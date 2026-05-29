// TDD Red フェーズ（Cycle 47）
// v1.0.7 リリース整合性ガード — Privacy Policy × home_screen 新機能 × pubspec
//
// 背景:
//   v1.0.7 では home_screen.dart にホーム画面リデザインを実装し、
//   「生の GPS 座標を Google Places API へ送信して半径 800m 圏のお店を表示する」
//   新機能が追加された。これに合わせて Privacy Policy 第2/3/4条が改定され、
//   `policy_screen.dart` の最終改定日も 2026年5月17日 に更新されている。
//   App Store 審査ガイドライン 5.1.1 / 個人情報保護法上、ポリシー本文と
//   実装の乖離は虚偽記載扱いとなりうるため、三者（policy / 実装 / pubspec）
//   が同一 commit で凍結されることを静的回帰テストで機械担保する。
//
// 受け入れ条件（C1〜C9）:
//   C1: policy_screen 第2条 — 位置情報の外部送信先として「Google Places API」が
//       明記されていること（生 GPS 送信経路の宣言）
//   C2: policy_screen 第3条 — 第三者サービスとして
//       「【Google LLC（Google Places API）】」の節が存在すること
//   C3: policy_screen 第3条 — 「検索半径（800m）」のリテラルが含まれていること
//       （実装側 `radiusMeters: 800` と数値整合）
//   C4: policy_screen 第4条 — 「生のGPS座標は ... Google Places API への送信時のみ使用」
//       という安全管理措置の文言が含まれていること
//   C5: policy_screen — 最終改定日が「2026年5月17日」であること
//   C6: home_screen.dart — 生 GPS 座標保持フィールド `_rawGpsLatLng` の経路が存在すること
//   C7: home_screen.dart — Google Places 呼び出しに `radiusMeters: 800` リテラルが
//       設定されていること（ポリシー本文と数値整合）
//   C8: pubspec.yaml — `version:` が `1.0.7+` で始まること
//   C9: support_screen FAQ — 「半径800m」の表記がユーザー向け説明に含まれていること
//       （新機能のヘルプ整合）
//
// 性質:
//   純粋な `File.readAsStringSync()` ベースの静的 grep テスト。
//   外部依存・widget pump 一切なし。本体コード差分ゼロで自己完結する。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String relativePath) {
  final file = File(relativePath);
  if (!file.existsSync()) {
    fail(
      '$relativePath が存在しません。\n'
      'パスが正しいか確認してください（ファイル非存在のまま PASS させると偽グリーンになります）。',
    );
  }
  return file.readAsStringSync();
}

