// TDD Red フェーズ
// Cycle 87: 集計系 5 コレクションの write 形状を `hasOnly` + 型固定で硬化する
//           (Security レビュー INFO: firestore.rules:122-141 の形状未検証穴)
//
// 問題:
//   集計系 5 コレクション
//     station_counts / station_demand / category_demand /
//     reservation_leads / decided_restaurants
//   の write ルールは現状すべて `allow write: if request.auth != null` のみで、
//   書き込みペイロードの **キー形状・型を一切検証していない**。
//   これらは read が公開（`allow read: if true`、ランキング表示用）なので、
//   認証済みなら誰でも:
//     - 想定外フィールド（任意キー）を注入してドキュメントを汚染できる。
//     - count / click_count 等の**集計カウンタに数値以外**（string/map 等）を
//       書いて、reader 側の orderBy('count') / パースを静かに破壊できる。
//   → 汚染ペイロードが全クライアントのランキング表示に反映される実在ギャップ。
//   隣の restaurant_cache_v3 で確立済みの `hasOnly` + `is <type>` パターン
//   (firestore.rules:101-107) の横展開で rules 単独で塞ぐのが本タスク。
//
// 修正方針（rules のみ・read: if true / auth 必須は温存）:
//   各ブロックの write を
//     allow write: if request.auth != null
//         && request.resource.data.keys().hasOnly([<writer の全キー>])
//         && request.resource.data.<counter> is int       // 集計カウンタを数値固定
//         && request.resource.data.updated_at is timestamp; // 更新時刻を型固定
//   へ強化する。`<counter>` は count / click_count / lead_count / decided_count。
//
// スコープ厳守（CLAUDE.md: 波及未確認で進めるな / 微小ガード量産禁止）:
//   - **area は String? でありヌル書き込みが正規**（logReservationTap /
//     logRestaurantDecided は area:null を書く）。`area is string` を足すと
//     正規の null-area 書き込みが全拒否される。area は hasOnly に含めるのみで
//     **型固定しない**（このテストが回帰として凍結する）。
//   - **count 値そのものの単調性ガード（monotonic）は付けない**。merge 増分
//     書き込み（FieldValue.increment）を壊すリスクがあり Cycle 88 候補へ分離。
//     型固定（is int）に留める。
//   - 配列ではないので添字アクセス・size() cap は付けない。
//
// テスト戦略（flutter_test のみ・静的解析）:
//   firestore.rules を文字列として読み、各ブロックの write 条件に
//   hasOnly / <counter> is int / updated_at is timestamp が含まれることを検証。
//   さらに正規 writer（analytics_service.dart）の set ペイロードキーと
//   hasOnly 許可集合の **完全一致** をクロスチェックし、ACCEPT 不変条件を凍結する。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/firestore_rules_helpers.dart';

/// rules ブロックから `keys().hasOnly([...])` の許可キー集合を抽出する。
/// 宣言が無ければ空集合（＝検証未追加 = Red）。
Set<String> _extractHasOnlyKeys(String block) {
  final m = RegExp(r'keys\(\)\.hasOnly\(\[([^\]]*)\]\)').firstMatch(block);
  if (m == null) return <String>{};
  return RegExp("['\"]([^'\"]+)['\"]")
      .allMatches(m.group(1)!)
      .map((x) => x.group(1)!)
      .toSet();
}

/// analytics_service.dart の `collection('<col>') ... .set({ ... }, SetOptions`
/// から、その集計コレクションへの set ペイロードキー集合を抽出する。
/// `'key':`（コロンが続くマップキー）のみを拾うため、`ctx['day_of_week']` の
/// ような添字アクセス（コロンが続かない）は値として除外される。
Set<String> _extractWriterKeys(String serviceContent, String collection) {
  final m = RegExp(
    "collection\\('$collection'\\)[\\s\\S]*?\\.set\\(\\{([\\s\\S]*?)\\}, SetOptions",
  ).firstMatch(serviceContent);
  if (m == null) return <String>{};
  return RegExp(r'''['"](\w+)['"]\s*:''')
      .allMatches(m.group(1)!)
      .map((x) => x.group(1)!)
      .toSet();
}

/// 集計コレクションの仕様（コレクション名 / 期待キー集合 / 集計カウンタ名 /
/// area を持つ（= null 書き込み正規）か）。
class _Agg {
  final String collection;
  final Set<String> expectedKeys;
  final String counterField;
  final bool hasNullableArea;
  const _Agg(
    this.collection,
    this.expectedKeys,
    this.counterField,
    this.hasNullableArea,
  );
}

