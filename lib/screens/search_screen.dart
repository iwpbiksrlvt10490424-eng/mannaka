import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/participant.dart';
import '../providers/search_provider.dart';
import '../providers/group_provider.dart';
import '../data/station_data.dart';
import '../providers/favorites_provider.dart';
import '../services/location_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/location_session_service.dart';
import '../theme/app_theme.dart';
import '../widgets/station_search_sheet.dart';
import 'results_screen.dart';
import '../utils/share_utils.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showHowToIfNeeded());
  }

  Future<void> _showHowToIfNeeded() async {
    final prefs = await SharedPreferences.getInstance();
    final shown = prefs.getBool('howto_shown') ?? false;
    if (!shown && mounted) {
      await prefs.setBool('howto_shown', true);
      if (mounted) {
        showModalBottomSheet(
          context: context,
          backgroundColor: Colors.transparent,
          isScrollControlled: true,
          builder: (_) => const _HowToSheet(),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(searchProvider);
    final notifier = ref.read(searchProvider.notifier);
    final located = state.participants.where((p) => p.hasLocation).length;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0.5,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppColors.divider),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '集合場所を探す',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${state.participants.length}人',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              HapticFeedback.lightImpact();
              showDialog(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('最初からやり直す'),
                  content: const Text('入力した出発地がすべて消えます。'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('キャンセル'),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                        notifier.reset();
                      },
                      child: const Text(
                        'やり直す',
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
                ),
              );
            },
            child: const Text(
              'リセット',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          // 旧: 大きなピンクのステップバー（1 駅を入れよう / 2 好みを選ぼう / 3 探す）
          // → UX critique を受けて撤去。チュートリアル画面っぽさを下げる。
          // 駅未入力のときの誘導は「先にメンバーの駅を入れてね」（下方の小さい区切り）が担う。

          const SizedBox(height: 8),

          // ─── 参加者 ──────────────────────────────────────────
          Container(
            color: AppColors.surface,
            child: Column(
              children: [
                const SizedBox(height: 1, child: ColoredBox(color: Color(0xFFEEEEEE))),
                ...state.participants.asMap().entries.map((e) {
                  final p = e.value;
                  final isLast = e.key == state.participants.length - 1;
                  return _ParticipantRow(
                    key: ValueKey(p.id),
                    participant: p,
                    index: e.key,
                    showDivider: !isLast,
                    canRemove: state.participants.length > 1,
                    onStationTap: () => _pickStation(p.id, isFirst: e.key == 0),
                    onStationClear: () => notifier.clearStation(p.id),
                    onNameChanged: (n) =>
                        notifier.updateParticipantName(p.id, n),
                    onRemove: () => notifier.removeParticipant(p.id),
                    onGpsTap: (idx, name) =>
                        notifier.setStation(p.id, idx, name),
                    onMapTap: (lat, lng) =>
                        notifier.setLocationDirect(p.id, lat, lng),
                    hostName: state.participants.first.name,
                    onLocationReceived: (lat, lng) =>
                        notifier.setLocationDirect(p.id, lat, lng),
                  );
                }),
                if (state.participants.length < 6) ...[
                  const SizedBox(height: 1, child: ColoredBox(color: Color(0xFFEEEEEE))),
                  Semantics(
                    button: true,
                    label: '友達を追加',
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        notifier.addParticipant();
                      },
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                            horizontal: 20, vertical: 14),
                        child: Row(
                          children: [
                            Icon(Icons.add_circle_outline,
                                size: 20, color: AppColors.primary),
                            SizedBox(width: 10),
                            Text(
                              '友達を追加',
                              style: TextStyle(
                                fontSize: 15,
                                color: AppColors.primary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 1, child: ColoredBox(color: Color(0xFFEEEEEE))),
              ],
            ),
          ),

          // ─── グループ保存・読み込み ──────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      _showSaveGroupDialog();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.divider),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.group_add_rounded,
                              size: 18, color: AppColors.primary),
                          SizedBox(width: 6),
                          Text(
                            'このメンバーを保存',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      _showSavedGroupsSheet();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.divider),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.groups_rounded,
                              size: 18, color: AppColors.textSecondary),
                          SizedBox(width: 6),
                          Text(
                            '保存グループを使用',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ─── ステップ区切り（2人未満のときのみ表示） ────────────────────
          if (located < 2)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(child: SizedBox(height: 1, child: ColoredBox(color: Color(0xFFE0E0E0)))),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text('先にメンバーの駅を入れてね',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFBBBBBB))),
                  ),
                  Expanded(child: SizedBox(height: 1, child: ColoredBox(color: Color(0xFFE0E0E0)))),
                ],
              ),
            ),
          if (located < 2) const SizedBox(height: 8),

          // ─── 好みを選ぼう（駅が2人分入力されるまでロック）───────────────
          // 初期表示は「お店の条件」（ジャンル / 予算）だけ。
          // 日程・誰と・集合場所の選び方・こだわり・シーンは「詳細条件」として
          // 折りたたみ。UX critique: 「最初から完璧な条件を入れたいわけではない」。
          IgnorePointer(
            ignoring: located < 2,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 300),
              opacity: located >= 2 ? 1.0 : 0.35,
              child: Column(
                children: [
                  // ─── ご飯ジャンル（Primary 表示） ─────────────────────
                  const SizedBox(height: 8),
                  _FoodCategoryChips(
                    selected: state.restaurantCategories,
                    onSelect: (cat) => notifier.toggleRestaurantCategory(cat),
                  ),

                  // ─── 予算（Primary 表示） ────────────────────────────
                  const SizedBox(height: 8),
                  _BudgetChips(
                    selected: state.maxBudget,
                    onSelect: (budget) => notifier.setMaxBudget(
                        budget == state.maxBudget ? 0 : budget),
                  ),

                  // ─── 詳細条件（折りたたみ） ───────────────────────────
                  const SizedBox(height: 12),
                  Theme(
                    data: Theme.of(context).copyWith(
                      dividerColor: Colors.transparent,
                    ),
                    child: ExpansionTile(
                      tilePadding:
                          const EdgeInsets.symmetric(horizontal: 16),
                      childrenPadding: EdgeInsets.zero,
                      backgroundColor: AppColors.surface,
                      collapsedBackgroundColor: AppColors.surface,
                      iconColor: AppColors.textSecondary,
                      collapsedIconColor: AppColors.textSecondary,
                      title: Row(
                        children: [
                          Icon(Icons.tune_rounded,
                              size: 18, color: AppColors.textSecondary),
                          const SizedBox(width: 8),
                          const Text(
                            '詳細条件',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '日程・誰と・個室・シーンなど',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                      children: [
                        // ─── 日程・時間帯 ─────────────────────────────
                        Container(
                          color: AppColors.surface,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 8, 16, 4),
                                child: Text(
                                  '日程・時間帯',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey.shade500,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                              _DateTimeChip(
                                state: state,
                                onTap: () => _showTimeSlotSheet(),
                              ),
                            ],
                          ),
                        ),

                        // ─── 誰と行く？ ───────────────────────────────
                        const SizedBox(height: 8),
                        _GroupRelationChips(
                          selected: state.groupRelation,
                          onSelect: (relation) =>
                              notifier.setGroupRelation(relation),
                        ),

                        // ─── 集合場所の選び方 ─────────────────────────
                        const SizedBox(height: 8),
                        _MeetingPreferenceToggle(
                          preferMajor: state.preferMajorStations,
                          onChanged: notifier.setPreferMajorStations,
                        ),

                        // ─── こだわり ────────────────────────────────
                        const SizedBox(height: 8),
                        _RequestToggles(
                          privateRoom: state.showPrivateRoom,
                          freeDrink: state.showFreeDrink,
                          excludeChains: state.excludeChains,
                          onPrivateRoomChanged: notifier.setPrivateRoom,
                          onFreeDrinkChanged: notifier.setFreeDrink,
                          onExcludeChainsChanged: notifier.setExcludeChains,
                        ),

                        // ─── シーン ──────────────────────────────────
                        const SizedBox(height: 8),
                        _OccasionChips(
                          selected: state.occasion,
                          onSelect: (o) {
                            notifier.setOccasion(
                                state.occasion == o ? Occasion.none : o);
                          },
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 80),
        ],
      ),
      bottomNavigationBar: _SearchButton(state: state, notifier: notifier),
    );
  }

  void _showSaveGroupDialog() {
    final participants = ref.read(searchProvider).participants;
    if (participants.isEmpty) return;

    showDialog<void>(
      context: context,
      builder: (ctx) => _SaveGroupDialog(
        participants: participants.map((p) => p.name).toList(),
        onSave: (name, names) async {
          final stations = participants.map((p) => p.stationName).toList();
          final indices = participants.map((p) => p.stationIndex).toList();
          // v1.0.7+ で lat/lng も保存。kAllTokyoStations の駅を選んだ場合、
          // stationIndex は最寄り kStations の代理値が入るため、復元時は
          // 代理値ではなく実座標を優先する必要がある。
          final lats = participants.map((p) => p.lat).toList();
          final lngs = participants.map((p) => p.lng).toList();
          await ref.read(groupProvider.notifier).add(
            name, names,
            memberStations: stations,
            memberStationIndices: indices,
            memberStationLats: lats,
            memberStationLngs: lngs,
          );
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('「$name」を保存しました'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        },
      ),
    );
  }

  void _showSavedGroupsSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const _SavedGroupsSheet(),
    );
  }

  void _showTimeSlotSheet() {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _TimeSlotSheet(
        currentSlot: ref.read(searchProvider).timeSlot,
        currentDate: ref.read(searchProvider).selectedDate,
        currentMeetingTime: ref.read(searchProvider).selectedMeetingTime,
        onSlotSelected: (slot) {
          ref.read(searchProvider.notifier).setTimeSlot(slot);
        },
        onDateSelected: (date) {
          ref.read(searchProvider.notifier).setDate(date);
        },
        onMeetingTimeSelected: (time) {
          ref.read(searchProvider.notifier).setMeetingTime(time);
        },
      ),
    );
  }

  void _pickStation(String participantId, {bool isFirst = false}) async {
    HapticFeedback.lightImpact();
    // よく使う駅は自分（先頭参加者）にのみ表示
    final favorites = isFirst ? ref.read(favoritesProvider) : const <FavoriteStation>[];
    final currentStation = ref
        .read(searchProvider)
        .participants
        .firstWhere((p) => p.id == participantId)
        .stationIndex;

    final result = await showModalBottomSheet<SelectedStation>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => StationSearchSheet(
        currentIndex: currentStation,
        favorites: favorites,
      ),
    );

    if (result != null) {
      if (result.kIndex != null) {
        // kStations に含まれる駅
        ref
            .read(searchProvider.notifier)
            .setStation(participantId, result.kIndex!, result.name);
        ref.read(favoritesProvider.notifier).add(FavoriteStation(
              stationIndex: result.kIndex!,
              stationName: result.name,
              emoji: kStationEmojis[result.kIndex!],
            ));
      } else {
        // kStations に含まれない駅（小さな駅など）
        ref
            .read(searchProvider.notifier)
            .setStationWithCoords(participantId, result.name, result.lat, result.lng);
      }
    }
  }
}

