// TDD Red フェーズ — Cycle 90:
//   cycle38 `[C5]` / cycle39 `[C4]` / cycle40 `[INV]` に **三重に残存**する
//   「非 voting セクション 1 バイト不変」per-file invariant を削除し、
//   Cycle 89 で共有ヘルパー（`kExpectedNonVotingSnapshot` /
//   `extractNonVotingContent`）へ集約した統合ガード
//   （cycle89 `[C4]`）1 箇所へ収束させる DRY 完遂を凍結する。
//
// 背景（2026-06-26 Cycle 4 Critic ISSUE = 根因の残り半分）:
//   Cycle 89 は snapshot 定数と excise ロジックを共有ヘルパーへ移したが、
//   cycle38/39/40 の 3 ファイルには **共有シンボルを使った同一アサーション**
//     extractNonVotingContent(content) == kExpectedNonVotingSnapshot
//   がそのまま残った（grep で完全同一と確認 / 下記 [C5] で機械検証）。
//   同一不変条件が 4 ファイル（cycle38/39/40 + cycle89）に併存し、voting 以外の
//   正当な rules 変更のたびに 4 箇所が同時に false-Red する churn 源が残存。
//   CLAUDE.md「共通処理は 1 箇所のみ（コピペ禁止）／同仕様が複数ファイルに
//   分散していたら統合する」の正面違反であり、これは既存重複の **純減**
//   （net-new ガードの量産ではない）。
//
// 修正方針（Engineer 向け / 挙動不変の重複削除）:
//   1. cycle38_test.dart から `[C5] ... 1 バイト不変` test を丸ごと削除。
//   2. cycle39_test.dart から `[C4] ... 1 バイト不変` test を丸ごと削除。
//   3. cycle40_test.dart から `[INV] ... 1 バイト不変` test を丸ごと削除。
//   4. 上記 3 削除で `kExpectedNonVotingSnapshot` / `extractNonVotingContent` の
//      参照が消えるため、各ファイルの
//      `import 'support/firestore_rules_helpers.dart';` も未使用となる → 削除。
//   5. **削除はこの invariant test のみ**。各ファイルの voting_sessions branch (b)
//      票偽装阻止アサーション本体（cycle38=TOP3×identity、cycle39=インフレ阻止、
//      cycle40=ペアワイズ growth 排他）は 1 バイト不変で残す。
//   6. `firestore.rules` / `lib/` / `functions/` には一切触れない。
//
// このファイルは **削除契約を凍結する meta-test**。現状は重複が残っているため
// [C1]〜[C3]/[C5] が Red、削除後に Green になる。
// [C4] は「集約先（cycle89）まで誤って消さない」over-deletion 防止の保護ガード。
//
// 受入条件:
//   [C1] cycle38_test.dart に非 voting invariant の残骸が無い
//        （`kExpectedNonVotingSnapshot` / `extractNonVotingContent` / 共有 import
//          が全て不在）。かつ branch (b) 票偽装阻止本体（`voters.hasAll`）は残存。
//   [C2] cycle39_test.dart 同上（票偽装阻止本体 `voters.size() ==` は残存）。
//   [C3] cycle40_test.dart 同上（票偽装阻止本体 `ペアワイズ` は残存）。
//   [C4] cycle89 統合ガードは保持（`kExpectedNonVotingSnapshot` と
//        `extractNonVotingContent` を依然参照＝集約先のカバレッジは消えない）。
//   [C5] **dedup 完了の機械検証**: `test/` 配下で共有 snapshot シンボルを参照する
//        “消費側” ファイルが cycle89 ちょうど 1 本に収束（ヘルパー定義元は除く）。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Cycle 90: 非 voting 1 バイト不変 invariant の三重重複を削除し cycle89 に集約', () {
    const cycle38Path =
        'test/security/firestore_rules_voting_sessions_cycle38_test.dart';
    const cycle39Path =
        'test/security/firestore_rules_voting_sessions_cycle39_test.dart';
    const cycle40Path =
        'test/security/firestore_rules_voting_sessions_cycle40_test.dart';
    const cycle89Path =
        'test/security/support/firestore_rules_non_voting_snapshot_cycle89_test.dart';
    const helperPath = 'test/security/support/firestore_rules_helpers.dart';

    const sharedImport = "import 'support/firestore_rules_helpers.dart';";

    String read(String path) {
      final file = File(path);
      expect(file.existsSync(), isTrue, reason: '$path が見つかりません');
      return file.readAsStringSync();
    }

    // ──────────────────────────────────────────────────────────────────
    // [C1] cycle38 から `[C5]` 非 voting invariant 残骸が消える
    // ──────────────────────────────────────────────────────────────────
    test('[C1] cycle38_test.dart に非 voting invariant の残骸が無く、票偽装阻止本体は残る', () {
      final src = read(cycle38Path);

      expect(src.contains('kExpectedNonVotingSnapshot'), isFalse,
          reason: 'cycle38 に kExpectedNonVotingSnapshot 参照が残っています。\n'
              '`[C5] ... 1 バイト不変` test ごと削除し cycle89 へ集約してください。');
      expect(src.contains('extractNonVotingContent'), isFalse,
          reason: 'cycle38 に extractNonVotingContent 参照が残っています。');
      expect(src.contains(sharedImport), isFalse,
          reason: 'cycle38 の共有ヘルパー import が未使用のまま残っています。\n'
              '[C5] 削除後は参照ゼロになるため import も削除してください'
              '（unused_import で analyze が落ちます）。');

      // 過剰削除でないこと: voting branch (b) の票偽装阻止本体は残す。
      expect(src.contains('voters.hasAll'), isTrue,
          reason: 'cycle38 の branch (b) 票偽装阻止アサーション（voters.hasAll）まで\n'
              '消えています。削除対象は [C5] 非 voting invariant のみです。');
    });

    // ──────────────────────────────────────────────────────────────────
    // [C2] cycle39 から `[C4]` 非 voting invariant 残骸が消える
    // ──────────────────────────────────────────────────────────────────
    test('[C2] cycle39_test.dart に非 voting invariant の残骸が無く、票偽装阻止本体は残る', () {
      final src = read(cycle39Path);

      expect(src.contains('kExpectedNonVotingSnapshot'), isFalse,
          reason: 'cycle39 に kExpectedNonVotingSnapshot 参照が残っています。\n'
              '`[C4] ... 1 バイト不変` test ごと削除し cycle89 へ集約してください。');
      expect(src.contains('extractNonVotingContent'), isFalse,
          reason: 'cycle39 に extractNonVotingContent 参照が残っています。');
      expect(src.contains(sharedImport), isFalse,
          reason: 'cycle39 の共有ヘルパー import が未使用のまま残っています。');

      // 過剰削除でないこと: インフレ阻止本体は残す。
      expect(src.contains('voters.size() =='), isTrue,
          reason: 'cycle39 のインフレ阻止アサーション（voters.size() == votes）まで\n'
              '消えています。削除対象は [C4] 非 voting invariant のみです。');
    });

    // ──────────────────────────────────────────────────────────────────
    // [C3] cycle40 から `[INV]` 非 voting invariant 残骸が消える
    // ──────────────────────────────────────────────────────────────────
    test('[C3] cycle40_test.dart に非 voting invariant の残骸が無く、票偽装阻止本体は残る', () {
      final src = read(cycle40Path);

      expect(src.contains('kExpectedNonVotingSnapshot'), isFalse,
          reason: 'cycle40 に kExpectedNonVotingSnapshot 参照が残っています。\n'
              '`[INV] ... 1 バイト不変` test ごと削除し cycle89 へ集約してください。');
      expect(src.contains('extractNonVotingContent'), isFalse,
          reason: 'cycle40 に extractNonVotingContent 参照が残っています。');
      expect(src.contains(sharedImport), isFalse,
          reason: 'cycle40 の共有ヘルパー import が未使用のまま残っています。');

      // 過剰削除でないこと: ペアワイズ growth 排他本体は残す。
      expect(src.contains('ペアワイズ'), isTrue,
          reason: 'cycle40 のペアワイズ growth 排他アサーションまで消えています。\n'
              '削除対象は [INV] 非 voting invariant のみです。');
    });

    // ──────────────────────────────────────────────────────────────────
    // [C4] 集約先（cycle89）のカバレッジは消さない（over-deletion 防止）
    // ──────────────────────────────────────────────────────────────────
    test('[C4] cycle89 統合ガードは共有 snapshot シンボルを依然参照し集約先として残る', () {
      final src = read(cycle89Path);
      expect(src.contains('kExpectedNonVotingSnapshot'), isTrue,
          reason: 'cycle89 の統合ガードから kExpectedNonVotingSnapshot 参照が消えています。\n'
              'ここは唯一の集約先なので削除してはいけません（カバレッジ消滅）。');
      expect(src.contains('extractNonVotingContent'), isTrue,
          reason: 'cycle89 の統合ガードから extractNonVotingContent 参照が消えています。');
    });

    // ──────────────────────────────────────────────────────────────────
    // [C5] dedup 完了の機械検証 — 消費側ファイルが cycle89 ちょうど 1 本
    // ──────────────────────────────────────────────────────────────────
    test('[C5] test/ 配下で共有 snapshot を参照する消費側ファイルは cycle89 ちょうど 1 本に収束', () {
      final testDir = Directory('test');
      expect(testDir.existsSync(), isTrue, reason: 'test/ が見つかりません');

      final consumers = testDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          // ヘルパー定義元と、この meta-test 自身（シンボル名を文字列として
          // 参照するだけで invariant をアサートしない）は “消費側” ではないので除外
          .where((f) => !f.path.endsWith('firestore_rules_helpers.dart'))
          .where((f) => !f.path.endsWith(
              'firestore_rules_non_voting_invariant_dedup_cycle90_test.dart'))
          .where((f) =>
              f.readAsStringSync().contains('kExpectedNonVotingSnapshot'))
          .map((f) => f.path)
          .toList()
        ..sort();

      expect(
        consumers.length,
        equals(1),
        reason: '非 voting snapshot を参照する消費側テストが ${consumers.length} 本あります:\n'
            '${consumers.map((p) => '  - $p').join('\n')}\n'
            '\n'
            'Cycle 89 で集約済みのため、消費側は cycle89 1 本だけであるべきです。\n'
            'cycle38/39/40 の重複アサーションを削除して 1 本に収束させてください。\n'
            '（ヘルパー定義元 $helperPath はカウント対象外）',
      );
      expect(
        consumers.single,
        equals(cycle89Path),
        reason: '唯一の消費側は cycle89 統合ガードであるべきです。実際: ${consumers.single}',
      );
    });
  });
}
