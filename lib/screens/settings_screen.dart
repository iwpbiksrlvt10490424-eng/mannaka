import 'dart:developer' as developer;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_theme.dart';
import '../providers/profile_provider.dart';
import '../providers/nav_provider.dart' show navIndexProvider, coachmarkReplayRequestProvider;
import '../providers/search_provider.dart';
import '../data/station_data.dart';
import '../services/geocoding_service.dart';
import '../services/location_service.dart';
import '../widgets/line_icon.dart';
import '../widgets/station_search_sheet.dart';
import 'saved_drafts_screen.dart';
import 'support_screen.dart';
import 'policy_screen.dart';
import '../utils/share_utils.dart';


class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final TextEditingController _nameCtrl;
  bool _isNavigating = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    // legacy 値（maxLength 導入前に保存された12超）を復元時に書記素12へクランプ。
    // 参加者名・nickname と同じ数え方（characters.take(12)）で揃える。
    final name = (prefs.getString('user_nickname') ?? '').characters.take(12).toString();
    final homeStation = prefs.getInt('home_station');
    final homeStationName = prefs.getString('home_station_name');
    final homeStationLat = prefs.getDouble('home_station_lat');
    final homeStationLng = prefs.getDouble('home_station_lng');
    final ageGroup = prefs.getString('age_group');
    final imagePath = prefs.getString('profile_image_path');
    if (mounted) {
      _nameCtrl.text = name;
      ref.read(nicknameProvider.notifier).state = name;
      ref.read(homeStationProvider.notifier).state = homeStation;
      if (homeStation != null) {
        double? lat = homeStationLat;
        double? lng = homeStationLng;
        String? stationName = homeStationName;
        if ((lat == null || lng == null) && homeStation < kStationLatLng.length) {
          final fallback = kStationLatLng[homeStation];
          lat ??= fallback.$1;
          lng ??= fallback.$2;
        }
        stationName ??= homeStation < kStations.length ? kStations[homeStation] : '最寄り駅';
        if (lat != null && lng != null) {
          ref.read(homeStationDataProvider.notifier).state = HomeStationData(
            name: stationName, lat: lat, lng: lng);
        }
      }
      ref.read(ageGroupProvider.notifier).state = ageGroup;
      ref.read(profileImagePathProvider.notifier).state = imagePath;
      setState(() {});
    }
  }

  Future<void> _saveName(String value) async {
    ref.read(nicknameProvider.notifier).state = value;
    // 探す画面の先頭参加者（自分）の表示名も同期
    ref.read(searchProvider.notifier).setHomeNickname(value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_nickname', value);
  }

  // 削除済: _pickProfileImage（プロフィール写真機能の撤去に伴い）

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final homeStationIdx = ref.watch(homeStationProvider);
    final homeStationData = ref.watch(homeStationDataProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: AppColors.surface,
            foregroundColor: AppColors.textPrimary,
            surfaceTintColor: Colors.transparent,
            scrolledUnderElevation: 0,
            // 原則4（明確）: タブ名「マイページ」と画面タイトルを一致させて
            // ユーザーが「今ここ」を即座に認識できるようにする。
            title: const Text(
              'マイページ',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            centerTitle: true,
          ),

          SliverToBoxAdapter(
            child: Column(
              children: [
                const SizedBox(height: 8),

                // ─── プロフィールカード（シンプル化）────────────────────
                // 削除済: プロフィール画像、カメラバッジ、年齢チップ。
                // 残る情報: ニックネーム、よく出発する駅。
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: AppColors.cardShadow,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 名前欄: 上に「あなたの名前」ラベルを常時表示（入力後も何の欄か分かる）
                        Text('あなたの名前',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textTertiary)),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Icon(Icons.edit_rounded,
                                size: 18, color: Colors.grey.shade500),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _nameCtrl,
                                onChanged: _saveName,
                                onTap: () => HapticFeedback.lightImpact(),
                                maxLength: 12,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                                decoration: const InputDecoration(
                                  hintText: '例: あいまち太郎',
                                  hintStyle: TextStyle(
                                    fontSize: 17,
                                    color: AppColors.textTertiary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  fillColor: Colors.transparent,
                                  filled: false,
                                  counterText: '',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        // 駅欄にも「あなたの出発駅」ラベルを常時表示（何の項目か明確に）
                        Text('あなたの出発駅',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textTertiary)),
                        const SizedBox(height: 2),
                        // 円アイコン＋駅名＋chevron のナビ行スタイル
                        InkWell(
                          onTap: () => _pickHomeStation(context, ref),
                          borderRadius: BorderRadius.circular(10),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: const BoxDecoration(
                                    color: AppColors.primaryLight,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: const Icon(Icons.train_rounded,
                                      size: 18, color: AppColors.primary),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    homeStationData != null
                                        ? '${homeStationData.name}駅'
                                        : homeStationIdx != null
                                            ? '${kStations[homeStationIdx]}駅'
                                            : 'タップして登録（毎回自動入力されます）',
                                    style: TextStyle(
                                      fontSize: 15,
                                      color: homeStationIdx != null
                                          ? AppColors.textPrimary
                                          : AppColors.primary,
                                      fontWeight: homeStationIdx != null
                                          ? FontWeight.w500
                                          : FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Icon(Icons.chevron_right_rounded,
                                    size: 20, color: Colors.grey.shade400),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // ─── 友だちに教える ────────────────────────────────────
                // 順序変更: 使い方 より「友だちに教える」を上位に配置。
                // マーケ主軸の LINE シェア導線へのアクセスを優先する。
                _SectionLabel('友だちに教える'),
                _SettingsGroup(
                  children: [
                    _NavItem(
                      icon: Icons.bookmark_rounded,
                      label: '保存した候補',
                      subtitle: 'あとで LINE に送る下書きをまとめて管理',
                      color: AppColors.primary,
                      onTap: () {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const SavedDraftsScreen(),
                        ));
                      },
                    ),
                    _NavItem(
                      leading: const LineIcon(size: 28, filled: true),
                      label: 'LINEで紹介する',
                      color: const Color(0xFF06C755),
                      subtitle: '友達にあいまち を教えよう',
                      onTap: () async {
                        // E1: 招待文は ShareUtils.buildInviteFriendsText で
                        // 1 箇所に集約。ホスト名（自分のニックネーム）も差し込み。
                        final nickname = ref.read(nicknameProvider);
                        final text = ShareUtils.buildInviteFriendsText(
                            hostName: nickname);
                        final size = MediaQuery.of(context).size;
                        final ok = await ShareUtils.launchLineWithText(text);
                        if (!ok) {
                          await Share.share(
                            text,
                            sharePositionOrigin: Rect.fromCenter(
                              center: Offset(
                                size.width / 2,
                                size.height / 2,
                              ),
                              width: 100,
                              height: 100,
                            ),
                          );
                        }
                      },
                    ),
                    _NavItem(
                      icon: Icons.share_rounded,
                      label: '友達に教える',
                      color: const Color(0xFF3B82F6),
                      subtitle: 'シェアして一緒に使おう',
                      onTap: () async {
                        final size = MediaQuery.of(context).size;
                        await Share.share(
                          'お店選び、もう迷わない\n\n'
                          'みんなの駅を入れるだけで、全員が行きやすいお店を自動で提案してくれるよ\n\n'
                          'あいまち（無料）\n${ShareUtils.appStoreUrl}',
                          sharePositionOrigin: Rect.fromCenter(
                            center: Offset(
                              size.width / 2,
                              size.height / 2,
                            ),
                            width: 100,
                            height: 100,
                          ),
                        );
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // ─── 使い方 ────────────────────────────────────────────
                _SectionLabel('使い方'),
                _SettingsGroup(
                  children: [
                    _NavItem(
                      icon: Icons.lightbulb_outline_rounded,
                      label: '使い方をもう一度見る',
                      subtitle: '探す画面のコーチマークを再表示',
                      color: const Color(0xFFF59E0B),
                      onTap: () {
                        HapticFeedback.lightImpact();
                        // 探す タブに切り替え + 再表示リクエスト increment。
                        // search_screen の listenManual がこれを受けて
                        // CoachmarkOverlay を起動する（IndexedStack で
                        // initState が再走しない構成に対応するため）。
                        ref.read(navIndexProvider.notifier).state = 0;
                        ref
                            .read(coachmarkReplayRequestProvider.notifier)
                            .state++;
                      },
                    ),
                    _NavItem(
                      icon: Icons.quiz_outlined,
                      label: '使い方・よくある質問',
                      subtitle: '操作手順とよくある質問をまとめて確認',
                      color: AppColors.primary,
                      onTap: () {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const SupportScreen(),
                        ));
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // ─── サポート ──────────────────────────────────────────
                _SectionLabel('サポート'),
                _SettingsGroup(
                  children: [
                    _NavItem(
                      icon: Icons.email_outlined,
                      label: 'お問い合わせ',
                      color: const Color(0xFF3B82F6),
                      onTap: () => launchUrl(
                        // subject: 「あいまち お問い合わせ」
                        Uri.parse(
                          'mailto:support@mannaka.app?subject=あいまち%20%E3%81%8A%E5%95%8F%E3%81%84%E5%90%88%E3%82%8F%E3%81%9B',
                        ),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                    _NavItem(
                      icon: Icons.feedback_outlined,
                      label: 'バグ・改善要望を送る',
                      color: const Color(0xFFEF4444),
                      onTap: () => launchUrl(
                        // subject: 「あいまち 不具合・改善要望」
                        Uri.parse(
                          'mailto:support@mannaka.app?subject=あいまち%20%E4%B8%8D%E5%85%B7%E5%90%88%E3%83%BB%E6%94%B9%E5%96%84%E8%A6%81%E6%9C%9B',
                        ),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                    _NavItem(
                      icon: Icons.star_rounded,
                      label: 'レビューを書いて応援する',
                      color: const Color(0xFFF59E0B),
                      onTap: () async {
                        // 優先: itms-apps スキームで App Store を直接開く
                        final nativeUrl =
                            Uri.parse(ShareUtils.appStoreReviewUrl);
                        if (await canLaunchUrl(nativeUrl)) {
                          await launchUrl(nativeUrl,
                              mode: LaunchMode.externalApplication);
                          return;
                        }
                        // フォールバック: https URL
                        final fallback = Uri.parse(
                            '${ShareUtils.appStoreUrl}?action=write-review');
                        if (await canLaunchUrl(fallback)) {
                          await launchUrl(fallback,
                              mode: LaunchMode.externalApplication);
                        }
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // ─── 情報 ──────────────────────────────────────────────
                _SectionLabel('情報'),
                _SettingsGroup(
                  children: [
                    _NavItem(
                      icon: Icons.shield_outlined,
                      label: 'プライバシーポリシー',
                      color: const Color(0xFF6B7280),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen()),
                      ),
                    ),
                    _NavItem(
                      icon: Icons.article_outlined,
                      label: '利用規約',
                      color: const Color(0xFF6B7280),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const TermsScreen()),
                      ),
                    ),
                    _InfoItem(label: 'バージョン', value: '1.0.12'),
                  ],
                ),

                const SizedBox(height: 48),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 削除済: _pickAgeGroup（年代機能の撤去に伴い）

  Future<void> _pickHomeStation(BuildContext context, WidgetRef ref) async {
    if (_isNavigating) return;
    _isNavigating = true;
    HapticFeedback.lightImpact();
    final currentHome = ref.read(homeStationProvider);
    final result = await showModalBottomSheet<SelectedStation>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => StationSearchSheet(
        currentIndex: currentHome,
      ),
    );
    if (mounted) _isNavigating = false;
    if (result != null) {
      // 検索用インデックス: kIndex が null の場合は最寄 kStation を使用
      final idx = result.kIndex ?? LocationService.nearestStationIndex(result.lat, result.lng);
      // ピン座標:
      //   kStations 内の駅 (kIndex 有効) → kStationLatLng（精度高）
      // GeocodingAPIで正確な座標を取得してからホームに遷移
      developer.log(
        '[HomeStation] 選択: ${result.name}, kIndex: ${result.kIndex}',
        name: 'SettingsScreen',
      );
      double finalLat = result.lat;
      double finalLng = result.lng;
      final coords = await GeocodingService.getStationLatLng(result.name);
      if (coords != null) {
        final (gLat, gLng) = coords;
        developer.log(
          '[HomeStation] Geocoding成功: ${result.name} → ($gLat, $gLng)',
          name: 'SettingsScreen',
        );
        finalLat = gLat;
        finalLng = gLng;
      } else {
        developer.log(
          '[HomeStation] Geocoding失敗、暫定座標使用',
          name: 'SettingsScreen',
        );
      }
      if (!mounted) return;
      ref.read(homeStationDataProvider.notifier).state = HomeStationData(
        name: result.name, lat: finalLat, lng: finalLng);
      ref.read(homeStationProvider.notifier).state = idx;
      // 探す画面の自分の駅にも設定
      ref.read(searchProvider.notifier).setHomeStationWithCoords(
        result.name, finalLat, finalLng);
      ref.read(navIndexProvider.notifier).state = 0;
      // prefs に座標を保存
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('home_station', idx);
      await prefs.setString('home_station_name', result.name);
      await prefs.setDouble('home_station_lat', finalLat);
      await prefs.setDouble('home_station_lng', finalLng);
    }
  }

}

// 削除済: _DefaultConditionTile, _MiniChip
// （よく使う条件・年代表示が撤去されたため）

// ─── セクションラベル ─────────────────────────────────────────────────────────
// 原則3（階層）: セクションの区切りが一目でわかるよう、文字色を
// textPrimary、weight を w800 にして本文と明確に分離する。
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: AppColors.textPrimary,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

// ─── グループコンテナ ─────────────────────────────────────────────────────────
class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: AppColors.cardShadow,
        ),
        child: Column(
          children: children.asMap().entries.map((e) {
            if (e.key < children.length - 1) {
              return Column(children: [
                e.value,
                const Padding(
                  padding: EdgeInsets.only(left: 52),
                  child: SizedBox(
                      height: 1, child: ColoredBox(color: Color(0xFFEEEEEE))),
                ),
              ]);
            }
            return e.value;
          }).toList(),
        ),
      ),
    );
  }
}

// ─── ナビゲーション行 ─────────────────────────────────────────────────────────
class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.onTap,
    this.icon,
    this.leading,
    this.color = AppColors.primary,
    this.subtitle,
  });
  final IconData? icon;
  /// icon の代わりに任意のウィジェット（LINE アイコン等）を表示
  final Widget? leading;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            if (leading != null) ...[
              SizedBox(width: 36, height: 36, child: Center(child: leading!)),
              const SizedBox(width: 14),
            ] else if (icon != null) ...[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: color),
              ),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          fontSize: 15, color: AppColors.textPrimary)),
                  if (subtitle != null)
                    Text(subtitle!,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded,
                color: Colors.grey.shade400, size: 20),
          ],
        ),
      ),
    );
  }
}

// ─── 情報行 ───────────────────────────────────────────────────────────────────
class _InfoItem extends StatelessWidget {
  const _InfoItem({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: const TextStyle(
                    fontSize: 15, color: AppColors.textPrimary)),
          ),
          Text(value,
              style: const TextStyle(
                  fontSize: 14, color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}
