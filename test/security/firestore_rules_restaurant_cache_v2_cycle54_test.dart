// TDD Red フェーズ
// Cycle 54: firestore.rules に restaurant_cache_v2 ルールが欠落している問題
//           (Security WARNING-1 / コスト直結のサイレント故障)
//
// 問題:
//   iOS の RestaurantCacheService._collection = _currentCollectionName()、
//   Cloud Functions の searchCache.ts IOS_COLLECTION = _currentCollectionName()
//   へリネーム済みだが、firestore.rules には旧 `restaurant_cache` の
//   ブロックしか存在しない（`restaurant_cache_v2` ブロックが無い）。
//
//   Firestore はパスをセグメント完全一致で評価するため、`restaurant_cache_v2`
//   はどの明示ルールにもマッチせず、デフォルト `allow read, write: if false`
//   （firestore.rules:5-6）に落ちて **全拒否** になる。
//   → キャッシュの read/write が静かに全失敗 ＝ 毎回 Google Places を叩き
//     API コストが膨らむサイレント故障。
//
// 修正方針:
//   旧 `restaurant_cache` ブロックは温存したまま、同一の許可ポリシー
//   （read: if true / write: if request.auth != null）を持つ
//   `restaurant_cache_v2` ブロックを追加する。
//   diff は restaurant_cache_v2 ブロック追加のみに限定する。
//
// テスト戦略（flutter_test のみ・静的解析）:
//   1. firestore.rules に `/restaurant_cache_v2/` パスが定義されている
//   2. restaurant_cache_v2 ブロックが旧 restaurant_cache と同一許可ポリシー
//      （read: if true / write: if request.auth != null）
//   3. 旧 restaurant_cache ブロックが温存されている（リグレッション凍結）
//   4. rules / service / searchCache.ts の三者でコレクション名が一致
//      （リネーム漏れ再発防止）

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/firestore_rules_helpers.dart';


// 現行のコレクション名を単一の真実(サービス実装)から動的に取得する。
// リネーム時にこのテストが「波及先の直し忘れ」を検出し続けるための設計。
String _currentCollectionName() {
  final src =
      File('lib/services/restaurant_cache_service.dart').readAsStringSync();
  final m =
      RegExp(r"_collection = '(restaurant_cache_v\d+)'").firstMatch(src);
  if (m == null) {
    fail('restaurant_cache_service.dart から _collection 名を抽出できません');
  }
  return m.group(1)!;
}

