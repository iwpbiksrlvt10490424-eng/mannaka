// settings_screen — async 後 setState の mounted ガード回帰テスト
//
// 経緯:
//   Cycle 9 で settings_screen.dart の `_pickProfileImage` に
//   await 後 setState の mounted ガードを追加するため本ファイルを起こした。
//   その後 home-redesign で「プロフィール写真の新規設定機能」自体が撤去され、
//   `_pickProfileImage` / `prefs.setString('profile_image_path')` /
//   `showModalBottomSheet`（画像選択）は lib/screens/settings_screen.dart から
//   削除済み。
//
//   そのため _pickProfileImage の存在を前提とした個別テスト群（旧 [2]）と、
//   setString / showModalBottomSheet の保持を要求する回帰テスト（旧 [4] の一部）は
//   撤去済み機能を要求する「偽 Red」となったため削除した。
//
// 本ファイルに残すのは、機能の有無に依存しない汎用ガードのみ:
//   [1] settings_screen.dart 単体の await 後 setState 無ガード検出
//   [2] lib/screens/ 全体の横展開スキャン（Cycle 8 → Cycle 9 ルールの恒久化）
//   [3] 表示用に温存された profileImagePathProvider への書き込み保持
//       （写真の「表示」経路はプロフィール画像表示のため存続している）
//
// これらは CLAUDE.md 必須ルール「非同期後の context 使用前に `if (mounted)` を確認」
// および「同パターンの全箇所を検索して一括修正」の静的リグレッションガードとして、
// 今後 lib/screens/ 配下で await 後の無ガード setState が再混入することを防止する。

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

const _targetFile = 'lib/screens/settings_screen.dart';

List<String> _readLines(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    fail(
      '$path が存在しません。\n'
      'ファイルパスが正しいか確認してください。\n'
      '（ファイル非存在のまま PASS させると偽グリーンになります）',
    );
  }
  return file.readAsLinesSync();
}

String _readSource(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    fail('$path が存在しません。');
  }
  return file.readAsStringSync();
}

/// `await` の後に現れる `setState(` のうち、
/// その前に `if (!mounted) return;` が置かれていない行を検出する。
///
/// 検出ロジック（Cycle 8 の location_share_screen 版と同仕様）:
///   対象行: `setState(` を含み、同行に `mounted` を含まない
///   直前の非空行に `mounted` が含まれない
///   直近15行以内に `await ` が存在する（= 非同期跨ぎの setState）
List<String> _findUncheckedSetStateAfterAwait(List<String> lines) {
  final violations = <String>[];

  for (int i = 0; i < lines.length; i++) {
    final line = lines[i];

    if (!line.contains('setState(') || line.contains('mounted')) continue;

    // 直前の「コードとして意味のある行」を取得する。
    // 空行・コメント行（`//` 始まり）は無視し、実コード行のみを対象にする。
    // これにより `if (!mounted) return;` の直後にコメントや空行を挟んでも
    // ガード済みと認識できる。
    String prevCode = '';
    for (int j = i - 1; j >= math.max(0, i - 10); j--) {
      final trimmed = lines[j].trim();
      if (trimmed.isEmpty) continue;
      if (trimmed.startsWith('//')) continue;
      prevCode = lines[j];
      break;
    }

    if (prevCode.contains('mounted')) continue;

    final start = math.max(0, i - 15);
    final preceding = lines.sublist(start, i);
    final hasAwait = preceding.any((l) {
      final trimmed = l.trimLeft();
      if (trimmed.startsWith('//')) return false;
      return l.contains('await ');
    });
    if (!hasAwait) continue;

    violations.add('L${i + 1}: ${line.trim()}');
  }

  return violations;
}

void main() {
  // ══════════════════════════════════════════════════════════════
  // [1] settings_screen.dart 静的スキャン: await 後 setState のガード
  // ══════════════════════════════════════════════════════════════

  group('settings_screen — async 後 setState の mounted ガード', () {
    test('await 後の setState がすべて mounted ガード直後にあるときクラッシュしない', () {
      final lines = _readLines(_targetFile);
      final violations = _findUncheckedSetStateAfterAwait(lines);

      expect(
        violations,
        isEmpty,
        reason: 'await 後の setState の前に `if (!mounted) return;` が必要です。\n'
            '違反箇所:\n${violations.map((l) => '  $l').join('\n')}\n'
            '\n'
            '修正例:\n'
            '  final prefs = await SharedPreferences.getInstance();\n'
            '  final value = prefs.getString(...);\n'
            '  if (!mounted) return;   ← 追加\n'
            '  setState(() {});\n'
            '\n'
            'CLAUDE.md: 「非同期後の context 使用前に if (mounted) を確認」',
      );
    });
  });

  // ══════════════════════════════════════════════════════════════
  // [2] lib/screens/ 全体の横展開スキャン（Cycle 8 → Cycle 9 ルール）
  // ══════════════════════════════════════════════════════════════

  group('lib/screens/ 全体 — async 後 setState の mounted ガード', () {
    test('lib/screens/ 配下のすべての *.dart で await 後 setState が mounted ガードされているとき横展開ルールが守られる', () {
      final dir = Directory('lib/screens');
      expect(dir.existsSync(), isTrue, reason: 'lib/screens/ が存在しません。');

      final violations = <String>[];
      final dartFiles = dir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList();

      for (final file in dartFiles) {
        final lines = file.readAsLinesSync();
        final fileViolations = _findUncheckedSetStateAfterAwait(lines);
        for (final v in fileViolations) {
          violations.add('${file.path} $v');
        }
      }

      expect(
        violations,
        isEmpty,
        reason: 'lib/screens/ 配下で await 後に無ガード setState が見つかりました。\n'
            '違反箇所:\n${violations.map((l) => '  $l').join('\n')}\n'
            '\n'
            'CLAUDE.md「同パターンの全箇所を検索して一括修正」ルールに従い、\n'
            '各 setState の直前に `if (!mounted) return;` を追加してください。',
      );
    });
  });

  // ══════════════════════════════════════════════════════════════
  // [3] 既存機能の回帰防止（プロフィール画像「表示」経路は温存）
  // ══════════════════════════════════════════════════════════════

  group('settings_screen — 回帰防止（既存構造を壊さない）', () {
    test('profileImagePathProvider への書き込みが保持されているとき UI 反映が壊れない', () {
      final source = _readSource(_targetFile);
      expect(
        source.contains('profileImagePathProvider.notifier'),
        isTrue,
        reason: 'profileImagePathProvider への notifier 書き込みが失われています。\n'
            'プロフィール画像の表示（温存された表示経路）に必要なので保持してください。',
      );
    });
  });
}
