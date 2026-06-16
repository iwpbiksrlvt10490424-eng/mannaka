// TDD Red フェーズ（Cycle 68: 口コミ機能全廃の残骸一掃）
//
// 背景:
//   commit a6d0e84（口コミ＝Google マップ直行のみに全廃）の波及修正に
//   漏れが残っている。
//   (1) dead code: lib/utils/trusted_photo_url.dart の isTrustedAuthorPhotoUrl は
//       唯一の production 呼出元 place_reviews_service.dart が削除済みで呼出ゼロ。
//       CLAUDE.md「呼出ゼロの関数/Widget は即削除」違反。
//   (2) プライバシーポリシーの実態乖離: policy_screen.dart 第3条が
//       「店舗の詳細画面で口コミを取得する際の店舗名・位置情報」を送信すると、
//       もう存在しない処理を記載したまま（App Store 公開予定アプリの
//       ポリシー正確性に関わるリリース面の問題）。
//
// 受け入れ条件（A〜F）:
//   A: trusted_photo_url の dead code を削除し、lib/ 全域に残骸キーワードゼロ
//      （host_allowlist.dart:3 のコメント残骸も含む）
//   B: 実装と共に test 側の trusted_photo_url 依存・参照も一掃する
//      （本テストファイル自身は走査から除外）
//   C: 第3条から口コミ取得の記載を撤去し、policy_screen.dart に「口コミ」ゼロ。
//      Google Places API セクション自体は現役（HP10件未満時の店舗情報取得）の
//      ため温存。lib/ 全域で「口コミ」は意図的 UI の 2 ファイルのみに限定
//   D: ポリシー本文改定に伴い最終改定日を 2026年6月12日 に更新
//      （利用規約 TermsScreen はスコープ外・無変更）
//   E: 既存の policy_screen_revision_date_test.dart を新改定日に追随させる
//      （放置すると本サイクルの改定で旧テストが赤化する）
//   F: ガードレール温存 —「Google マップで口コミを見る」ボタン /
//      support_screen の案内文 / host_allowlist.dart（reservation_url が現役利用）
//      は削除しない（現状 Green の回帰ガード）
//
// Engineer への実装依頼は team/workspace/tdd_tests.md を参照。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 本テストファイル自身の正規パス（test/ 走査からの除外用）。
/// Cycle 66 の前例に倣い endsWith ではなく完全一致で除外する。
bool _isSelf(String path) =>
    path == 'test/reviews_removal_residue_cycle68_test.dart';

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
  // [A] dead code 一掃 — trusted_photo_url
  // ══════════════════════════════════════════════════════════════
  group('Cycle 68 [A] trusted_photo_url の dead code 一掃', () {
    test('[A1] 唯一の呼出元が削除済みのとき lib/utils/trusted_photo_url.dart が存在しない', () {
      expect(
        File('lib/utils/trusted_photo_url.dart').existsSync(),
        isFalse,
        reason: 'isTrustedAuthorPhotoUrl は place_reviews_service.dart の削除'
            '（a6d0e84）以降 production 呼出ゼロの dead code。\n'
            'CLAUDE.md「呼出ゼロの関数/Widget は即削除」に従いファイルごと削除すること。',
      );
    });

    test('[A2] lib/ 全域を走査したとき trusted_photo_url の残骸キーワードがゼロになる', () {
      final offenders = <String>{
        ..._offenders('lib', 'trusted_photo_url'),
        ..._offenders('lib', 'isTrustedAuthorPhotoUrl'),
      };
      expect(
        offenders,
        isEmpty,
        reason: '削除した概念のキーワードが lib/ に残存しています: $offenders\n'
            'CLAUDE.md「機能削除時はキーワードを 1 ワードずつ grep し残骸を全部消す」。\n'
            '既知の残骸: lib/utils/host_allowlist.dart:3 のコメント'
            '（trusted_photo_url.dart に分散していた旨の記述）も実装と一致するよう更新すること。',
      );
    });
  });

  // ══════════════════════════════════════════════════════════════
  // [B] test 側の残骸一掃
  // ══════════════════════════════════════════════════════════════
  group('Cycle 68 [B] test 側の trusted_photo_url 残骸一掃', () {
    test('[B1] 対象実装を削除したとき test/utils/trusted_photo_url_cycle64_test.dart も存在しない', () {
      expect(
        File('test/utils/trusted_photo_url_cycle64_test.dart').existsSync(),
        isFalse,
        reason: 'cycle64 テストは削除対象の isTrustedAuthorPhotoUrl を import して'
            'おり、実装削除後はコンパイル不能の残骸になる。実装と同じ commit で削除すること。\n'
            '（host サフィックス判定の真理値表カバレッジは '
            'test/utils/host_allowlist_cycle65_test.dart が直接担保済み）',
      );
    });

    test('[B2] test/ 全域を走査したとき trusted_photo_url への参照が本テスト以外ゼロになる', () {
      final offenders =
          _offenders('test', 'trusted_photo_url', exclude: _isSelf);
      expect(
        offenders,
        isEmpty,
        reason: 'test/ に trusted_photo_url の参照が残存しています: $offenders\n'
            '既知の残骸:\n'
            '  - test/security/host_allowlist_consolidation_guard_cycle65_test.dart'
            '（trusted_photo_url.dart の委譲を File 読込で検査するテストと冒頭コメント）\n'
            '  - test/utils/host_allowlist_cycle65_test.dart'
            '（コメント・reason 内の出自記述）\n'
            'テスト本体の削除・コメントの現実整合化を同じ commit で行うこと。',
      );
    });
  });

  // ══════════════════════════════════════════════════════════════
  // [C] プライバシーポリシー第3条の実態乖離解消
  // ══════════════════════════════════════════════════════════════
  group('Cycle 68 [C] policy_screen 第3条の実態乖離解消', () {
    test('[C1] 口コミ取得処理が全廃済みのとき 第3条に「口コミを取得する際の店舗名・位置情報」の記載が残っていない',
        () {
      final content = _read('lib/screens/policy_screen.dart');
      expect(
        content.contains('口コミを取得する際の店舗名・位置情報'),
        isFalse,
        reason: '第3条【Google LLC（Google Places API）】が、もう存在しない'
            '「店舗詳細画面での口コミ取得」を送信実態として記載したまま。\n'
            'App Store 審査上、実態と異なるポリシー記載は虚偽記載扱いとなり得る。\n'
            '対象: lib/screens/policy_screen.dart:79 付近。',
      );
    });

    test('[C2] 口コミ取得処理が全廃済みのとき policy_screen.dart に「口コミ」の記載が 1 箇所もない', () {
      final content = _read('lib/screens/policy_screen.dart');
      final lines = content.split('\n');
      final violations = <String>[];
      for (int i = 0; i < lines.length; i++) {
        if (lines[i].contains('口コミ')) {
          violations.add('  L${i + 1}: ${lines[i].trim()}');
        }
      }
      expect(
        violations,
        isEmpty,
        reason: 'アプリは口コミデータを一切取得・送信しない（Google マップへの'
            '外部リンク直行のみ）ため、ポリシーに口コミの記載が残ってはならない。\n'
            '違反箇所:\n${violations.join('\n')}\n'
            '（「利用目的：周辺のお店情報・Google 口コミの取得」の行も対象）',
      );
    });

    test('[C3] Google Places API は現役のとき 第3条の Places セクションが温存される', () {
      final content = _read('lib/screens/policy_screen.dart');
      expect(
        content.contains('【Google LLC（Google Places API）】'),
        isTrue,
        reason: 'ガードレール: Google Places API は HP 写真 10 件未満時の'
            '店舗情報取得で現役利用のため、セクションごと削除してはならない。\n'
            '口コミに関する記載「のみ」を撤去すること。',
      );
      expect(
        content.contains('集合地点の駅座標・検索カテゴリ'),
        isTrue,
        reason: 'ガードレール: 駅座標・検索カテゴリの送信は実在する処理のため'
            '提供情報の記載を維持すること。',
      );
    });

    test('[C4] lib/ 全域を走査したとき 「口コミ」が意図的 UI の 2 ファイル以外に存在しない', () {
      const allowed = {
        // 新設計の意図的 UI（温存指定）: Google マップ直行ボタンとその説明
        'lib/screens/restaurant_detail_screen.dart',
        'lib/screens/support_screen.dart',
      };
      final offenders =
          _offenders('lib', '口コミ', exclude: allowed.contains);
      expect(
        offenders,
        isEmpty,
        reason: '「口コミ」キーワードが温存指定 2 ファイル以外に残存: $offenders\n'
            '口コミ機能全廃（a6d0e84）の残骸のため撤去すること。',
      );
    });
  });

  // ══════════════════════════════════════════════════════════════
  // [D] 最終改定日の更新（ポリシー本文改定に連動）
  // ══════════════════════════════════════════════════════════════
  group('Cycle 68 [D] プライバシーポリシー最終改定日', () {
    test('[D1] 第3条を改定したとき 最終改定日が 2026年6月12日 になる', () {
      final content = _read('lib/screens/policy_screen.dart');
      expect(
        content.contains('最終改定日：2026年6月12日'),
        isTrue,
        reason: 'ポリシー本文（第3条）の改定に伴い最終改定日を更新すること。\n'
            '本文と改定日の不一致は虚偽記載扱いとなり得る（Cycle 22 の前例）。\n'
            '対象: lib/screens/policy_screen.dart の PrivacyPolicyScreen header。',
      );
    });

    test('[D2] プライバシーポリシーのヘッダーが 制定日 + 新改定日 の完全一致リテラルになる', () {
      final content = _read('lib/screens/policy_screen.dart');
      // ソースコード上のリテラル `\n` に一致させるため raw string を使う
      expect(
        content.contains(
          r'Aimachi プライバシーポリシー\n制定日：2024年4月1日\n最終改定日：2026年6月12日',
        ),
        isTrue,
        reason: 'プライバシーポリシーのヘッダーが期待する完全な文字列になっていません。\n'
            '期待値: Aimachi プライバシーポリシー\\n制定日：2024年4月1日\\n'
            '最終改定日：2026年6月12日',
      );
    });

    test('[D3] 改定後のとき 旧改定日 2026年5月29日 が policy_screen.dart に残っていない', () {
      final content = _read('lib/screens/policy_screen.dart');
      final lines = content.split('\n');
      final violations = <String>[];
      for (int i = 0; i < lines.length; i++) {
        if (lines[i].contains('2026年5月29日')) {
          violations.add('  L${i + 1}: ${lines[i].trim()}');
        }
      }
      expect(
        violations,
        isEmpty,
        reason: '前サイクルの改定日「2026年5月29日」が残っています（更新漏れ防止）。\n'
            '違反箇所:\n${violations.join('\n')}',
      );
    });

    test('[D4] 利用規約はスコープ外のとき TermsScreen の改定日 2025年3月15日 が無変更になる', () {
      final content = _read('lib/screens/policy_screen.dart');
      expect(
        content.contains(
          r'Aimachi 利用規約\n制定日：2024年4月1日\n最終改定日：2025年3月15日',
        ),
        isTrue,
        reason: 'ガードレール: 利用規約は本サイクルの改定対象外。\n'
            'ヘッダーは「最終改定日：2025年3月15日」のまま維持すること。',
      );
    });
  });

  // ══════════════════════════════════════════════════════════════
  // [E] 既存改定日テストへの波及（放置すると本サイクルの改定で赤化する）
  // ══════════════════════════════════════════════════════════════
  group('Cycle 68 [E] 既存 policy テストの追随', () {
    test('[E1] 改定日を更新したとき policy_screen_revision_date_test.dart が新改定日を要求するよう追随している',
        () {
      final content =
          _read('test/screens/policy_screen_revision_date_test.dart');
      expect(
        content.contains('2026年6月12日'),
        isTrue,
        reason: '既存の改定日テスト（Cycle 22 由来）は最終改定日のリテラルを'
            '機械検査している。本サイクルの改定日 2026年6月12日 に追随させないと'
            '実装変更と同時に旧テストが赤化する。',
      );
      expect(
        content.contains('2026年5月29日'),
        isFalse,
        reason: '旧改定日 2026年5月29日 を「あるべき値」として要求する記述が'
            '残っていると D1〜D3 と矛盾する。新改定日へ全置換すること'
            '（C2/C3 相当の「過去日付が残っていないこと」検査の対象日付に'
            '2026年5月29日 を追加するのは可）。',
      );
    });
  });

  // ══════════════════════════════════════════════════════════════
  // [F] ガードレール温存（現状 Green の回帰ガード — 過剰削除の防止）
  // ══════════════════════════════════════════════════════════════
  group('Cycle 68 [F] ガードレール温存', () {
    test('[F1] 口コミ導線は Google マップ直行の新設計のとき 「Google マップで口コミを見る」ボタンが残存する',
        () {
      final content = _read('lib/screens/restaurant_detail_screen.dart');
      expect(
        content.contains('Google マップで口コミを見る'),
        isTrue,
        reason: 'ガードレール: このボタンは a6d0e84 の新設計（口コミ＝Google '
            'マップ直行）の意図的 UI。残骸一掃で巻き込み削除してはならない。',
      );
    });

    test('[F2] support_screen の Google 店舗ページ案内文が残存する', () {
      final content = _read('lib/screens/support_screen.dart');
      expect(
        content.contains('口コミ・写真・メニュー・営業時間'),
        isTrue,
        reason: 'ガードレール: support_screen の案内文は新設計の意図的 UI。'
            '残骸一掃で巻き込み削除してはならない。',
      );
    });

    test('[F3] host_allowlist.dart は reservation_url が現役利用のとき 削除されず委譲が維持される', () {
      expect(
        File('lib/utils/host_allowlist.dart').existsSync(),
        isTrue,
        reason: 'ガードレール: isHttpsHostAllowed は reservation_url.dart が'
            '現役利用。trusted_photo_url の削除に巻き込んで削除してはならない。',
      );
      final src = _read('lib/utils/reservation_url.dart');
      expect(
        src.contains('isHttpsHostAllowed'),
        isTrue,
        reason: 'ガードレール: reservation_url.dart の共通ヘルパー委譲'
            '（Cycle 65）を維持すること。',
      );
    });
  });
}
