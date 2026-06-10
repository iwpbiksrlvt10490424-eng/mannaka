import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/secrets.dart';
import '../models/reserved_restaurant.dart';
import '../models/visited_restaurant.dart';
import '../providers/reserved_restaurants_provider.dart';
import '../providers/visited_restaurants_provider.dart';
import '../theme/app_theme.dart';
import '../utils/photo_ref.dart';
import '../utils/reservation_url.dart';
import '../widgets/manual_restaurant_add_sheet.dart';

class ReservedScreen extends ConsumerStatefulWidget {
  const ReservedScreen({super.key});

  @override
  ConsumerState<ReservedScreen> createState() => _ReservedScreenState();
}

class _ReservedScreenState extends ConsumerState<ReservedScreen> {
  @override
  Widget build(BuildContext context) {
    final reserved = ref.watch(reservedRestaurantsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('予定',
            style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
      ),
      body: reserved.isEmpty ? _empty() : _list(reserved),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showManualRestaurantAddSheet(context,
            initialTarget: AddTarget.reserved),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('お店を追加',
            style: TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }

  Widget _empty() {
    // 履歴リンクカードは撤去し、画面中央にセンタリング。
    // FAB「お店を追加」(Scaffold 側、右下) が主動線。
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _ReservedEmptyIllustration(),
            const SizedBox(height: 20),
            const Text(
              '予定のお店はまだありません',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '予約したお店や保存した候補を\nここで確認できます。',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade600,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _list(List<ReservedRestaurant> reserved) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: reserved.length,
      itemBuilder: (ctx, i) {
        final entry = reserved[i];
        return Dismissible(
          key: ValueKey(entry.id),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            decoration: BoxDecoration(
              color: Colors.red.shade100,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Icons.delete_rounded, color: Colors.red),
          ),
          onDismissed: (_) {
            HapticFeedback.lightImpact();
            ref.read(reservedRestaurantsProvider.notifier).remove(entry.id);
          },
          child: _ReservedCard(entry: entry),
        );
      },
    );
  }

}

class _ReservedCard extends ConsumerWidget {
  const _ReservedCard({required this.entry});
  final ReservedRestaurant entry;

