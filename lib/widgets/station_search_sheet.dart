import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/station_data.dart';
import '../data/all_stations_data.dart';
import '../data/station_furigana.dart';
import '../data/transit_graph_data.dart';
import '../providers/favorites_provider.dart';
import '../services/station_search_service.dart';
import '../theme/app_theme.dart';

/// 駅選択の結果
class SelectedStation {
  const SelectedStation({
    required this.name,
    required this.lat,
    required this.lng,
    this.kIndex, // kStations のインデックス（kStationsに含まれる駅の場合のみ）
  });
  final String name;
  final double lat;
  final double lng;
  final int? kIndex;
}

/// 駅選択シート（Yahoo!乗換案内スタイル）。
///
/// 設計のポイント:
/// - ほぼフルスキャン（高さ ~96%）で集中して入力できる
/// - 検索バーは大型・autofocus・クリアボタン
/// - 検索未入力時は「お気に入り」+ 50音クイックフィルタ + 全駅一覧
/// - 駅行は「駅名（大） + ふりがな（小・グレー）」を左、路線サブテキストを右下
/// - 単一選択（タップ即決定）なので「確定」ボタンは置かない
class StationSearchSheet extends StatefulWidget {
  const StationSearchSheet({
    super.key,
    this.currentIndex,
    required this.favorites,
  });

  final int? currentIndex;
  final List<FavoriteStation> favorites;

  @override
  State<StationSearchSheet> createState() => _StationSearchSheetState();
}

class _StationSearchSheetState extends State<StationSearchSheet> {
  final TextEditingController _ctrl = TextEditingController();
  String _query = '';
  String? _kanaFilter; // 50音クイックフィルタ（あ・か・さ・た・な・は・ま・や・ら・わ）
  List<StationCandidate> _apiResults = [];
  bool _isSearching = false;
  Timer? _debounce;

  // 50音行ごとの先頭ひらがなセット（フィルタ判定用）
  static const _kanaRows = <String, List<String>>{
    'あ': ['あ', 'い', 'う', 'え', 'お'],
    'か': ['か', 'き', 'く', 'け', 'こ', 'が', 'ぎ', 'ぐ', 'げ', 'ご'],
    'さ': ['さ', 'し', 'す', 'せ', 'そ', 'ざ', 'じ', 'ず', 'ぜ', 'ぞ'],
    'た': ['た', 'ち', 'つ', 'て', 'と', 'だ', 'ぢ', 'づ', 'で', 'ど'],
    'な': ['な', 'に', 'ぬ', 'ね', 'の'],
    'は': ['は', 'ひ', 'ふ', 'へ', 'ほ', 'ば', 'び', 'ぶ', 'べ', 'ぼ', 'ぱ', 'ぴ', 'ぷ', 'ぺ', 'ぽ'],
    'ま': ['ま', 'み', 'む', 'め', 'も'],
    'や': ['や', 'ゆ', 'よ'],
    'ら': ['ら', 'り', 'る', 'れ', 'ろ'],
    'わ': ['わ', 'を', 'ん'],
  };

  // kStations の名前 → インデックスマップ
  static final Map<String, int> _kStationIndex = {
    for (int i = 0; i < kStations.length; i++) kStations[i]: i,
  };

  // ローカル全駅リスト（重複除去済み + 経路計算可能な駅のみ）
  static final List<TokyoStation> _allLocalStations = () {
    final seen = <String>{};
    final result = <TokyoStation>[];
    for (final s in kAllTokyoStations) {
      if (!kTransitGraph.containsKey(s.name)) continue;
      if (seen.add(s.name)) result.add(s);
    }
    return result;
  }();

  // 50音フィルタ結果を行ごとに lazy キャッシュする（1000+駅×毎build を回避）
  static final Map<String, List<TokyoStation>> _kanaCache = {};

  List<TokyoStation> _kanaFiltered() {
    if (_kanaFilter == null) return _allLocalStations;
    return _kanaCache.putIfAbsent(_kanaFilter!, () {
      final initials = _kanaRows[_kanaFilter]!;
      return _allLocalStations.where((s) {
        final furigana = kStationFurigana[s.name] ?? '';
        if (furigana.isEmpty) return false;
        return initials.any(furigana.startsWith);
      }).toList();
    });
  }

  // 検索クエリでの並べ替え＋（クエリ無しなら 50音フィルタ）の合成リスト
  List<TokyoStation> get _localFiltered {
    if (_query.isEmpty) {
      // クエリ無し時：50音フィルタ結果（キャッシュ済み）をそのまま返す
      return _kanaFiltered();
    }
    final q = _query;
    // スコア: 1=名前前方一致, 2=ふりがな前方一致, 3=名前中間一致, 4=ふりがな中間一致
    final buckets = [<TokyoStation>[], <TokyoStation>[], <TokyoStation>[], <TokyoStation>[]];
    for (final s in _allLocalStations) {
      final furigana = kStationFurigana[s.name] ?? '';
      if (s.name.startsWith(q)) {
        buckets[0].add(s);
      } else if (furigana.startsWith(q)) {
        buckets[1].add(s);
      } else if (s.name.contains(q)) {
        buckets[2].add(s);
      } else if (furigana.contains(q)) {
        buckets[3].add(s);
      }
    }
    return [...buckets[0], ...buckets[1], ...buckets[2], ...buckets[3]];
  }

