// TDD Red フェーズ（Cycle 65: ホスト許可リスト判定ロジックの共通ヘルパー集約）
//
// 背景:
//   `isReservationUrlAllowed`（lib/utils/reservation_url.dart:12-17）と
//   `isTrustedAuthorPhotoUrl`（lib/utils/trusted_photo_url.dart:16-25）が
//   「Uri.tryParse → scheme == 'https' 検査 → host 小文字化 →
//     apex 完全一致 or ドット境界 endsWith」の完全同型コピペ。
//   Cycle 64 Critic WARNING-1 指摘・CLAUDE.md 必須ルール「共通処理は 1 箇所のみ」
//   に抵触。放置すると判定強化（IDN 正規化等）が片側にしか入らない修正漏れの温床。
//
// 新コントラクト（Engineer への実装依頼）:
//   `lib/utils/host_allowlist.dart` にトップレベル関数を新設する。
//
//   bool isHttpsHostAllowed(String? url, Set<String> allowedApexHosts)
//
//   許可条件（AND）:
//     1. url が null でなくパース可能
//     2. scheme == 'https'（http/javascript/data/ftp 等は不可）
//     3. host（小文字化後）が allowedApexHosts のいずれかについて
//        apex 自体、または '.{apex}' で終わる（ドット境界サブドメイン）
//   前提: allowedApexHosts は小文字 apex ドメインのみ（呼出側は const リテラル）。
//
//   既存 2 関数は本ヘルパーへの委譲に置換する。
//   **挙動変更ゼロ厳守**: 両関数のシグネチャ・定義ファイル・真理値表は完全不変。
//   cycle57/cycle64 の既存テスト（計約 40 件）は無修正のまま Green を維持すること。

import 'package:flutter_test/flutter_test.dart';
import 'package:mannaka/utils/host_allowlist.dart';

