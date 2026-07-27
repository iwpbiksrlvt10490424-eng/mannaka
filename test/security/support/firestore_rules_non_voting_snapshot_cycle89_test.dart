// TDD Red フェーズ — Cycle 89:
//   cycle38 / cycle39 / cycle40 の 3 テストに **三重コピペ** された
//   非 voting スナップショット `_kExpectedNonVotingSnapshot`（byte 同一）と
//   その除去ヘルパー `_exciseVotingSection`（ロジック同一）を、
//   共有モジュール `test/security/support/firestore_rules_helpers.dart` に
//   単一の `kExpectedNonVotingSnapshot` / `extractNonVotingContent` として集約する。
//
// 背景（2026-06-26 Cycle 3 Critic ISSUE-2 = 根因）:
//   3 ファイルが `firestore.rules` 全文を private 定数でコピペ埋め込みしていたため、
//   集計章のコメント追従など voting 以外の正当な rules 変更のたびに 3 箇所を
//   手で書き換える必要があり、Cycle 80/81/87/88 を連続で浪費させた false-Red の
//   張本人になっていた。CLAUDE.md「共通処理は 1 箇所のみ（コピペ禁止）／
//   同仕様が複数ファイルに分散していたら統合する」の正面違反。
//
// 修正方針（Engineer 向け / 挙動不変の DRY 統合）:
//   1. `firestore_rules_helpers.dart` に以下 2 シンボルを public で追加:
//        - const String kExpectedNonVotingSnapshot   ← 3 ファイル byte 同一の snapshot
//        - String extractNonVotingContent(String content)
//              ← voting_sessions セクション（先頭の連続 `//` コメント行＋
//                 match ブロック全体）を `<<VOTING_SECTION>>` に置換して返す
//                （旧 `_exciseVotingSection` と 1 バイト同一の出力）
//   2. cycle38/39/40 は private 定義を削除し、共有シンボルを import して使う。
//   3. `firestore.rules` / `lib/` / `functions/` には一切触れない。
//      voting_sessions branch (b) の票偽装阻止アサーション本体は 1 バイト不変。
//
// このファイルは共有 fixture の**契約を凍結**する単体テスト。
// 共有モジュールに両シンボルがまだ無いため、import 解決（シンボル未定義）で
// コンパイルに失敗し Red になる。
//
// 受入条件:
//   [C1] 共有 `kExpectedNonVotingSnapshot` が定義され、placeholder
//        `<<VOTING_SECTION>>` を 1 個だけ含む正規 snapshot である
//   [C2] 共有 `extractNonVotingContent` が voting_sessions セクション
//        （先頭コメント行＋ネスト match を含むブロック全体）を placeholder に置換し、
//        voting 以外の match ブロックは 1 バイト不変で保持する
//   [C3] `extractNonVotingContent` は冪等（placeholder 化済み入力で結果不変相当）
//   [C4] **統合ガード**: 実ファイル `firestore.rules` から抽出した非 voting content が
//        共有 `kExpectedNonVotingSnapshot` と完全一致する
//        （cycle38/39/40 に散っていた [C5] を 1 箇所に集約した姿）

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'firestore_rules_helpers.dart';

