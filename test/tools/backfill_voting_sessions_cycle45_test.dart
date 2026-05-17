// TDD Red フェーズ — Cycle 45:
//   Cycle 44 Critic carry-over (ISSUE-C1 + WARNING-C2) を構造的に塞ぐ Red 契約。
//
// 背景（review_feedback.md / 2026-05-08）:
//   ISSUE-C1: `test/tools/backfill_voting_sessions_cli_shell_test.dart` の
//     `Process.start` 呼び出しが `workingDirectory:` 指定なしのまま carry-over。
//     CWD = プロジェクトルートを暗黙仮定しており、別 CWD で実行された場合に
//     `tools/backfill_voting_sessions.dart` を見つけられず exit 1 で全滅する。
//     旧 QA エージェントが exit 1 で停止した root cause 候補もここに重なる。
//   WARNING-C2: `backfill_voting_sessions_logic_cycle43_test.dart` の
//     C25-3 regex `as\s+List(?:<[^>]*>(?!\?)|(?![<\?]))` が
//     ネスト generic を取りこぼす / 誤検出する。
//     - `as List<List<String>>?`（nullable nested）→ 内側の `<List<String>` を
//       hard cast と誤検出（false positive）
//     - `as List<List<String>>` / `as List<Map<String, dynamic>>` 等は
//       内側部分のみ部分一致して通っているだけで、契約として nested 構造を
//       担保していない（mutation テストにも明示ケースなし）
//
// このファイルが固定する契約:
//   C45-1: cli_shell_test 内の `Process.start` 呼び出しは `workingDirectory:` を
//          明示している（CWD 非依存）。
//   C45-2: C25-3 regex はネスト generic の hard cast を正しく検出する。
//          `as List<List<String>>` / `as List<Map<String, dynamic>>` 等が
//          mutation テストの shouldMatch に含まれている（生 regex に対しても通る）。
//   C45-3: C25-3 regex はネスト generic の nullable cast を hard cast と
//          誤検出しない。`as List<List<String>>?` / `as List<Map<String, dynamic>>?`
//          に対して allMatches() が空であること（false positive ゼロ）。
//
// このファイルは「テスト 2 ファイルのみ修正」スコープに従い、Engineer が
// 上記 2 ファイルを修正することで本テストが Green になる契約を Red で固定する。
// 実装本体 (`lib/tools/voting_sessions_backfill_logic.dart`) / CLI shell
// (`tools/backfill_voting_sessions.dart`) / `pubspec.yaml` には一切触れない。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Cycle 45 / ISSUE-C1: cli_shell_test の workingDirectory 明示', () {
    test('[C45-1] `Process.start` 呼び出しが `workingDirectory:` を明示している', () {
      // cli_shell_test は `dart run tools/backfill_voting_sessions.dart` を
      // 相対パスで起動するため、CWD = リポジトリルートを暗黙仮定している。
      // 別 CWD（例: `flutter test test/tools/...` 単独実行・CI ワーキングディレクトリ違い）
      // から起動された場合に tools/... が見つからず exit 1 で全滅する。
      //
      // 修正契約: `Process.start` 呼び出しに `workingDirectory:` 引数を明示する
      // （例: `Directory.current.path` ベースの絶対化、または明示的に
      // プロジェクトルートを指定する）。
      final f = File('test/tools/backfill_voting_sessions_cli_shell_test.dart');
      expect(f.existsSync(), isTrue,
          reason: 'cli_shell_test が存在しない — 削除されていないか確認');

      final src = f.readAsStringSync();

      // `Process.start(` 呼び出しが少なくとも 1 箇所あること
      expect(
        RegExp(r'Process\.start\s*\(').hasMatch(src),
        isTrue,
        reason: 'cli_shell_test は Process.start を使って shell を起動する前提',
      );

      // `Process.start(` の引数列に `workingDirectory:` 名前付き引数が
      // 同一ファイル内で出現していること。
      // 厳密には Process.start ごとに workingDirectory 指定する必要があるが、
      // このファイルでは Process.start は 1 箇所のみ（runShell ヘルパー内）
      // のため、ファイル全体での出現有無で十分。
      expect(
        src.contains('workingDirectory:'),
        isTrue,
        reason:
            '`Process.start` に `workingDirectory:` 引数が明示されていない。\n'
            'CWD 非依存にするため `workingDirectory: Directory.current.path` 等を明示すること。\n'
            '（ISSUE-C1 carry-over）',
      );
    });
  });

  group('Cycle 45 / WARNING-C2: C25-3 regex のネスト generic 対応', () {
    // Engineer が更新する「正しい」regex の期待挙動を Red で固定する。
    // 旧 regex `as\s+List(?:<[^>]*>(?!\?)|(?![<\?]))` は
    //   - `as List<List<String>>?` で内側 `<List<String>` を誤検出（false positive）
    //   - generic 内に `>` を含むネスト構造を構造的に扱えていない
    // という弱点があり、本テストはそのいずれもが解消されたことを担保する。
    //
    // Engineer は `backfill_voting_sessions_logic_cycle43_test.dart` の
    // C25-3 / C25-3-mutation で使う regex 自体を、以下の契約を満たす形に
    // 書き換える。

    test('[C45-2] mutation テストの shouldMatch にネスト generic ケースが含まれている', () {
      // 「regex が nested generics の hard cast を検出する」契約を
      // mutation テストに明示ケースとして書き残しておかないと、
      // 将来 `[^>]*` のような generic-blind な regex に退化した時に
      // 再発を検出できない。
      final f = File(
          'test/tools/backfill_voting_sessions_logic_cycle43_test.dart');
      expect(f.existsSync(), isTrue);

      final src = f.readAsStringSync();

      // 少なくとも以下の 2 パターンが shouldMatch（または同等の検出契約）の
      // 文字列リテラルとしてソースに登場すること。
      // raw string でも通常文字列でも検出できるよう、`>>` の有無で判定する。
      expect(
        src.contains('as List<List<String>>'),
        isTrue,
        reason:
            'C25-3-mutation の shouldMatch に `as List<List<String>>` ケースが\n'
            '含まれていない（ネスト generic の hard cast 検出契約欠落）。\n'
            '`shouldMatch` または同等の検出契約に明示すること。',
      );
      expect(
        src.contains('as List<Map<String, dynamic>>'),
        isTrue,
        reason:
            'C25-3-mutation の shouldMatch に `as List<Map<String, dynamic>>` ケースが\n'
            '含まれていない（実プロジェクトで最も出やすいネスト形）。',
      );
    });

    test('[C45-3] cycle43_test 中の C25-3 regex は nested-generic nullable を誤検出しない', () {
      // テストファイルから C25-3 で使われる正規表現リテラルを抽出して
      // 直接動作確認する。生 regex に対しても契約が成立することを担保するため、
      // Engineer は regex 本体を nested-generic 対応の形に書き換える必要がある。
      //
      // 抽出戦略: `RegExp(` に続く raw-string (`r'...'`) のうち、
      // `as\s+List` を含む最初のリテラルを採用する。
      final f = File(
          'test/tools/backfill_voting_sessions_logic_cycle43_test.dart');
      expect(f.existsSync(), isTrue);

      final src = f.readAsStringSync();

      // `RegExp(\s*r'...'` の中で `as\\s+List` を含むリテラルを抽出。
      // raw string なので `\` の二重エスケープ不要。
      final regexLiteralRe = RegExp(
        r"RegExp\(\s*r'([^']*)'",
        multiLine: true,
      );
      final matches = regexLiteralRe.allMatches(src).toList();
      expect(
        matches,
        isNotEmpty,
        reason: 'C25-3 で使われる RegExp(r\'...\') リテラルが見つからない',
      );

      String? targetPattern;
      for (final m in matches) {
        final body = m.group(1)!;
        if (body.contains(r'as\s+List')) {
          targetPattern = body;
          break;
        }
      }
      expect(
        targetPattern,
        isNotNull,
        reason: '`as\\s+List` を含む regex リテラルが C25-3 経路に見当たらない',
      );

      final re = RegExp(targetPattern!);

      // 検出されるべき（hard cast = 危険、ネスト generic 込み）
      const shouldMatch = <String>[
        r'final x = doc as List<List<String>>;',
        r'final x = doc as List<Map<String, dynamic>>;',
        r'final x = doc as List<Map<String, int>>;',
      ];
      for (final s in shouldMatch) {
        expect(
          re.hasMatch(s),
          isTrue,
          reason:
              'C25-3 regex は nested hard cast「$s」を検出すべき\n'
              '（取りこぼし＝Cycle 44 WARNING-C2 の根因）',
        );
      }

      // 検出されないべき（nullable nested = 安全）
      // 旧 regex `as\s+List(?:<[^>]*>(?!\?)|(?![<\?]))` は
      // 内側の `<List<String>` 部分にマッチして false positive を出す。
      const shouldNotMatch = <String>[
        r'final x = doc as List<List<String>>?;',
        r'final x = doc as List<Map<String, dynamic>>?;',
        r'final x = doc as List<Map<String, int>>?;',
      ];
      for (final s in shouldNotMatch) {
        expect(
          re.hasMatch(s),
          isFalse,
          reason:
              'C25-3 regex は nullable nested cast「$s」を hard cast と\n'
              '誤検出してはならない（false positive＝Cycle 44 WARNING-C2 の表側症状）',
        );
      }
    });
  });
}
