// TDD Red フェーズ
// Cycle 5: 絵文字 Text ウィジェット残存 (Critic 参考)
// Cycle 6: リテラル絵文字検出の偽グリーン修正
//
// 問題:
//   CLAUDE.md: 「絵文字をUIアイコンとして使用禁止 — Material Icons のみ」
//   以下のファイルで r.emoji を Text ウィジェットに渡してアイコン代わりに使っている。
//
// Cycle 5 違反箇所（修正済）:
//   lib/widgets/restaurant_map.dart:424   child: Text(r.emoji, ...)
//   lib/screens/share_preview_screen.dart:162  Text(r.emoji, ...)
//
// Cycle 6 追加違反箇所（リテラル絵文字）:
//   lib/widgets/restaurant_map.dart:142  Text('📍', ...)  重心マーカー
//   lib/widgets/restaurant_map.dart:236  Text('📍', ...)  凡例
//   lib/widgets/restaurant_map.dart:259  Text('🍴', ...)  凡例
//   lib/widgets/restaurant_map.dart:399-403  '🥇'/'🥈'/'🥉'  順位表示
//
// 修正方針:
//   Text(r.emoji, ...) → Icon(Icons.restaurant_rounded, size: 20)
//   Text('📍', ...)    → Icon(Icons.place_rounded, size: 20)
//   Text('🍴', ...)    → Icon(Icons.restaurant_rounded, size: 20)
//   '🥇'/'🥈'/'🥉'    → 数字テキスト ('1'/'2'/'3') または Icon
//
// 偽グリーン修正:
//   旧検出: Text(r.emoji のみ → リテラル絵文字を見逃していた
//   新検出: Text(r.emoji + Unicode絵文字文字を含むソース行も検出

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// ファイル内の "Text(r.emoji" パターンを含む行を返す。
/// ファイルが存在しない場合は fail() する（偽グリーン防止）。
List<String> _findEmojiTextWidgets(String filePath) {
  final file = File(filePath);
  if (!file.existsSync()) fail('$filePath が存在しません');

  return file
      .readAsLinesSync()
      .asMap()
      .entries
      .where((e) =>
          e.value.contains('Text(r.emoji') ||
          e.value.contains('Text( r.emoji'))
      .map((e) => '行${e.key + 1}: ${e.value.trim()}')
      .toList();
}

// _hasLiteralEmoji / _findLiteralEmojiLines は restaurant_map.dart 廃止に伴い
// 利用元が無くなったため削除した（Cycle 6 由来）。
// 将来同種のチェックを復活させる場合は git history を参照。

void main() {
  group('UIデザインルール — 絵文字アイコン禁止 (CLAUDE.md)', () {
    // ── Cycle 5: r.emoji パターン ──────────────────────────────────────────
    test(
        'share_preview_screen.dart が Text(r.emoji を含まないとき '
        '絵文字アイコン禁止ルールに準拠する',
        () {
      final violations =
          _findEmojiTextWidgets('lib/screens/share_preview_screen.dart');

      expect(
        violations,
        isEmpty,
        reason: '絵文字を Text ウィジェットでアイコンとして使用しています。\n'
            'Icon(Icons.restaurant_rounded, size: 20) に置き換えてください。\n'
            '違反箇所:\n${violations.map((l) => '  $l').join('\n')}',
      );
    });

    // ── Cycle 23: SortOptionExt.icon 絵文字 getter 削除（★ 現在は RED ★）──
    // CLAUDE.md: 「絵文字をUIアイコンとして使用禁止 — Material Icons のみ」
    // search_provider.dart の SortOptionExt.icon が '✨'/'📍'/'⭐'/'💴' を返すため違反。
    // materialIcon getter は既にあるので icon getter ごと削除する。
    test(
        'search_provider.dart が SortOptionExt の icon getter を含まないとき '
        '絵文字アイコン禁止ルールに準拠する',
        () {
      final file = File('lib/providers/search_provider.dart');
      if (!file.existsSync()) fail('lib/providers/search_provider.dart が存在しません');

      final lines = file.readAsLinesSync();
      // SortOptionExt ブロック内の "String get icon" 定義を検出する
      // （OccasionExt.emoji はシェアテキスト用途のため対象外）
      final violations = lines
          .asMap()
          .entries
          .where((e) =>
              e.value.contains('String get icon') &&
              // SortOptionExt の context か確認（直近50行以内に SortOptionExt がある）
              lines
                  .skip(e.key > 50 ? e.key - 50 : 0)
                  .take(50)
                  .any((l) => l.contains('SortOptionExt')))
          .map((e) => '行${e.key + 1}: ${e.value.trim()}')
          .toList();

      expect(
        violations,
        isEmpty,
        reason: 'SortOptionExt に String get icon getter が残っています。\n'
            '  icon getter を削除し、呼び出し元は materialIcon getter を使用してください。\n'
            '  違反箇所:\n${violations.map((l) => '  $l').join('\n')}',
      );
    });
  });
}
