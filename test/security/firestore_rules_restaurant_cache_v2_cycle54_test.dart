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
// 修正方針（Cycle 85 で現行設計へ是正済み）:
//   稼働コレクションは `restaurant_cache_v3`（service の _collection /
//   firestore.rules の match パス）であり、本テストは _currentCollectionName()
//   で稼働名を動的に解決する。失敗時は「稼働コレクションの match ブロックを
//   firestore.rules に揃える」: read は公開（read: if true）、write は
//   Cycle 61 の形状硬化（write: if request.auth != null
//   && request.resource.data.keys().hasOnly(['restaurants','cached_at'])）
//   に合わせる。legacy `restaurant_cache` は Cycle 80 で `if false` 閉塞済み
//   のため再開放しない（撤去もしない）。
//
// テスト戦略（flutter_test のみ・静的解析）:
//   1. firestore.rules に稼働コレクション（v3）のパスが定義されている
//   2. 稼働コレクションブロックが read 公開・write 認証必須
//      （read: if true / write: if request.auth != null）
//   3. legacy restaurant_cache ブロックは温存しつつ Cycle 80 で `if false`
//      閉塞済み（パス温存の凍結。read 公開は撤廃）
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
        reason: '`firestore.rules` に稼働コレクション '
            '`${_currentCollectionName()}` のパス定義がありません。\n'
            '\n'
            '問題: RestaurantCacheService と searchCache.ts は\n'
            '      `${_currentCollectionName()}` を読み書きするが、rules に\n'
            '      その match ブロックが無い。Firestore はセグメント完全一致\n'
            '      で評価するため明示ルールにマッチせず、デフォルト\n'
            '      `allow read, write: if false` に落ちて全拒否になる。\n'
            '      → キャッシュ全失敗で毎回 Google Places を叩き API コスト増。\n'
            '\n'
            '修正: 稼働コレクションの match ブロックを firestore.rules に揃える。\n'
            '  read は公開、write は Cycle 61 の形状硬化に合わせる:\n'
            '    read: if true\n'
            '    write: if request.auth != null\n'
            "         && request.resource.data.keys()\n"
            "              .hasOnly(['restaurants','cached_at'])\n"
            '  ※legacy `restaurant_cache` は Cycle 80 で `if false` 閉塞済み。\n'
            '    再開放しない（撤去もしない）。\n'
            '\n'
            '現在の firestore.rules:\n$rulesContent',
      );
    });

    test(
        '稼働コレクションブロックが read 公開・write 認証必須のとき '
        'キャッシュ read/write が正しく許可される', () {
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
        reason: '稼働コレクションブロックに `allow read: if true` が'
            'ありません。\n'
            'キャッシュは公開情報であり read を公開する必要があります\n'
            '（read 不可だとキャッシュヒットしなくなり API コストが増える）。\n'
            '\n'
            'v2 ブロックの内容:\n$v2Block',
      );

      // 書き込みは認証ユーザーのみ
      expect(
        v2Block.contains('allow write: if request.auth != null'),
        isTrue,
        reason: '稼働コレクションブロックに '
            '`allow write: if request.auth != null` がありません。\n'
            '書き込みは認証ユーザーのみに限定する必要があります\n'
            '（Cycle 61 の形状硬化と整合）。\n'
            '\n'
            'v2 ブロックの内容:\n$v2Block',
      );
    });

    test(
        '旧 restaurant_cache ブロックが温存されているとき '
        '閉塞の意図が rules 上で明示され続ける（パス温存の凍結）', () {
      // セグメント完全一致のトークン `/restaurant_cache/`（末尾スラッシュ）は
      // `restaurant_cache_v2` にはマッチしない。
      final hasLegacyPath = rulesContent.contains('/restaurant_cache/');

      expect(
        hasLegacyPath,
        isTrue,
        reason: '旧 `restaurant_cache` のパス定義が firestore.rules から'
            '消えています。\n'
            '\n'
            'Cycle 80 で旧ブロックは `if false` 閉塞済みだが、撤去はしない。\n'
            'ブロックを残すことで「この legacy は意図的に全拒否」と rules 上で\n'
            '明示し、将来の名前衝突・パスパラメータ評価での意図せぬ復活を防ぐ。\n'
            '\n'
            '現在の firestore.rules:\n$rulesContent',
      );

      // Cycle 80 で方針転換: 旧 restaurant_cache は死蔵コレクション
      // （lib/・functions/src/ に裸参照 0 件）であり、公開 read（旧 Photo URL =
      // 課金経路の全公開）+ 無検証 write（汚染出口）を残す価値が無い。
      // よって Cycle 54 時点の「read: if true 温存」方針を改め、`if false` 閉塞へ
      // 転換する。詳細な閉塞ガードは
      // firestore_rules_legacy_restaurant_cache_closure_cycle80_test.dart。
      final legacyBlock = extractMatchBlock(rulesContent, 'restaurant_cache');
      expect(
        legacyBlock,
        isNotNull,
        reason: '旧 restaurant_cache の match ブロックが抽出できません。',
      );
      final legacyNormalized = normalizeWhitespace(legacyBlock!);
      expect(
        legacyNormalized.contains('allow read: if true'),
        isFalse,
        reason: '旧 restaurant_cache に公開 read が残存しています。\n'
            'Cycle 80 で死蔵 legacy は `if false` 閉塞する方針へ転換済み。\n'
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