  bool _apiFailed = false;

  void _onQueryChanged(String value) {
    setState(() {
      _query = value;
      _apiResults = [];
      _apiFailed = false;
      if (value.isNotEmpty) _kanaFilter = null;
    });
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      setState(() => _isSearching = false);
      return;
    }
    setState(() => _isSearching = true);
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      // 縮退OK: API失敗時はローカル437駅のみで継続するが、偽装せず明示する
      List<StationCandidate> results = const [];
      var failed = false;
      try {
        results = await StationSearchService.search(value.trim());
      } catch (_) {
        failed = true;
      }
      if (!mounted) return;
      // バグ12対応: 入力が進んでいたら古い応答を捨てる（後着の上書き防止）
      if (value.trim() != _query.trim()) return;
      setState(() {
        _apiResults = results;
        _apiFailed = failed;
        _isSearching = false;
      });
    });
  }

  void _toggleKana(String kana) {
    HapticFeedback.selectionClick();
    setState(() {
      _kanaFilter = _kanaFilter == kana ? null : kana;
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  // ローカル + API の統合リスト（ローカル優先、API で補完）
  List<_StationItem> get _mergedResults {
    final localFiltered = _localFiltered;
    final localNames = {for (final s in localFiltered) s.name};

    final apiOnly = _apiResults.where((c) => !localNames.contains(c.name));

    return <_StationItem>[
      for (final s in localFiltered)
        _StationItem.fromLocal(s, _kStationIndex[s.name]),
      for (final c in apiOnly) _StationItem.fromApi(c),
    ];
  }

  void _select(_StationItem item) {
    HapticFeedback.selectionClick();
    Navigator.pop(
      context,
      SelectedStation(
        name: item.name,
        lat: item.lat,
        lng: item.lng,
        kIndex: item.kIndex,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final merged = _mergedResults;
    final hasQuery = _query.isNotEmpty;
    // API失敗時の縮退通知（偽装しない: ローカル候補のみである旨を明示）
    final apiFailNotice = (_apiFailed && hasQuery)
        ? Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
            child: Row(children: [
              Icon(Icons.cloud_off_rounded,
                  size: 14, color: Colors.orange.shade700),
              const SizedBox(width: 6),
              Expanded(
                child: Text('オンライン検索に失敗。主要駅の候補のみ表示しています',
                    style: TextStyle(
                        fontSize: 11, color: Colors.orange.shade700)),
              ),
            ]),
          )
        : const SizedBox.shrink();
    final mq = MediaQuery.of(context);
    // キーボード上端ピッタリまで使う:
    // - 上端: status bar 直下に 16px 余裕
    // - 下端: キーボードの上に貼り付く（Padding で持ち上げ）
    // 旧実装は `height - viewInsets.bottom` で Container を縮めて
    // 底面を画面 bottom に置いていたため、キーボードがコンテンツに
    // かぶり可視領域が極端に小さくなっていた。
    final available =
        mq.size.height - mq.padding.top - mq.viewInsets.bottom - 16;
    final sheetHeight =
        available > 0 ? available : mq.size.height * 0.8;

    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: Container(
        height: sheetHeight,
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
        children: [
          // ─── ヘッダー（X 閉じる + タイトル） ──────────────────────
          Container(
            padding: EdgeInsets.fromLTRB(8, mq.padding.top * 0.3 + 8, 8, 8),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 26),
                  color: AppColors.primary,
                  onPressed: () => Navigator.pop(context),
                  tooltip: '閉じる',
                ),
                const Expanded(
                  child: Text(
                    '駅を選択',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 44),
              ],
            ),
          ),
          // ─── 検索バー ─────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: TextField(
                controller: _ctrl,
                autofocus: true,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: '駅名・路線名',
                  hintStyle: TextStyle(
                    fontSize: 16,
                    color: Colors.grey.shade400,
                    fontWeight: FontWeight.w500,
                  ),
                  prefixIcon: const Icon(Icons.search_rounded,
                      color: AppColors.primary, size: 24),
                  suffixIcon: _isSearching
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.primary,
                            ),
                          ),
                        )
                      : hasQuery
                          ? IconButton(
                              icon: const Icon(Icons.cancel_rounded,
                                  size: 20, color: AppColors.textTertiary),
                              onPressed: () {
                                _ctrl.clear();
                                _onQueryChanged('');
                              },
                              tooltip: 'クリア',
                            )
                          : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onChanged: _onQueryChanged,
              ),
            ),
          ),

          // ─── お気に入り駅チップ（検索未入力時のみ） ────────────────
          if (widget.favorites.isNotEmpty && !hasQuery) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Row(
                children: [
                  const Icon(Icons.star_rounded,
                      size: 14, color: AppColors.primary),
                  const SizedBox(width: 4),
                  Text(
                    'よく使う駅',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.grey.shade600,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: widget.favorites.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final f = widget.favorites[i];
                  return GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      final (lat, lng) = kStationLatLng[f.stationIndex];
                      Navigator.pop(
                        context,
                        SelectedStation(
                          name: f.stationName,
                          lat: lat,
                          lng: lng,
                          kIndex: f.stationIndex,
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.primaryBorder),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.train_rounded,
                              size: 14, color: AppColors.primary),
                          const SizedBox(width: 5),
                          Text(
                            f.stationName,
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
          ],

          // ─── 50音クイックフィルタ（検索未入力時のみ） ──────────────
          if (!hasQuery) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Row(
                children: [
                  Icon(Icons.sort_by_alpha_rounded,
                      size: 14, color: Colors.grey.shade600),
                  const SizedBox(width: 4),
                  Text(
                    '50音で絞り込み',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.grey.shade600,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _kanaRows.keys.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (_, i) {
                  final kana = _kanaRows.keys.elementAt(i);
                  final selected = _kanaFilter == kana;
                  return GestureDetector(
                    onTap: () => _toggleKana(kana),
                    child: Container(
                      width: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color:
                            selected ? AppColors.primary : AppColors.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: selected
                              ? AppColors.primary
                              : const Color(0xFFD1D5DB),
                        ),
                      ),
                      child: Text(
                        kana,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: selected
                              ? Colors.white
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
          ],

          // ─── 区切り + 件数 ───────────────────────────────────
          apiFailNotice,
          const SizedBox(
              height: 1, child: ColoredBox(color: Color(0xFFEEEEEE))),
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Text(
                  merged.isEmpty && !_isSearching && hasQuery
                      ? '「$_query」は見つかりませんでした'
                      : '${merged.length}件',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade600),
                ),
                if (_kanaFilter != null && !hasQuery) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '「$_kanaFilter」行',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // ─── 結果リスト ───────────────────────────────────
          Expanded(
            child: merged.isEmpty && !_isSearching && hasQuery
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.train_outlined,
                            size: 40, color: Colors.grey.shade300),
                        const SizedBox(height: 8),
                        Text(
                          '「$_query」は見つかりませんでした',
                          style: TextStyle(
                              fontSize: 14, color: Colors.grey.shade500),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '別の読み方や漢字で試してみてください',
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade400),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    itemCount: merged.length,
                    separatorBuilder: (_, __) => const Padding(
                      padding: EdgeInsets.only(left: 64),
                      child: SizedBox(
                          height: 1,
                          child: ColoredBox(color: Color(0xFFEEEEEE))),
                    ),
                    itemBuilder: (_, i) {
                      final item = merged[i];
                      final isSelected = item.kIndex != null &&
                          widget.currentIndex == item.kIndex;
                      final furigana = kStationFurigana[item.name] ?? '';
                      return InkWell(
                        onTap: () => _select(item),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.primary
                                      : AppColors.primary
                                          .withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                alignment: Alignment.center,
                                child: Icon(
                                  Icons.train_rounded,
                                  size: 20,
                                  color: isSelected
                                      ? Colors.white
                                      : AppColors.primary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            item.name,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              color: isSelected
                                                  ? AppColors.primary
                                                  : AppColors.textPrimary,
                                              fontSize: 16,
                                              letterSpacing: -0.3,
                                            ),
                                          ),
                                        ),
                                        if (furigana.isNotEmpty) ...[
                                          const SizedBox(width: 8),
                                          Text(
                                            furigana,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.grey.shade500,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    if (item.line.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        item.line,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey.shade600,
                                          fontWeight: FontWeight.w500,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (isSelected)
                                const Icon(Icons.check_circle_rounded,
                                    color: AppColors.primary, size: 22)
                              else
                                Icon(Icons.chevron_right_rounded,
                                    color: Colors.grey.shade400, size: 22),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
        ),
      ),
    );
  }
}

// ─── 内部DTO ─────────────────────────────────────────────────────────────────

class _StationItem {
  const _StationItem({
    required this.name,
    required this.lat,
    required this.lng,
    required this.line,
    required this.kIndex,
  });

  factory _StationItem.fromLocal(TokyoStation s, int? kIdx) {
    return _StationItem(
      name: s.name,
      lat: s.lat,
      lng: s.lng,
      line: '',
      kIndex: kIdx,
    );
  }

  factory _StationItem.fromApi(StationCandidate c) {
    final isRealMatch =
        c.kIndex < kStations.length && kStations[c.kIndex] == c.name;
    return _StationItem(
      name: c.name,
      lat: c.lat,
      lng: c.lng,
      line: c.line,
      kIndex: isRealMatch ? c.kIndex : null,
    );
  }

  final String name;
  final double lat;
  final double lng;
  final String line;
  final int? kIndex;
}