// ─── 参加者行 ─────────────────────────────────────────────────────────────────

class _ParticipantRow extends StatefulWidget {
  const _ParticipantRow({
    super.key,
    required this.participant,
    required this.index,
    required this.showDivider,
    required this.canRemove,
    required this.onStationTap,
    required this.onStationClear,
    required this.onNameChanged,
    required this.onRemove,
    this.onGpsTap,
    this.onMapTap,
    this.hostName,
    this.onLocationReceived,
  });

  final Participant participant;
  final int index;
  final bool showDivider;
  final bool canRemove;
  final VoidCallback onStationTap;
  final VoidCallback onStationClear;
  final void Function(String) onNameChanged;
  final VoidCallback onRemove;
  final void Function(int stationIndex, String stationName)? onGpsTap;
  final void Function(double lat, double lng)? onMapTap;
  // Location sharing (index > 0)
  final String? hostName;
  final void Function(double lat, double lng)? onLocationReceived;

  @override
  State<_ParticipantRow> createState() => _ParticipantRowState();
}

class _ParticipantRowState extends State<_ParticipantRow> {
  late final TextEditingController _ctrl;
  bool _locating = false;
  bool _waitingForLocation = false;
  StreamSubscription<dynamic>? _sessionSub;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.participant.name);
  }

  @override
  void didUpdateWidget(covariant _ParticipantRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 親の Participant.name（マイページ変更・グループロード等）が変わったら
    // コントローラの表示テキストも同期する。カーソル位置を末尾に。
    if (widget.participant.name != _ctrl.text) {
      _ctrl.value = TextEditingValue(
        text: widget.participant.name,
        selection:
            TextSelection.collapsed(offset: widget.participant.name.length),
      );
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _sessionSub?.cancel();
    super.dispose();
  }

  Future<void> _shareLocation(Rect shareOrigin) async {
    HapticFeedback.lightImpact();
    final hostName = widget.hostName ?? '自分';
    final participantName = widget.participant.name;
    final slotIndex = widget.index;

    String sessionId;
    try {
      sessionId = await LocationSessionService.createSession(
        hostName: hostName,
        slotIndex: slotIndex,
        participantName: participantName,
        ownerUid: FirebaseAuth.instance.currentUser?.uid ?? '',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('共有リンクの作成に失敗しました。ネット接続を確認してもう一度お試しください'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    // LINEで送る時にいきなり「出発エリアを教えて」だと何のアプリか分からず
    // 警戒されるため、まんなか の説明とアプリ導線も添える。
    // 相手の名前は LINE のトーク画面で既に分かっているので入れない。
    final shareText = '【Aimachi】\n'
        '$hostNameさんがみんなに合うお店を探しています🍽\n'
        '出発エリアを教えてもらえると、ちょうど良い集合場所を提案できます。\n\n'
        '▼ タップしてエリアを送信\n'
        'mannaka://location?session=$sessionId\n\n'
        '※正確な現在地は共有されず、エリア情報のみ使用します\n'
        '※アプリ未インストールの場合: ${ShareUtils.appStoreUrl}';

    await Share.share(shareText, sharePositionOrigin: shareOrigin);

    if (!mounted) return;

    // Start watching for location
    setState(() => _waitingForLocation = true);
    _sessionSub?.cancel();
    _sessionSub =
        LocationSessionService.watchSession(sessionId).listen((snap) {
      if (!snap.exists) return;
      final data = snap.data();
      if (data == null) return;
      final submitted = data['submitted'] as bool? ?? false;
      if (submitted) {
        final lat = (data['lat'] as num?)?.toDouble();
        final lng = (data['lng'] as num?)?.toDouble();
        if (lat != null && lng != null && mounted) {
          widget.onLocationReceived?.call(lat, lng);
          _sessionSub?.cancel();
          _sessionSub = null;
          setState(() => _waitingForLocation = false);
        }
      }
    });
  }

  Future<void> _gpsLocate() async {
    HapticFeedback.lightImpact();
    setState(() => _locating = true);
    try {
      final pos = await LocationService.getCurrentPosition()
          .timeout(const Duration(seconds: 10));
      if (pos != null && mounted) {
        final idx = LocationService.nearestStationIndex(
            pos.latitude, pos.longitude);
        widget.onGpsTap?.call(idx, kStations[idx]);
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('現在地を設定すると最寄駅が自動入力できます。設定 > プライバシー > 位置情報 から有効化してください'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } on TimeoutException catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('少し時間がかかっています。もう一度タップしてみてください'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('現在地を設定すると最寄駅が自動入力できます。設定 > プライバシー > 位置情報 から有効化してください'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.participant;
    final hasStation = p.stationIndex != null;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: [
              // 駅エリア（左側・主役）: 入力すべき情報を視覚的に強調する。
              // 駅が必須・名前は任意、という優先度を「左にあって幅広く取る」レイアウトで示す。
              Expanded(
                child: Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      if (hasStation) ...[
                        // 駅選択済み: 他の選択項目と同じ primaryLight スタイルで統一
                        Flexible(
                          child: GestureDetector(
                            onTap: widget.onStationTap,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppColors.primaryLight,
                                borderRadius: BorderRadius.circular(8),
                                border:
                                    Border.all(color: AppColors.primaryBorder),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                      Icons.directions_subway_rounded,
                                      size: 12,
                                      color: AppColors.primary),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      p.stationName ?? '',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primary,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 1,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  GestureDetector(
                                    onTap: widget.onStationClear,
                                    child: const Icon(Icons.close_rounded,
                                        size: 14, color: AppColors.primary),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ] else ...[
                        // GPS ボタン（最初の参加者のみ）
                        if (widget.index == 0 && widget.onGpsTap != null)
                          Semantics(
                            label: '現在地を取得',
                            button: true,
                            child: GestureDetector(
                              onTap: _locating ? null : _gpsLocate,
                              child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 5),
                              decoration: BoxDecoration(
                                color: _locating
                                    ? AppColors.background
                                    : AppColors.primaryLight,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                    color: AppColors.primaryBorder),
                              ),
                              child: _locating
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.primary),
                                    )
                                  : const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.my_location_rounded,
                                            size: 13,
                                            color: AppColors.primary),
                                        SizedBox(width: 3),
                                        Text(
                                          '現在地',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                            ),
                          ),
                        // シェアボタン（2人目以降、アイコンのみ）
                        if (widget.index > 0)
                          Builder(
                            builder: (btnCtx) => GestureDetector(
                              onTap: _waitingForLocation
                                  ? null
                                  : () {
                                      final box = btnCtx.findRenderObject()
                                          as RenderBox?;
                                      final position =
                                          box != null && box.hasSize
                                              ? box.localToGlobal(
                                                      Offset.zero) &
                                                  box.size
                                              : const Rect.fromLTWH(
                                                  0, 400, 100, 40);
                                      _shareLocation(position);
                                    },
                              child: SizedBox(
                                width: 32,
                                height: 28,
                                child: Center(
                                  child: _waitingForLocation
                                      ? const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppColors.primary,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.ios_share,
                                          size: 16,
                                          color: AppColors.textSecondary,
                                        ),
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: GestureDetector(
                            onTap: widget.onStationTap,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.primary
                                        .withValues(alpha: 0.25),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.directions_subway_rounded,
                                      size: 20, color: Colors.white),
                                  SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      '最寄り駅を入力',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                        letterSpacing: -0.2,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 1,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
              ),
              // 名前入力（右側・任意）。視覚的に控えめにして「任意」だと
              // ぱっと見で分かるようにする。
              const SizedBox(width: 8),
              Container(
                width: 110,
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.divider, width: 1),
                ),
                child: Row(
                  children: [
                    Icon(Icons.person_outline_rounded,
                        size: 14, color: Colors.grey.shade500),
                    const SizedBox(width: 4),
                    Expanded(
                      child: TextField(
                        controller: _ctrl,
                        maxLength: 12,
                        textInputAction: TextInputAction.done,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: AppColors.textPrimary,
                        ),
                        decoration: const InputDecoration(
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          hintText: '名前(任意)',
                          hintStyle: TextStyle(
                              color: AppColors.textTertiary,
                              fontSize: 12,
                              fontWeight: FontWeight.w500),
                          counterText: '',
                        ),
                        onChanged: widget.onNameChanged,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.canRemove) ...[
                const SizedBox(width: 12),
                Semantics(
                  label: '参加者を削除',
                  button: true,
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      widget.onRemove();
                    },
                    child: const Icon(Icons.close,
                        size: 20, color: AppColors.textTertiary),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (widget.showDivider)
          const Padding(padding: EdgeInsets.only(left: 20), child: SizedBox(height: 1, child: ColoredBox(color: Color(0xFFEEEEEE)))),
      ],
    );
  }
}

// ─── 検索ボタン ───────────────────────────────────────────────────────────────

class _SearchButton extends ConsumerWidget {
  const _SearchButton({required this.state, required this.notifier});
  final SearchState state;
  final SearchNotifier notifier;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canSearch = state.canCalculate && !state.isCalculating;

    return Container(
      padding: EdgeInsets.fromLTRB(
          16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (state.hasUnsetStation && state.participants.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Icon(Icons.info_outline,
                      size: 16, color: AppColors.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '駅名を入力してください（全員分）',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: canSearch
                  ? () {
                      HapticFeedback.mediumImpact();
                      // 先に画面遷移してスケルトン表示 → 体感速度が向上
                      notifier.calculate();
                      Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const ResultsScreen()),
                      );
                    }
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    canSearch ? AppColors.primary : Colors.grey.shade200,
                foregroundColor:
                    canSearch ? Colors.white : AppColors.textTertiary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: state.isCalculating
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.people_alt_rounded, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          state.occasion != Occasion.none
                              ? '${state.occasion.label}のお店を見つける'
                              : '真ん中のお店を探す',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── 駅選択シート ─────────────────────────────────────────────────────────────

// ─── 保存済みグループ一覧シート ────────────────────────────────────────────────

class _SavedGroupsSheet extends ConsumerWidget {
  const _SavedGroupsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(groupProvider);

    return Container(
      height: MediaQuery.of(context).size.height * 0.55,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 8),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '保存済みグループ',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: groups.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.groups_rounded,
                              size: 48, color: AppColors.textTertiary),
                          SizedBox(height: 12),
                          Text(
                            'まだ保存したグループがありません',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'よく集まるメンバーを保存しておくと\n次回からすぐ使えます',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                    itemCount: groups.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final group = groups[i];
                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          ref
                              .read(searchProvider.notifier)
                              .setParticipantsFromHistory(
                                group.memberNames,
                                stations: group.memberStations,
                                stationIndices: group.memberStationIndices,
                                lats: group.memberStationLats,
                                lngs: group.memberStationLngs,
                              );
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content:
                                  Text('「${group.name}」を読み込みました'),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color:
                                    Colors.black.withValues(alpha: 0.06),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryLight,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Center(
                                  child: Icon(Icons.groups_rounded,
                                      size: 20,
                                      color: AppColors.primary),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      group.name,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: group.memberNames
                                          .map(
                                            (name) => Container(
                                              padding:
                                                  const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 10,
                                                      vertical: 4),
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(
                                                        22),
                                                border: Border.all(
                                                    color: AppColors
                                                        .divider),
                                              ),
                                              child: Text(
                                                name,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight:
                                                      FontWeight.w400,
                                                  color: AppColors
                                                      .textSecondary,
                                                ),
                                              ),
                                            ),
                                          )
                                          .toList(),
                                    ),
                                  ],
                                ),
                              ),
                              GestureDetector(
                                onTap: () {
                                  HapticFeedback.lightImpact();
                                  ref
                                      .read(groupProvider.notifier)
                                      .remove(group.id);
                                },
                                child: const Padding(
                                  padding: EdgeInsets.all(4),
                                  child: Icon(Icons.delete_outline_rounded,
                                      size: 20,
                                      color: AppColors.textTertiary),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}


// ─── 日時選択チップ ────────────────────────────────────────────────────────────

class _DateTimeChip extends StatelessWidget {
  const _DateTimeChip({required this.state, required this.onTap});
  final SearchState state;
  final VoidCallback onTap;

  // 日曜始まりで weekday(1=Mon..7=Sun) を 日本式の「日月火水木金土」に変換
  static const _jaWeekdays = ['月', '火', '水', '木', '金', '土', '日'];

  String get _dateLabel {
    final date = state.selectedDate;
    if (date == null) return '今日';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final d = DateTime(date.year, date.month, date.day);
    final w = _jaWeekdays[date.weekday - 1];
    if (d == today) return '今日($w)';
    if (d == tomorrow) return '明日($w)';
    return '${date.month}/${date.day}($w)';
  }

  String? get _timeLabel {
    final t = state.selectedMeetingTime;
    if (t == null) return null;
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  bool get _isDefault =>
      state.selectedDate == null && state.selectedMeetingTime == null;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        color: _isDefault ? AppColors.surface : AppColors.primaryLight,
        child: Column(
          children: [
            const SizedBox(height: 1, child: ColoredBox(color: Color(0xFFEEEEEE))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_today_rounded,
                    size: 18,
                    color: _isDefault ? AppColors.textSecondary : AppColors.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isDefault
                              ? _dateLabel
                              : _timeLabel == null
                                  ? _dateLabel
                                  : '$_dateLabel・$_timeLabel 予約',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: _isDefault
                                ? AppColors.textPrimary
                                : AppColors.primary,
                          ),
                        ),
                        if (_isDefault)
                          const Text(
                            '日程と予約時間を選択してください',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textTertiary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.expand_more_rounded,
                    size: 20,
                    color: _isDefault ? AppColors.textTertiary : AppColors.primary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 1, child: ColoredBox(color: Color(0xFFEEEEEE))),
          ],
        ),
      ),
    );
  }
}

// ─── シーン選択チップ（初期 4 個 + もっと見る） ───────────────────────────────

class _OccasionChips extends StatefulWidget {
  const _OccasionChips({required this.selected, required this.onSelect});
  final Occasion selected;
  final ValueChanged<Occasion> onSelect;

  // UX critique: 初期表示の選択肢を絞って判断コストを下げる。
  // 利用頻度の高そうな 4 個を先に出し、残りは「もっと見る」で展開。
  // 既に選択済みのオプションが折りたたまれている場合は自動展開する。
  static const _options = [
    (Occasion.dinner, 'ごはん会'),
    (Occasion.drinking, '飲み会'),
    (Occasion.girlsNight, '女子会'),
    (Occasion.lunch, 'ランチ'),
    (Occasion.date, 'デート'),
    (Occasion.birthday, '誕生日'),
    (Occasion.mixer, '合コン'),
    (Occasion.welcome, '歓迎会'),
  ];
  static const _initialCount = 4;

  @override
  State<_OccasionChips> createState() => _OccasionChipsState();
}

class _OccasionChipsState extends State<_OccasionChips> {
  bool _expanded = false;

  bool _isHiddenSelected() {
    // 折りたたみ時に隠れている選択肢が「選択中」の場合は強制展開
    final hidden =
        _OccasionChips._options.skip(_OccasionChips._initialCount).map((e) => e.$1);
    return hidden.contains(widget.selected);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 1, child: ColoredBox(color: Color(0xFFEEEEEE))),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'シーン',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade500,
                letterSpacing: 0.5,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Builder(builder: (_) {
              final showAll = _expanded || _isHiddenSelected();
              final visible = showAll
                  ? _OccasionChips._options
                  : _OccasionChips._options
                      .take(_OccasionChips._initialCount)
                      .toList();
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ...visible.map((opt) {
                    final (occasion, label) = opt;
                    final isSelected = widget.selected == occasion;
                    return GestureDetector(
                      onTap: () => widget.onSelect(occasion),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.chipSelectedBg
                              : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.chipSelectedBg
                                : AppColors.divider,
                            width: 1,
                          ),
                        ),
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: isSelected
                                ? AppColors.chipSelectedText
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    );
                  }),
                  if (!showAll)
                    GestureDetector(
                      onTap: () => setState(() => _expanded = true),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: AppColors.divider, width: 1),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'もっと見る',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(Icons.expand_more_rounded,
                                size: 16,
                                color: AppColors.textSecondary),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            }),
          ),
          const SizedBox(height: 1, child: ColoredBox(color: Color(0xFFEEEEEE))),
        ],
      ),
    );
  }
}

