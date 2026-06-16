// TDD Red フェーズ（Cycle 69: dead code rating_enrichment_service 一掃
//                + ポリシー第5条の条番号誤参照修正）
//
// 背景:
//   (1) dead code: lib/services/rating_enrichment_service.dart（397 行）は
//       production 呼出 0 件（lib/ 内の参照はファイル自身のみ）。Google Places
//       Text Search（課金 API）へ店舗名を送るコードが残り続け、ポリシー第3条
//       との突合のたびに「dead code だから過少記載ではない」という確認コストが
//       発生している（Cycle 68 Critic WARNING-1）。Cycle 68 で削除した
//       旧 photo URL 検証ユーティリティと完全同型の「呼出ゼロは即削除」違反。
//   (2) 条番号誤参照: policy_screen.dart:123（第5条）が「第7条に記載の
//       お問い合わせ窓口」と記載。第7条は「プライバシーポリシーの変更」で、
//       お問い合わせは第8条（:57 は正しく第8条を参照）。改定日は Cycle 68
//       （同日サイクル2）で更新済みのため、同日中の修正で再 bump 不要と判断
//       （Cycle 68 Critic WARNING-4）。
//
// 受け入れ条件（A〜E）:
//   A: rating_enrichment_service.dart を削除し、lib/ 全域に残骸キーワードゼロ
//   B: test 側の依存・参照も同 commit で一掃する（本テストファイル自身は除外）
//      - 削除: rating_enrichment_real_api_test.dart（サービスを import）
//      - 削除: rating_enrichment_real_api_guard_cycle34_test.dart（隔離対象が消滅）
//      - 削除: rating_enrichment_log_redaction_cycle42_test.dart（File 読込検査対象が消滅）
//      - コメント整合化のみ: restaurant_to_json_photo_ref_cycle34_test.dart /
//        visited_restaurant_to_json_photo_ref_cycle35_test.dart
//        （アサーション本体 = restaurant_cache 経路の API キー漏洩ガードは無変更）
//   C: 第5条の誤参照「第7条に記載のお問い合わせ窓口」→「第8条に記載の
//      お問い合わせ窓口」に修正。:57 の正しい記載と条タイトルは無変更
//   D: （Cycle 70 で時限テスト D1「改定日の維持」を撤去済み。改定日の検査は
//      test/screens/policy_screen_revision_date_test.dart が唯一の正）
//   E: ガードレール温存 — lib/utils/photo_ref.dart（history/visited/reserved/
//      voting 等 10 ファイルが現役利用・削除厳禁）/ model テスト 2 件の
//      `&key=` 漏洩ガード / 利用規約側の独自条番号（第7条（免責事項）等）
//
// Engineer への実装依頼は team/workspace/tdd_tests.md を参照。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 本テストファイル自身の正規パス（test/ 走査からの除外用）。
/// Cycle 66/68 の前例に倣い endsWith ではなく完全一致で除外する。
bool _isSelf(String path) =>
    path == 'test/dead_code_policy_article_cycle69_test.dart';

String _read(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    fail('$path が存在しません。（ファイル非存在のまま PASS させると偽グリーンになります）');
  }
  return file.readAsStringSync();
}

/// dir 配下の .dart ファイルから pattern を含むものを列挙する。
List<String> _offenders(String dir, Pattern pattern,
    {bool Function(String path)? exclude}) {
  final offenders = <String>[];
  final files = Directory(dir)
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'));
  for (final f in files) {
    if (exclude != null && exclude(f.path)) continue;
    if (f.readAsStringSync().contains(pattern)) {
      offenders.add(f.path);
    }
  }
  return offenders;
}

