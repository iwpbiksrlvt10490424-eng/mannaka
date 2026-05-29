import 'package:flutter/foundation.dart';

/// AdMob 設定。デバッグビルドでは Google 提供のテストID、リリースビルドでは
/// 本番ID を使う。テストID を使うのは AdMob ポリシー要件（実機テストで本番広告
/// をクリックするとアカウント停止リスクがある）。
class AdMobConfig {
  // 本番 ID（AdMob 管理画面から取得）
  static const _prodAppId = 'ca-app-pub-8680446946965007~5513992228';
  static const _prodNativeAdUnitId =
      'ca-app-pub-8680446946965007/4015939659';

  // Google 公式テスト 広告ユニットID（誰でも使える固定値）
  // 出典: https://developers.google.com/admob/ios/test-ads
  // App ID は Info.plist に固定なのでテスト値は持たない（本番App ID で実機テスト
  // できる。広告クリックの誤検知防止のため広告ユニットIDだけ kDebugMode で切替）。
  static const _testNativeAdUnitId =
      'ca-app-pub-3940256099942544/3986624511';

  /// Info.plist の GADApplicationIdentifier に書く値はビルド時に固定なので、
  /// 本番ビルド・デバッグビルド両方で本番 App ID を使う。広告ユニットIDは
  /// kDebugMode で切り替え（広告クリックの誤検知防止）。
  static String get appId => _prodAppId;

  static String get nativeAdUnitId =>
      kDebugMode ? _testNativeAdUnitId : _prodNativeAdUnitId;
}