// ─── ご飯ジャンルチップ（初期 6 個 + もっと見る） ──────────────────────────────

class _FoodCategoryChips extends StatefulWidget {
  const _FoodCategoryChips({required this.selected, required this.onSelect});
  final Set<String> selected;
  final ValueChanged<String> onSelect;

  // UX critique: 初期表示の選択肢を絞って判断コストを下げる。
  // 利用頻度の高そうな 6 個を先に出し、残りは「もっと見る」で展開。
  static const _options = [
    ('居酒屋', '居酒屋'),
    ('カフェ', 'カフェ'),
    ('焼肉', '焼肉'),
    ('イタリアン', 'イタリアン'),
    ('和食', '和食'),
    ('韓国料理', '韓国料理'),
    ('フレンチ', 'フレンチ'),
    ('ラーメン', 'ラーメン'),
    ('中華', '中華'),
  ];
  static const _initialCount = 6;

  @override
  State<_FoodCategoryChips> createState() => _FoodCategoryChipsState();
}

class _FoodCategoryChipsState extends State<_FoodCategoryChips> {
  bool _expanded = false;

  bool _isHiddenSelected() {
    final hiddenKeys = _FoodCategoryChips._options
        .skip(_FoodCategoryChips._initialCount)
        .map((e) => e.$1);
    return widget.selected.any(hiddenKeys.contains);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 1, child: ColoredBox(color: Color(0xFFEEEEEE))),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'ジャンル',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade500,
                letterSpacing: 0.5,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Builder(builder: (_) {
              final showAll = _expanded || _isHiddenSelected();
              final visible = showAll
                  ? _FoodCategoryChips._options
                  : _FoodCategoryChips._options
                      .take(_FoodCategoryChips._initialCount)
                      .toList();
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ...visible.map((opt) {
                    final (key, label) = opt;
                    final isSelected = widget.selected.contains(key);
                    return GestureDetector(
                      onTap: () => widget.onSelect(key),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.chipSelectedBg
                              : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.chipSelectedBg
                                : AppColors.divider,
                            width: 1,
                          ),
                        ),
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: isSelected
                                ? AppColors.chipSelectedText
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    );
                  }),
                  if (!showAll)
                    GestureDetector(
                      onTap: () => setState(() => _expanded = true),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: AppColors.divider, width: 1),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'もっと見る',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(Icons.expand_more_rounded,
                                size: 16, color: AppColors.textSecondary),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            }),
          ),
          const SizedBox(height: 1, child: ColoredBox(color: Color(0xFFEEEEEE))),
        ],
      ),
    );
  }
}