void main() {
  group('Cycle 89: 非 voting snapshot の共有 fixture 集約', () {
    // 合成 rules（実ファイル非依存で extractNonVotingContent の判別力を凍結）
    const syntheticRules = '''rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // ユーザーデータ
    match /users/{userId}/{document=**} {
      allow read, write: if request.auth != null
          && request.auth.uid == userId;
    }
    // voting コメント行 1
    // voting コメント行 2
    match /voting_sessions/{sessionId} {
      allow read: if request.auth != null;
      match /votes/{voteId} {
        allow write: if false;
      }
    }
    // 位置情報セッション
    match /location_sessions/{sessionId} {
      allow read: if request.auth != null;
    }
  }
}
''';

    // ──────────────────────────────────────────────────────────────────
    // [C1] 共有 snapshot 定数の形
    // ──────────────────────────────────────────────────────────────────
    test('[C1] kExpectedNonVotingSnapshot は <<VOTING_SECTION>> を 1 個だけ含む正規 snapshot',
        () {
      expect(kExpectedNonVotingSnapshot, isNotEmpty,
          reason: '共有 snapshot 定数 kExpectedNonVotingSnapshot が未定義/空です');
      expect(
        '<<VOTING_SECTION>>'.allMatches(kExpectedNonVotingSnapshot).length,
        equals(1),
        reason: 'snapshot には voting セクションの placeholder '
            '<<VOTING_SECTION>> がちょうど 1 個含まれるべきです',
      );
      // voting 固有トークンが snapshot 本体に残っていない（= 確かに除去済み）
      expect(kExpectedNonVotingSnapshot.contains('voting_sessions'), isFalse,
          reason: 'snapshot に voting_sessions が残っています（除去漏れ）');
      expect(kExpectedNonVotingSnapshot.contains('candidates'), isFalse,
          reason: 'snapshot に candidates が残っています（除去漏れ）');
    });

    // ──────────────────────────────────────────────────────────────────
    // [C2] extractNonVotingContent の判別力
    // ──────────────────────────────────────────────────────────────────
    test('[C2] extractNonVotingContent は voting セクションのみ placeholder 化し他は保持',
        () {
      final result = extractNonVotingContent(syntheticRules);

      // placeholder が 1 個入る
      expect(
        '<<VOTING_SECTION>>'.allMatches(result).length,
        equals(1),
        reason: 'voting_sessions ブロックが <<VOTING_SECTION>> に置換されていません',
      );
      // voting 固有要素（先頭コメント・ブロック・ネスト match）が全て消える
      expect(result.contains('voting_sessions'), isFalse,
          reason: 'voting_sessions ブロックが除去されていません');
      expect(result.contains('votes/{voteId}'), isFalse,
          reason: 'ネストした votes サブコレクション match が除去されていません');
      expect(result.contains('voting コメント行 1'), isFalse,
          reason: 'voting ブロック直前の連続コメント行が除去されていません');
      expect(result.contains('voting コメント行 2'), isFalse,
          reason: 'voting ブロック直前の連続コメント行が除去されていません');

      // voting 以外の match ブロックは 1 バイト不変で保持
      expect(result.contains('match /users/{userId}/{document=**}'), isTrue,
          reason: 'users ブロックが失われています（過剰除去）');
      expect(result.contains('match /location_sessions/{sessionId}'), isTrue,
          reason: 'location_sessions ブロックが失われています（過剰除去）');
      expect(result.contains('// 位置情報セッション'), isTrue,
          reason: 'voting 以外のコメントまで除去されています（過剰除去）');
    });

    // ──────────────────────────────────────────────────────────────────
    // [C3] 冪等性（placeholder 化済みには voting_sessions が無いので不変相当）
    // ──────────────────────────────────────────────────────────────────
    test('[C3] extractNonVotingContent は voting セクション不在の入力をそのまま返す', () {
      final once = extractNonVotingContent(syntheticRules);
      final twice = extractNonVotingContent(once);
      expect(twice, equals(once),
          reason: 'placeholder 化済み（voting_sessions 不在）の入力で結果が変わりました');
    });

    // ──────────────────────────────────────────────────────────────────
    // [C4] 統合ガード — 実ファイルと共有 snapshot の一致（旧 [C5] の集約）
    // ──────────────────────────────────────────────────────────────────
    test('[C4] 実 firestore.rules の非 voting content が共有 snapshot と完全一致', () {
      final file = File('firestore.rules');
      expect(file.existsSync(), isTrue, reason: 'firestore.rules が見つかりません');
      final actual = extractNonVotingContent(file.readAsStringSync());

      expect(
        actual,
        equals(kExpectedNonVotingSnapshot),
        reason: 'firestore.rules の voting_sessions セクション以外が共有 snapshot と\n'
            '一致しません。voting 以外の rules を正当に変更した場合は、3 ファイルではなく\n'
            'この共有 kExpectedNonVotingSnapshot 1 箇所だけを追従させてください。',
      );
    });
  });
}
