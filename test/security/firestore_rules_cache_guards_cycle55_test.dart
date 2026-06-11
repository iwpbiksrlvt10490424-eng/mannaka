// Cycle 55: search_midpoint_cache_v1 への専用ガードテスト
// (place_reviews_cache は 2026-06-11 に口コミのアプリ内取得全廃に伴い rules ごと撤去)
//           (Cycle 54 Critic ISSUE-2「テスト必須違反」carry-over の解消)
//
// 背景:
//   Cycle 54 で restaurant_cache_v2 のルール欠落（デフォルト deny への
//   サイレント故障 → Google Places コスト増）を潰し、専用ガードテスト
//   (firestore_rules_restaurant_cache_v2_cycle54_test.dart) を追加した。
//   だが同 Cycle で同時に追加された
//     - place_reviews_cache          (firestore.rules:103-106)
//     - search_midpoint_cache_v1     (firestore.rules:109-111)
//   には専用ガードが無く、保護は cycle37〜40 の「ルール全文スナップショット
//   文字列」頼みだった。全文スナップショットは脆く（無関係な行の整形でも
//   揺れる / 何のために何を凍結しているかが不明）、各コレクションの
//   許可ポリシーを単体で凍結できていない。Critic が「テスト必須違反」を指摘。
//
// このタスクの性質（重要）:
//   これは **リグレッション凍結（guard）テストの追加** であり、新規実装を
//   伴わない。受け入れ条件で `firestore.rules` / `lib/` / `functions/` の
//   非接触が厳守事項のため、対象ルールは既に存在し正しい。よって本テストは
//   追加直後から GREEN になる（実装欠落で Red になる通常の TDD とは異なる）。
//   テスト自体が成果物であり、目的は「将来 place_reviews_cache が誤って
//   消える / search_midpoint_cache_v1 が誤って if true に開放される」と
//   いう再発を検知して Red 化できるようにすること。
//
// 凍結する不変条件:
//   [place_reviews_cache]  公開 read（キャッシュヒット維持）+ 認証 write。
//                          restaurant_cache_v2 と同強度。消えるとデフォルト
//                          deny に落ちて口コミキャッシュ全失敗 → API コスト増。
//   [search_midpoint_cache_v1]  Functions(admin SDK) 専用。クライアント直
//                          アクセスは read,write 共に if false で全拒否。
//                          if true への誤開放は Red 化する。
//   [名前一致]  rules と実使用箇所（service / searchCache.ts）でコレクション
//              名が一致（リネーム漏れ＝サイレント故障の再発防止）。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/firestore_rules_helpers.dart';

void main() {
  late String rulesContent;

  setUp(() {
    final file = File('firestore.rules');
    if (!file.existsSync()) {
      fail('firestore.rules が存在しません。');
    }
    rulesContent = file.readAsStringSync();
  });

  group('セキュリティ — search_midpoint_cache_v1 専用ガード (Cycle 55)', () {
    test(
        'firestore.rules に search_midpoint_cache_v1 パスが定義されているとき '
        'Functions 専用キャッシュの境界が明示される', () {
      final hasPath = rulesContent.contains('/search_midpoint_cache_v1/');

      expect(
        hasPath,
        isTrue,
        reason: '`firestore.rules` に `search_midpoint_cache_v1` のパス定義が'
            'ありません。\n'
            '\n'
            'search_midpoint_cache_v1 は Cloud Functions(admin SDK) 専用の\n'
            '検索キャッシュ。一般クライアントからの直接アクセスを明示的に\n'
            '拒否するブロックを温存すること:\n'
            '  match /search_midpoint_cache_v1/{document=**} {\n'
            '    allow read, write: if false;\n'
            '  }\n'
            '\n'
            '現在の firestore.rules:\n$rulesContent',
      );
    });

    test(
        'search_midpoint_cache_v1 が read, write: if false のとき '
        'クライアント直アクセスが全拒否される', () {
      final block =
          extractMatchBlock(rulesContent, 'search_midpoint_cache_v1');

      expect(
        block,
        isNotNull,
        reason: '`search_midpoint_cache_v1` の match ブロックが見つかりません。',
      );

      final normalized = normalizeWhitespace(block!);

      // admin SDK はセキュリティルールをバイパスするため、クライアント向けの
      // ルールは read/write 共に if false（全拒否）が正解。
      expect(
        normalized.contains('allow read, write: if false'),
        isTrue,
        reason: 'search_midpoint_cache_v1 ブロックに '
            '`allow read, write: if false` がありません。\n'
            'このコレクションは Functions(admin SDK) 専用であり、admin SDK は\n'
            'セキュリティルールをバイパスするため、クライアント向けルールは\n'
            '全拒否(if false)が正しい。\n'
            '\n'
            'ブロックの内容:\n$block',
      );
    });

    test(
        'search_midpoint_cache_v1 が if true に誤開放されていないとき '
        'Functions 専用キャッシュがクライアントに露出しない', () {
      final block =
          extractMatchBlock(rulesContent, 'search_midpoint_cache_v1');
      expect(block, isNotNull);
      final normalized = normalizeWhitespace(block!);

      // read / write のいずれかが if true に開いていたら誤開放。
      // `allow read: if true` / `allow write: if true` /
      // `allow read, write: if true` のいずれも禁止。
      final hasAnyTrue = normalized.contains('allow read: if true') ||
          normalized.contains('allow write: if true') ||
          normalized.contains('allow read, write: if true') ||
          normalized.contains('allow write, read: if true') ||
          normalized.contains('allow write: if request.auth') ||
          normalized.contains('allow read: if request.auth');

      expect(
        hasAnyTrue,
        isFalse,
        reason: 'search_midpoint_cache_v1 がクライアントへ誤開放されています。\n'
            'Functions(admin SDK) 専用キャッシュであり、クライアント向け\n'
            'ルールは read,write 共に `if false`（全拒否）でなければならない。\n'
            'if true や認証許可へ緩めてはいけない。\n'
            '\n'
            'ブロックの内容:\n$block',
      );
    });

    test(
        'rules と searchCache.ts でコレクション名が一致するとき '
        'リネーム漏れによる境界崩れが再発しない', () {
      const expected = 'search_midpoint_cache_v1';

      final rulesHas = rulesContent.contains('/$expected/');

      final tsFile = File('functions/src/lib/searchCache.ts');
      expect(tsFile.existsSync(), isTrue,
          reason: 'functions/src/lib/searchCache.ts が存在しません。');
      final tsContent = tsFile.readAsStringSync();
      final tsHas = tsContent.contains("'$expected'") ||
          tsContent.contains('"$expected"');

      expect(
        rulesHas && tsHas,
        isTrue,
        reason: 'コレクション名 `$expected` の一致が崩れています。\n'
            '\n'
            '  firestore.rules : ${rulesHas ? "OK" : "欠落"}\n'
            '  searchCache.ts  : ${tsHas ? "OK" : "欠落"}\n'
            '\n'
            'rules と Functions でコレクション名がズレると、Functions が\n'
            '書く先と rules が拒否する先が食い違い、境界保証が崩れる。\n'
            '両者を必ず同じコレクション名に揃えること。',
      );
    });
  });
}
