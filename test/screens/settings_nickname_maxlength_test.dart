// Cycle 52 — settings 画面の nickname TextField に maxLength: 12 を付与し、
//            参加者名 TextField（search_screen.dart の maxLength: 12）と上限を統一する。
//
// 本ファイルは UI 側（maxLength の付与）をソース文字列ベースで凍結する構造ガード。
// 振る舞い側（データ層クランプ）は
//   test/providers/search_provider_nickname_clamp_test.dart が担保する。
//
// 背景:
//   settings_screen.dart の nickname TextField（controller: _nameCtrl）には現状
//   maxLength も inputFormatters も無く、12超のタイピングを受け付ける。
//   一方 search_screen.dart の参加者名入力は maxLength: 12。同じ表示位置に流れる
//   名前で上限が二重基準になっている。
//
// 方針（Engineer の Green 条件）:
//   nickname TextField（controller: _nameCtrl のウィジェット）に maxLength: 12 を付与する。
//   - ML-C1 は現状 *Red*（nickname の TextField に maxLength が無い）。付与で Green。
//   - ML-C2 は参加者名側（search_screen.dart）が maxLength: 12 のままであることの凍結
//     （比較基準が動くと "統一" が崩れるため、基準値の退行も検出する）。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _readSource(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    fail('$path が存在しません。（非存在のまま PASS させると偽グリーンになります）');
  }
  return file.readAsStringSync();
}

/// [anchor] を含む `WidgetName(` 呼び出しの全文（丸括弧バランス）を抽出する。
/// 例: anchor='controller: _nameCtrl', widget='TextField' → その TextField(...) 全体。
String? _extractWidgetCall(String source, String widget, String anchor) {
  final anchorIdx = source.indexOf(anchor);
  if (anchorIdx < 0) return null;

  // anchor より前にある直近の `widget(` を探す。
  final openMarker = '$widget(';
  final callStart = source.lastIndexOf(openMarker, anchorIdx);
  if (callStart < 0) return null;

  // `widget(` の '(' から丸括弧をバランスさせて末尾を求める。
  final parenStart = callStart + widget.length; // '(' の位置
  int depth = 0;
  for (int i = parenStart; i < source.length; i++) {
    final ch = source[i];
    if (ch == '(') {
      depth++;
    } else if (ch == ')') {
      depth--;
      if (depth == 0) {
        return source.substring(callStart, i + 1);
      }
    }
  }
  return null;
}

void main() {
  const settingsFile = 'lib/screens/settings_screen.dart';
  const searchFile = 'lib/screens/search_screen.dart';

  group('ML-C1: settings の nickname TextField に maxLength: 12', () {
    test('controller: _nameCtrl の TextField が maxLength: 12 を持つとき入力上限が統一される', () {
      final source = _readSource(settingsFile);
      final block =
          _extractWidgetCall(source, 'TextField', 'controller: _nameCtrl');

      expect(
        block,
        isNotNull,
        reason: 'nickname TextField（controller: _nameCtrl）を抽出できませんでした。\n'
            'ウィジェット構造が TextField(controller: _nameCtrl, ...) のままか確認してください。',
      );

      expect(
        RegExp(r'maxLength:\s*12').hasMatch(block!),
        isTrue,
        reason: 'nickname TextField に maxLength: 12 が必要です（現状 maxLength 無し）。\n'
            'search_screen.dart の参加者名入力（maxLength: 12）と上限を統一してください。\n'
            'CLAUDE.md「同パターンの全箇所を一括修正」。',
      );
    });
  });

  group('ML-C2: 比較基準（参加者名入力）の maxLength: 12 を凍結', () {
    test('search_screen.dart の参加者名 TextField が maxLength: 12 のままであるとき統一基準が保たれる', () {
      final source = _readSource(searchFile);
      expect(
        RegExp(r'maxLength:\s*12').hasMatch(source),
        isTrue,
        reason: '参加者名入力の maxLength: 12 が失われています。\n'
            'これが "統一" の比較基準値なので退行させないこと。',
      );
    });
  });
}
