// TDD Red フェーズ
// Cycle 81: restaurant_cache_v3 ブロック直上コメントの「v2」誤表記を「v3」へ
//           是正し、コメント↔実装の不一致を静的ガードで遮断する
//           (Cycle 80 Critic carry-over WARNING の解消)
//
// 問題:
//   firestore.rules:101 は `match /restaurant_cache_v3/`、
//   lib/services/restaurant_cache_service.dart の `_collection` も
//   `'restaurant_cache_v3'`。実装は **v3**。
//   ところが v3 ブロック直上のコメント (firestore.rules:98) は
//     // 飲食店検索結果のキャッシュ v2（公開情報、service/Functions のリネーム先）
//   と **v2 表記のまま** 取り残されている（本サイクル以前から存在する
//   既存ドリフト）。CLAUDE.md ハードルール「コメントと実装を一致させる」に
//   明確に抵触する。
//
// 修正方針（diff は firestore.rules の v3 ブロック直上コメント 1 トークンのみ）:
//   // 飲食店検索結果のキャッシュ v3（公開情報、service/Functions のリネーム先）
//   ↑ `v2` → `v3` の 1 文字置換。許可ロジック・他 match・legacy ブロックは
//   完全非接触。
//
// テスト戦略（flutter_test のみ・静的解析。helper は Cycle 56 集約を再利用）:
//   [AC1] v3 ブロック直上コメントが実装と同じ「v3」を指す (Red)
//   [AC2] v3 ブロック直上コメントに stale な「v2」表記が残らない (Red)
//   [AC3] 実装が真に v3 である裏取り（match パス + service _collection）
//   [AC4] v3 ブロック本体は非接触（公開 read + hasOnly 硬化 write を維持）
//   [AC5] legacy restaurant_cache ブロックとそのコメントは非接触
//         （`if false` 閉塞・「旧」表記を巻き込み変更しない）

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/firestore_rules_helpers.dart';

/// `match /<collection>/` 行の直上に連続する `//` コメント行を、出現順に返す。
/// extractMatchBlock がブロック「本体」を返すのに対し、こちらはブロックを
/// 説明する直上コメントを取り出す（コメント↔実装の整合を照合するため）。
List<String> _leadingCommentLines(String content, String collection) {
  final lines = content.split('\n');
  final marker = 'match /$collection/';
  final idx = lines.indexWhere((l) => l.contains(marker));
  if (idx < 0) return const [];
  final comments = <String>[];
  var i = idx - 1;
  while (i >= 0 && lines[i].trimLeft().startsWith('//')) {
    comments.insert(0, lines[i]);
    i--;
  }
  return comments;
}