void main() {
  // ═══════════════════════════════════════════════════════════════════════
  // [1] Privacy Policy 本文整合（C1〜C5）
  // ═══════════════════════════════════════════════════════════════════════

  group('Cycle 47 — Privacy Policy v1.0.7 本文整合', () {
    test('[C1] 第2条に Google Places API への緯度・経度送信が明記されているとき正しい',
        () {
      final src = _read('lib/screens/policy_screen.dart');

      final hasPlacesSendMention = src.contains(
        'Google Places API に緯度・経度を送信します',
      );

      expect(
        hasPlacesSendMention,
        isTrue,
        reason: 'policy_screen.dart 第2条に「Google Places API に緯度・経度を送信します」の'
            '文言が含まれていません。\n'
            'home_screen.dart の生 GPS → Google Places 経路と policy 本文が乖離します。',
      );
    });

    test('[C2] 第3条に「Google LLC（Google Places API）」節が存在するとき正しい', () {
      final src = _read('lib/screens/policy_screen.dart');

      final hasPlacesSection = src.contains('【Google LLC（Google Places API）】');

      expect(
        hasPlacesSection,
        isTrue,
        reason: 'policy_screen.dart 第3条に「【Google LLC（Google Places API）】」の'
            '第三者提供節が見つかりません。\n'
            '新機能は外部API送信を伴うため、第3条への明記が必要です。',
      );
    });

    test('[C3] 第3条に「検索半径（800m）」のリテラルが含まれているとき実装と数値整合する',
        () {
      final src = _read('lib/screens/policy_screen.dart');

      final hasRadiusLiteral = src.contains('検索半径（800m）');

      expect(
        hasRadiusLiteral,
        isTrue,
        reason: 'policy_screen.dart 第3条に「検索半径（800m）」のリテラルが含まれていません。\n'
            '実装側 home_screen.dart の `radiusMeters: 800` と数値が乖離すると'
            'App Store 審査・個人情報保護法上の虚偽記載リスクがあります。',
      );
    });

    test('[C4] 第4条に「生のGPS座標は Google Places API への送信時のみ」の安全管理措置が明記されているとき正しい',
        () {
      final src = _read('lib/screens/policy_screen.dart');

      // 改行・連結を跨いで含まれていれば OK（policy 本文は複数文字列リテラル連結）
      final hasGpsScopeLimit = src.contains('生のGPS座標は') &&
          src.contains('Google Places API への送信時のみ使用');

      expect(
        hasGpsScopeLimit,
        isTrue,
        reason: 'policy_screen.dart 第4条の安全管理措置に「生のGPS座標は ... '
            'Google Places API への送信時のみ使用」の文言が含まれていません。\n'
            '生 GPS の使途限定をポリシー本文で約束しないと、実装の '
            '`_rawGpsLatLng` 経路と約束が乖離します。',
      );
    });

    test('[C5] プライバシーポリシー最終改定日が 2026年5月17日 のとき正しい', () {
      final src = _read('lib/screens/policy_screen.dart');

      final hasRevisionDate = src.contains('最終改定日：2026年5月17日');

      expect(
        hasRevisionDate,
        isTrue,
        reason: 'policy_screen.dart のプライバシーポリシー最終改定日が '
            '「2026年5月17日」になっていません。\n'
            'v1.0.7 で第2/3/4条を改定したため、改定日も同 commit で揃える必要があります。',
      );
    });
  });

  // ═══════════════════════════════════════════════════════════════════════
  // [2] home_screen.dart 実装側の経路存在（C6〜C7）
  // ═══════════════════════════════════════════════════════════════════════

  group('Cycle 47 — home_screen.dart 新機能経路', () {
    test('[C6] 生 GPS 座標保持フィールド `_rawGpsLatLng` の経路が存在するとき正しい', () {
      final src = _read('lib/screens/home_screen.dart');

      final hasRawGpsField = src.contains('_rawGpsLatLng');

      expect(
        hasRawGpsField,
        isTrue,
        reason: 'home_screen.dart に `_rawGpsLatLng` の経路が見つかりません。\n'
            '生 GPS を Google Places API に直送する v1.0.7 新機能の中核経路が'
            '欠落しています。',
      );
    });

    test('[C7] Google Places 呼び出しに `radiusMeters: 800` リテラルが設定されているとき正しい',
        () {
      final src = _read('lib/screens/home_screen.dart');

      final hasRadius800 =
          RegExp(r'radiusMeters:\s*800\b').hasMatch(src);

      expect(
        hasRadius800,
        isTrue,
        reason: 'home_screen.dart に `radiusMeters: 800` リテラルが見つかりません。\n'
            'policy_screen.dart 第3条「検索半径（800m）」との数値整合が崩れます。',
      );
    });
  });

  // ═══════════════════════════════════════════════════════════════════════
  // [3] pubspec.yaml バージョン整合（C8）
  // ═══════════════════════════════════════════════════════════════════════

  group('Cycle 47 — pubspec.yaml v1.0.7 整合', () {
    test('[C8] pubspec.yaml の `version:` が `1.0.7+` で始まるとき正しい', () {
      final src = _read('pubspec.yaml');

      final hasV107 =
          RegExp(r'^version:\s*1\.0\.7\+\d+\s*$', multiLine: true).hasMatch(src);

      expect(
        hasV107,
        isTrue,
        reason: 'pubspec.yaml の `version:` が `1.0.7+<build>` 形式ではありません。\n'
            'v1.0.7 リリースは policy 第2/3/4条改定・home_screen 新機能と同 commit '
            'で揃える必要があります。',
      );
    });
  });

  // ═══════════════════════════════════════════════════════════════════════
  // [4] support_screen FAQ ユーザー向け説明整合（C9）
  // ═══════════════════════════════════════════════════════════════════════

  group('Cycle 47 — support_screen FAQ 整合', () {
    test('[C9] support_screen FAQ に「半径800m」の説明が含まれているときユーザー向け表記と整合する',
        () {
      final src = _read('lib/screens/support_screen.dart');

      final hasRadiusFaq = src.contains('半径800m');

      expect(
        hasRadiusFaq,
        isTrue,
        reason: 'support_screen.dart の FAQ に「半径800m」の表記が見つかりません。\n'
            'ホーム画面の新機能（現在地周辺のお店表示）をユーザーが理解できるよう、'
            'policy / 実装と同じ数値（800m）で FAQ にも記載する必要があります。',
      );
    });
  });
}