  void _markAsVisited(BuildContext context, WidgetRef ref) {
    HapticFeedback.mediumImpact();
    final visited = VisitedRestaurant(
      id: 'visited_${entry.id}',
      restaurantName: entry.restaurantName,
      category: entry.category,
      visitedAt: DateTime.now(),
      groupNames: entry.groupNames,
      address: entry.address,
      nearestStation: entry.nearestStation,
      hotpepperUrl: entry.hotpepperUrl,
      imageUrl: entry.imageUrl,
      photoRefs: entry.photoRefs,
      lat: entry.lat,
      lng: entry.lng,
    );
    ref.read(visitedRestaurantsProvider.notifier).add(visited);
    ref.read(reservedRestaurantsProvider.notifier).remove(entry.id);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('行ったお店に追加しました！'),
      backgroundColor: Color(0xFFFF6B81),
      behavior: SnackBarBehavior.floating,
    ));
  }

  /// 日程ピッカー：日記化のメイン機能。
  /// 未来 1 年分から選択。クリアも可能。
  Future<void> _pickPlannedDate(BuildContext context, WidgetRef ref) async {
    HapticFeedback.lightImpact();
    final now = DateTime.now();
    final initial = entry.plannedDate ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now.add(const Duration(days: 365)),
      locale: const Locale('ja', 'JP'),
      helpText: '行く日を選ぶ',
      cancelText: 'キャンセル',
      confirmText: '決定',
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.primary,
            onPrimary: Colors.white,
            surface: Colors.white,
            onSurface: AppColors.textPrimary,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      await ref
          .read(reservedRestaurantsProvider.notifier)
          .updateEntry(entry.id, plannedDate: picked);
    }
  }

  /// メモ編集：自由記述で日記感を演出。
  Future<void> _editMemo(BuildContext context, WidgetRef ref) async {
    HapticFeedback.lightImpact();
    final result = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _MemoEditSheet(initial: entry.memo ?? ''),
    );
    if (result != null) {
      await ref.read(reservedRestaurantsProvider.notifier).updateEntry(
            entry.id,
            memo: result.isEmpty ? null : result,
            clearMemo: result.isEmpty,
          );
    }
  }

  /// 「あと N 日」テキストを返す。今日は「今日」、明日は「明日」、
  /// 過去日は「過ぎた」、それ以外は「あと N 日」。
  String _countdownText(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final days = target.difference(today).inDays;
    if (days == 0) return '今日';
    if (days == 1) return '明日';
    if (days < 0) return '${-days}日前';
    return 'あと$days日';
  }

  String _formatPlannedDate(DateTime d) {
    const weekdays = ['月', '火', '水', '木', '金', '土', '日'];
    return '${d.month}/${d.day} (${weekdays[d.weekday - 1]})';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 5 枚スワイプ写真プレビュー（詳細画面に行く前から見える）
            if (entry.photoRefs.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    height: 160,
                    width: double.infinity,
                    child: _ReservedPhotoCarousel(
                      urls: PhotoRef.listToUrls(entry.photoRefs,
                          googleApiKey: Secrets.placesApiKey),
                    ),
                  ),
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 日程チップ（日記化の主役）。タップで日付ピッカー。
                      // 未設定なら primary 色で「日付を入れる」誘導、設定済なら
                      // カウントダウン + 日付表示。
                      Builder(builder: (_) {
                        final pd = entry.plannedDate;
                        final isSet = pd != null;
                        return InkWell(
                          onTap: () => _pickPlannedDate(context, ref),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              gradient: isSet
                                  ? LinearGradient(
                                      colors: [
                                        AppColors.primary
                                            .withValues(alpha: 0.12),
                                        AppColors.primary
                                            .withValues(alpha: 0.06),
                                      ],
                                    )
                                  : null,
                              color: isSet ? null : AppColors.primaryLight,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSet
                                    ? AppColors.primary
                                        .withValues(alpha: 0.3)
                                    : AppColors.primary,
                                width: isSet ? 1 : 1.2,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.calendar_today_rounded,
                                    size: 13, color: AppColors.primary),
                                const SizedBox(width: 5),
                                if (isSet) ...[
                                  Text(
                                    _formatPlannedDate(pd),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimary,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary,
                                      borderRadius:
                                          BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      _countdownText(pd),
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ] else
                                  const Text('日程を入れる',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.primary,
                                      )),
                              ],
                            ),
                          ),
                        );
                      }),
                      const SizedBox(height: 8),
                      Text(
                        entry.restaurantName,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(entry.category,
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade500)),
                    ],
                  ),
                ),
                Text(
                  _formatDate(entry.reservedAt),
                  style:
                      TextStyle(fontSize: 11, color: Colors.grey.shade400),
                ),
              ],
            ),
            if (entry.groupNames.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(entry.groupNames.join('、'),
                  style:
                      TextStyle(fontSize: 12, color: Colors.grey.shade500)),
            ],
            if (entry.nearestStation.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.train_rounded,
                      size: 13, color: Colors.grey.shade500),
                  const SizedBox(width: 4),
                  Text('${entry.nearestStation}駅',
                      style: TextStyle(
                          fontSize: 12, color: Colors.grey.shade600)),
                ],
              ),
            ],
            if (entry.address.isNotEmpty) ...[
              const SizedBox(height: 2),
              Row(
                children: [
                  Icon(Icons.location_on_rounded,
                      size: 13, color: Colors.grey.shade500),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(entry.address,
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                if (entry.lat != null && entry.lng != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final uri = Uri.parse(
                            'https://maps.google.com/maps?daddr=${entry.lat},${entry.lng}');
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri,
                              mode: LaunchMode.externalApplication);
                        }
                      },
                      icon: const Icon(Icons.directions_rounded, size: 14),
                      label: const Text('道順',
                          style: TextStyle(fontSize: 12)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF1A73E8),
                        side: const BorderSide(
                            color: Color(0xFF1A73E8), width: 1),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ),
                if (entry.lat != null &&
                    entry.lng != null &&
                    entry.hotpepperUrl != null &&
                    isReservationUrlAllowed(entry.hotpepperUrl!))
                  const SizedBox(width: 8),
                if (entry.hotpepperUrl != null &&
                    isReservationUrlAllowed(entry.hotpepperUrl!))
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => launchUrl(
                          Uri.parse(entry.hotpepperUrl!),
                          mode: LaunchMode.externalApplication),
                      icon: const Icon(Icons.open_in_new_rounded, size: 14),
                      label: const Text('予約ページ',
                          style: TextStyle(fontSize: 12)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: BorderSide(color: AppColors.primary, width: 1),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            // ─── メモ（日記の文章） ─────────────────────────────
            InkWell(
              onTap: () => _editMemo(context, ref),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFAF5E8), // ノートっぽい薄黄
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE8DFC4), width: 1),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.edit_note_rounded,
                        size: 16, color: Color(0xFF8C7B4F)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        entry.memo == null || entry.memo!.isEmpty
                            ? 'メモを追加（誰と・楽しみなことなど）'
                            : entry.memo!,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: entry.memo == null
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: entry.memo == null
                              ? Colors.grey.shade500
                              : const Color(0xFF5A4F30),
                          height: 1.5,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _markAsVisited(context, ref),
                icon: const Icon(Icons.check_circle_rounded, size: 16),
                // 原則4（断言）: 「決定！」の感嘆符は不要。完了の事実をシンプルに。
                label: const Text('このお店に行った',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime dt) =>
      '${dt.year}/${dt.month.toString().padLeft(2, '0')}/${dt.day.toString().padLeft(2, '0')}';
}

