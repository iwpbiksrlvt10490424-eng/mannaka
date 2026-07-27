// v1.0.9 文面リフレッシュ後の cycle24 後継テスト。
//
// 旧 lineDownloadCta = 'あなたもあいまち（無料）で同じ条件のお店を探してみましょう👇'
// は宣伝感が強く LINE 受信側の反応を下げていたため撤去。
// 新フッターは `footerBrand = 'あいまち'` の 1 単語のみ。
//
// 本テストは:
//   [1] footerBrand 定数が宣言され、新仕様の値（"あいまち"）と一致する
//   [2] buildLineTextForSelections の出力末尾に footerBrand が含まれる
//   [3] saved_drafts_screen.dart が ShareUtils 経由（リテラル直書きしない）
//
// 旧 CTA 文字列の単一所在ガードは「あいまち」がブランド名としてあちこちに
// 出現するため有意な assertion を作れない。撤去のうえ概念ガードに置換。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mannaka/models/restaurant.dart';
import 'package:mannaka/models/scored_restaurant.dart';
import 'package:mannaka/providers/search_provider.dart';
import 'package:mannaka/utils/share_utils.dart';

const _expectedFooter = 'あいまち';

Restaurant _restaurant({required String id, required String name}) {
  return Restaurant(
    id: id,
    name: name,
    stationIndex: 0,
    category: 'イタリアン',
    rating: 4.0,
    reviewCount: 50,
    priceLabel: '¥¥',
    priceAvg: 3000,
    tags: const [],
    emoji: '🍽️',
    description: 'テスト用',
    distanceMinutes: 5,
    address: '渋谷区1-1',
    openHours: '11:00-23:00',
  );
}

ScoredRestaurant _scored(Restaurant r) {
  return ScoredRestaurant(
    restaurant: r,
    score: 0.8,
    distanceKm: 0.4,
    participantDistances: const {},
    fairnessScore: 0.8,
  );
}

void main() {
  group('share_utils.dart — footerBrand 定数の宣言', () {
    test('static const footerBrand が宣言され、値は "あいまち" である', () {
      const path = 'lib/utils/share_utils.dart';
      final content = File(path).readAsStringSync();
      final decl = RegExp(
        r"""static\s+const\s+footerBrand\s*=\s*['"]([^'"]+)['"]\s*;""",
      );
      final m = decl.firstMatch(content);
      expect(m, isNotNull, reason: '$path に footerBrand 定数が見つかりません。');
      expect(m!.group(1), equals(_expectedFooter));
    });

    test('lineDownloadCta は後方互換のため footerBrand と同値', () {
      expect(ShareUtils.lineDownloadCta, equals(_expectedFooter));
    });
  });

  group('ShareUtils.buildLineTextForSelections — 末尾フッター', () {
    test('出力末尾に footerBrand + App Store URL の 2 行が並ぶ', () {
      final r = _restaurant(id: 'r1', name: 'テスト食堂');
      final sr = _scored(r);
      final state = SearchState(centroidLat: 35.658, centroidLng: 139.701);

      final text = ShareUtils.buildLineTextForSelections(
        state,
        [(station: '新宿', scored: sr)],
      );

      expect(text.endsWith(ShareUtils.appStoreUrl), isTrue,
          reason: '末尾は App Store URL（改行なし）で終わる。');
      expect(
        text.contains(
            '\nあいまち で集合場所のまんなかから探したお店です\n${ShareUtils.appStoreUrl}'),
        isTrue,
        reason: 'selections の文脈付きフッターが末尾に並ぶ。',
      );
    });
  });

  group('saved_drafts_screen.dart — フッター文言', () {
    test('あいまち ブランドを ShareUtils 単一ソース経由で含み、旧 CTA リテラル直書きは残らない',
        () {
      const path = 'lib/screens/saved_drafts_screen.dart';
      final content = File(path).readAsStringSync();
      // Cycle 77: フッター文は ShareUtils.selectionsFooterContext に集約。
      // ブランド名はその単一ソース経由で本文に入る（リテラル直書きしない）。
      expect(
        content.contains('ShareUtils.selectionsFooterContext'),
        isTrue,
        reason: 'フッター文は ShareUtils.selectionsFooterContext を参照する。',
      );
      expect(
        ShareUtils.selectionsFooterContext.contains('あいまち'),
        isTrue,
        reason: '単一ソースのフッター文に あいまち のブランド名が含まれること。',
      );
      expect(
        content.contains('あなたもあいまち（無料）'),
        isFalse,
        reason: '旧 CTA リテラルが残っています。',
      );
    });
  });
}
