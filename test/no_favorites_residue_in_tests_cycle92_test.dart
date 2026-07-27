// TDD Red フェーズ（Cycle 92: 削除済み「お気に入り駅」機能の残骸を test/ からも一掃）
//
// 背景:
//   home-redesign で `favorites_provider.dart`（お気に入り駅）は削除済み。
//   Cycle 91 で lib/screens/policy_screen.dart 第5条の残骸は一掃済みだが、
//   その残骸 grep は【lib/ 限定】で test/ を走査していなかった。
//   その結果、test/ 側に削除済み機能名の残骸が取り残されている:
//     test/widgets/manual_restaurant_add_sheet_station_test.dart:75
//       reason 文字列「お気に入り駅・全駅検索のフォールバックを…」
//   ※ この行のテスト本体は StationSearchSheet 連携（現存機能）を検査しており、
//     削除済み機能名は reason 文言に残った dead な残骸に過ぎない。
//
// 根因（5-why）:
//   なぜ残骸が残った → Cycle 91 の残骸 grep が lib/ 限定で test/ 未走査。
//   なぜ test/ 未走査 → CLAUDE.md「削除概念を 1 ワードずつ grep し残骸ゼロで
//   commit」の走査範囲に test/ が含まれていなかった。
//   → 恒久対策 = test/ 全域を機械走査する残骸ガードを 1 本置く
//     （foursquare cycle71 [AC2] の lib/ 全域ガードと同型。微小ガード量産ではない）。
//
// 受け入れ条件:
//   C1: test/ 配下の .dart（cycle91 の正当な残骸ガードを除く）に、削除済み機能
//       「お気に入り(駅)」のキーワードが 1 件も残っていないこと。
//
// 初回結果: RED
//   manual_restaurant_add_sheet_station_test.dart:75 がヒットするため C1 は失敗する。
//
// Engineer への実装依頼:
//   manual_restaurant_add_sheet_station_test.dart:75 の reason 文字列から
//   削除済み機能名を除去する（例:「全駅検索のフォールバックを他画面と共通化するため
//   必須。」）。テスト本体（StationSearchSheet 検査）のロジックは変えない。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 削除済み機能名「お気に入り」を literal で書かない。
/// （本ガード自身のソースに literal を置くと、自分が残骸として検知されてしまうため。
///   foursquare cycle71 と同じく、削除済み機能名は code point から組み立てる。）
///   0x304A=お 0x6C17=気 0x306B=に 0x5165=入 0x308A=り
final String _needle =
    String.fromCharCodes(const [0x304A, 0x6C17, 0x306B, 0x5165, 0x308A]);

/// cycle91 の policy 残骸ガードは、policy_screen.dart の残骸を検知するために
/// literal「お気に入り(駅)」を assertion 内で正当に保持している。
/// これは残骸ではなく現役の検査コードなので、本ガードのスコープから除外する。
/// （blanket grep で誤検知させないための最小除外。パス完全一致・前例 cycle71 に倣う。）
/// 本ガード自身も、何を検知するかを説明するコメントで削除済み機能名を正当に持つ。
/// （cycle91 と同じく残骸ではなく検査コード。）自己検知を避けるため除外する。
const _allowlist = <String>{
  'test/screens/policy_screen_article5_favorites_residue_cycle91_test.dart',
  'test/no_favorites_residue_in_tests_cycle92_test.dart',
};

/// test/ 配下の .dart から、_needle を含む行を「path:line: 内容」で列挙する。
List<String> _offenders() {
  final offenders = <String>[];
  final files = Directory('test')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .where((f) => !_allowlist.contains(f.path.replaceAll(r'\', '/')));
  for (final f in files) {
    final lines = f.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].contains(_needle)) {
        offenders.add('${f.path}:${i + 1}: ${lines[i].trim()}');
      }
    }
  }
  return offenders;
}

void main() {
  group('Cycle 92 — 削除済み「お気に入り(駅)」機能の残骸が test/ に無い', () {
    test('[C1] test/（cycle91 残骸ガード除く）に削除済み機能名の残骸がゼロ', () {
      final offenders = _offenders();
      expect(
        offenders,
        isEmpty,
        reason: '削除済み機能「$_needle(駅)」のキーワードが test/ に残存しています:\n'
            '${offenders.join('\n')}\n\n'
            'CLAUDE.md「機能削除時はキーワードを 1 ワードずつ grep し残骸を全部消す」。\n'
            'Cycle 91 の残骸 grep が lib/ 限定で test/ を走査していなかったのが根因。\n'
            '該当行の reason 文字列から削除済み機能名を除去してください'
            '（テスト本体のロジックは変えない）。',
      );
    });
  });
}