void main() {
  group('セキュリティ — restaurant_cache_v3 コメント整合 (Cycle 81)', () {
    late String rulesContent;

    setUp(() {
      final file = File('firestore.rules');
      if (!file.existsSync()) {
        fail('firestore.rules が存在しません。');
      }
      rulesContent = file.readAsStringSync();
    });

    // ────────────────────────────────────────────────────────────────
    // [AC1] v3 ブロック直上コメントが実装と同じ「v3」を指す（Red 本丸）
    // ────────────────────────────────────────────────────────────────
    test(
        'restaurant_cache_v3 ブロック直上コメントが v3 を指すとき '
        'コメントと実装（match /restaurant_cache_v3/）が一致する', () {
      final comments = _leadingCommentLines(rulesContent, 'restaurant_cache_v3');
      expect(
        comments,
        isNotEmpty,
        reason: 'restaurant_cache_v3 ブロック直上のコメントが見つかりません。',
      );
      final joined = comments.join('\n');

      expect(
        joined.contains('キャッシュ v3'),
        isTrue,
        reason: 'restaurant_cache_v3 ブロックの直上コメントが実装と一致して'
            'いません。\n'
            '\n'
            '実装は `match /restaurant_cache_v3/`（service の _collection も'
            ' restaurant_cache_v3）で **v3** なのに、\n'
            'コメントは「キャッシュ v2」と v3 を指していない。\n'
            'CLAUDE.md「コメントと実装を一致させる」に抵触。\n'
            '\n'
            '修正: コメントの `v2` を `v3` に置換する:\n'
            '  // 飲食店検索結果のキャッシュ v3（公開情報、service/Functions のリネーム先）\n'
            '\n'
            '現在の直上コメント:\n$joined',
      );
    });

    // ────────────────────────────────────────────────────────────────
    // [AC2] v3 ブロック直上コメントに stale な「v2」表記が残らない（Red）
    // ────────────────────────────────────────────────────────────────
    test(
        'restaurant_cache_v3 ブロック直上コメントに v2 が残っていないとき '
        'コメントの誤表記ドリフトが解消される', () {
      final comments = _leadingCommentLines(rulesContent, 'restaurant_cache_v3');
      final joined = comments.join('\n');

      expect(
        joined.contains('キャッシュ v2'),
        isFalse,
        reason: 'restaurant_cache_v3 ブロックの直上コメントに stale な'
            '「キャッシュ v2」表記が残存しています。\n'
            '\n'
            'このコメントは v3 ブロックを説明するものなので「v2」は誤り。\n'
            '`v2` → `v3` に是正してください。\n'
            '\n'
            '現在の直上コメント:\n$joined',
      );
    });

    // ────────────────────────────────────────────────────────────────
    // [AC3] 実装が真に v3 である裏取り（コメントが v3 でなければならない根拠）
    // ────────────────────────────────────────────────────────────────
    test(
        'match パスと service の _collection が共に v3 のとき '
        'コメントが指すべきは v3 で確定する', () {
      // rules 側: v3 パスが定義されている。
      expect(
        rulesContent.contains('match /restaurant_cache_v3/'),
        isTrue,
        reason: 'firestore.rules に restaurant_cache_v3 パスがありません。'
            '前提（実装が v3）が崩れています。',
      );

      // client 側: service の _collection も v3。
      final serviceFile = File('lib/services/restaurant_cache_service.dart');
      expect(serviceFile.existsSync(), isTrue,
          reason: 'lib/services/restaurant_cache_service.dart が存在しません。');
      final serviceContent = serviceFile.readAsStringSync();
      expect(
        serviceContent.contains("'restaurant_cache_v3'") ||
            serviceContent.contains('"restaurant_cache_v3"'),
        isTrue,
        reason: 'service の _collection が restaurant_cache_v3 では'
            'ありません。実装が v3 でないなら、コメントの是正方針自体を'
            '見直す必要があります。',
      );
    });

    // ────────────────────────────────────────────────────────────────
    // [AC4] v3 ブロック本体は非接触（コメントのみ変更／許可ロジック不変）
    // ────────────────────────────────────────────────────────────────
    test(
        'restaurant_cache_v3 の許可ロジックが維持されているとき '
        'コメント是正が write 硬化・公開 read を巻き込んでいない', () {
      final v3Block = extractMatchBlock(rulesContent, 'restaurant_cache_v3');
      expect(
        v3Block,
        isNotNull,
        reason: 'restaurant_cache_v3 の match ブロックが見つかりません。',
      );
      final normalized = normalizeWhitespace(v3Block!);

      expect(
        normalized.contains('allow read: if true'),
        isTrue,
        reason: 'restaurant_cache_v3 の公開 read が壊れています。\n'
            '本タスクはコメント 1 トークンの是正のみ。許可ロジックは非接触。\n'
            '\n'
            'v3 ブロック内容:\n$v3Block',
      );

      expect(
        normalized.contains('allow write: if request.auth') &&
            normalized.contains('.keys().hasOnly') &&
            normalized.contains("'restaurants'") &&
            normalized.contains("'cached_at'"),
        isTrue,
        reason: 'restaurant_cache_v3 の write 形状硬化（Cycle 61 hasOnly）が'
            '壊れています。\n'
            '本タスクはコメント 1 トークンの是正のみ。許可ロジックは非接触。\n'
            '\n'
            'v3 ブロック内容:\n$v3Block',
      );
    });

    // ────────────────────────────────────────────────────────────────
    // [AC5] legacy restaurant_cache ブロックとコメントは非接触
    // ────────────────────────────────────────────────────────────────
    test(
        'legacy restaurant_cache が if false 閉塞と「旧」コメントを保つとき '
        'v3 コメント是正が legacy ブロックを巻き込んでいない', () {
      // 閉塞ロジックは Cycle 80 のまま維持。
      final legacyBlock = extractMatchBlock(rulesContent, 'restaurant_cache');
      expect(legacyBlock, isNotNull,
          reason: 'legacy restaurant_cache ブロックが見つかりません。');
      final normalized = normalizeWhitespace(legacyBlock!);
      expect(
        normalized.contains('allow read, write: if false') ||
            normalized.contains('allow write, read: if false'),
        isTrue,
        reason: 'legacy restaurant_cache の `if false` 閉塞（Cycle 80）が'
            '壊れています。\n'
            '本タスクは v3 コメントのみが対象。legacy は非接触。\n'
            '\n'
            'legacy ブロック内容:\n$legacyBlock',
      );

      // legacy の直上コメントは「旧」「死蔵」を説明するもので v3 とは別物。
      // ここは是正対象ではないため、誤って v3 コメントと混同・変更しない。
      final legacyComments =
          _leadingCommentLines(rulesContent, 'restaurant_cache');
      final joinedLegacy = legacyComments.join('\n');
      expect(
        joinedLegacy.contains('旧'),
        isTrue,
        reason: 'legacy restaurant_cache の「旧」コメントが失われています。\n'
            'legacy のコメントは死蔵・閉塞を説明するもので、本タスクの\n'
            'v3 コメント是正の対象外。巻き込み変更しないこと。\n'
            '\n'
            'legacy 直上コメント:\n$joinedLegacy',
      );
    });
  });
}