void main() {
  group('isHttpsHostAllowed() — ACCEPT（汎用 apex での許可判定）', () {
    test('apex 自体のとき 許可される', () {
      expect(
        isHttpsHostAllowed('https://example.jp/path', {'example.jp'}),
        isTrue,
        reason: 'apex ドメイン完全一致は許可する（reservation_url と同真理値表）。',
      );
    });

    test('ドット境界サブドメインのとき 許可される', () {
      expect(
        isHttpsHostAllowed('https://www.example.jp/path', {'example.jp'}),
        isTrue,
        reason: '.{apex} で終わるサブドメインは許可する。',
      );
    });

    test('ホスト大文字小文字が混在しても 許可される', () {
      expect(
        isHttpsHostAllowed('https://WWW.Example.JP/path', {'example.jp'}),
        isTrue,
        reason: 'host は小文字化してから判定する。',
      );
    });

    test('クエリ・パス付きでも 許可される', () {
      expect(
        isHttpsHostAllowed(
            'https://sub.example.jp/a/b?c=d&e=f', {'example.jp'}),
        isTrue,
        reason: 'path/query は判定に影響しない（scheme と host のみで判定）。',
      );
    });

    test('複数 apex の 2 つ目に一致するとき 許可される', () {
      expect(
        isHttpsHostAllowed(
            'https://x.bar.test/p', {'foo.test', 'bar.test'}),
        isTrue,
        reason: 'trusted_photo_url（googleusercontent.com + ggpht.com の'
            ' 2 apex）への委譲に必須。',
      );
    });
  });

  group('isHttpsHostAllowed() — null・不正入力ガード', () {
    test('null のとき 拒否される', () {
      expect(isHttpsHostAllowed(null, {'example.jp'}), isFalse,
          reason: 'trusted_photo_url の null 入力（photoUri 欠落）と同真理値表。');
    });

    test('空文字のとき 拒否される', () {
      expect(isHttpsHostAllowed('', {'example.jp'}), isFalse);
    });

    test('URL でない文字列のとき 拒否される', () {
      expect(isHttpsHostAllowed('not-a-url', {'example.jp'}), isFalse);
    });

    test('許可リストが空のとき 拒否される', () {
      expect(
        isHttpsHostAllowed('https://example.jp/', <String>{}),
        isFalse,
        reason: '空許可リストは全拒否（フェイルクローズ）。',
      );
    });
  });

  group('isHttpsHostAllowed() — scheme ガード', () {
    test('http 降格 URL のとき 拒否される', () {
      expect(
        isHttpsHostAllowed('http://www.example.jp/', {'example.jp'}),
        isFalse,
        reason: 'host が正規でも平文 http は拒否する（降格攻撃の遮断）。',
      );
    });

    test('javascript: スキームのとき 拒否される', () {
      expect(
        isHttpsHostAllowed('javascript:alert(1)', {'example.jp'}),
        isFalse,
      );
    });

    test('data: スキームのとき 拒否される', () {
      expect(
        isHttpsHostAllowed(
            'data:image/png;base64,iVBORw0KGgo=', {'example.jp'}),
        isFalse,
      );
    });

    test('ftp: スキームのとき 拒否される', () {
      expect(
        isHttpsHostAllowed('ftp://example.jp/file', {'example.jp'}),
        isFalse,
      );
    });
  });

  group('isHttpsHostAllowed() — host 偽装ガード', () {
    test('prefix 偽装 evilexample.jp のとき 拒否される', () {
      expect(
        isHttpsHostAllowed('https://evilexample.jp/', {'example.jp'}),
        isFalse,
        reason: 'ドット境界なしの endsWith すり抜けを拒否する（境界）。',
      );
    });

    test('ハイフン偽装 my-example.jp のとき 拒否される', () {
      expect(
        isHttpsHostAllowed('https://my-example.jp/', {'example.jp'}),
        isFalse,
        reason: "'-example.jp' は '.example.jp' で終わらないため拒否する（境界）。",
      );
    });

    test('suffix 偽装 example.jp.evil.com のとき 拒否される', () {
      expect(
        isHttpsHostAllowed('https://example.jp.evil.com/', {'example.jp'}),
        isFalse,
        reason: 'host が .{apex} で終わらないため拒否する（境界）。',
      );
    });

    test('userinfo 偽装 example.jp@evil.com のとき 拒否される', () {
      expect(
        isHttpsHostAllowed('https://example.jp@evil.com/', {'example.jp'}),
        isFalse,
        reason: '@ より前は userinfo。実 host は evil.com のため拒否する。',
      );
    });
  });

  group('isHttpsHostAllowed() — 既存 2 関数の真理値表との同値性（委譲の安全網）', () {
    test('hotpepper.jp セットで www.hotpepper.jp のとき 許可される', () {
      expect(
        isHttpsHostAllowed(
            'https://www.hotpepper.jp/strJ001/?vos=x', {'hotpepper.jp'}),
        isTrue,
        reason: 'ACCEPT 回帰: isReservationUrlAllowed の正規 URL（Hotpepper API'
            ' urls.pc）が委譲後も通ること。拒否すると予約導線が全滅する。',
      );
    });

    test('photo セットで lh3.googleusercontent.com のとき 許可される', () {
      expect(
        isHttpsHostAllowed('https://lh3.googleusercontent.com/a-/ACg8ocK=s128',
            {'googleusercontent.com', 'ggpht.com'}),
        isTrue,
        reason: 'ACCEPT 回帰: isTrustedAuthorPhotoUrl の正規 photoUri が'
            '委譲後も通ること。',
      );
    });

    test('photo セットで evilggpht.com のとき 拒否される', () {
      expect(
        isHttpsHostAllowed(
            'https://evilggpht.com/a.png', {'googleusercontent.com', 'ggpht.com'}),
        isFalse,
        reason: 'REJECT 回帰: cycle64 偽装ガードの真理値表を委譲後も保持すること。',
      );
    });
  });
}