void main() {
  group('セキュリティ — Firestore Rules restaurant_cache_v2 (Cycle 54)', () {
    late String rulesContent;

    setUp(() {
      final file = File('firestore.rules');
      if (!file.existsSync()) {
        fail('firestore.rules が存在しません。');
      }
      rulesContent = file.readAsStringSync();
    });

    test(
        'firestore.rules に restaurant_cache_v2 パスが定義されているとき '
        'キャッシュ read/write がデフォルト deny に落ちない', () {
      final hasV2Path = rulesContent.contains('/${_currentCollectionName()}/');

      expect(
        hasV2Path,
        isTrue,
        reason: '`firestore.rules` に `restaurant_cache_v2` のパス定義がありません。\n'
            '\n'
            '問題: RestaurantCacheService と searchCache.ts は\n'
            '      `restaurant_cache_v2` を読み書きするが、rules には旧\n'
            '      `restaurant_cache` しか無い。Firestore はセグメント完全一致\n'
            '      で評価するため `_v2` は明示ルールにマッチせず、デフォルト\n'
            '      `allow read, write: if false` に落ちて全拒否になる。\n'
            '      → キャッシュ全失敗で毎回 Google Places を叩き API コスト増。\n'
            '\n'
            '修正: 旧 restaurant_cache ブロックは温存したまま、以下を追加:\n'
            '  match /restaurant_cache_v2/{document=**} {\n'
            '    allow read: if true;\n'
            '    allow write: if request.auth != null;\n'
            '  }\n'
            '\n'
            '現在の firestore.rules:\n$rulesContent',
      );
    });

    test(
        'restaurant_cache_v2 ブロックが read 公開・write 認証必須のとき '
        '旧 restaurant_cache と同一の許可ポリシーになる', () {
      final v2Block = extractMatchBlock(rulesContent, _currentCollectionName());

      expect(
        v2Block,
        isNotNull,
        reason: '`restaurant_cache_v2` の match ブロックが見つかりません。\n'
            '先に「restaurant_cache_v2 パスが定義されているとき」テストを'
            '満たしてください。',
      );

      // 公開 read（キャッシュは公開情報）
      expect(
        v2Block!.contains('allow read: if true'),
        isTrue,
        reason: 'restaurant_cache_v2 ブロックに `allow read: if true` が'
            'ありません。\n'
            'キャッシュは公開情報であり、旧 restaurant_cache と同じく\n'
            'read を公開する必要があります（read 不可だとキャッシュヒット\n'
            'しなくなり API コストが増える）。\n'
            '\n'
            'v2 ブロックの内容:\n$v2Block',
      );

      // 書き込みは認証ユーザーのみ
      expect(
        v2Block.contains('allow write: if request.auth != null'),
        isTrue,
        reason: 'restaurant_cache_v2 ブロックに '
            '`allow write: if request.auth != null` がありません。\n'
            '旧 restaurant_cache と同一の書き込みポリシー（認証ユーザーのみ）\n'
            'に揃える必要があります。\n'
            '\n'
            'v2 ブロックの内容:\n$v2Block',
      );
    });

    test(
        '旧 restaurant_cache ブロックが温存されているとき '
        '既存キャッシュ資産が読み取り不能にならない（リグレッション凍結）', () {
      // セグメント完全一致のトークン `/restaurant_cache/`（末尾スラッシュ）は
      // `restaurant_cache_v2` にはマッチしない。
      final hasLegacyPath = rulesContent.contains('/restaurant_cache/');

      expect(
        hasLegacyPath,
        isTrue,
        reason: '旧 `restaurant_cache` のパス定義が firestore.rules から'
            '消えています。\n'
            '\n'
            '問題: 旧 restaurant_cache には移行前の Photo URL 等の資産が\n'
            '      残っており、ブロックを削除すると read がデフォルト deny に\n'
            '      落ちて既存キャッシュが読めなくなる。v2 追加は「追加のみ」で\n'
            '      旧ブロックを消してはならない。\n'
            '\n'
            '現在の firestore.rules:\n$rulesContent',
      );

      final legacyBlock = extractMatchBlock(rulesContent, 'restaurant_cache');
      expect(
        legacyBlock,
        isNotNull,
        reason: '旧 restaurant_cache の match ブロックが抽出できません。',
      );
      expect(
        legacyBlock!.contains('allow read: if true'),
        isTrue,
        reason: '旧 restaurant_cache の read 公開ポリシーが変更されています。\n'
            'リグレッション: v2 追加で旧ブロックを壊してはいけません。\n'
            '\n'
            '旧ブロックの内容:\n$legacyBlock',
      );
    });

    test(
        'rules / service / searchCache.ts の三者でコレクション名が一致するとき '
        'リネーム漏れによるサイレント故障が再発しない', () {
      final expectedCollection = _currentCollectionName();

      // (1) firestore.rules
      final rulesHasV2 = rulesContent.contains('/$expectedCollection/');

      // (2) Dart 側: RestaurantCacheService._collection
      final serviceFile =
          File('lib/services/restaurant_cache_service.dart');
      expect(serviceFile.existsSync(), isTrue,
          reason: 'lib/services/restaurant_cache_service.dart が存在しません。');
      final serviceContent = serviceFile.readAsStringSync();
      final serviceHasV2 =
          serviceContent.contains("'$expectedCollection'") ||
              serviceContent.contains('"$expectedCollection"');

      // (3) Functions 側: searchCache.ts IOS_COLLECTION
      final tsFile = File('functions/src/lib/searchCache.ts');
      expect(tsFile.existsSync(), isTrue,
          reason: 'functions/src/lib/searchCache.ts が存在しません。');
      final tsContent = tsFile.readAsStringSync();
      final tsHasV2 = tsContent.contains("'$expectedCollection'") ||
          tsContent.contains('"$expectedCollection"');

      expect(
        rulesHasV2 && serviceHasV2 && tsHasV2,
        isTrue,
        reason: 'コレクション名 `$expectedCollection` の三者一致が崩れています。\n'
            '\n'
            '  firestore.rules            : ${rulesHasV2 ? "OK" : "欠落"}\n'
            '  restaurant_cache_service.dart : ${serviceHasV2 ? "OK" : "欠落"}\n'
            '  searchCache.ts             : ${tsHasV2 ? "OK" : "欠落"}\n'
            '\n'
            '三者のいずれかがズレると、クライアントとルール、または\n'
            'クライアント間でコレクションが食い違い、デフォルト deny による\n'
            'サイレント故障（キャッシュ全失敗→API コスト増）が起きる。\n'
            '3 ファイルを必ず同じコレクション名に揃えること。',
      );
    });
  });
}
