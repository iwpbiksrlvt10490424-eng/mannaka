// TDD Red フェーズ（Cycle 57 構造ガード）
//
// 受け入れ条件:
//   (1) reserved_screen.dart「予約ページ」ボタンの launchUrl(hotpepperUrl) を
//       ガード関数 isReservationUrlAllowed 経由にする（ノーガード解消）。
//   (2) isReservationUrlAllowed の定義は lib/utils/reservation_url.dart の
//       1 箇所のみ。restaurant_detail_screen.dart の screen-local 定義は撤去。
//
// 純粋なロジックの境界値は reserve_url_security_test.dart で網羅する。
// 本テストは「ガードの一括適用漏れ」を将来改修から守るソース構造ガード。

import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Cycle 57 予約 URL ガードの一元化と全箇所適用', () {
    test('isReservationUrlAllowed が lib/utils/reservation_url.dart に定義されている', () {
      final f = File('lib/utils/reservation_url.dart');
      expect(f.existsSync(), isTrue,
          reason: '共通処理として utils へ移設する。');
      expect(
        f.readAsStringSync().contains('bool isReservationUrlAllowed('),
        isTrue,
        reason: 'ガード関数本体は utils に置く。',
      );
    });

    test('restaurant_detail_screen.dart に screen-local の重複定義が残っていない', () {
      final src =
          File('lib/screens/restaurant_detail_screen.dart').readAsStringSync();
      expect(
        src.contains('bool isReservationUrlAllowed('),
        isFalse,
        reason: '共通処理は 1 箇所のみ（コピペ禁止）。utils へ移設済みであること。',
      );
    });

    test('reserved_screen.dart の予約ページ launch がガード関数を経由している', () {
      final src =
          File('lib/screens/reserved_screen.dart').readAsStringSync();
      expect(
        src.contains('isReservationUrlAllowed'),
        isTrue,
        reason: 'reserved_screen の「予約ページ」ボタンはノーガードを解消し '
            'isReservationUrlAllowed を経由すること。',
      );
    });

    test('reserved_screen.dart に utils/reservation_url の import がある', () {
      final src =
          File('lib/screens/reserved_screen.dart').readAsStringSync();
      expect(
        src.contains('utils/reservation_url.dart'),
        isTrue,
        reason: 'ガード関数は共通モジュールから import すること。',
      );
    });
  });
}