void main() {
  late String rulesContent;
  late String serviceContent;

  setUp(() {
    final rulesFile = File('firestore.rules');
    if (!rulesFile.existsSync()) {
      fail('firestore.rules が存在しません。');
    }
    rulesContent = rulesFile.readAsStringSync();

    final serviceFile = File('lib/services/analytics_service.dart');
    if (!serviceFile.existsSync()) {
      fail('lib/services/analytics_service.dart が存在しません。');
    }
    serviceContent = serviceFile.readAsStringSync();
  });

  // 正規 writer（analytics_service.dart）の固定キー set 形状に対応。
  const aggs = <_Agg>[
    _Agg('station_counts',
        {'station_name', 'station_index', 'count', 'updated_at'}, 'count', false),
    _Agg(
        'station_demand',
        {'station_name', 'time_slot', 'day_of_week', 'count', 'updated_at'},
        'count',
        false),
    _Agg('category_demand', {'category', 'click_count', 'updated_at'},
        'click_count', false),
    _Agg(
        'reservation_leads',
        {'restaurant_name', 'category', 'area', 'lead_count', 'updated_at'},
        'lead_count',
        true),
    _Agg(
        'decided_restaurants',
        {'restaurant_name', 'category', 'area', 'decided_count', 'updated_at'},
        'decided_count',
        true),
  ];

  for (final agg in aggs) {
    group('セキュリティ — ${agg.collection} write 形状/型硬化 (Cycle 87)', () {
      // ----------------------------------------------------------------------
      // (1) hasOnly が無いとき = 任意フィールド注入が可能 → 追加されると Green
      // ----------------------------------------------------------------------
      test(
          'write ルールに keys().hasOnly があるとき '
          '想定外フィールド注入がルールレベルで遮断される', () {
        final block = extractMatchBlock(rulesContent, agg.collection);
        expect(block, isNotNull,
            reason: '${agg.collection} の match ブロックが見つかりません。');
        final normalized = normalizeWhitespace(block!);

        expect(
          normalized.contains('keys().hasOnly('),
          isTrue,
          reason: '${agg.collection} の write に `keys().hasOnly([...])` が'
              'ありません。\n'
              '現状 write は `if request.auth != null` のみで、認証済みなら任意キーを\n'
              '注入できる。read が公開（ランキング表示）なので汚染が全クライアントに\n'
              '出る。top-level キーを正規 writer の集合に固定すること。\n'
              '\nブロックの内容:\n$block',
        );
      });

      // ----------------------------------------------------------------------
      // (2) hasOnly 許可集合が正規 writer のキー集合と完全一致
      //     （狭い→正規書込全拒否で集計が止まる / 広い→注入を許す）
      // ----------------------------------------------------------------------
      test(
          'hasOnly の許可キーが正規 writer の set ペイロードと完全一致するとき '
          '過不足ないキー形状が凍結される', () {
        final block = extractMatchBlock(rulesContent, agg.collection);
        expect(block, isNotNull);
        final ruleKeys = _extractHasOnlyKeys(block!);
        final writerKeys = _extractWriterKeys(serviceContent, agg.collection);

        // writer 側が想定形状であることを独立に固定（writer が変わったら気付く）。
        expect(
          writerKeys,
          equals(agg.expectedKeys),
          reason: '${agg.collection} の analytics_service.dart set ペイロードキーが\n'
              '  実際: $writerKeys\n  期待: ${agg.expectedKeys}\n'
              'と一致しません。writer が形状を変えたら rules の hasOnly も同 commit で\n'
              '更新すること（CLAUDE.md: 仕様変更は波及を一括修正）。',
        );

        // rules の許可集合 == writer の書込集合 ＝ 正規ペイロード ACCEPT 凍結。
        expect(
          ruleKeys,
          equals(writerKeys),
          reason: '${agg.collection} の hasOnly 許可集合\n  rules : $ruleKeys\n'
              '  writer: $writerKeys\n'
              'が一致しません。狭いと正規の集計書込が全拒否されランキングが更新\n'
              'されなくなる。広いと想定外フィールド注入を許す。',
        );
      });

      // ----------------------------------------------------------------------
      // (3) 集計カウンタの数値固定（orderBy/パース破壊を遮断）
      // ----------------------------------------------------------------------
      test(
          '集計カウンタ ${agg.counterField} が is int で検証されるとき '
          '数値以外を書いて orderBy/パースを破壊できない', () {
        final block = extractMatchBlock(rulesContent, agg.collection);
        expect(block, isNotNull);
        final normalized = normalizeWhitespace(block!);

        expect(
          normalized.contains('.${agg.counterField} is int'),
          isTrue,
          reason: '${agg.collection} の write に '
              '`request.resource.data.${agg.counterField} is int` がありません。\n'
              '正規 writer は FieldValue.increment(1)（整数）を書く。string/map を\n'
              '書かれると reader の orderBy/集計が静かに壊れる。`is int` で固定すること。\n'
              '\nブロックの内容:\n$block',
        );
      });

      // ----------------------------------------------------------------------
      // (4) updated_at の timestamp 固定
      // ----------------------------------------------------------------------
      test(
          'updated_at が is timestamp で検証されるとき '
          'タイムスタンプ以外の混入を弾く', () {
        final block = extractMatchBlock(rulesContent, agg.collection);
        expect(block, isNotNull);
        final normalized = normalizeWhitespace(block!);

        expect(
          normalized.contains('.updated_at is timestamp'),
          isTrue,
          reason: '${agg.collection} の write に '
              '`request.resource.data.updated_at is timestamp` がありません。\n'
              '正規 writer は serverTimestamp() を書く（rules 上は request.time =\n'
              'timestamp）。型を固定すること。\n\nブロックの内容:\n$block',
        );
      });

      // ----------------------------------------------------------------------
      // (5) area を持つコレクションは area を型固定しない（null 書き込みが正規）
      //     ※ 既に Red の (3)(4) を満たした実装が誤って area is string を足すと
      //       正規の null-area 書込を全拒否する事故を凍結で防ぐ。
      // ----------------------------------------------------------------------
      if (agg.hasNullableArea) {
        test(
            'area は String? で null 書き込みが正規のとき '
            '`area is string` で正規の null-area 書込を全拒否しない', () {
          final block = extractMatchBlock(rulesContent, agg.collection);
          expect(block, isNotNull);
          final normalized = normalizeWhitespace(block!);

          expect(
            normalized.contains('.area is string'),
            isFalse,
            reason: '${agg.collection} の write に `request.resource.data.area is '
                'string` があります。\n'
                'area は logReservationTap / logRestaurantDecided で null を書く\n'
                '正規パスがある（String? area）。`is string` は null を弾くため、\n'
                '正規の null-area 書込が全拒否される。area は hasOnly に含めるのみで\n'
                '型固定しないこと。\n\nブロックの内容:\n$block',
          );

          // area は許可キーには含める（hasOnly から漏らすと正規書込が拒否される）。
          final ruleKeys = _extractHasOnlyKeys(block);
          expect(
            ruleKeys.contains('area'),
            isTrue,
            reason: '${agg.collection} の hasOnly に area が含まれていません。\n'
                '正規 writer は area キーを書くため、hasOnly から漏らすと\n'
                '正規書込が全拒否される。',
          );
        });
      }

      // ----------------------------------------------------------------------
      // (R1) 公開 read 温存（リグレッション凍結 / 既に Green）
      // ----------------------------------------------------------------------
      test(
          'read が if true を温存しているとき '
          'ランキング公開 read が壊れない（リグレッション凍結）', () {
        final block = extractMatchBlock(rulesContent, agg.collection);
        expect(block, isNotNull);
        expect(
          normalizeWhitespace(block!).contains('allow read: if true'),
          isTrue,
          reason: '${agg.collection} の `allow read: if true` が失われています。\n'
              'read が閉じるとランキング表示が壊れる。形状硬化で read は触らないこと。',
        );
      });

      // ----------------------------------------------------------------------
      // (R2) 認証必須温存・無認証全公開への退行なし（リグレッション凍結）
      // ----------------------------------------------------------------------
      test(
          'write が認証必須を温存しているとき '
          '無認証書込への退行が無い（リグレッション凍結）', () {
        final block = extractMatchBlock(rulesContent, agg.collection);
        expect(block, isNotNull);
        final normalized = normalizeWhitespace(block!);

        expect(
          normalized.contains('allow write: if request.auth != null'),
          isTrue,
          reason: '${agg.collection} の write 先頭の '
              '`allow write: if request.auth != null` が失われています。\n'
              '形状/型検証を足す際も認証必須は温存すること。',
        );
        expect(
          normalized.contains('allow write: if true'),
          isFalse,
          reason: '${agg.collection} の write が `if true`（無認証で全公開）に'
              '誤開放されています。',
        );
      });

      // ----------------------------------------------------------------------
      // (R3) 配列添字・size() cap を付けない（Cycle 54 型サイレント故障源回避）
      // ----------------------------------------------------------------------
      test(
          '配列添字アクセス・size() cap を付けていないとき '
          'Cycle 54 型のサイレント故障源を作らない', () {
        final block = extractMatchBlock(rulesContent, agg.collection);
        expect(block, isNotNull);
        final normalized = normalizeWhitespace(block!);
        expect(
          normalized.contains('.size()'),
          isFalse,
          reason: '${agg.collection} の write に size() cap があります。\n'
              '集計ドキュメントはフラットなマップで配列反復は不要。cap 誤設定は\n'
              '正規書込全拒否のサイレント故障源（Cycle 54）。hasOnly + is <type> に\n'
              '留めること。\n\nブロックの内容:\n$block',
        );
      });
    });
  }
}
