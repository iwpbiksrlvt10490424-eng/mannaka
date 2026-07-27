// TDD Red フェーズ（Cycle 91）
// policy_screen.dart 第5条 削除済み「お気に入り駅」機能の残骸一掃テスト
//
// 背景:
//   home-redesign で `favorites_provider.dart`（お気に入り駅）が削除済みなのに、
//   `policy_screen.dart:110` の第5条が
//   「・お気に入り駅：マイページ > お気に入りの駅から削除が可能です」と
//   存在しない機能の削除方法をユーザーに案内し続けている。
//   個人情報保護法・App Store 審査上、実在しない導線の記載は虚偽記載扱いと
//   なり得るため、当該残骸を削除する（CLAUDE.md「機能削除は残骸を全部消す」）。
//
// 受け入れ条件（C1〜C4）:
//   C1: プライバシーポリシーに「お気に入り駅」の削除導線が残っていないこと
//   C2: 「お気に入りの駅」というサブ画面参照が残っていないこと
//   C3: 第5条の他の生きた導線（プロフィール／履歴／全データ削除）は維持されること
//   C4: 実在する「マイページ」画面への参照（第5条プロフィール導線）は維持されること
//
// Engineer への実装依頼:
//   policy_screen.dart 第5条から
//   '・お気に入り駅：マイページ > お気に入りの駅から削除が可能です\n' の行を削除する。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _readPolicySource() {
  final file = File('lib/screens/policy_screen.dart');
  if (!file.existsSync()) {
    fail(
      'lib/screens/policy_screen.dart が存在しません。\n'
      '（ファイル非存在のまま PASS させると偽グリーンになります）',
    );
  }
  return file.readAsStringSync();
}

void main() {
  group('policy_screen — 第5条 削除済み「お気に入り駅」機能の残骸', () {
    test('[C1] 「お気に入り駅」の削除導線がプライバシーポリシーに残っていない', () {
      final content = _readPolicySource();
      final lines = content.split('\n');
      final violations = <String>[];

      for (int i = 0; i < lines.length; i++) {
        if (lines[i].contains('お気に入り駅')) {
          violations.add('  L${i + 1}: ${lines[i].trim()}');
        }
      }

      expect(
        violations,
        isEmpty,
        reason: '削除済みの「お気に入り駅」機能の削除導線がまだ残っています。\n'
            'favorites_provider.dart は削除済みで、お気に入り駅を削除する画面は存在しません。\n'
            '当該行を第5条から削除してください。\n'
            '違反箇所:\n${violations.join('\n')}',
      );
    });

    test('[C2] 「お気に入りの駅」サブ画面参照がプライバシーポリシーに残っていない', () {
      final content = _readPolicySource();

      expect(
        content.contains('お気に入りの駅'),
        isFalse,
        reason: '存在しない「マイページ > お気に入りの駅」導線が残っています。削除してください。',
      );
    });

    test('[C3] 第5条の生きた削除導線（プロフィール・履歴・全データ削除）は維持されている', () {
      final content = _readPolicySource();

      expect(content.contains('プロフィール情報：マイページ画面から編集・削除が可能です'), isTrue,
          reason: 'プロフィール削除導線が誤って消えています。');
      expect(content.contains('検索履歴・飲食記録：履歴画面から削除が可能です'), isTrue,
          reason: '検索履歴・飲食記録の削除導線が誤って消えています。');
      expect(
          content.contains('全データ削除：アプリをアンインストールすることで端末内の全データが削除されます'),
          isTrue,
          reason: '全データ削除導線が誤って消えています。');
    });

    test('[C4] 実在する「マイページ」画面への参照は維持されている', () {
      final content = _readPolicySource();

      expect(content.contains('マイページ画面'), isTrue,
          reason: '実在するマイページ画面へのプロフィール導線が誤って消えています。');
    });
  });
}