void main() {
  // ══════════════════════════════════════════════════════════════
  // [A] dead code 一掃 — rating_enrichment_service
  // ══════════════════════════════════════════════════════════════
  group('Cycle 69 [A] rating_enrichment_service の dead code 一掃', () {
    test('[A1] production 呼出がゼロのとき lib/services/rating_enrichment_service.dart が存在しない',
        () {
      expect(
        File('lib/services/rating_enrichment_service.dart').existsSync(),
        isFalse,
        reason: 'RatingEnrichmentService は lib/ 内で自分自身以外から一切参照'
            'されない dead code（397 行）。Google Places Text Search（課金 API）'
            'へ店舗名を送るコードが残り続けると、ポリシー第3条との突合のたびに'
            '確認コストが発生する（Cycle 68 Critic が実際にヒヤリとした箇所）。\n'
            'CLAUDE.md「呼出ゼロの関数/Widget は即削除」に従いファイルごと削除すること。',
      );
    });

    test('[A2] lib/ 全域を走査したとき rating_enrichment の残骸キーワードがゼロになる', () {
      final offenders = <String>{
        ..._offenders('lib', 'rating_enrichment'),
        ..._offenders('lib', 'RatingEnrichmentService'),
      };
      expect(
        offenders,
        isEmpty,
        reason: '削除した概念のキーワードが lib/ に残存しています: $offenders\n'
            'CLAUDE.md「機能削除時はキーワードを 1 ワードずつ grep し残骸を全部消す」。',
      );
    });
  });

  // ══════════════════════════════════════════════════════════════
  // [B] test 側の残骸一掃
  // ══════════════════════════════════════════════════════════════
  group('Cycle 69 [B] test 側の rating_enrichment 残骸一掃', () {
    test('[B1] 対象実装を削除したとき test/services/rating_enrichment_real_api_test.dart も存在しない',
        () {
      expect(
        File('test/services/rating_enrichment_real_api_test.dart').existsSync(),
        isFalse,
        reason: 'real_api テストは削除対象の RatingEnrichmentService.enrich を'
            'import / 呼び出ししており、実装削除後はコンパイル不能の残骸になる。'
            '実装と同じ commit で削除すること。',
      );
    });

    test('[B2] 隔離対象が消滅したとき test/security/rating_enrichment_real_api_guard_cycle34_test.dart も存在しない',
        () {
      expect(
        File('test/security/rating_enrichment_real_api_guard_cycle34_test.dart')
            .existsSync(),
        isFalse,
        reason: 'cycle34 ガードは「real_api テストが通常 flutter test から隔離'
            'されているか」を検査するメタテスト。隔離対象（B1）が消滅すると'
            '存在意義がなくなる（File 読込で fail し赤化する）ため同 commit で'
            '削除すること。',
      );
    });

    test('[B3] 検査対象が消滅したとき test/security/rating_enrichment_log_redaction_cycle42_test.dart も存在しない',
        () {
      expect(
        File('test/security/rating_enrichment_log_redaction_cycle42_test.dart')
            .existsSync(),
        isFalse,
        reason: 'cycle42 ガードは rating_enrichment_service.dart の例外ログ漏洩を'
            'File 読込で機械検査している。検査対象ファイル（A1）の削除と同時に'
            '赤化するため同 commit で削除すること。',
      );
    });

    test('[B4] test/ 全域を走査したとき rating_enrichment への参照が本テスト以外ゼロになる', () {
      final offenders = <String>{
        ..._offenders('test', 'rating_enrichment', exclude: _isSelf),
        ..._offenders('test', 'RatingEnrichmentService', exclude: _isSelf),
      };
      expect(
        offenders,
        isEmpty,
        reason: 'test/ に rating_enrichment の参照が残存しています: $offenders\n'
            '既知の残骸（コメント整合化のみ。アサーション本体は無変更）:\n'
            '  - test/models/restaurant_to_json_photo_ref_cycle34_test.dart:4'
            '（背景コメントの出自記述）\n'
            '  - test/models/visited_restaurant_to_json_photo_ref_cycle35_test.dart:4'
            '（背景コメントの出自記述）\n'
            'コメントは「restaurant_cache 経路の API キー漏洩ガード」という現役の'
            '意義が伝わる記述へ書き換えること（削除済みサービス名への言及を残さない）。',
      );
    });
  });

  // ══════════════════════════════════════════════════════════════
  // [C] ポリシー第5条の条番号誤参照修正
  // ══════════════════════════════════════════════════════════════
  group('Cycle 69 [C] policy_screen 第5条の条番号誤参照', () {
    test('[C1] お問い合わせ窓口は第8条のとき 第5条の誤参照「第7条に記載のお問い合わせ窓口」が残っていない',
        () {
      final content = _read('lib/screens/policy_screen.dart');
      expect(
        content.contains('第7条に記載のお問い合わせ窓口'),
        isFalse,
        reason: '第5条（個人情報の開示・訂正・削除）が「第7条に記載のお問い合わせ'
            '窓口」と誤参照したまま。第7条は「プライバシーポリシーの変更」であり、'
            'お問い合わせ窓口は第8条。\n'
            '対象: lib/screens/policy_screen.dart:123。',
      );
    });

    test('[C2] 誤参照を修正したとき 第5条が「第8条に記載のお問い合わせ窓口」を参照する', () {
      final content = _read('lib/screens/policy_screen.dart');
      expect(
        content.contains('第8条に記載のお問い合わせ窓口までご連絡ください'),
        isTrue,
        reason: '誤参照の修正は文言削除ではなく正しい条番号（第8条）への置換で'
            '行うこと。開示・訂正等の連絡先案内自体は法令対応上必要な記載。',
      );
    });

    test('[C3] 修正は :123 のみのとき :57 の既存の正しい参照「第8条のお問い合わせ窓口」が無変更になる',
        () {
      final content = _read('lib/screens/policy_screen.dart');
      expect(
        content.contains('第8条のお問い合わせ窓口までご連絡ください。'),
        isTrue,
        reason: 'ガードレール: policy_screen.dart:57 は元から正しく第8条を参照'
            'している。:123 の修正に巻き込んで変更してはならない。',
      );
    });

    test('[C4] 条構成は無変更のとき プライバシーポリシーの第7条・第8条タイトルが維持される', () {
      final content = _read('lib/screens/policy_screen.dart');
      expect(
        content.contains('第7条（プライバシーポリシーの変更）'),
        isTrue,
        reason: 'ガードレール: 修正は参照側（第5条本文）のみ。第7条の条タイトル'
            'を変えてはならない。',
      );
      expect(
        content.contains('第8条（お問い合わせ）'),
        isTrue,
        reason: 'ガードレール: 参照先となる第8条（お問い合わせ）の条タイトルを'
            '変えてはならない。',
      );
    });

    test('[C5] 利用規約はスコープ外のとき 規約側の独自条番号（第7条（免責事項）等）が無変更になる', () {
      final content = _read('lib/screens/policy_screen.dart');
      expect(
        content.contains('第7条（免責事項）'),
        isTrue,
        reason: 'ガードレール: 利用規約 TermsScreen 側にも独自の第7条（免責事項）'
            'が存在する。プライバシーポリシーの条番号修正で「第7条」を一括置換'
            'すると規約側を巻き込むため、置換は完全一致フレーズで行うこと。',
      );
      expect(
        content.contains('第10条（お問い合わせ）'),
        isTrue,
        reason: 'ガードレール: 規約側のお問い合わせは第10条。無変更とすること。',
      );
    });
  });

  // ══════════════════════════════════════════════════════════════
  // [E] ガードレール温存（現状 Green の回帰ガード — 過剰削除の防止）
  // ══════════════════════════════════════════════════════════════
  group('Cycle 69 [E] ガードレール温存', () {
    test('[E1] photo_ref.dart は 10 ファイルが現役利用のとき 削除されず存在する', () {
      expect(
        File('lib/utils/photo_ref.dart').existsSync(),
        isTrue,
        reason: 'ガードレール: lib/utils/photo_ref.dart は history/visited/'
            'reserved/voting 等 10 ファイルが現役利用しており削除厳禁。\n'
            'rating_enrichment と名前的に近い領域（Google Places 写真 URL）だが'
            '役割が異なる。巻き込み削除してはならない（タスク明記の温存指定）。',
      );
    });

    test('[E2] restaurant_to_json_photo_ref_cycle34_test.dart のアサーション本体（API キー漏洩ガード）が無変更になる',
        () {
      final content =
          _read('test/models/restaurant_to_json_photo_ref_cycle34_test.dart');
      expect(
        content.contains('DUMMY_LEAKED_KEY_123'),
        isTrue,
        reason: 'ガードレール: restaurant_cache 経路の API キー漏洩ガード'
            '（&key= 完全排除）のテストデータは無変更とすること。'
            'コメント整合化（B4）でアサーション本体を巻き込んではならない。',
      );
      expect(
        content.contains("contains('&key=')"),
        isTrue,
        reason: 'ガードレール: `&key=` 排除アサーション本体は無変更とすること。',
      );
    });

    test('[E3] visited_restaurant_to_json_photo_ref_cycle35_test.dart のアサーション本体が無変更になる',
        () {
      final content = _read(
          'test/models/visited_restaurant_to_json_photo_ref_cycle35_test.dart');
      expect(
        content.contains('DUMMY_LEAKED_KEY_VISITED_111'),
        isTrue,
        reason: 'ガードレール: VisitedRestaurant 経路の API キー漏洩ガードの'
            'テストデータは無変更とすること。',
      );
      expect(
        content.contains("contains('&key=')"),
        isTrue,
        reason: 'ガードレール: `&key=` 排除アサーション本体は無変更とすること。',
      );
    });
  });
}
