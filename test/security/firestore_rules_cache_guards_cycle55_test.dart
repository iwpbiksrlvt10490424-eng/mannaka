// Cycle 55: place_reviews_cache / search_midpoint_cache_v1 への専用ガードテスト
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

  group('セキュリティ — place_reviews_cache 専用ガード (Cycle 55)', () {
    test(
        'firestore.rules に place_reviews_cache パスが定義されているとき '
        '口コミキャッシュ read/write がデフォルト deny に落ちない', () {
      final hasPath = rulesContent.contains('/place_reviews_cache/');

      expect(
        hasPath,
        isTrue,
        reason: '`firestore.rules` に `place_reviews_cache` のパス定義が'
            'ありません。\n'
            '\n'
            '問題: PlaceReviewsService は `place_reviews_cache` を読み書き\n'
            '      するが、rules から定義が消えると Firestore はセグメント\n'
            '      完全一致のためデフォルト `allow read, write: if false`\n'
            '      (firestore.rules:5-6) に落ちて全拒否になる。\n'
            '      → 口コミキャッシュが全失敗し毎回 Google Places を叩いて\n'
            '        API コストが膨らむサイレント故障。\n'
            '\n'
            '修正: 以下を温存すること:\n'
            '  match /place_reviews_cache/{document=**} {\n'
            '    allow read: if true;\n'
            '    allow write: if request.auth != null;\n'
            '  }\n'
            '\n'
            '現在の firestore.rules:\n$rulesContent',
      );
    });

    test(
        'place_reviews_cache ブロックが read 公開・write 認証必須のとき '
        'restaurant_cache_v2 と同強度の許可ポリシーになる', () {
      final block = extractMatchBlock(rulesContent, 'place_reviews_cache');

      expect(
        block,
        isNotNull,
        reason: '`place_reviews_cache` の match ブロックが見つかりません。\n'
            '先に「place_reviews_cache パスが定義されているとき」テストを'
            '満たしてください。',
      );

      final normalized = normalizeWhitespace(block!);

      // 公開 read（キャッシュは公開情報。read 不可だとヒットしなくなり
      // API コストが増える）
      expect(
        normalized.contains('allow read: if true'),
        isTrue,
        reason: 'place_reviews_cache ブロックに `allow read: if true` が'
            'ありません。\n'
            'キャッシュは公開情報であり、restaurant_cache_v2 と同じく read を\n'
            '公開する必要がある。\n'
            '\n'
            'ブロックの内容:\n$block',
      );

      // 書き込みは認証ユーザーのみ
      expect(
        normalized.contains('allow write: if request.auth != null'),
        isTrue,
        reason: 'place_reviews_cache ブロックに '
            '`allow write: if request.auth != null` がありません。\n'
            'restaurant_cache_v2 と同一の書き込みポリシー（認証ユーザーのみ）に\n'
            '揃える必要がある。\n'
            '\n'
            'ブロックの内容:\n$block',
      );
    });

    test(
        'place_reviews_cache が誤って全公開 write されていないとき '
        'キャッシュポイズニングの間口が広がらない', () {
      final block = extractMatchBlock(rulesContent, 'place_reviews_cache');
      expect(block, isNotNull);
      final normalized = normalizeWhitespace(block!);

      // write を `if true`（無認証で誰でも書込）に開放してはならない。
      // 認証必須ポリシーの劣化（誤開放）を Red 化する。
      expect(
        normalized.contains('allow write: if true'),
        isFalse,
        reason: 'place_reviews_cache の write が `if true`（無認証で全公開）に'
            '開放されています。\n'
            '誤開放はキャッシュポイズニングの間口を広げる。write は\n'
            '`if request.auth != null` を維持すること。\n'
            '\n'
            'ブロックの内容:\n$block',
      );
    });

    test(
        'rules と PlaceReviewsService でコレクション名が一致するとき '
        'リネーム漏れによるサイレント故障が再発しない', () {
      const expected = 'place_reviews_cache';

      final rulesHas = rulesContent.contains('/$expected/');

      final serviceFile = File('lib/services/place_reviews_service.dart');
      expect(serviceFile.existsSync(), isTrue,
          reason: 'lib/services/place_reviews_service.dart が存在しません。');
      final serviceContent = serviceFile.readAsStringSync();
      final serviceHas = serviceContent.contains("'$expected'") ||
          serviceContent.contains('"$expected"');

      expect(
        rulesHas && serviceHas,
        isTrue,
        reason: 'コレクション名 `$expected` の一致が崩れています。\n'
            '\n'
            '  firestore.rules           : ${rulesHas ? "OK" : "欠落"}\n'
            '  place_reviews_service.dart: ${serviceHas ? "OK" : "欠落"}\n'
            '\n'
            'rules と service でコレクション名がズレると、ルールがマッチせず\n'
            'デフォルト deny によるキャッシュ全失敗（API コスト増）が起きる。\n'
            '両者を必ず同じコレクション名に揃えること。',
      );
    });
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
