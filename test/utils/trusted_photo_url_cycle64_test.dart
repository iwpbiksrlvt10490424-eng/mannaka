// TDD Red フェーズ（Cycle 64: 口コミ投稿者写真 URL の読み取り側ホスト許可リスト）
//
// 背景:
//   `place_reviews_cache` は公開 read + 匿名認証 write + 配列要素無検証のため、
//   攻撃者が `reviews[].authorPhotoUrl` に任意 URL を注入すると
//   restaurant_detail_screen.dart の `Image.network` が無検証ロードし、
//   全閲覧者の IP/UA ハーベスト・不適切画像の表示が成立する
//   （Security が Cycle 61/62/63 の 3 連続で最優先 WARNING 指摘）。
//
// 新コントラクト（Engineer への実装依頼）:
//   `lib/utils/trusted_photo_url.dart` にトップレベル関数を新設する
//   （Cycle 57 `reservation_url.dart` と同型・共通処理は 1 箇所のみ）。
//
//   bool isTrustedAuthorPhotoUrl(String? url) { ... }
//
//   許可条件（AND）:
//     1. url が null でなくパース可能
//     2. scheme == 'https'（http/javascript/data 等は不可）
//     3. host（小文字化後）が以下のいずれか:
//        - 'googleusercontent.com' 自体、または '.googleusercontent.com' で終わる
//        - 'ggpht.com' 自体、または '.ggpht.com' で終わる
//        （Google Places attribution の photoUri 配信元はこの 2 ドメインのみ）
//
//   それ以外（無関係ホスト/prefix・suffix・userinfo 偽装/http 降格）は全て拒否。
//   ACCEPT 回帰（正規 googleusercontent/ggpht URL の保持）が最重要 —
//   既存の正常表示を壊さないこと。

import 'package:flutter_test/flutter_test.dart';
import 'package:mannaka/utils/trusted_photo_url.dart';

void main() {
  group('isTrustedAuthorPhotoUrl() — ACCEPT 回帰（正規 URL の保持が最重要）', () {
    test('https の lh3.googleusercontent.com のとき 投稿者写真が許可される', () {
      expect(
        isTrustedAuthorPhotoUrl(
            'https://lh3.googleusercontent.com/a-/ACg8ocK=s128-c'),
        isTrue,
        reason: 'Google Places attribution の標準的な photoUri。'
            '拒否すると既存の正常表示が全滅するため最重要回帰。',
      );
    });

    test('https の googleusercontent.com 自体（apex）のとき 投稿者写真が許可される', () {
      expect(
        isTrustedAuthorPhotoUrl('https://googleusercontent.com/photo.jpg'),
        isTrue,
        reason: 'apex ドメインも同一配信元のため許可する。',
      );
    });

    test('https の lh5.ggpht.com のとき 投稿者写真が許可される', () {
      expect(
        isTrustedAuthorPhotoUrl('https://lh5.ggpht.com/photo.jpg'),
        isTrue,
        reason: '旧 Google 画像配信ドメイン *.ggpht.com も正規配信元として許可する。',
      );
    });

    test('https の ggpht.com 自体（apex）のとき 投稿者写真が許可される', () {
      expect(
        isTrustedAuthorPhotoUrl('https://ggpht.com/photo.jpg'),
        isTrue,
      );
    });

    test('ホスト大文字小文字が混在しても 投稿者写真が許可される', () {
      expect(
        isTrustedAuthorPhotoUrl('https://LH3.GoogleUserContent.COM/a=s128'),
        isTrue,
        reason: 'host は大文字小文字を区別せず許可判定する。',
      );
    });

    test('クエリ・パス付きの正規 URL のとき 投稿者写真が許可される', () {
      expect(
        isTrustedAuthorPhotoUrl(
            'https://lh3.googleusercontent.com/a/path?sz=128&v=2'),
        isTrue,
        reason: 'path/query は判定に影響しない（host と scheme のみで判定）。',
      );
    });
  });

  group('isTrustedAuthorPhotoUrl() — null・不正入力ガード', () {
    test('null のとき 投稿者写真が拒否される', () {
      expect(
        isTrustedAuthorPhotoUrl(null),
        isFalse,
        reason: 'photoUri 欠落時は UI の Icons.person_outline へ安全側劣化する。',
      );
    });

    test('空文字のとき 投稿者写真が拒否される', () {
      expect(isTrustedAuthorPhotoUrl(''), isFalse);
    });

    test('URL でない文字列のとき 投稿者写真が拒否される', () {
      expect(isTrustedAuthorPhotoUrl('not-a-url'), isFalse);
    });
  });

  group('isTrustedAuthorPhotoUrl() — scheme ガード', () {
    test('http 降格 URL のとき 投稿者写真が拒否される', () {
      expect(
        isTrustedAuthorPhotoUrl('http://lh3.googleusercontent.com/a=s128'),
        isFalse,
        reason: 'host が正規でも平文 http は拒否する（降格攻撃の遮断）。',
      );
    });

    test('javascript: スキームのとき 投稿者写真が拒否される', () {
      expect(
        isTrustedAuthorPhotoUrl('javascript:alert(1)'),
        isFalse,
        reason: '不正スキームは XSS リスクがあるため拒否する。',
      );
    });

    test('data: スキームのとき 投稿者写真が拒否される', () {
      expect(
        isTrustedAuthorPhotoUrl('data:image/png;base64,iVBORw0KGgo='),
        isFalse,
        reason: 'インライン data URL は配信元を検証できないため拒否する。',
      );
    });
  });

  group('isTrustedAuthorPhotoUrl() — host 偽装ガード', () {
    test('無関係ホスト attacker.example のとき 投稿者写真が拒否される', () {
      expect(
        isTrustedAuthorPhotoUrl('https://attacker.example/track.png'),
        isFalse,
        reason: 'CRITICAL: 攻撃者サーバへの画像リクエストは IP/UA ハーベストに'
            '直結するため拒否する。',
      );
    });

    test('prefix 偽装 evilgoogleusercontent.com のとき 投稿者写真が拒否される', () {
      expect(
        isTrustedAuthorPhotoUrl('https://evilgoogleusercontent.com/a.png'),
        isFalse,
        reason: 'ドット境界なしの endsWith すり抜けを拒否する（境界）。',
      );
    });

    test('suffix 偽装 googleusercontent.com.evil.com のとき 投稿者写真が拒否される', () {
      expect(
        isTrustedAuthorPhotoUrl(
            'https://googleusercontent.com.evil.com/a.png'),
        isFalse,
        reason: 'host が .googleusercontent.com で終わらないため拒否する（境界）。',
      );
    });

    test('userinfo 偽装 googleusercontent.com@evil.com のとき 投稿者写真が拒否される', () {
      expect(
        isTrustedAuthorPhotoUrl(
            'https://lh3.googleusercontent.com@evil.com/a.png'),
        isFalse,
        reason: '@ より前は userinfo。実 host は evil.com のため拒否する。',
      );
    });

    test('prefix 偽装 evilggpht.com のとき 投稿者写真が拒否される', () {
      expect(
        isTrustedAuthorPhotoUrl('https://evilggpht.com/a.png'),
        isFalse,
      );
    });

    test('suffix 偽装 ggpht.com.evil.com のとき 投稿者写真が拒否される', () {
      expect(
        isTrustedAuthorPhotoUrl('https://ggpht.com.evil.com/a.png'),
        isFalse,
      );
    });
  });
}
