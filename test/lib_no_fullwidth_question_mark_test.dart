// TDD Red フェーズ
// Cycle 62: lib/ 全域から全角「？」を排除する静的回帰ガード
//
// 背景:
//   CLAUDE.md UI Design Rules
//   「UIテキストに「？」（全角・半角問わず）使用禁止
//     — 疑問形は断言・体言止め・命令形に言い換える」
//
//   半角 `?` は Dart 構文（nullable / 三項 / URL クエリ / 正規表現）に
//   正当な用途が多数あり全域での機械検出は偽陽性を生む。
//   一方、全角「？」は **コード構文上いかなる正当用途も持たない**ため、
//   lib/ 配下に出現したら 100% ルール違反（UI 文言 or 装飾コメント）である。
//   よって本ガードは全角「？」を lib/ 全域から完全排除する。
//
//   既存の局所ガード
//   `test/screens/manual_restaurant_add_sheet_station_test.dart`
//   （最寄り駅ピッカー周辺 400 文字ブロックのみ検査）を、
//   ファイル境界に依存しない全域スキャンへ一元化・前進させる位置づけ。
//
// 違反の現状（2026-06-10 計測 / `grep -rn '？' lib/` で 10 ヒット）:
//   lib/screens/support_screen.dart        : 7（FAQ 設問文の UI テキスト）
//     L42  '最適なお店はどうやって決まるの？'
//     L50  '一人で使ってもいい？'
//     L82  'LINEで送れるお店は何件？'
//     L86  'お店のリンクをタップすると何が見られる？'
//     L94  '友達がアプリを持っていなくても使える？'
//     L106 '予約したお店はどこで確認できる？'
//     L114 '「予約ページへ進む」を押すと何が起きる？'
//   lib/screens/search_screen.dart         : 2（装飾コメント）
//     L450  // ─── 誰と行く？ ───
//     L1723 // ─── 誰と行く？チップ ───
//   lib/widgets/review_prompt_dialog.dart  : 1（ダイアログ見出しの UI テキスト）
//     L44  'Aimachi はどうでしたか？'
//
// 本テストの責務:
//   [1] lib/ 配下の全 .dart から全角「？」を完全排除する（全域ガード）
//   [2][3][4] 既知の 3 ファイルを個別検証し、Engineer に修正箇所を明示する
//
// このテストは lib/ 全域静的スキャンなので、
// 将来新しいファイルに全角「？」が再混入しても即座に検出できる。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _libDir = 'lib';
const _fullWidthQuestion = '？';

/// lib/ 配下のすべての `.dart` ファイルを再帰的に列挙する。
List<File> _allLibDartFiles() {
  final dir = Directory(_libDir);
  if (!dir.existsSync()) {
    fail(
      '$_libDir/ が存在しません。\n'
      '（ディレクトリ非存在のまま PASS させると偽グリーンになります）',
    );
  }
  return dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();
}

/// 1 ファイルから全角「？」を含む行を `path:lineNo: 行内容` の形で列挙する。
List<String> _violationsIn(File file) {
  final hits = <String>[];
  final lines = file.readAsLinesSync();
  for (var i = 0; i < lines.length; i++) {
    if (lines[i].contains(_fullWidthQuestion)) {
      hits.add('${file.path}:${i + 1}: ${lines[i].trim()}');
    }
  }
  return hits;
}

void main() {
  group('Cycle 62 — lib/ 全域 全角「？」排除ガード', () {
    test('lib/ 配下のどの .dart ファイルにも全角「？」が含まれないとき PASS する', () {
      final allHits = <String>[];
      for (final file in _allLibDartFiles()) {
        allHits.addAll(_violationsIn(file));
      }

      expect(
        allHits,
        isEmpty,
        reason:
            'lib/ 内に全角「？」が ${allHits.length} 箇所残っています。\n'
            'CLAUDE.md UI Design Rules: 疑問形は断言・体言止め・命令形に言い換える。\n'
            '${allHits.join('\n')}',
      );
    });

    test('support_screen.dart の FAQ 設問文に全角「？」が含まれないとき PASS する', () {
      final file = File('lib/screens/support_screen.dart');
      expect(file.existsSync(), isTrue, reason: '${file.path} が存在しません');

      final hits = _violationsIn(file);
      expect(
        hits,
        isEmpty,
        reason:
            'support_screen.dart の FAQ 設問に全角「？」が残っています。\n'
            '設問は体言止め（例「最適なお店の決まり方」）等に言い換える。\n'
            '${hits.join('\n')}',
      );
    });

    test('review_prompt_dialog.dart の見出しに全角「？」が含まれないとき PASS する', () {
      final file = File('lib/widgets/review_prompt_dialog.dart');
      expect(file.existsSync(), isTrue, reason: '${file.path} が存在しません');

      final hits = _violationsIn(file);
      expect(
        hits,
        isEmpty,
        reason:
            'review_prompt_dialog.dart の見出しに全角「？」が残っています。\n'
            '疑問形を断言・体言止め（例「Aimachi の使い心地」）に言い換える。\n'
            '${hits.join('\n')}',
      );
    });

    test('search_screen.dart の装飾コメントに全角「？」が含まれないとき PASS する', () {
      final file = File('lib/screens/search_screen.dart');
      expect(file.existsSync(), isTrue, reason: '${file.path} が存在しません');

      final hits = _violationsIn(file);
      expect(
        hits,
        isEmpty,
        reason:
            'search_screen.dart の装飾コメントに全角「？」が残っています。\n'
            '装飾コメントも体言止め（例「誰と行く」）に統一する。\n'
            '${hits.join('\n')}',
      );
    });
  });
}
