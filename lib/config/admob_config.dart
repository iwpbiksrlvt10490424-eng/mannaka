import 'package:flutter/foundation.dart';

/// AdMob 設定。デバッグビルドでは Google 提供のテストID、リリースビルドでは
/// 本番ID を使う。テストID を使うのは AdMob ポリシー要件（実機テストで本番広告
/// をクリックするとアカウント停止リスクがある）。
class AdMobConfig {
  // ─── 本番 ID（AdMob 管理画面で発行） ───────────────────────────
  static const _prodAppId = 'ca-app-pub-8680446946965007~5513992228';
  static const _prodNativeAdUnitId =
      'ca-app-pub-8680446946965007/4015939659';
  // v1.0.9+7: 専用広告ユニットを AdMob 管理画面で発行済み。
  static const _prodBannerAdUnitId =
      'ca-app-pub-8680446946965007/6851086634';
  static const _prodInterstitialAdUnitId =
      'ca-app-pub-8680446946965007/2645768221';

  // ─── Google 公式テスト ID（誰でも使える固定値） ────────────────
  // 出典: https://developers.google.com/admob/ios/test-ads
  static const _testNativeAdUnitId =
      'ca-app-pub-3940256099942544/3986624511';
  static const _testBannerAdUnitId =
      'ca-app-pub-3940256099942544/2934735716';
  static const _testInterstitialAdUnitId =
      'ca-app-pub-3940256099942544/4411468910';

  /// Info.plist の GADApplicationIdentifier に書く値はビルド時に固定なので、
  /// 本番ビルド・デバッグビルド両方で本番 App ID を使う。広告ユニットIDは
  /// kDebugMode で切り替え（広告クリックの誤検知防止）。
  static String get appId => _prodAppId;

  static String get nativeAdUnitId =>
      kDebugMode ? _testNativeAdUnitId : _prodNativeAdUnitId;

  static String get bannerAdUnitId =>
      kDebugMode ? _testBannerAdUnitId : _prodBannerAdUnitId;

  static String get interstitialAdUnitId =>
      kDebugMode ? _testInterstitialAdUnitId : _prodInterstitialAdUnitId;
}