// ─── 予算チップ ────────────────────────────────────────────────────────────────

class _BudgetChips extends StatelessWidget {
  const _BudgetChips({required this.selected, required this.onSelect});
  final int selected;
  final ValueChanged<int> onSelect;

  static const _options = [
    (1500, '〜¥1,500'),
    (3000, '〜¥3,000'),
    (5000, '〜¥5,000'),
    (10000, '〜¥10,000'),
    (-10000, '¥10,000以上'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 1, child: ColoredBox(color: Color(0xFFEEEEEE))),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              '予算（1人あたり）',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade500,
                letterSpacing: 0.5,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _options.map((opt) {
                final (budget, label) = opt;
                final isSelected = selected == budget;
                return GestureDetector(
                  onTap: () => onSelect(budget),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.chipSelectedBg
                          : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.chipSelectedBg
                            : AppColors.divider,
                        width: 1,
                      ),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: isSelected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: isSelected
                            ? AppColors.chipSelectedText
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 1, child: ColoredBox(color: Color(0xFFEEEEEE))),
        ],
      ),
    );
  }
}

// ─── 誰と行く？チップ ──────────────────────────────────────────────────────────

class _GroupRelationChips extends StatelessWidget {
  const _GroupRelationChips({required this.selected, required this.onSelect});
  final String? selected;
  final ValueChanged<String> onSelect;