/// 予約済みカード用の小型 PageView 写真カルーセル。
class _ReservedPhotoCarousel extends StatefulWidget {
  const _ReservedPhotoCarousel({required this.urls});
  final List<String> urls;

  @override
  State<_ReservedPhotoCarousel> createState() => _ReservedPhotoCarouselState();
}

class _ReservedPhotoCarouselState extends State<_ReservedPhotoCarousel> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    if (widget.urls.length == 1) {
      return CachedNetworkImage(
        imageUrl: widget.urls.first,
        fit: BoxFit.cover,
        placeholder: (_, __) => Container(color: Colors.grey.shade100),
        errorWidget: (_, __, ___) => Container(color: Colors.grey.shade200),
      );
    }
    return Stack(
      children: [
        PageView.builder(
          itemCount: widget.urls.length,
          onPageChanged: (i) => setState(() => _index = i),
          itemBuilder: (_, i) => CachedNetworkImage(
            imageUrl: widget.urls[i],
            fit: BoxFit.cover,
            placeholder: (_, __) => Container(color: Colors.grey.shade100),
            errorWidget: (_, __, ___) => Container(color: Colors.grey.shade200),
          ),
        ),
        Positioned(
          bottom: 6,
          right: 6,
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '${_index + 1} / ${widget.urls.length}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ─── 予定 empty 用の自作イラスト ─────────────────────────────────
// モックアップを Flutter プリミティブで再現:
//   - ピンクのブロブ背景（角丸超大の楕円）
//   - 中央にカレンダー（白いカード + ピンク帯 + 綴じ穴 + 日付グリッド + ハートマーカー）
//   - 左にハート吹き出し（小円）
//   - 右にコーヒーマグ
//   - 周囲に煌めき（小さい円）
class _ReservedEmptyIllustration extends StatelessWidget {
  const _ReservedEmptyIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 240,
      height: 170,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // ─ ピンクのブロブ背景 ─
          Container(
            width: 240,
            height: 150,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(120),
            ),
          ),
          // ─ 煌めき小円（複数配置） ─
          ..._sparkles(),
          // ─ ハート吹き出し（左） ─
          const Positioned(
            left: 16,
            top: 56,
            child: _HeartBubble(),
          ),
          // ─ コーヒーマグ（右） ─
          const Positioned(
            right: 18,
            bottom: 22,
            child: _CoffeeMug(),
          ),
          // ─ カレンダー（中央） ─
          const _Calendar(),
        ],
      ),
    );
  }

  /// ブロブ周囲の小さい煌めき
  List<Widget> _sparkles() {
    const dots = [
      (left: 20.0, top: 18.0, size: 4.0),
      (left: 200.0, top: 12.0, size: 5.0),
      (left: 220.0, top: 60.0, size: 3.0),
      (left: 10.0, top: 100.0, size: 4.0),
      (left: 90.0, top: 12.0, size: 3.0),
    ];
    return [
      for (final d in dots)
        Positioned(
          left: d.left,
          top: d.top,
          child: Container(
            width: d.size,
            height: d.size,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.35),
              shape: BoxShape.circle,
            ),
          ),
        ),
    ];
  }
}

