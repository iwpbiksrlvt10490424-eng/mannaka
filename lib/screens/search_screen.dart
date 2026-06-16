import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/participant.dart';
import '../providers/search_provider.dart';
import '../providers/group_provider.dart';
import '../providers/nav_provider.dart';
import '../data/station_data.dart';
import '../providers/favorites_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/station_search_sheet.dart';
import '../widgets/coachmark_overlay.dart';
import '../widgets/review_prompt_dialog.dart';
import '../services/interstitial_ad_service.dart';
import '../services/notification_service.dart';
import 'results_screen.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  /// チュートリアル用のターゲットキー（初回コーチマークで強調する場所）。
  /// カード本体（Container）に付けて、外側 Padding の余白までハイライトしないようにする。
  final _selfCardKey = GlobalKey();
  final _addFriendKey = GlobalKey();
  final _detailsKey = GlobalKey();
  final _ctaKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _showCoachmarkIfNeeded());
    // マイページ「使い方をもう一度見る」からのトリガを購読。
    // CLAUDE.md: ref.listen は build に書かず initState で listenManual する。
    ref.listenManual<int>(coachmarkReplayRequestProvider, (prev, next) {
      if (prev == null || next <= prev) return;
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _showCoachmark());
    });
  }

  /// 強制表示版（SharedPreferences をチェックせず常に表示）。
  Future<void> _showCoachmark() async {
    if (!mounted) return;
    await CoachmarkOverlay.show(
      context,
      steps: [
        CoachmarkStep(
          targetKey: _selfCardKey,
          title: '① 出発駅を入れる',
          description:
              'カードをタップして出発駅を選ぶだけ。これが集合場所を計算するスタート地点になります。',
          padding: 4,
        ),
        CoachmarkStep(
          targetKey: _addFriendKey,
          title: '② 友達を追加',
          description:
              '一緒に集まる友達もここから追加。最大9人まで。名前と駅を入れるだけでOK。',
          padding: 4,
        ),
        CoachmarkStep(
          targetKey: _detailsKey,
          title: '③ 詳細条件で絞り込み（任意）',
          description:
              '日程・予算・シーン・個室ありなど、こだわりがあればここを開いて選べます。スキップしても結果は出ます。',
          padding: 4,
        ),
        CoachmarkStep(
          targetKey: _ctaKey,
          title: '④ 真ん中のお店を探す',
          description:
              '全員の駅と条件が決まったらここをタップ。全員が公平に集まれる駅周辺のお店が一覧で出ます。',
          padding: 4,
        ),
        const CoachmarkStep(
          targetKey: null,
          title: '⑤ 結果をLINEで共有',
          description:
              '気になるお店を最大5件選んで「LINEで送る」をタップ。集合場所と候補が整形済みで友達に届きます。',
        ),
      ],
    );
  }

  Future<void> _showCoachmarkIfNeeded() async {
    final prefs = await SharedPreferences.getInstance();
    final shown = prefs.getBool('coachmark_shown_v1') ?? false;
    if (shown || !mounted) return;
    await prefs.setBool('coachmark_shown_v1', true);
    await _showCoachmark();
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
          // やり直しは原則10: 全消し = 確認ありの不可逆操作。
          // アイコンで控えめに（テキスト「リセット」が常時目立つと誤操作を誘発）。
          IconButton(
            tooltip: '最初からやり直す',
            icon: const Icon(Icons.refresh_rounded,
                size: 22, color: AppColors.textSecondary),
            onPressed: () {
              HapticFeedback.lightImpact();
              showDialog(
                context: context,
                builder: (_) => AlertDialog(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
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

          // ─── 参加者（モックアップ準拠の白カード列） ─────────────
          // 各参加者を独立した白カードにし、背景に並べる。
          // 「+ 友達を追加」は最下部に控えめなテキストリンクで配置。
          Column(
            children: [
              ...state.participants.asMap().entries.map((e) {
                final p = e.value;
                final row = _ParticipantRow(
                  key: ValueKey(p.id),
                  participant: p,
                  index: e.key,
                  showDivider: false,
                  canRemove: state.participants.length > 1,
                  onStationTap: () => _pickStation(p.id, isFirst: e.key == 0),
                  onStationClear: () => notifier.clearStation(p.id),
                  onNameChanged: (n) =>
                      notifier.updateParticipantName(p.id, n),
                  onRemove: () => notifier.removeParticipant(p.id),
                  // チュートリアル: 1番目（自分）のカード本体に GlobalKey を付与。
                  cardKey: e.key == 0 ? _selfCardKey : null,
                );
                return row;
              }),
              // 上限9人（自分 + 友達A〜H）
              // モックアップ準拠: ピンクで縁取った dashed-like 横長ボタン。
              // ジャーニーの主動線（駅入力→友達追加→検索）の真ん中なので
              // テキストリンクでは弱すぎる。Outline ボタンで存在感を出しつつ
              // 主CTAの「真ん中のお店を探す」とは塗り/枠で差別化。
              if (state.participants.length < 9)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                  child: Semantics(
                    button: true,
                    label: '友達を追加',
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        notifier.addParticipant();
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        key: _addFriendKey,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.55),
                            width: 1.2,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 22,
                              height: 22,
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: const Icon(Icons.add_rounded,
                                  size: 16, color: Colors.white),
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              '友達を追加',
                              style: TextStyle(
                                fontSize: 14,
                                color: AppColors.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),

          // ─── グループ保存・読み込み（控えめなテキストリンク） ────────────
          // 原則1（ジャーニー）・原則2（即店）: 初回ユーザーの主動線は「駅入力→検索」。
          // 保存系はサブ機能なので、太枠ボタンで主動線と等価に見せず、
          // 小さなテキストリンクで脇に置く。
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _SubtleLink(
                  icon: Icons.group_add_rounded,
                  label: 'このメンバーを保存',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    _showSaveGroupDialog();
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text('・',
                      style: TextStyle(
                          fontSize: 12, color: Colors.grey.shade400)),
                ),
                _SubtleLink(
                  icon: Icons.groups_rounded,
                  label: '保存グループから読み込み',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    _showSavedGroupsSheet();
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // ─── 駅未入力ガイド（原則3 アフォーダンス・原則4 断言） ────────────
          // 「ここを次にタップする」と明示。グレーDividerだと存在感が弱く、
          // 駅入力欄の重要性が伝わらなかった。
          if (located < 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.primaryBorder),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.arrow_upward_rounded,
                        size: 18, color: AppColors.primary),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        '上の「駅名を入力」をタップして駅を選ぼう',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (located < 1) const SizedBox(height: 8),

          // ─── 好みを選ぼう（駅が 1 人以上入力されるまでロック）─────────
          // 初期表示は「お店の条件」（ジャンル / 予算）だけ。
          // 日程・誰と・集合場所の選び方・こだわり・シーンは「詳細条件」として
          // 折りたたみ。UX critique: 「最初から完璧な条件を入れたいわけではない」。
          IgnorePointer(
            ignoring: located < 1,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 300),
              opacity: located >= 1 ? 1.0 : 0.35,
              child: Column(
                children: [
                  // ─── 集合場所の選び方（必須・最上段に固定表示） ─────
                  // 必須項目なので折りたたみ内に隠さず、ジャンル/予算より
                  // 先に出して選択を促す。
                  const SizedBox(height: 8),
                  _MeetingPreferenceToggle(
                    preferMajor: state.preferMajorStations,
                    onChanged: notifier.setPreferMajorStations,
                  ),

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
                  // v1.0.9+7: GlobalKey は ExpansionTile に直接付けると
                  // 折りたたみアニメーションの再ビルドで RenderObject が
                  // 入れ替わり、計測位置がズレるバグがあった。
                  // 外側を KeyedSubtree で固定して、ハイライトが「詳細条件」
                  // 行に正しく当たるようにする。
                  // 強調枠を「詳細条件」見出し行だけに限定するため key は title へ移設。
                  // 外側は構造維持のための単純ラッパー。
                  Builder(builder: (context) => Theme(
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
                      title: KeyedSubtree(
                        key: _detailsKey,
                        child: Row(
                          children: const [
                            Icon(Icons.tune_rounded,
                                size: 18, color: AppColors.textSecondary),
                            SizedBox(width: 8),
                            Text(
                              '詳細条件',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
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
                                child: const Text(
                                  '日程・時間帯',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                    letterSpacing: 0.3,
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

                        // ─── 誰と行く ───────────────────────────────
                        const SizedBox(height: 8),
                        _GroupRelationChips(
                          selected: state.groupRelation,
                          onSelect: (relation) =>
                              notifier.setGroupRelation(relation),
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
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 80),
        ],
      ),
      bottomNavigationBar:
          _SearchButton(state: state, notifier: notifier, ctaKey: _ctaKey),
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
      if (!mounted) return; // await後のref使用ガード（CLAUDE.mdルール）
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
    this.cardKey,
  });

  final Participant participant;
  final int index;
  final bool showDivider;
  final bool canRemove;
  final VoidCallback onStationTap;
  final VoidCallback onStationClear;
  final void Function(String) onNameChanged;
  final VoidCallback onRemove;
  /// チュートリアル用。カード本体 Container に付ける GlobalKey。
  final Key? cardKey;

  @override
  State<_ParticipantRow> createState() => _ParticipantRowState();
}

class _ParticipantRowState extends State<_ParticipantRow> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.participant.name);
  }

  @override
  void didUpdateWidget(covariant _ParticipantRow oldWidget) {
    super.didUpdateWidget(oldWidget);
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
    super.dispose();
  }

  /// 名前編集モーダル（アバタータップで開く）。
  /// インライン編集よりタップ精度が高く、誤操作を減らせる。
  /// CLAUDE.md: ダイアログの TextEditingController は StatefulWidget で持つ
  /// （`.then(dispose)` だとクローズアニメ中に呼ばれてクラッシュするため）。
  Future<void> _openNameEditSheet() async {
    HapticFeedback.selectionClick();
    final result = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _NameEditSheet(initial: _ctrl.text),
    );
    if (result != null && result.isNotEmpty && mounted) {
      _ctrl.text = result;
      widget.onNameChanged(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.participant;
    final hasStation = p.stationIndex != null;
    final name = p.name.isEmpty
        ? (widget.index == 0 ? '自分' : '友達${widget.index}')
        : p.name;

    // フォーム型2段カード（モックアップ準拠）:
    // - 白カード + 控えめな影 + 角丸 16
    // - 上段: ピンク数字バッジ | 「メンバー」label / 名前 | ✏️
    // - 区切り: 細い薄グレー線
    // - 下段: ピンク pin アイコン | 「出発駅」label / 駅名 | × or LINE
    // - パッと見て「何を入れる入力欄か」がラベルで判る
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Container(
        key: widget.cardKey,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.primaryLight.withValues(alpha: 0.6),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ─── 上段: メンバー行 ──────────────────────────
            InkWell(
              onTap: _openNameEditSheet,
              borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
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
                      child: Text(
                        '${widget.index + 1}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'メンバー',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textTertiary,
                              letterSpacing: 0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            name,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                              letterSpacing: -0.3,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.edit_rounded,
                        size: 18, color: AppColors.primary.withValues(alpha: 0.75)),
                    if (widget.canRemove)
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            widget.onRemove();
                          },
                          borderRadius: BorderRadius.circular(20),
                          child: const Padding(
                            padding: EdgeInsets.all(6),
                            child: Icon(Icons.close_rounded,
                                size: 18, color: AppColors.textTertiary),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            // 区切り
            Container(
              height: 1,
              margin: const EdgeInsets.symmetric(horizontal: 14),
              color: const Color(0xFFF0F0F2),
            ),
            // ─── 下段: 出発駅行 ──────────────────────────
            InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                widget.onStationTap();
              },
              borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                child: Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.22),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: const Icon(Icons.place_rounded,
                          size: 14, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '出発駅',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textTertiary,
                              letterSpacing: 0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            hasStation
                                ? (p.stationName ?? '')
                                : '駅名を入力',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: hasStation
                                  ? AppColors.textPrimary
                                  : AppColors.textTertiary,
                              letterSpacing: -0.3,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    _buildStationAction(hasStation),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 駅タイルの右側アクション。
  /// 駅選択済 → クリア / 未選択 → なし（GPS 機能廃止）
  Widget _buildStationAction(bool hasStation) {
    if (hasStation) {
      return IconButton(
        icon: const Icon(Icons.cancel_rounded,
            size: 20, color: AppColors.textTertiary),
        onPressed: () {
          HapticFeedback.selectionClick();
          widget.onStationClear();
        },
        tooltip: '駅をクリア',
        visualDensity: VisualDensity.compact,
      );
    }
    return const SizedBox.shrink();
  }
}

// 削除済: _ParticipantTwoRow（リッチカード化で不要になった）

// ─── サブ機能用の控えめなテキストリンク ─────────────────────────────────────
// 原則1（ジャーニー）: 主動線でないアクションは大きいボタンで主動線と並べず、
// テキストリンクで脇に置くことで認知負荷を下げる。
class _SubtleLink extends StatelessWidget {
  const _SubtleLink({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: AppColors.textSecondary),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                  decoration: TextDecoration.underline,
                  decorationColor: AppColors.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── 検索ボタン ───────────────────────────────────────────────────────────────

class _SearchButton extends ConsumerWidget {
  const _SearchButton({
    required this.state,
    required this.notifier,
    this.ctaKey,
  });
  final SearchState state;
  final SearchNotifier notifier;
  /// チュートリアル強調用。CTA Container に付ける。
  final Key? ctaKey;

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
                      state.participants.length == 1
                          ? '駅名を入力してください'
                          : '駅名を入力してください（全員分）',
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
          Semantics(
            button: true,
            enabled: canSearch,
            label: state.occasion != Occasion.none
                ? '${state.occasion.label}のお店を見つける'
                : '真ん中のお店を探す',
            // モックアップ精度: CTA に primary 色の影を付けて
            // 「押せるボタン」をより強調する（背景白から浮き上がる）。
            child: Container(
              key: ctaKey,
              decoration: canSearch
                  ? BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.30),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    )
                  : null,
              child: SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
              onPressed: canSearch
                  ? () async {
                      HapticFeedback.mediumImpact();
                      // 先に画面遷移してスケルトン表示 → 体感速度が向上
                      notifier.calculate();
                      // 検索カウント更新を裏で走らせる。
                      final shouldPromptReview =
                          NotificationService.markSearchAndShouldPromptReview();
                      // v1.0.9+7: マネタイズ強化。
                      // 5 検索ごとに Interstitial（フル画面広告）を表示。
                      // load 済みなら即時表示、未ロードならスキップ + 次回用ロード。
                      // 結果画面に遷移する直前に出すのでフロー上自然。
                      unawaited(
                          InterstitialAdService.maybeShowAfterSearch());
                      final pushed = Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const ResultsScreen()),
                      );
                      await pushed;
                      final prompt = await shouldPromptReview;
                      if (prompt && context.mounted) {
                        await showReviewPromptDialog(context);
                      }
                    }
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    canSearch ? AppColors.primary : Colors.grey.shade200,
                foregroundColor:
                    canSearch ? Colors.white : AppColors.textTertiary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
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

  @override
  State<_OccasionChips> createState() => _OccasionChipsState();
}

class _OccasionChipsState extends State<_OccasionChips> {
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
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: 0.3,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Builder(builder: (_) {
              // 仕様変更: シーンは最初から全表示（折りたたみ廃止）
              final visible = _OccasionChips._options;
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
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: 0.3,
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
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: 0.3,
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

// ─── 誰と行くチップ ──────────────────────────────────────────────────────────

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
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: 0.3,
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

// ─── 名前編集ボトムシート ──────────────────────────────────────────────────
// StatefulWidget で TextEditingController を所有し、dispose で破棄する
// （クローズアニメ中に外部から dispose されるとクラッシュするため）。

class _NameEditSheet extends StatefulWidget {
  const _NameEditSheet({required this.initial});
  final String initial;

  @override
  State<_NameEditSheet> createState() => _NameEditSheetState();
}

class _NameEditSheetState extends State<_NameEditSheet> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _save() {
    Navigator.pop(context, _ctrl.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 16, 24, 24 + viewInsets),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            '名前を入力',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            autofocus: true,
            maxLength: 12,
            textInputAction: TextInputAction.done,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
            decoration: InputDecoration(
              hintText: '例: 自分 / 友達A / さくら',
              hintStyle: TextStyle(
                color: Colors.grey.shade400,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
              filled: true,
              fillColor: AppColors.background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide:
                    const BorderSide(color: AppColors.primary, width: 2),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              counterText: '',
            ),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('保存',
                  style:
                      TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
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
          // セクションラベル + 必須 pill
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                const Text(
                  '集合場所の選び方',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEEDED),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    '必須',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFE53935),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              children: [
                _PreferenceCard(
                  title: '移動時間を公平にする',
                  description: '全員の移動時間差が小さい駅を選びます',
                  isSelected: !preferMajor,
                  onTap: () => onChanged(false),
                ),
                const SizedBox(height: 10),
                _PreferenceCard(
                  title: '行きやすい駅を優先する',
                  description: '乗換しやすい大きな駅から選びます',
                  isSelected: preferMajor,
                  onTap: () => onChanged(true),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 集合場所の選び方カード（ラジオ + アイコン円 + タイトル + 説明 + chevron）
/// 選択時: ピンク枠 + 薄ピンク背景 + ピンク塗りラジオ
/// 非選択: グレー枠 + 白背景 + 空ラジオ
class _PreferenceCard extends StatelessWidget {
  const _PreferenceCard({
    required this.title,
    required this.description,
    required this.isSelected,
    required this.onTap,
  });
  final String title;
  final String description;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: '$title。$description',
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primaryLight : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected
                  ? AppColors.primary
                  : const Color(0xFFE5E7EB),
              width: isSelected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              // ラジオ円（左）
              _RadioDot(isSelected: isSelected),
              const SizedBox(width: 14),
              // 削除済: 中央のアイコン円（balance_rounded / train_rounded）
              // タイトル + 説明
              // 原則: テキスト色は選択状態で変えない。
              // 選択シグナルはラジオドット + アイコン円 + 枠色だけで表現する。
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: AppColors.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ラジオドット（中央に小さい塗りつぶし円）
class _RadioDot extends StatelessWidget {
  const _RadioDot({required this.isSelected});
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: isSelected ? AppColors.primary : const Color(0xFFCED1D6),
          width: 2,
        ),
      ),
      alignment: Alignment.center,
      child: isSelected
          ? Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
            )
          : null,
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
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: 0.3,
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