  static const _options = [
    ('friends', '友人'),
    ('couple', 'カップル'),
    ('colleagues', '同僚'),
    ('family', '家族'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 1, child: ColoredBox(color: Color(0xFFEEEEEE))),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'メンバー',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade500,
                letterSpacing: 0.5,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _options.map((opt) {
                final (key, label) = opt;
                final isSelected = selected == key;
                return GestureDetector(
                  onTap: () => onSelect(key),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.chipSelectedBg
                          : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.chipSelectedBg
                            : AppColors.divider,
                        width: 1,
                      ),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: isSelected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: isSelected
                            ? AppColors.chipSelectedText
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 1, child: ColoredBox(color: Color(0xFFEEEEEE))),
        ],
      ),
    );
  }
}

// ─── 日時選択ボトムシート ──────────────────────────────────────────────────────

class _TimeSlotSheet extends StatefulWidget {
  const _TimeSlotSheet({
    required this.currentSlot,
    required this.currentDate,
    required this.currentMeetingTime,
    required this.onSlotSelected,
    required this.onDateSelected,
    required this.onMeetingTimeSelected,
  });
  final TimeSlot currentSlot;
  final DateTime? currentDate;
  final TimeOfDay? currentMeetingTime;
  final void Function(TimeSlot) onSlotSelected;
  final void Function(DateTime?) onDateSelected;
  final void Function(TimeOfDay?) onMeetingTimeSelected;

