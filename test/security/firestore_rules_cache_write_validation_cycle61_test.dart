// TDD Red フェーズ
// Cycle 61: 公開キャッシュ（restaurant_cache_v2 / place_reviews_cache）の
//           write ルールに「top-level キー形状 + 型検証」を追加する
//           (Cycle 60 Security WARNING ISSUE-1 / Firestore キャッシュポイズニング
//            多層防御の 1 枚)
//
// 問題:
//   両コレクションの write ルールは現状 `allow write: if request.auth != null`
//   のみで、書き込みペイロードの **キー形状・型を一切検証していない**。
//   認証済みなら誰でも:
//     - `restaurants` に list 以外（string / map / number）を書ける
//       → reader 側のパース（list 前提）を静かに破壊する型混同。
//     - 想定外フィールド（任意キー）を注入してドキュメントを汚染できる。
//   rules 単独（lib/・functions/ 非接触）でこの 2 つを遮断するのが本タスク。
//
// 修正方針（rules のみ）:
//   restaurant_cache_v2 の write を以下へ強化（read: if true は温存）:
//     allow write: if request.auth != null
//         && request.resource.data.keys().hasOnly(['restaurants', 'cached_at'])
//         && request.resource.data.restaurants is list
//         && request.resource.data.cached_at is timestamp;
//   place_reviews_cache の write を以下へ強化（read: if true は温存）:
//     allow write: if request.auth != null
//         && request.resource.data.keys().hasOnly(['reviews', 'cached_at'])
//         && request.resource.data.reviews is list
//         && request.resource.data.cached_at is timestamp;
//
//   `is` 型チェックがフィールドの存在も兼ねる（欠落フィールドは型不一致で弾く）
//   ため、必須キーは `is list`/`is timestamp` で担保し、`hasOnly` が想定外
//   フィールド注入を遮断する。`hasAll` は不要。
//
// スコープ厳守:
//   - 対象 2 ブロックの `allow write` 行のみ変更。read は if true 温存。
//   - **array 要素反復・サイズ cap は付けない**（rules は配列反復不可・
//     1 doc 1MB 上限・cap 誤設定こそ Cycle 54 型のサイレント故障源）。
//   - 正規 writer ペイロード `{restaurants|reviews: list, cached_at: timestamp}`
//     が許可されること（ACCEPT 回帰）を rules レベルで凍結し、キャッシュ全拒否
//     → API 課金増の再発を防ぐ。
//
// テスト戦略（flutter_test のみ・静的解析）:
//   firestore.rules を文字列として読み、対象ブロックの write 条件に
//   hasOnly / is list / is timestamp が含まれることを検証する。さらに正規
//   writer（service）の set ペイロードキーと hasOnly 許可集合の **完全一致**
//   をクロスチェックして ACCEPT 不変条件を凍結する。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/firestore_rules_helpers.dart';

/// rules ブロックから `keys().hasOnly([...])` の許可キー集合を抽出する。
/// 宣言が無ければ空集合（＝検証未追加）。
Set<String> _extractHasOnlyKeys(String block) {
  final m = RegExp(r'keys\(\)\.hasOnly\(\[([^\]]*)\]\)').firstMatch(block);
  if (m == null) return <String>{};
  return RegExp("['\"]([^'\"]+)['\"]")
      .allMatches(m.group(1)!)
      .map((x) => x.group(1)!)
      .toSet();
}

/// service ファイルの `.set({ ... })` 呼び出しから書き込みキー集合を抽出する。
/// `'key':` 形式のマップキーを拾う。正規 writer のペイロード形状を凍結用に取得。
Set<String> _extractSetPayloadKeys(String serviceContent) {
  final setMatch =
      RegExp(r'\.set\(\{(.*?)\}\)', dotAll: true).firstMatch(serviceContent);
  if (setMatch == null) return <String>{};
  return RegExp(r'''['"](\w+)['"]\s*:''')
      .allMatches(setMatch.group(1)!)
      .map((x) => x.group(1)!)
      .toSet();
}


// 現行コレクション名を単一の真実(サービス実装)から動的取得（リネーム追従）
String _currentCacheCollection() {
  final src =
      File('lib/services/restaurant_cache_service.dart').readAsStringSync();
  final m =
      RegExp(r"_collection = '(restaurant_cache_v\d+)'").firstMatch(src);
  if (m == null) {
    fail('restaurant_cache_service.dart から _collection 名を抽出できません');
  }
  return m.group(1)!;
}

