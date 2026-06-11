// TDD Red フェーズ（Cycle 64 構造ガード）
//
// 受け入れ条件:
//   (1) isTrustedAuthorPhotoUrl の定義は lib/utils/trusted_photo_url.dart の
//       1 箇所のみ（Cycle 57 reservation_url.dart と同型・コピペ禁止）。
//   (2) place_reviews_service.dart の PlaceReview 構築 2 経路
//       （_fromJson / _fromJsonPlain）の両方で authorPhotoUrl に
//       isTrustedAuthorPhotoUrl を適用し、許可外を null 正規化する
//       （UI は既存の Icons.person_outline フォールバックで安全側劣化）。
//
// 純粋なロジックの境界値は test/utils/trusted_photo_url_cycle64_test.dart で
// 網羅する。本テストは「片方の構築経路だけガード適用漏れ」を将来改修から守る
// ソース構造ガード。
//
// 非接触厳守: firestore.rules / functions/ / restaurant_detail_screen.dart は
// 本 Cycle のスコープ外（W-2 根本対策はユーザー判断待ち）。

import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Cycle 64 authorPhotoUrl ガードの一元化と 2 構築経路への全適用', () {
    test('isTrustedAuthorPhotoUrl が lib/utils/trusted_photo_url.dart に定義されている',
        () {
      final f = File('lib/utils/trusted_photo_url.dart');
      expect(f.existsSync(), isTrue,
          reason: '共通処理として utils へ新設する（reservation_url.dart と同型）。');
      expect(
        f.readAsStringSync().contains('bool isTrustedAuthorPhotoUrl('),
        isTrue,
        reason: 'ガード関数本体は utils に置く。',
      );
    });

    test('place_reviews_service.dart に service-local の重複定義がない', () {
      final src =
          File('lib/services/place_reviews_service.dart').readAsStringSync();
      expect(
        src.contains('bool isTrustedAuthorPhotoUrl('),
        isFalse,
        reason: '共通処理は 1 箇所のみ（コピペ禁止）。utils から import すること。',
      );
    });

    test('place_reviews_service.dart に utils/trusted_photo_url の import がある',
        () {
      final src =
          File('lib/services/place_reviews_service.dart').readAsStringSync();
      expect(
        src.contains('utils/trusted_photo_url.dart'),
        isTrue,
        reason: 'ガード関数は共通モジュールから import すること。',
      );
    });

    test('_fromJson（API 経路）が isTrustedAuthorPhotoUrl を経由している', () {
      final src =
          File('lib/services/place_reviews_service.dart').readAsStringSync();
      final start = src.indexOf('factory PlaceReview._fromJson(');
      final end = src.indexOf('factory PlaceReview._fromJsonPlain(');
      expect(start, greaterThanOrEqualTo(0),
          reason: '_fromJson 構築経路が現存すること（前提）。');
      expect(end, greaterThan(start),
          reason: '_fromJsonPlain 構築経路が現存すること（前提）。');
      expect(
        src.substring(start, end).contains('isTrustedAuthorPhotoUrl'),
        isTrue,
        reason: 'API 経路（authorAttribution.photoUri）でも許可外 URL を '
            'null 正規化すること。キャッシュ経由でなくても無検証ロードは不可。',
      );
    });

    test('_fromJsonPlain（Firestore キャッシュ経路）が isTrustedAuthorPhotoUrl を経由している',
        () {
      final src =
          File('lib/services/place_reviews_service.dart').readAsStringSync();
      final start = src.indexOf('factory PlaceReview._fromJsonPlain(');
      expect(start, greaterThanOrEqualTo(0),
          reason: '_fromJsonPlain 構築経路が現存すること（前提）。');
      expect(
        src.substring(start).contains('isTrustedAuthorPhotoUrl'),
        isTrue,
        reason: 'CRITICAL: 公開キャッシュ place_reviews_cache は攻撃者が任意 '
            'authorPhotoUrl を注入できる主要経路。ここの適用漏れは W1 未緩和と同義。',
      );
    });
  });
}
