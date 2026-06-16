// TDD Red フェーズ（Cycle 70: 時限テスト [D1] の撤去）
//
// 背景:
//   Cycle 69 の dead_code_policy_article_cycle69_test.dart [D1] は
//   「改定日修正を本日中に完了するなら再 bump 不要」を検査する時限テストで、
//   改定日リテラルを assert に固定している（Cycle 69 Critic WARNING-2）。
//   役目（本日中完了の担保）は Cycle 69 QA APPROVED で終わっており、
//   放置すると次回のポリシー改定で必ず赤化する時限爆弾になる。
//   改定日の検査は policy_screen_revision_date_test.dart（[C1]/[C6] 等）が
//   唯一の正であり、重複固定を解消する。
//
// 受け入れ条件:
//   R1: cycle69 テストから [D1] テストが撤去されている
//   R2: cycle69 テストから group [D]（改定日の維持）が空殻ごと撤去されている
//   R3: cycle69 テストに改定日リテラルの出現がゼロ（assert・コメント残骸とも）
//   G1: cycle69 の他 14 テスト（[A1]〜[E3]）は道連れ削除されず全て残存
//   G2: 改定日検査の唯一の正 policy_screen_revision_date_test.dart が維持される
//   G3: lib/screens/policy_screen.dart は完全非接触（改定日ヘッダー無変更）
//
// 注意（コミット保全について）:
//   Cycle 70 のもう一方の受け入れ条件「Cycle 68/69 成果物のコミット保全」は
//   git 状態に依存するため自動テスト化しない（恒久テストにすると将来の
//   作業ツリー WIP で suite 全体が赤化する）。QA が git log で検証すること。
//
// Engineer への実装依頼は team/workspace/tdd_tests.md を参照。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 撤去対象 [D1] を含む Cycle 69 テストファイル。
const _cycle69TestPath = 'test/dead_code_policy_article_cycle69_test.dart';

/// 改定日検査の唯一の正として維持するテストファイル。
const _revisionDateTestPath = 'test/screens/policy_screen_revision_date_test.dart';

/// 時限リテラル（改定日）。本ファイル自身が grep で「重複固定」として
/// 検出されないよう、隣接文字列リテラル連結で分割して保持する。
/// 本ファイルの assert は「cycle69 ファイルに存在しないこと」のみで、
/// 日付の経過によって赤化することはない（時限性なし）。
const _revisionDateLiteral = '2026年' '6月12日';

String _read(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    fail('$path が存在しません。（ファイル非存在のまま PASS させると偽グリーンになります）');
  }
  return file.readAsStringSync();
}

void main() {
  // ══════════════════════════════════════════════════════════════
  // [R] 時限テスト [D1] の撤去（現状 Red — Engineer の実装対象）
  // ══════════════════════════════════════════════════════════════
  group('Cycle 70 [R] 時限テスト [D1] の撤去', () {
    test('[R1] 役目を終えた時限テストを撤去したとき cycle69 テストに [D1] マーカーが残っていない', () {
      final content = _read(_cycle69TestPath);
      expect(
        content.contains('[D1]'),
        isFalse,
        reason: '[D1]（最終改定日の維持）は「本日中完了なら再 bump 不要」を担保する'
            '時限テストで、Cycle 69 QA APPROVED により役目を終えた。'
            '放置すると次回のポリシー改定で必ず赤化する。\n'
            '$_cycle69TestPath の group [D] ごと撤去すること'
            '（Critic WARNING-2 / PM 指定: コミット保全の後、別 commit で撤去）。',
      );
    });

    test('[R2] [D1] が group 唯一のテストのとき group [D]（改定日の維持）が空殻ごと撤去されている', () {
      final content = _read(_cycle69TestPath);
      expect(
        content.contains("group('Cycle 69 [D]"),
        isFalse,
        reason: '[D] group のテストは [D1] のみ。テスト本体だけ消して空の group を'
            '残すと dead code になる（CLAUDE.md「呼出ゼロは即削除」）。'
            'group ブロックごと撤去すること。',
      );
    });

    test('[R3] 改定日検査の正を revision_date_test に一本化したとき cycle69 テストに改定日リテラルの出現がゼロになる', () {
      final content = _read(_cycle69TestPath);
      final lines = content.split('\n');
      final offenders = <String>[];
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].contains(_revisionDateLiteral)) {
          offenders.add('  L${i + 1}: ${lines[i].trim()}');
        }
      }
      expect(
        offenders,
        isEmpty,
        reason: '改定日リテラルが cycle69 テストに残存しています'
            '（assert 撤去だけでなくヘッダーコメントの残骸も一掃対象）:\n'
            '${offenders.join('\n')}\n'
            '改定日の検査・記載は $_revisionDateTestPath が唯一の正。'
            'ヘッダーの受け入れ条件 D 行は「Cycle 70 で時限テスト [D1] を撤去済み」'
            'の旨に書き換え、日付リテラルを残さないこと'
            '（CLAUDE.md「コメントと実装を一致させる」）。',
      );
    });
  });

  // ══════════════════════════════════════════════════════════════
  // [G] ガードレール温存（現状 Green の回帰ガード — 過剰削除の防止）
  // ══════════════════════════════════════════════════════════════
  group('Cycle 70 [G] ガードレール温存', () {
    test('[G1] 撤去は [D1] のみのとき cycle69 の他 14 テストが道連れ削除されず全て残存する', () {
      final content = _read(_cycle69TestPath);
      const retained = [
        '[A1]', '[A2]',
        '[B1]', '[B2]', '[B3]', '[B4]',
        '[C1]', '[C2]', '[C3]', '[C4]', '[C5]',
        '[E1]', '[E2]', '[E3]',
      ];
      final missing =
          retained.where((marker) => !content.contains(marker)).toList();
      expect(
        missing,
        isEmpty,
        reason: 'ガードレール: PM 指定「[D1] 以外の cycle69 テスト 14 件は'
            '道連れ削除禁止」。欠落マーカー: $missing\n'
            'dead code 一掃（A/B）・条番号修正（C）・温存ガード（E）は'
            '現役の回帰ガードであり撤去対象ではない。',
      );
    });

    test('[G2] 改定日検査を一本化したとき 唯一の正 policy_screen_revision_date_test が維持される', () {
      final content = _read(_revisionDateTestPath);
      expect(
        content.contains('[C1]'),
        isTrue,
        reason: 'ガードレール: 改定日検査の唯一の正（[C1] 最終改定日の検査）が'
            '$_revisionDateTestPath から消えている。'
            '[D1] 撤去は「重複の解消」であり「検査の全廃」ではない。',
      );
      expect(
        content.contains('最終改定日：'),
        isTrue,
        reason: 'ガードレール: 改定日アサーション本体（最終改定日：）を'
            '維持すること。',
      );
    });

    test('[G3] 修正は test/ のみのとき lib/screens/policy_screen.dart の改定日ヘッダーが無変更になる', () {
      final content = _read('lib/screens/policy_screen.dart');
      expect(
        RegExp(r'最終改定日：\d{4}年\d{1,2}月\d{1,2}日').hasMatch(content),
        isTrue,
        reason: 'ガードレール: PM 指定「lib/ production コードは完全非接触」。'
            '改定日ヘッダー（最終改定日：YYYY年M月D日）が存在しなくなるのは'
            '巻き込み変更の兆候。日付の値自体は $_revisionDateTestPath が検査する'
            'ため、本テストは形式のみを見る（時限性を持たせない）。',
      );
    });
  });
}
