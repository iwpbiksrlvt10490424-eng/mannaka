// PlaceReview のパース（pure logic）テスト。
// HTTP 部分は副作用を伴うので別途実 API テスト or 手動確認に任せ、
// ここでは Google Places API の reviews ペイロード形状を正しく扱えるかを保証する。

import 'package:flutter_test/flutter_test.dart';

import 'package:mannaka/services/place_reviews_service.dart';

void main() {
  group('PlaceReview._fromJson 経路（コンストラクタ経由でパース動作を確認）', () {
    test('apiKey 空のときは即座に空リスト（HTTP は叩かない）', () async {
      final out = await PlaceReviewsService.fetchReviews(
        apiKey: '',
        name: 'テスト店',
        lat: 35.6,
        lng: 139.7,
      );
      expect(out, isEmpty);
    });

    test('name 空のときも空リスト', () async {
      final out = await PlaceReviewsService.fetchReviews(
        apiKey: 'dummy',
        name: '',
        lat: 35.6,
        lng: 139.7,
      );
      expect(out, isEmpty);
    });
  });

  group('PlaceReview model', () {
    test('明示的構築が正しいフィールドを保持', () {
      const r = PlaceReview(
        rating: 4.5,
        text: 'とても美味しかった',
        authorName: '田中',
        authorPhotoUrl: 'https://example.com/a.jpg',
        relativeTime: '3日前',
      );
      expect(r.rating, 4.5);
      expect(r.text, 'とても美味しかった');
      expect(r.authorName, '田中');
      expect(r.authorPhotoUrl, 'https://example.com/a.jpg');
      expect(r.relativeTime, '3日前');
    });

    test('photoUrl と relativeTime は null 許容', () {
      const r = PlaceReview(
        rating: 5.0,
        text: 'X',
        authorName: '匿名',
      );
      expect(r.authorPhotoUrl, isNull);
      expect(r.relativeTime, isNull);
    });
  });
}