  @override
  State<_TimeSlotSheet> createState() => _TimeSlotSheetState();
}

class _TimeSlotSheetState extends State<_TimeSlotSheet> {
  late TimeSlot _slot;
  late DateTime? _date;
  TimeOfDay? _meetingTime;

  @override
  void initState() {
    super.initState();
    _slot = widget.currentSlot;
    _date = widget.currentDate;
    _meetingTime = widget.currentMeetingTime;
  }

  bool _isSameDay(DateTime? a, DateTime? b) {
    if (a == null || b == null) return false;
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dates = List.generate(30, (i) => today.add(Duration(days: i)));
    final size = MediaQuery.of(context).size;

    return Container(
      height: size.height * 0.55,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 8),
          Container(
            width: 40, height: 4,
            decoration: BoxDecoration(
              color: AppColors.divider,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          const Text('日程・予約時間を選択',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          // 日付選択
          SizedBox(
            height: 64,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: dates.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final d = dates[i];
                final isSelected = _isSameDay(_date, d) ||
                    (_date == null && i == 0);
                // 日本式カレンダーの曜日色：日=赤 / 土=青 / 平日=通常
                const jaWeekdays = ['月', '火', '水', '木', '金', '土', '日'];
                final weekday = jaWeekdays[d.weekday - 1];
                final topLabel = i == 0
                    ? '今日'
                    : i == 1
                        ? '明日'
                        : '${d.month}/${d.day}';
                final Color weekdayColor = isSelected
                    ? Colors.white.withValues(alpha: 0.85)
                    : d.weekday == DateTime.sunday
                        ? const Color(0xFFD14A44)
                        : d.weekday == DateTime.saturday
                            ? const Color(0xFF394B8A)
                            : AppColors.textSecondary;
                return GestureDetector(
                  onTap: () => setState(() => _date = i == 0 ? null : d),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 60,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.divider,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          topLabel,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? Colors.white
                                : AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          weekday,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: weekdayColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          // 予約時間選択：Cupertino スタイルのホイールピッカーで直感的に
          Expanded(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      const Text('予約時間',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondary)),
                      const Spacer(),
                      if (_meetingTime != null)
                        GestureDetector(
                          onTap: () => setState(() => _meetingTime = null),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: 6, vertical: 4),
                            child: Text('解除',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textTertiary)),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                // 予約時間が未指定なら picker を出さず、明示的な「指定する」CTA を出す。
                // CupertinoDatePicker は wheel 位置が内部で保持され、解除しても
                // 視覚的に「指定中のまま」に見える + 再スクロールで値が戻ってしまうため、
                // 未指定状態を別 UI で扱うのが安全（解除が確実に伝わる）。
                Expanded(
                  child: _meetingTime == null
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '予約時間は未指定',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () => setState(() =>
                                    _meetingTime =
                                        const TimeOfDay(hour: 19, minute: 0)),
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.primary,
                                ),
                                child: const Text(
                                  '予約時間を指定する',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      : CupertinoDatePicker(
                          // ValueKey で _meetingTime が変わるたび picker を再構築。
                          // null→TimeOfDay の遷移で wheel が確実に初期化される。
                          key: ValueKey(
                              'time_${_meetingTime?.hour}_${_meetingTime?.minute}'),
                          mode: CupertinoDatePickerMode.time,
                          initialDateTime: DateTime(
                            2024,
                            1,
                            1,
                            _meetingTime?.hour ?? 19,
                            _meetingTime?.minute ?? 0,
                          ),
                          minuteInterval: 15,
                          use24hFormat: true,
                          onDateTimeChanged: (dt) => setState(
                            () => _meetingTime = TimeOfDay(
                                hour: dt.hour, minute: dt.minute),
                          ),
                        ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
                16, 0, 16, MediaQuery.of(context).padding.bottom + 16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  widget.onSlotSelected(_slot);
                  widget.onDateSelected(_date);
                  widget.onMeetingTimeSelected(_meetingTime);
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('決定',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── 使い方ガイド（初回のみ表示） ──────────────────────────────────────────────

class _HowToSheet extends StatelessWidget {
  const _HowToSheet();

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(24, 20, 24, bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            '使い方はかんたん、3ステップ',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            '準備は駅の名前だけ。あとは Aimachi におまかせ。',
            style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          _HowToStep(
            number: '1',
            icon: Icons.train_rounded,
            title: '全員の最寄り駅を入力',
            body: '自分と友達の駅を入れるだけ。GPS自動取得も使えるよ。',
            color: AppColors.primary,
          ),
          const SizedBox(height: 16),
          _HowToStep(
            number: '2',
            icon: Icons.tune_rounded,
            title: '好みを選ぶ（任意）',
            body: '日程・ジャンル・女子会モードなど好みで絞り込める。',
            color: const Color(0xFF7C3AED),
          ),
          const SizedBox(height: 16),
          _HowToStep(
            number: '3',
            icon: Icons.restaurant_rounded,
            title: 'みんなにぴったりなお店を発見',
            body: '全員の移動バランスと予約可否を考えて、最高のお店を提案。LINEでそのまま共有できる。',
            color: const Color(0xFF059669),
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text(
                'さっそく使ってみる',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HowToStep extends StatelessWidget {
  const _HowToStep({
    required this.number,
    required this.icon,
    required this.title,
    required this.body,
    required this.color,
  });
  final String number;
  final IconData icon;
  final String title;
  final String body;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 20, color: color),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Step $number  $title',
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w700, color: color),
              ),
              const SizedBox(height: 3),
              Text(
                body,
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600, height: 1.5),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SaveGroupDialog extends StatefulWidget {
  final List<String> participants;
  final Future<void> Function(String name, List<String> names) onSave;

  const _SaveGroupDialog({required this.participants, required this.onSave});

  @override
  State<_SaveGroupDialog> createState() => _SaveGroupDialogState();
}

class _SaveGroupDialogState extends State<_SaveGroupDialog> {
  final _controller = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'グループを保存',
        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'メンバー: ${widget.participants.join(', ')}',
            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: '例: 金曜の飲み仲間 / 大学の友達',
              labelText: 'グループ名',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('キャンセル'),
        ),
        TextButton(
          onPressed: _saving
              ? null
              : () async {
                  final name = _controller.text.trim();
                  if (name.isEmpty) return;
                  final nav = Navigator.of(context);
                  final messenger = ScaffoldMessenger.of(context);
                  setState(() => _saving = true);
                  try {
                    await widget.onSave(name, widget.participants);
                    if (mounted) nav.pop();
                  } catch (_) {
                    if (mounted) {
                      setState(() => _saving = false);
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('保存に失敗しました。もう一度お試しください。'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  }
                },
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('保存'),
        ),
      ],
    );
  }
}

/// 集合場所の選び方（まんなか重視 / 主要駅重視）の切替トグル。
/// 縦並び・絵文字なし・各選択肢の下に短い説明を添える。
class _MeetingPreferenceToggle extends StatelessWidget {
  const _MeetingPreferenceToggle({
    required this.preferMajor,
    required this.onChanged,
  });
  final bool preferMajor;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 1, child: ColoredBox(color: Color(0xFFEEEEEE))),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              '集合場所の選び方',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade500,
                letterSpacing: 0.5,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              children: [
                _segment(
                  '移動時間を公平にする',
                  '全員の移動時間差が小さい駅を選びます',
                  !preferMajor,
                  () => onChanged(false),
                ),
                const SizedBox(height: 8),
                _segment(
                  '行きやすい駅を優先する',
                  '乗換しやすい大きな駅から選びます',
                  preferMajor,
                  () => onChanged(true),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _segment(
      String label, String description, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.chipSelectedBg : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.chipSelectedBg : AppColors.divider,
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: isSelected
                    ? AppColors.chipSelectedText
                    : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              description,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w400,
                color: isSelected
                    ? AppColors.chipSelectedText.withValues(alpha: 0.8)
                    : AppColors.textSecondary,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 個室・飲み放題 のトグル（要望指定）
class _RequestToggles extends StatelessWidget {
  const _RequestToggles({
    required this.privateRoom,
    required this.freeDrink,
    required this.excludeChains,
    required this.onPrivateRoomChanged,
    required this.onFreeDrinkChanged,
    required this.onExcludeChainsChanged,
  });
  final bool privateRoom;
  final bool freeDrink;
  final bool excludeChains;
  final ValueChanged<bool> onPrivateRoomChanged;
  final ValueChanged<bool> onFreeDrinkChanged;
  final ValueChanged<bool> onExcludeChainsChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 1, child: ColoredBox(color: Color(0xFFEEEEEE))),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'こだわり',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade500,
                letterSpacing: 0.5,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _toggleChip('個室あり', privateRoom,
                    () => onPrivateRoomChanged(!privateRoom)),
                _toggleChip('飲み放題あり', freeDrink,
                    () => onFreeDrinkChanged(!freeDrink)),
                _toggleChip('チェーン店を除く', excludeChains,
                    () => onExcludeChainsChanged(!excludeChains)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _toggleChip(String label, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.chipSelectedBg : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.chipSelectedBg : AppColors.divider,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            color: isSelected
                ? AppColors.chipSelectedText
                : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