/// 中央のカレンダー本体
class _Calendar extends StatelessWidget {
  const _Calendar();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.15),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // ─ ピンクの上帯 + 綴じ穴 ─
          Container(
            height: 22,
            decoration: const BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(
                2,
                (_) => Container(
                  width: 6,
                  height: 10,
                  margin: const EdgeInsets.only(top: 2),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          ),
          // ─ 日付グリッド + ハート ─
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: List.generate(3, (row) {
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(5, (col) {
                      // 中央セルに小さいハートを描く
                      final isHeart = row == 1 && col == 2;
                      if (isHeart) {
                        return const Icon(Icons.favorite_rounded,
                            size: 12, color: AppColors.primary);
                      }
                      return Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.25),
                          shape: BoxShape.circle,
                        ),
                      );
                    }),
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 左側のハート吹き出し
class _HeartBubble extends StatelessWidget {
  const _HeartBubble();

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.12),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: const Icon(Icons.favorite_rounded,
              size: 16, color: AppColors.primary),
        ),
        // 吹き出しのしっぽ
        Positioned(
          bottom: -2,
          left: 6,
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ],
    );
  }
}

/// 右側のコーヒーマグ
class _CoffeeMug extends StatelessWidget {
  const _CoffeeMug();

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        // マグ本体
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.85),
            borderRadius: const BorderRadius.only(
              bottomLeft: Radius.circular(10),
              bottomRight: Radius.circular(10),
              topLeft: Radius.circular(2),
              topRight: Radius.circular(2),
            ),
          ),
          alignment: Alignment.topCenter,
          padding: const EdgeInsets.only(top: 3),
          child: Container(
            width: 22,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        // 取っ手
        Positioned(
          right: -6,
          top: 10,
          child: Container(
            width: 10,
            height: 12,
            decoration: BoxDecoration(
              border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.85), width: 2.4),
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ),
      ],
    );
  }
}

// ─── メモ編集シート ─────────────────────────────────────────────
// CLAUDE.md ルール: TextEditingController は StatefulWidget で所有・dispose。
class _MemoEditSheet extends StatefulWidget {
  const _MemoEditSheet({required this.initial});
  final String initial;

  @override
  State<_MemoEditSheet> createState() => _MemoEditSheetState();
}

class _MemoEditSheetState extends State<_MemoEditSheet> {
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

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + viewInsets),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
            'メモを書く',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '誰と・楽しみなこと・予約番号など自由に',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            autofocus: true,
            maxLines: 5,
            maxLength: 200,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
              height: 1.5,
            ),
            decoration: InputDecoration(
              hintText: '例: 太郎の誕生日。サプライズケーキ準備🎂',
              hintStyle: TextStyle(
                color: Colors.grey.shade400,
                fontSize: 14,
                fontWeight: FontWeight.w400,
              ),
              filled: true,
              fillColor: const Color(0xFFFAF5E8),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE8DFC4)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE8DFC4)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide:
                    const BorderSide(color: AppColors.primary, width: 1.5),
              ),
              contentPadding: const EdgeInsets.all(12),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.pop(context, ''),
                  child: Text('クリア',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade600)),
                ),
              ),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 46,
                  child: ElevatedButton(
                    onPressed: () =>
                        Navigator.pop(context, _ctrl.text.trim()),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('保存',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
