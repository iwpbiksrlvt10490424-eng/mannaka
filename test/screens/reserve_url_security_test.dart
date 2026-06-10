// TDD Red フェーズ（Cycle 57 で新コントラクトに更新）
//
// 旧コントラクト: https:// スキームのみ許可（host 不問）。
//   → `https://phishing.example` が通過し CRITICAL（フィッシング誘導）が
//     実質オープンだった。
//
// 新コントラクト（Engineer への実装依頼）:
//   `lib/utils/reservation_url.dart` にトップレベル関数を新設し、
//   screen-local 定義（restaurant_detail_screen.dart）を撤去する。
//
//   bool isReservationUrlAllowed(String url) { ... }
//
//   許可条件（AND）:
//     1. scheme == 'https'（http/javascript/data 等は不可）
//     2. host が hotpepper.jp 自体、または `.hotpepper.jp` で終わる
//        （正規の予約 URL 生成元は Hotpepper API `urls.pc` = www.hotpepper.jp のみ）
//
//   それ以外（gnavi/tabelog/phishing/ホスト偽装）は全て拒否。

import 'package:flutter_test/flutter_test.dart';
import 'package:mannaka/utils/reservation_url.dart';

void main() {
  group('isReservationUrlAllowed() — scheme ガード', () {
    test('http:// URLのとき 予約リンクが開かれない', () {
      expect(
        isReservationUrlAllowed('http://www.hotpepper.jp/abc/'),
        isFalse,
        reason: 'http:// は通信が平文になるため host が正規でも拒否する。',
      );
    });

    test('javascript: スキームのとき 予約リンクが開かれない', () {
      expect(
        isReservationUrlAllowed('javascript:alert(1)'),
        isFalse,
        reason: '不正なスキームは XSS リスクがあるため拒否する。',
      );
    });

    test('data: スキームのとき 予約リンクが開かれない', () {
      expect(
        isReservationUrlAllowed('data:text/html,<script>alert(1)</script>'),
        isFalse,
      );
    });

    test('空文字のとき 予約リンクが開かれない', () {
      expect(isReservationUrlAllowed(''), isFalse);
    });

    test('不正な文字列のとき 予約リンクが開かれない', () {
      expect(isReservationUrlAllowed('not-a-url'), isFalse);
    });
  });

  group('isReservationUrlAllowed() — host 許可リスト', () {
    test('https の www.hotpepper.jp のとき 予約リンクが開かれる', () {
      expect(
        isReservationUrlAllowed('https://www.hotpepper.jp/strJ000/'),
        isTrue,
        reason: '正規の予約 URL 生成元（Hotpepper urls.pc）は許可する。',
      );
    });

    test('https の hotpepper.jp 自体（apex）のとき 予約リンクが開かれる', () {
      expect(
        isReservationUrlAllowed('https://hotpepper.jp/strJ000/'),
        isTrue,
        reason: 'apex ドメインも同一登録ドメインのため許可する。',
      );
    });

    test('https の任意サブドメイン s.hotpepper.jp のとき 予約リンクが開かれる', () {
      expect(
        isReservationUrlAllowed('https://s.hotpepper.jp/x'),
        isTrue,
        reason: '*.hotpepper.jp のサブドメインは許可する。',
      );
    });

    test('ホスト大文字小文字が混在しても 予約リンクが開かれる', () {
      expect(
        isReservationUrlAllowed('https://WWW.HotPepper.JP/x'),
        isTrue,
        reason: 'host は大文字小文字を区別せず許可判定する。',
      );
    });

    test('https の phishing.example のとき 予約リンクが開かれない', () {
      expect(
        isReservationUrlAllowed('https://phishing.example/reserve'),
        isFalse,
        reason: 'CRITICAL: 無関係ホストはフィッシング誘導のため拒否する。',
      );
    });

    test('https の gnavi(旧コントラクトで許可されていた) のとき 予約リンクが開かれない', () {
      expect(
        isReservationUrlAllowed('https://r.gnavi.co.jp/abc/'),
        isFalse,
        reason: '許可リスト外のため新コントラクトでは拒否する。',
      );
    });

    test('サフィックス偽装 hotpepper.jp.evil.com のとき 予約リンクが開かれない', () {
      expect(
        isReservationUrlAllowed('https://hotpepper.jp.evil.com/reserve'),
        isFalse,
        reason: 'host が .hotpepper.jp で終わらないため拒否する（境界）。',
      );
    });

    test('文字列偽装 evilhotpepper.jp のとき 予約リンクが開かれない', () {
      expect(
        isReservationUrlAllowed('https://evilhotpepper.jp/reserve'),
        isFalse,
        reason: 'ドット境界なしの endsWith すり抜けを拒否する（境界）。',
      );
    });
  });
}