void main() {
  late String rulesContent;

  setUp(() {
    final file = File('firestore.rules');
    if (!file.existsSync()) {
      fail('firestore.rules が存在しません。');
    }
    rulesContent = file.readAsStringSync();
  });

  // ---------------------------------------------------------------------------
  // restaurant_cache_v2
  // ---------------------------------------------------------------------------
  group('セキュリティ — restaurant_cache_v2 write 形状/型検証 (Cycle 61)', () {
    const expectedKeys = {'restaurants', 'cached_at'};

    test(
        'write ルールに keys().hasOnly があるとき '
        '想定外フィールド注入がルールレベルで遮断される', () {
      final block = extractMatchBlock(rulesContent, _currentCacheCollection());
      expect(block, isNotNull,
          reason: 'restaurant_cache_v2 の match ブロックが見つかりません。');
      final normalized = normalizeWhitespace(block!);

      expect(
        normalized.contains('keys().hasOnly('),
        isTrue,
        reason: 'restaurant_cache_v2 の write に `keys().hasOnly([...])` が'
            'ありません。\n'
            '\n'
            '現状の write は `if request.auth != null` のみで、認証済みなら\n'
            '任意キーを注入できる。top-level キーを\n'
            '`['
            "'restaurants', 'cached_at'"
            ']` に固定し、想定外フィールド注入を遮断すること。\n'
            '\n'
            'ブロックの内容:\n$block',
      );
    });

    test(
        'hasOnly が許可するキーが {restaurants, cached_at} に一致するとき '
        '過不足ないキー形状が凍結される', () {
      final block = extractMatchBlock(rulesContent, _currentCacheCollection());
      expect(block, isNotNull);
      final keys = _extractHasOnlyKeys(block!);

      expect(
        keys,
        equals(expectedKeys),
        reason: 'restaurant_cache_v2 の hasOnly 許可キーが\n'
            '  実際   : $keys\n'
            '  期待   : $expectedKeys\n'
            'と一致しません。正規 writer は restaurants / cached_at の 2 キー\n'
            'のみを書く（restaurant_cache_service.dart:56）。許可集合が writer\n'
            'より狭いと正規書込が全拒否（API コスト増）、広いと想定外フィールド\n'
            '注入を許す。',
      );
    });

    test(
        'restaurants が is list で検証されるとき '
        'list 以外を書いて reader のパースを破壊できない', () {
      final block = extractMatchBlock(rulesContent, _currentCacheCollection());
      expect(block, isNotNull);
      final normalized = normalizeWhitespace(block!);

      expect(
        normalized.contains('.restaurants is list'),
        isTrue,
        reason: 'restaurant_cache_v2 の write に '
            '`request.resource.data.restaurants is list` がありません。\n'
            'reader は restaurants を list 前提でパースする。string/map/number\n'
            'を書かれると静かにパースが壊れる（型混同）。`is list` で弾くこと。\n'
            '\n'
            'ブロックの内容:\n$block',
      );
    });

    test(
        'cached_at が is timestamp で検証されるとき '
        'タイムスタンプ以外の混入を弾く', () {
      final block = extractMatchBlock(rulesContent, _currentCacheCollection());
      expect(block, isNotNull);
      final normalized = normalizeWhitespace(block!);

      expect(
        normalized.contains('.cached_at is timestamp'),
        isTrue,
        reason: 'restaurant_cache_v2 の write に '
            '`request.resource.data.cached_at is timestamp` がありません。\n'
            '正規 writer は serverTimestamp() を書く。型を固定すること。\n'
            '\n'
            'ブロックの内容:\n$block',
      );
    });

    test(
        '正規 writer の set ペイロードキーが hasOnly 許可集合と完全一致するとき '
        '正規書込が ACCEPT され続ける（キャッシュ全拒否→API 課金増を防ぐ）', () {
      final block = extractMatchBlock(rulesContent, _currentCacheCollection());
      expect(block, isNotNull);
      final ruleKeys = _extractHasOnlyKeys(block!);

      final serviceFile =
          File('lib/services/restaurant_cache_service.dart');
      expect(serviceFile.existsSync(), isTrue,
          reason: 'restaurant_cache_service.dart が存在しません。');
      final writerKeys =
          _extractSetPayloadKeys(serviceFile.readAsStringSync());

      // writer 側が想定形状であることを独立に固定（writer が増えたら気付く）。
      expect(
        writerKeys,
        equals(expectedKeys),
        reason: 'restaurant_cache_service の set ペイロードキーが\n'
            '  実際: $writerKeys / 期待: $expectedKeys\n'
            'と一致しません。writer が形状を変えたら rules の hasOnly も同時に\n'
            '更新すること（CLAUDE.md: 仕様変更は波及を一括修正）。',
      );

      // rules の許可集合と writer の書込集合が一致 ＝ 正規ペイロード ACCEPT 凍結。
      expect(
        ruleKeys,
        equals(writerKeys),
        reason: 'rules の hasOnly 許可集合 $ruleKeys と writer の書込キー\n'
            '$writerKeys が一致しません。\n'
            '不一致だと正規ペイロードがルールで全拒否され、キャッシュが効かず\n'
            '毎回 Google Places を叩いて API 課金が膨らむサイレント故障になる。',
      );
    });

    test(
        'write が認証必須（request.auth != null）を温存しているとき '
        '無認証書込への退行が無い（リグレッション凍結）', () {
      final block = extractMatchBlock(rulesContent, _currentCacheCollection());
      expect(block, isNotNull);
      final normalized = normalizeWhitespace(block!);

      expect(
        normalized.contains('allow write: if request.auth != null'),
        isTrue,
        reason: 'restaurant_cache_v2 の write 先頭の '
            '`allow write: if request.auth != null` が失われています。\n'
            '形状/型検証を足す際も認証必須は温存すること。\n'
            '\n'
            'ブロックの内容:\n$block',
      );
      expect(
        normalized.contains('allow write: if true'),
        isFalse,
        reason: 'restaurant_cache_v2 の write が `if true`（無認証で全公開）に'
            '誤開放されています。',
      );
    });

    test(
        'read が if true を温存しているとき '
        'キャッシュ公開 read が壊れない（リグレッション凍結）', () {
      final block = extractMatchBlock(rulesContent, _currentCacheCollection());
      expect(block, isNotNull);
      expect(
        normalizeWhitespace(block!).contains('allow read: if true'),
        isTrue,
        reason: 'restaurant_cache_v2 の `allow read: if true` が失われています。\n'
            'read が閉じるとキャッシュヒットしなくなり API コストが増える。',
      );
    });

    test(
        'array 要素反復・サイズ cap を付けていないとき '
        'Cycle 54 型のサイレント故障源を作らない', () {
      final block = extractMatchBlock(rulesContent, _currentCacheCollection());
      expect(block, isNotNull);
      final normalized = normalizeWhitespace(block!);

      // 配列要素の添字アクセス（rules は配列反復不可・Cycle 54 の cap 誤設定源）。
      expect(
        normalized.contains('.restaurants['),
        isFalse,
        reason: 'restaurant_cache_v2 の write で restaurants 配列を添字\n'
            'アクセス（要素反復）しています。rules は配列反復に不向きで、\n'
            'cap 誤設定はキャッシュ全拒否→API コスト増のサイレント故障源。\n'
            'top-level の hasOnly + is list までに留めること。\n'
            '\n'
            'ブロックの内容:\n$block',
      );
      // restaurants.size() による要素数 cap も付けない。
      expect(
        normalized.contains('.restaurants.size()'),
        isFalse,
        reason: 'restaurant_cache_v2 の write に restaurants の size() cap が'
            'あります。\n'
            '要素数上限は付けない（1 doc 1MB 上限が既にある / cap 誤設定が\n'
            'サイレント故障源）。is list の型検証までに留めること。\n'
            '\n'
            'ブロックの内容:\n$block',
      );
    });
  });

  // ---------------------------------------------------------------------------
  // place_reviews_cache
  // ---------------------------------------------------------------------------
  group('セキュリティ — place_reviews_cache write 形状/型検証 (Cycle 61)', () {
    const expectedKeys = {'reviews', 'cached_at'};

    test(
        'write ルールに keys().hasOnly があるとき '
        '想定外フィールド注入がルールレベルで遮断される', () {
      final block = extractMatchBlock(rulesContent, 'place_reviews_cache');
      expect(block, isNotNull,
          reason: 'place_reviews_cache の match ブロックが見つかりません。');
      final normalized = normalizeWhitespace(block!);

      expect(
        normalized.contains('keys().hasOnly('),
        isTrue,
        reason: 'place_reviews_cache の write に `keys().hasOnly([...])` が'
            'ありません。\n'
            'top-level キーを `['
            "'reviews', 'cached_at'"
            ']` に固定し、想定外フィールド注入を遮断すること。\n'
            '\n'
            'ブロックの内容:\n$block',
      );
    });

    test(
        'hasOnly が許可するキーが {reviews, cached_at} に一致するとき '
        '過不足ないキー形状が凍結される', () {
      final block = extractMatchBlock(rulesContent, 'place_reviews_cache');
      expect(block, isNotNull);
      final keys = _extractHasOnlyKeys(block!);

      expect(
        keys,
        equals(expectedKeys),
        reason: 'place_reviews_cache の hasOnly 許可キーが\n'
            '  実際   : $keys\n'
            '  期待   : $expectedKeys\n'
            'と一致しません。正規 writer は reviews / cached_at の 2 キーのみを\n'
            '書く（place_reviews_service.dart:182）。',
      );
    });

    test(
        'reviews が is list で検証されるとき '
        'list 以外を書いて reader のパースを破壊できない', () {
      final block = extractMatchBlock(rulesContent, 'place_reviews_cache');
      expect(block, isNotNull);
      final normalized = normalizeWhitespace(block!);

      expect(
        normalized.contains('.reviews is list'),
        isTrue,
        reason: 'place_reviews_cache の write に '
            '`request.resource.data.reviews is list` がありません。\n'
            'reader は reviews を list 前提でパースする。`is list` で弾くこと。\n'
            '\n'
            'ブロックの内容:\n$block',
      );
    });

    test(
        'cached_at が is timestamp で検証されるとき '
        'タイムスタンプ以外の混入を弾く', () {
      final block = extractMatchBlock(rulesContent, 'place_reviews_cache');
      expect(block, isNotNull);
      final normalized = normalizeWhitespace(block!);

      expect(
        normalized.contains('.cached_at is timestamp'),
        isTrue,
        reason: 'place_reviews_cache の write に '
            '`request.resource.data.cached_at is timestamp` がありません。\n'
            '\n'
            'ブロックの内容:\n$block',
      );
    });

    test(
        '正規 writer の set ペイロードキーが hasOnly 許可集合と完全一致するとき '
        '正規書込が ACCEPT され続ける（キャッシュ全拒否→API 課金増を防ぐ）', () {
      final block = extractMatchBlock(rulesContent, 'place_reviews_cache');
      expect(block, isNotNull);
      final ruleKeys = _extractHasOnlyKeys(block!);

      final serviceFile = File('lib/services/place_reviews_service.dart');
      expect(serviceFile.existsSync(), isTrue,
          reason: 'place_reviews_service.dart が存在しません。');
      final writerKeys =
          _extractSetPayloadKeys(serviceFile.readAsStringSync());

      expect(
        writerKeys,
        equals(expectedKeys),
        reason: 'place_reviews_service の set ペイロードキーが\n'
            '  実際: $writerKeys / 期待: $expectedKeys\n'
            'と一致しません。writer が形状を変えたら rules も同時更新すること。',
      );
      expect(
        ruleKeys,
        equals(writerKeys),
        reason: 'rules の hasOnly 許可集合 $ruleKeys と writer の書込キー\n'
            '$writerKeys が一致しません。正規ペイロードが全拒否されると口コミ\n'
            'キャッシュが効かず毎回 Google Places を叩く課金膨張になる。',
      );
    });

    test(
        'write が認証必須（request.auth != null）を温存しているとき '
        '無認証書込への退行が無い（リグレッション凍結）', () {
      final block = extractMatchBlock(rulesContent, 'place_reviews_cache');
      expect(block, isNotNull);
      final normalized = normalizeWhitespace(block!);

      expect(
        normalized.contains('allow write: if request.auth != null'),
        isTrue,
        reason: 'place_reviews_cache の '
            '`allow write: if request.auth != null` が失われています。\n'
            '\n'
            'ブロックの内容:\n$block',
      );
      expect(
        normalized.contains('allow write: if true'),
        isFalse,
        reason: 'place_reviews_cache の write が `if true` に誤開放されています。',
      );
    });

    test(
        'read が if true を温存しているとき '
        'キャッシュ公開 read が壊れない（リグレッション凍結）', () {
      final block = extractMatchBlock(rulesContent, 'place_reviews_cache');
      expect(block, isNotNull);
      expect(
        normalizeWhitespace(block!).contains('allow read: if true'),
        isTrue,
        reason: 'place_reviews_cache の `allow read: if true` が失われています。',
      );
    });

    test(
        'array 要素反復・サイズ cap を付けていないとき '
        'Cycle 54 型のサイレント故障源を作らない', () {
      final block = extractMatchBlock(rulesContent, 'place_reviews_cache');
      expect(block, isNotNull);
      final normalized = normalizeWhitespace(block!);

      expect(
        normalized.contains('.reviews['),
        isFalse,
        reason: 'place_reviews_cache の write で reviews 配列を添字アクセス\n'
            '（要素反復）しています。top-level の hasOnly + is list に留めること。\n'
            '\n'
            'ブロックの内容:\n$block',
      );
      expect(
        normalized.contains('.reviews.size()'),
        isFalse,
        reason: 'place_reviews_cache の write に reviews の size() cap が'
            'あります。\n'
            '要素数上限は付けない（cap 誤設定がサイレント故障源）。\n'
            '\n'
            'ブロックの内容:\n$block',
      );
    });
  });
}
