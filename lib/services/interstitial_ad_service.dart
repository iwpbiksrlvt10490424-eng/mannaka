import 'dart:developer' as developer;
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/admob_config.dart';

/// インタースティシャル広告（フル画面広告）のロード + 表示を一元管理。
///
/// 表示タイミング: 検索ボタン押下時の N 回ごと（後述）。
/// AdMob ポリシー: 連続表示・必須操作の妨害は禁止。Aimachi は「集合場所
/// 検索 → 結果画面」のフロー中、結果画面遷移時に挿入する設計。
///
/// 表示間隔のチューニング:
///   - 3 回に 1 回: 収益は高いが UX 低下
///   - 5 回に 1 回: バランス推奨
///   - 8 回に 1 回: 控えめ
class InterstitialAdService {
  InterstitialAdService._();

  static const _searchCountKey = 'interstitial_search_count';
  static const _showEvery = 5; // 5 検索に 1 回表示

  static InterstitialAd? _ad;
  static bool _isLoading = false;

  /// アプリ起動時 / 表示後にプリロードする。
  static void preload() {
    if (_ad != null || _isLoading) return;
    _isLoading = true;
    InterstitialAd.load(
      adUnitId: AdMobConfig.interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _ad = ad;
          _isLoading = false;
          developer.log('Interstitial loaded', name: 'InterstitialAdService');
        },
        onAdFailedToLoad: (error) {
          _ad = null;
          _isLoading = false;
          developer.log(
            'Interstitial load failed: ${error.code} ${error.message}',
            name: 'InterstitialAdService',
          );
        },
      ),
    );
  }

  /// 検索が完了したタイミングで呼ぶ。
  /// N 回目（_showEvery の倍数）なら広告を表示し、その後プリロードしておく。
  /// 戻り値: true = 表示した、false = 表示しなかった
  static Future<bool> maybeShowAfterSearch() async {
    final prefs = await SharedPreferences.getInstance();
    final count = (prefs.getInt(_searchCountKey) ?? 0) + 1;
    await prefs.setInt(_searchCountKey, count);

    if (count % _showEvery != 0) {
      // まだ表示タイミングではない。次回に備えて load しておく。
      preload();
      return false;
    }

    final ad = _ad;
    if (ad == null) {
      // ロード未完。次回に備えて load。
      preload();
      return false;
    }
    _ad = null; // 一度きり使用

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        preload(); // 次回分プリロード
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        developer.log(
          'Interstitial show failed: ${error.code} ${error.message}',
          name: 'InterstitialAdService',
        );
        preload();
      },
    );
    await ad.show();
    return true;
  }
}
