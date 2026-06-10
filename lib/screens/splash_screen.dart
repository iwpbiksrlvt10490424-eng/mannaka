import 'dart:developer' as developer;
import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../services/interstitial_ad_service.dart';
import '../providers/onboarding_provider.dart';
import '../providers/profile_provider.dart';
import '../theme/app_theme.dart';

/// アプリ初期化用のブートストラップ画面。
///
/// 仕様変更: Aimachi アイコン/テキスト/アニメーションは廃止し、視覚的には空白の
/// 単色画面として一瞬だけ表示する。中身（ATT 許可ダイアログ・MobileAds 初期化・
/// SharedPreferences 読み込み・/onboarding か /main への遷移）は維持する。
/// iOS の ATT は window が key かつ visible になった後でないとダイアログが
/// 出ない（v1.0.7 リジェクト原因）ので、postFrameCallback + 遅延でフローを保つ。
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    // SharedPreferences を先読みしてキャッシュに乗せる
    SharedPreferences.getInstance();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _initTrackingAndAds();
      if (!mounted) return;
      _navigate();
    });
  }

  /// iOS のみで ATT 許可ダイアログを出し、続けて MobileAds を初期化する。
  /// 失敗してもアプリは続行（Android / 古い iOS では ATT を呼ばない）。
  Future<void> _initTrackingAndAds() async {
    try {
      if (Platform.isIOS) {
        // 500ms 待って window を完全に visible にする（iOS 要件）
        await Future.delayed(const Duration(milliseconds: 500));
        if (!mounted) return;
        final status =
            await AppTrackingTransparency.trackingAuthorizationStatus;
        if (status == TrackingStatus.notDetermined) {
          await AppTrackingTransparency.requestTrackingAuthorization();
        }
      }
    } catch (e) {
      developer.log('ATT 許可取得エラー: ${e.runtimeType}',
          name: 'SplashScreen');
    }
    try {
      await MobileAds.instance.initialize();
      // 起動直後に Interstitial をプリロード。
      // 検索 5 回目で表示するときに既にロード済みの状態にしておく。
      InterstitialAdService.preload();
    } catch (e) {
      developer.log('MobileAds 初期化エラー: ${e.runtimeType}',
          name: 'SplashScreen');
    }
  }

  Future<void> _navigate() async {
    if (!mounted) return;
    // プロフィールデータをSharedPreferencesから読み込み
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final nickname = prefs.getString('user_nickname') ?? '';
    final homeStation = prefs.getInt('home_station');
    final ageGroup = prefs.getString('age_group');
    final profileImagePath = prefs.getString('profile_image_path');
    if (nickname.isNotEmpty) ref.read(nicknameProvider.notifier).state = nickname;
    if (homeStation != null) ref.read(homeStationProvider.notifier).state = homeStation;
    if (ageGroup != null) ref.read(ageGroupProvider.notifier).state = ageGroup;
    if (profileImagePath != null) ref.read(profileImagePathProvider.notifier).state = profileImagePath;

    if (!mounted) return;
    final completed = prefs.getBool('onboarding_completed') ?? false;
    if (completed) ref.read(onboardingCompletedProvider.notifier).state = true;
    if (completed) {
      Navigator.of(context).pushReplacementNamed('/main');
    } else {
      Navigator.of(context).pushReplacementNamed('/onboarding');
    }
  }

  @override
  Widget build(BuildContext context) {
    // 視覚要素は廃止。iOS LaunchScreen → 単色画面 → onboarding/main へ即遷移。
    return const Scaffold(
      backgroundColor: AppColors.background,
      body: SizedBox.shrink(),
    );
  }
}
