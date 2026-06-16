import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/participant.dart';
import '../models/meeting_point.dart';
import '../models/restaurant.dart';
import '../models/scored_restaurant.dart';
import '../data/station_data.dart';
import '../services/midpoint_service.dart';
import '../services/hotpepper_service.dart';
import '../services/google_places_service.dart';
import '../config/api_config.dart';
import '../data/restaurant_data.dart';
import '../services/notification_service.dart';
import '../services/analytics_service.dart';
import '../services/restaurant_cache_service.dart';
import '../services/location_service.dart';
import 'profile_provider.dart';

enum Occasion {
  none,
  girlsNight,
  birthday,
  lunch,
  mixer,
  welcome,
  date,
  dinner,    // ごはん会（普通に友達と食事、カジュアル）
  drinking,  // 飲み会（居酒屋優先・飲み放題優遇）
}

extension OccasionExt on Occasion {
  String get label => switch (this) {
        Occasion.none => 'なし',
        Occasion.girlsNight => '女子会',
        Occasion.birthday => '誕生日',
        Occasion.lunch => 'ランチ',
        Occasion.mixer => '合コン',
        Occasion.welcome => '歓迎会',
        Occasion.date => 'デート',
        Occasion.dinner => 'ごはん会',
        Occasion.drinking => '飲み会',
      };
  String get emoji => switch (this) {
        Occasion.none => '',
        Occasion.girlsNight => '👑',
        Occasion.birthday => '🎂',
        Occasion.lunch => '🥗',
        Occasion.mixer => '🥂',
        Occasion.welcome => '🎉',
        Occasion.date => '💕',
        Occasion.dinner => '🍽',
        Occasion.drinking => '🍻',
      };
  bool get filterFemale =>
      this == Occasion.girlsNight || this == Occasion.mixer || this == Occasion.date;
  bool get filterPrivate =>
      this == Occasion.birthday || this == Occasion.girlsNight || this == Occasion.welcome;
  bool get filterLunch => this == Occasion.lunch;
  bool get filterFreeDrink => this == Occasion.drinking || this == Occasion.welcome;
}

enum TimeSlot { all, lunch, cafe, dinner, drinking }

enum SortOption { recommended, distance, rating, budget }

extension SortOptionExt on SortOption {
  String get label => switch (this) {
        SortOption.recommended => 'おすすめ順',
        SortOption.distance => '距離順',
        SortOption.rating => '評価順',
        SortOption.budget => '価格順',
      };
}

extension TimeSlotExt on TimeSlot {
  String get label => switch (this) {
        TimeSlot.all => 'すべて',
        TimeSlot.lunch => 'ランチ',
        TimeSlot.cafe => 'カフェ',
        TimeSlot.dinner => 'ディナー',
        TimeSlot.drinking => '飲み',
      };
  String get shortLabel => switch (this) {
        TimeSlot.all => '時間帯を選択',
        TimeSlot.lunch => 'ランチ（11-14時）',
        TimeSlot.cafe => 'カフェ（14-17時）',
        TimeSlot.dinner => 'ディナー（17-22時）',
        TimeSlot.drinking => '飲み（18-23時）',
      };
  String get chipLabel => switch (this) {
        TimeSlot.all => '今夜 ディナー',
        TimeSlot.lunch => 'ランチ',
        TimeSlot.cafe => 'カフェタイム',
        TimeSlot.dinner => 'ディナー',
        TimeSlot.drinking => '飲み',
      };
}

class SearchState {
  SearchState({
    this.participants = const [],
    this.results = const [],
    this.isCalculating = false,
    this.hasCalculated = false,
    this.selectedMeetingPoint,
    this.restaurantCategories = const {},
    this.showFemaleFriendly = false,
    this.showPrivateRoom = false,
    this.showFreeDrink = false,
    this.excludeChains = false,
    this.reservableOnly = false,
    this.preferMajorStations = false,
    this.occasion = Occasion.none,
    this.timeSlot = TimeSlot.all,
    this.maxBudget = 0,
    this.centroidLat,
    this.centroidLng,
    this.geoCentroidLat,
    this.geoCentroidLng,
    this.hotpepperRestaurants = const [],
    this.sortOption = SortOption.rating,
    this.errorMessage,
    this.restaurantCache = const <String, List<Restaurant>>{},
    this.loadingMessage,
    this.selectedDate,
    this.selectedMeetingTime,
    this.groupRelation,
    List<ScoredRestaurant>? scoredCache,
    List<ScoredRestaurant>? sortedCache,
  })  : _scoredCache = scoredCache,
        _sortedCache = sortedCache;

  final List<ScoredRestaurant>? _scoredCache;
  final List<ScoredRestaurant>? _sortedCache;

  final List<Participant> participants;
  final List<MeetingPoint> results;
  final bool isCalculating;
  final bool hasCalculated;
  final MeetingPoint? selectedMeetingPoint;
  final Set<String> restaurantCategories;
  final bool showFemaleFriendly;
  final bool showPrivateRoom;
  final bool showFreeDrink;
  /// チェーン店を除外するかどうか
  final bool excludeChains;
  /// 予約可能な店舗のみ表示（ローカル絞り込み）
  final bool reservableOnly;
  /// 真ん中重視(false) か 主要駅重視(true) か。
  /// true のときは `kStations`（35の主要駅）のみを集合候補に絞る
  final bool preferMajorStations;
  final Occasion occasion;
  final TimeSlot timeSlot;
  final int maxBudget;
  final double? centroidLat;
  final double? centroidLng;
  final double? geoCentroidLat;   // 地理的重心（参加者の平均座標）
  final double? geoCentroidLng;
  final List<Restaurant> hotpepperRestaurants;
  final SortOption sortOption;
  final String? errorMessage;
  final String? loadingMessage;
  final DateTime? selectedDate;
  /// 集合時間（時刻のみ、例: 19:30）。date と独立に保持。
  final TimeOfDay? selectedMeetingTime;
  // キャッシュ: stationName → restaurants
  final Map<String, List<Restaurant>> restaurantCache;
  // グループ関係性（おすすめ改善用）
  final String? groupRelation; // 'friends' | 'couple' | 'colleagues' | 'family'

  /// 「Aima を探す」が押せる条件:
  /// - 全員が駅を入力済（hasStation または stationName があること）
  /// - 1 人以上いる（1 人なら入力済の駅をそのまま集合地点とする）
  bool get canCalculate {
    if (participants.isEmpty) return false;
    return participants.every((p) => p.hasStation || (p.stationName?.isNotEmpty ?? false));
  }

  /// 1 人検索（駅周辺おすすめ）か複数人検索（中間地点）か
  bool get isSinglePersonSearch => participants.length == 1;
  bool get hasUnsetStation =>
      participants.any((p) => !(p.hasStation || (p.stationName?.isNotEmpty ?? false)));
  bool get hasCentroid => centroidLat != null && centroidLng != null;

  // ハードフィルタ判定はユーザーが明示的にトグルしたものだけを反映。
  // シーン由来の好み（女子会→個室など）は scoreRestaurants 内で
  // occasion ラベル経由のソフトな優遇として扱われる。
  bool get _effectiveFemale => showFemaleFriendly;
  bool get _effectivePrivate => showPrivateRoom;
  bool get _effectiveFreeDrink => showFreeDrink;
  TimeSlot get _effectiveTimeSlot =>
      occasion.filterLunch ? TimeSlot.lunch : timeSlot;

  /// 重心ベースのスコアリング済みレストラン（フィルター適用済み・キャッシュ付き）
  late final List<ScoredRestaurant> scoredRestaurants = _scoredCache ?? _computeScored();

  List<ScoredRestaurant> _computeScored() {
    if (!hasCentroid) return [];

    // APIデータがない場合は計算された集合地点の駅のレストランのみに絞る
    // （全駅一括スコアリングだと遠い駅の高評価店が上位に来てしまうため）
    List<Restaurant>? base;
    if (hotpepperRestaurants.isNotEmpty) {
      base = hotpepperRestaurants;
    } else if (results.isNotEmpty) {
      final stationNames = results.map((r) => r.stationName).toSet();
      base = kRestaurants
          .where((r) => r.stationIndex < kStations.length &&
              stationNames.contains(kStations[r.stationIndex]))
          .toList();
    }

    // ジャンル除外をスコアリング前に適用（カフェにお好み焼き等を出さない）
    final filteredBase = MidpointService.filterRestaurantsForDisplayGenre(
      base ?? [],
      restaurantCategories,
    );

    return MidpointService.scoreRestaurants(
      participants: participants,
      centroidLat: centroidLat!,
      centroidLng: centroidLng!,
      baseRestaurants: filteredBase.isNotEmpty ? filteredBase : base,
      categories: restaurantCategories,
      femaleFriendly: _effectiveFemale,
      hasPrivateRoom: _effectivePrivate,
      hasFreeDrink: _effectiveFreeDrink,
      excludeChains: excludeChains,
      timeSlot: _effectiveTimeSlot,
      maxBudget: maxBudget,
      occasion: occasion != Occasion.none ? occasion.label : null,
      groupRelation: groupRelation,
      selectedDate: selectedDate, // 日付指定はスコアで優遇（ハード除外はしない: midpoint_service参照）
    );
  }

  /// ソート済みレストラン（表示用・キャッシュ付き）
  late final List<ScoredRestaurant> sortedRestaurants = _sortedCache ?? _computeSorted();

  /// 表示用の絞り込み後リスト（予約可のみ等のローカルフィルタ適用後）。
  /// スコアリングを通さないので reservableOnly の切替では再計算しない。
  List<ScoredRestaurant> get displayRestaurants {
    if (!reservableOnly) return sortedRestaurants;
    return sortedRestaurants
        .where((s) => s.restaurant.isReservable)
        .toList();
  }

  List<ScoredRestaurant> _computeSorted() {
    final base = scoredRestaurants;
    return switch (sortOption) {
      SortOption.recommended => base,
      SortOption.distance =>
        [...base]..sort((a, b) => a.distanceKm.compareTo(b.distanceKm)),
      SortOption.rating => [...base]
        ..sort((a, b) =>
            compareByRatingWithReviewThreshold(a.restaurant, b.restaurant)),
      SortOption.budget => [...base]
        ..sort((a, b) =>
            _priceSortKey(a.restaurant.priceAvg).compareTo(_priceSortKey(b.restaurant.priceAvg))),
    };
  }

  /// 後方互換：選択中のMeetingPointのレストラン（集合エリアタブ用）
  List<Restaurant> get restaurants {
    if (selectedMeetingPoint == null) return [];
    return MidpointService.getRestaurants(
      stationIndex: selectedMeetingPoint!.stationIndex,
      categories: restaurantCategories,
      femaleFriendly: _effectiveFemale,
      hasPrivateRoom: _effectivePrivate,
      timeSlot: _effectiveTimeSlot,
      maxBudget: maxBudget,
    );
  }

  SearchState copyWith({
    List<Participant>? participants,
    List<MeetingPoint>? results,
    bool? isCalculating,
    bool? hasCalculated,
    MeetingPoint? selectedMeetingPoint,
    Set<String>? restaurantCategories,
    bool? showFemaleFriendly,
    bool? showPrivateRoom,
    bool? showFreeDrink,
    bool? excludeChains,
    bool? reservableOnly,
    bool? preferMajorStations,
    Occasion? occasion,
    TimeSlot? timeSlot,
    int? maxBudget,
    double? centroidLat,
    double? centroidLng,
    double? geoCentroidLat,
    double? geoCentroidLng,
    List<Restaurant>? hotpepperRestaurants,
    SortOption? sortOption,
    String? errorMessage,
    String? loadingMessage,
    Map<String, List<Restaurant>>? restaurantCache,
    bool clearMeetingPoint = false,
    bool clearCategory = false,
    bool clearCentroid = false,
    bool clearError = false,
    bool clearLoadingMessage = false,
    DateTime? selectedDate,
    bool clearDate = false,
    TimeOfDay? selectedMeetingTime,
    bool clearMeetingTime = false,
    String? groupRelation,
    bool clearGroupRelation = false,
  }) {
    // スコアリング入力が1つも変わっていない場合は計算済みキャッシュを引き継ぐ
    final isScoringUnchanged = participants == null &&
        results == null &&
        hotpepperRestaurants == null &&
        centroidLat == null &&
        centroidLng == null &&
        !clearCentroid &&
        restaurantCategories == null &&
        !clearCategory &&
        showFemaleFriendly == null &&
        showPrivateRoom == null &&
        showFreeDrink == null &&
        excludeChains == null &&
        preferMajorStations == null &&
        occasion == null &&
        timeSlot == null &&
        maxBudget == null &&
        groupRelation == null &&
        !clearGroupRelation &&
        selectedDate == null &&
        !clearDate;

    final isSortUnchanged = isScoringUnchanged && sortOption == null;

    return SearchState(
      participants: participants ?? this.participants,
      results: results ?? this.results,
      isCalculating: isCalculating ?? this.isCalculating,
      hasCalculated: hasCalculated ?? this.hasCalculated,
      selectedMeetingPoint:
          clearMeetingPoint ? null : (selectedMeetingPoint ?? this.selectedMeetingPoint),
      restaurantCategories: clearCategory ? const {} : (restaurantCategories ?? this.restaurantCategories),
      showFemaleFriendly: showFemaleFriendly ?? this.showFemaleFriendly,
      showPrivateRoom: showPrivateRoom ?? this.showPrivateRoom,
      showFreeDrink: showFreeDrink ?? this.showFreeDrink,
      excludeChains: excludeChains ?? this.excludeChains,
      reservableOnly: reservableOnly ?? this.reservableOnly,
      preferMajorStations: preferMajorStations ?? this.preferMajorStations,
      occasion: occasion ?? this.occasion,
      timeSlot: timeSlot ?? this.timeSlot,
      maxBudget: maxBudget ?? this.maxBudget,
      centroidLat: clearCentroid ? null : (centroidLat ?? this.centroidLat),
      centroidLng: clearCentroid ? null : (centroidLng ?? this.centroidLng),
      geoCentroidLat: clearCentroid ? null : (geoCentroidLat ?? this.geoCentroidLat),
      geoCentroidLng: clearCentroid ? null : (geoCentroidLng ?? this.geoCentroidLng),
      hotpepperRestaurants: hotpepperRestaurants ?? this.hotpepperRestaurants,
      sortOption: sortOption ?? this.sortOption,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      loadingMessage: clearLoadingMessage ? null : (loadingMessage ?? this.loadingMessage),
      restaurantCache: restaurantCache ?? this.restaurantCache,
      selectedDate: clearDate ? null : (selectedDate ?? this.selectedDate),
      selectedMeetingTime: clearMeetingTime
          ? null
          : (selectedMeetingTime ?? this.selectedMeetingTime),
      groupRelation: clearGroupRelation ? null : (groupRelation ?? this.groupRelation),
      scoredCache: isScoringUnchanged ? scoredRestaurants : null,
      sortedCache: isSortUnchanged ? sortedRestaurants : null,
    );
  }
}

class SearchNotifier extends Notifier<SearchState> {
  /// コスト圧縮②(2026-06-11): Hotpepper(無料)を先に取得し、件数がこの閾値未満の
  /// 場合のみ Google Places(有料)を追加で呼ぶ。人気駅は HP だけで十分賄えるため
  /// 有料コールを大幅削減する（薄い駅では従来どおり両方表示）。
  static const _minShopsBeforeGoogle = 10;

  /// コスト圧縮②の判定（テスト用に公開した純関数）
  static bool shouldFetchGoogle({required bool hpFailed, required int hpCount}) =>
      hpFailed || hpCount < _minShopsBeforeGoogle;

  @override
  SearchState build() {
    Future.microtask(_autoFillHomeStation);
    Future.microtask(_autoFillNickname);
    // ニックネームが変わったら先頭参加者に即反映する。
    // これで nicknameProvider を single source of truth として扱える
    // （settings 初期ロード・onChanged どちらの経路でも追従する）。
    ref.listen<String>(nicknameProvider, (_, next) {
      if (next.isNotEmpty) setHomeNickname(next);
    });
    final initialName = ref.read(nicknameProvider);
    return SearchState(
      participants: [
        Participant(
          id: '1',
          name: initialName.isEmpty ? '自分' : _clampNickname(initialName),
        ),
      ],
    );
  }

  /// nickname を参加者名 TextField（maxLength: 12）と同じ上限に揃える。
  /// 書記素クラスタ単位で切り詰め、絵文字・国旗・ZWJ を途中で割らない
  /// （substring/runes は割れる）。クランプ経路を1箇所に集約する。
  static String _clampNickname(String nickname) =>
      nickname.characters.take(12).toString();


  /// バグ7対応: ホーム駅の適用は「保存済みGeocoding座標(name/lat/lng)」を最優先。
  /// int(home_station)は kStations の最寄り代理値のことがあり、それだけで復元すると
  /// 中目黒→恵比寿のように駅が静かにすり替わる（CLAUDE.md既知クラス）。
  Future<void> _applyHomeStationTo(String participantId) async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('home_station_name');
    final lat = prefs.getDouble('home_station_lat');
    final lng = prefs.getDouble('home_station_lng');
    if (name != null && name.isNotEmpty && lat != null && lng != null) {
      setStationWithCoords(participantId, name, lat, lng);
      return;
    }
    // 旧データ用フォールバック（int のみ保存されていた世代）
    final homeIdx = prefs.getInt('home_station');
    if (homeIdx != null && homeIdx < kStations.length) {
      setStation(participantId, homeIdx, kStations[homeIdx]);
    }
  }

  Future<void> _autoFillHomeStation() async {
    if (state.participants.isEmpty) return;
    final first = state.participants.first;
    if (first.stationIndex != null || first.stationName != null) {
      return; // 既にセット済み
    }
    await _applyHomeStationTo(first.id);
  }

  /// マイページで設定されたニックネームを「自分」の名前に反映。
  /// 理由: マイページと探す画面で同じ表示名を使う（不整合解消）
  Future<void> _autoFillNickname() async {
    final prefs = await SharedPreferences.getInstance();
    final nickname = prefs.getString('user_nickname') ?? '';
    if (nickname.isEmpty) return;
    setHomeNickname(nickname);
  }

  /// マイページで名前が変更されたとき、先頭参加者（自分）の名前を更新
  void setHomeNickname(String nickname) {
    if (state.participants.isEmpty) return;
    if (nickname.isEmpty) return;
    final clamped = _clampNickname(nickname);
    final first = state.participants.first;
    final updated = first.copyWith(name: clamped);
    state = state.copyWith(
      participants: [updated, ...state.participants.skip(1)],
    );
  }

  /// マイページでホーム駅が変更されたとき、自分（先頭参加者）の駅を更新する
  void setHomeStation(int stationIndex) {
    if (state.participants.isEmpty) return;
    final first = state.participants.first;
    if (stationIndex < kStations.length) {
      setStation(first.id, stationIndex, kStations[stationIndex]);
    }
  }

  /// マイページでホーム駅が変更されたとき、座標付きで自分の駅を更新する（kStations外対応）
  void setHomeStationWithCoords(String stationName, double lat, double lng) {
    if (state.participants.isEmpty) return;
    final first = state.participants.first;
    setStationWithCoords(first.id, stationName, lat, lng);
  }

  /// 参加者の上限（自分 + 友達A〜H = 9人）。全生成経路で共通の不変条件。
  static const _maxParticipants = 9;

  /// 自分 + 友達A〜H = 最大9人。N人目以降の汎用「参加者N」は使わない。
  static const _friendNamePool = [
    '友達A', '友達B', '友達C', '友達D',
    '友達E', '友達F', '友達G', '友達H',
  ];

  void addParticipant() {
    // 上限9人のハードガード（自分 + 友達A〜H）。改名でプール名が空いても
    // 件数で打ち止める。UI の length<9 に頼らずデータ層で不変条件を担保する。
    if (state.participants.length >= _maxParticipants) return;
    // IDは現在の最大IDより1大きい値を使用（削除後の重複を防ぐ）
    final maxId = state.participants
        .map((p) => int.tryParse(p.id) ?? 0)
        .fold(0, (a, b) => a > b ? a : b);
    final newId = maxId + 1;
    // 既存参加者名と被らない最初の候補を採用。
    // （削除→追加で同じ名前が再生成される問題を防ぎ、MidpointService の
    //  participantTimes が名前キーで衝突しないようにする）
    final used = state.participants.map((p) => p.name).toSet();
    final freeName = _friendNamePool.firstWhere(
      (n) => !used.contains(n),
      orElse: () => '',
    );
    if (freeName.isEmpty) return; // 上限超過 or 全候補が使用済み
    state = state.copyWith(
      participants: [
        ...state.participants,
        Participant(id: '$newId', name: freeName),
      ],
    );
  }

  void removeParticipant(String id) {
    if (state.participants.length <= 1) return;
    state = state.copyWith(
      participants: state.participants.where((p) => p.id != id).toList(),
    );
  }

  /// 名前を更新。空文字や前後空白の正規化と、他参加者と被らない一意化を行う。
  /// 既に同じ名前が他参加者にある場合は末尾に " (2)", " (3)" を付与して一意にする。
  /// 重複名のままだと MidpointService の participantTimes が名前キーで衝突して
  /// 移動時間表示・スコアが壊れるため、データ層で一意性を担保する。
  void updateParticipantName(String id, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      // 空文字はそのまま保存（自動デフォルト名で表示される側で吸収）
      state = state.copyWith(
        participants: state.participants
            .map((p) => p.id == id ? p.copyWith(name: '') : p)
            .toList(),
      );
      return;
    }
    final others = state.participants.where((p) => p.id != id).map((p) => p.name).toSet();
    var unique = trimmed;
    var suffix = 2;
    while (others.contains(unique)) {
      unique = '$trimmed ($suffix)';
      suffix++;
    }
    state = state.copyWith(
      participants: state.participants
          .map((p) => p.id == id ? p.copyWith(name: unique) : p)
          .toList(),
    );
  }

  void setStation(String id, int stationIndex, String stationName) {
    final (lat, lng) = kStationLatLng[stationIndex];
    state = state.copyWith(
      participants: state.participants.map((p) {
        return p.id == id
            ? p.copyWith(
                stationIndex: stationIndex,
                stationName: stationName,
                lat: lat,
                lng: lng,
              )
            : p;
      }).toList(),
      hasCalculated: false,
      clearCentroid: true,
    );
  }

  /// kStations に含まれない駅を名前+座標で設定（全駅検索対応）
  void setStationWithCoords(
      String id, String stationName, double lat, double lng) {
    final idx = _nearestStation(lat, lng);
    state = state.copyWith(
      participants: state.participants.map((p) {
        return p.id == id
            ? p.copyWith(
                stationIndex: idx,
                stationName: stationName,
                lat: lat,
                lng: lng,
              )
            : p;
      }).toList(),
      hasCalculated: false,
      clearCentroid: true,
    );
  }

  /// 地図タップで緯度経度を直接指定（最寄り駅を自動判定）
  void setLocationDirect(String id, double lat, double lng) {
    final idx = _nearestStation(lat, lng);
    state = state.copyWith(
      participants: state.participants.map((p) {
        return p.id == id
            ? p.copyWith(
                stationIndex: idx,
                stationName: kStations[idx],
                lat: lat,
                lng: lng,
              )
            : p;
      }).toList(),
      hasCalculated: false,
      clearCentroid: true,
    );
  }

  int _nearestStation(double lat, double lng) {
    return LocationService.nearestStationIndex(lat, lng);
  }

  void clearStation(String id) {
    state = state.copyWith(
      participants: state.participants.map((p) => p.id == id ? p.clearStation() : p).toList(),
      hasCalculated: false,
    );
  }

  void setOccasion(Occasion o) {
    state = state.copyWith(occasion: o);
  }

  void setGroupRelation(String? relation) {
    state = state.copyWith(
      groupRelation: relation,
      clearGroupRelation: relation == null,
    );
  }

  void setTimeSlot(TimeSlot t) {
    state = state.copyWith(timeSlot: t);
  }

  void setMaxBudget(int budget) {
    // 改善5: サーバーサイド条件変更は駅別キャッシュを無効化
    state = state.copyWith(
        maxBudget: budget,
        restaurantCache: const <String, List<Restaurant>>{});
  }

  void setDate(DateTime? date) {
    state = date == null
        ? state.copyWith(clearDate: true)
        : state.copyWith(selectedDate: date);
  }

  Future<void> calculate() async {
    if (!state.canCalculate) return;
    state = state.copyWith(isCalculating: true, clearError: true, loadingMessage: '移動時間を計算中...');

    try {
      List<MeetingPoint> results;
      (double, double)? centroid;
      double? geoCentLat, geoCentLng;

      if (state.isSinglePersonSearch) {
        // 1 人時: 参加者の駅をそのまま集合地点として扱い、移動時間計算をスキップ
        final p = state.participants.first;
        final lat = p.lat;
        final lng = p.lng;
        final stationName = p.stationName ??
            (p.stationIndex != null && p.stationIndex! < kStations.length
                ? kStations[p.stationIndex!]
                : '');
        if (lat == null || lng == null || stationName.isEmpty) {
          state = state.copyWith(
            isCalculating: false,
            errorMessage: '駅情報が不完全です',
            clearLoadingMessage: true,
          );
          return;
        }
        results = [
          MeetingPoint(
            stationIndex: p.stationIndex ?? -1,
            stationName: stationName,
            stationEmoji: p.stationIndex != null && p.stationIndex! < kStationEmojis.length
                ? kStationEmojis[p.stationIndex!]
                : '🚉',
            lat: lat,
            lng: lng,
            totalMinutes: 0,
            maxMinutes: 0,
            minMinutes: 0,
            averageMinutes: 0,
            fairnessScore: 1.0,
            overallScore: 1.0,
            participantTimes: const {},
            stdDev: 0,
            reason: null,
          ),
        ];
        centroid = (lat, lng);
      } else {
        results = MidpointService.calculate(
          state.participants,
          preferMajorStations: state.preferMajorStations,
        );
        state = state.copyWith(loadingMessage: 'ちょうどいい場所を探しています...');
        // Uber Eats式: 交通最適駅の座標を集合地点として使用
        centroid = MidpointService.calcCentroid(state.participants, meetingPoints: results);

        // 地理的重心（参加者座標の単純平均）
        final located = state.participants.where((p) => p.lat != null && p.lng != null).toList();
        if (located.length >= 2) {
          geoCentLat = located.map((p) => p.lat!).reduce((a, b) => a + b) / located.length;
          geoCentLng = located.map((p) => p.lng!).reduce((a, b) => a + b) / located.length;
        }
      }

      List<Restaurant> hotpepperRestaurants = [];
      if (centroid != null) {
        state = state.copyWith(loadingMessage: 'お店を検索中...');

        // カテゴリが1つだけ選択されていればHotpepperのジャンルコードに変換（サーバーサイド絞り込み）
        final selectedGenre = state.restaurantCategories.length == 1
            ? HotpepperService.categoryToGenreCode(state.restaurantCategories.first)
            : null;

        // Hotpepper API が未設定なら検索不可
        if (ApiConfig.hotpepperApiKey.isEmpty) {
          state = state.copyWith(
            isCalculating: false,
            errorMessage: '検索APIキーが設定されていません',
            clearLoadingMessage: true,
          );
          return;
        }

        // Check Firebase cache first（ジャンルコードをキーに含める）
        developer.log(
          '[Search] centroid: (${centroid.$1}, ${centroid.$2}), genre: $selectedGenre',
          name: 'SearchNotifier',
        );
        final cached = await RestaurantCacheService.get(
          centroid.$1,
          centroid.$2,
          genre: selectedGenre,
          maxBudget: state.maxBudget,
          privateRoom: state.showPrivateRoom,
          freeDrink: state.showFreeDrink,
          lunch: state.occasion.filterLunch || state.timeSlot == TimeSlot.lunch,
        );
        developer.log(
          '[Search] cache: ${cached?.length ?? "null"}件',
          name: 'SearchNotifier',
        );
        if (cached != null && cached.isNotEmpty) {
          hotpepperRestaurants = cached;
        } else {
          // Hotpepper と Google Places を並列取得してマージする。
          // Hotpepper: 有料掲載店のみ・詳細フィルタ可（個室/飲み放題/予算）
          // Google Places: 全店舗網羅・日本特有フィルタ不可・有料API
          // 両方のお店を同時に見せるための設計。
          // 監査E-1対応: 失敗は個別catchで縮退（両方失敗かつ0件のみエラー扱い）。
          // コスト圧縮②: HP(無料)を先に取得し、薄い時だけGoogle(有料)を追加。
          var hpFailed = false;
          var gpFailed = false;
          List<Restaurant> hpList = const [];
          try {
            hpList = await HotpepperService.searchNearCentroid(
              apiKey: ApiConfig.hotpepperApiKey,
              lat: centroid.$1,
              lng: centroid.$2,
              genre: selectedGenre,
              maxBudget: state.maxBudget,
              privateRoom: state.showPrivateRoom,
              freeDrink: state.showFreeDrink,
              lunch: state.occasion.filterLunch || state.timeSlot == TimeSlot.lunch,
            );
          } catch (e) {
            hpFailed = true;
            developer.log('[Search] Hotpepper失敗: $e', name: 'SearchNotifier');
          }
          List<Restaurant> gpList = const [];
          if (shouldFetchGoogle(hpFailed: hpFailed, hpCount: hpList.length)) {
            try {
              gpList = await GooglePlacesService.searchNearby(
                apiKey: ApiConfig.placesApiKey,
                lat: centroid.$1,
                lng: centroid.$2,
                category: state.restaurantCategories.length == 1
                    ? state.restaurantCategories.first
                    : null,
              );
            } catch (e) {
              gpFailed = true;
              developer.log('[Search] GooglePlaces失敗: $e', name: 'SearchNotifier');
            }
          }
          hotpepperRestaurants = _mergeRestaurants(hpList, gpList);
          if (hotpepperRestaurants.isEmpty && (hpFailed || gpFailed)) {
            // 通信失敗由来の0件 → エラーとして提示（負のキャッシュも作らない）
            state = state.copyWith(
              isCalculating: false,
              errorMessage: 'お店の取得に失敗しました。通信状況を確認してください。',
              clearLoadingMessage: true,
            );
            return;
          }

          // v1.0.9+4: RatingEnrichment（Google Places Text Search 経由の
          // ★評価補完）を全廃。★表示自体を UI から撤去し、Hotpepper origin
          // の店は写真もプレースホルダーで運用する方針に変更。
          // Google origin の店は searchNearby が返した rating データを
          // スコアリングに使うのみで、UI には出さない。
          // 1検索あたり Text Search 3コール (¥14) を恒久的に削減。

          // Firestore キャッシュへ保存（fire-and-forget）。
          // バグ2対応: 片側APIでも失敗していたら保存しない（不完全な結果を30日固定しない）
          if (hotpepperRestaurants.isNotEmpty && !hpFailed && !gpFailed) {
            RestaurantCacheService.set(centroid.$1, centroid.$2,
                    hotpepperRestaurants,
                    genre: selectedGenre,
                    maxBudget: state.maxBudget,
                    privateRoom: state.showPrivateRoom,
                    freeDrink: state.showFreeDrink,
                    lunch: state.occasion.filterLunch ||
                        state.timeSlot == TimeSlot.lunch)
                .ignore();
          }
        }
      }

      // Build cache — already fetched for the centroid/best point
      final cache = <String, List<Restaurant>>{};
      if (results.isNotEmpty) {
        cache[results.first.stationName] = hotpepperRestaurants;
      }

      // コスト削減: 2〜5位のプリフェッチを廃止。
      // 旧仕様: 4駅 × (Hotpepper + Google Places) = 4-8 API call/検索
      // 新仕様: ユーザーが該当タブをタップした時のみ取得
      //  （selectMeetingPointAndFetch がキャッシュ込みで処理）。
      // タブ切替時は数百ms ロード表示が出るが、コスト 75% 削減を優先。
      await NotificationService.recordSearch();

      // Firestoreに検索ログを記録（Aimachi指数ランキング用）
      if (results.isNotEmpty) {
        final bestStation = results.first;
        unawaited(AnalyticsService.logSearch(
          stationName: bestStation.stationName,
          stationIndex: bestStation.stationIndex,
          participantCount: state.participants.length,
        ));
      }

      state = state.copyWith(
        isCalculating: false,
        hasCalculated: true,
        results: results,
        selectedMeetingPoint: results.isNotEmpty ? results.first : null,
        centroidLat: centroid?.$1,
        centroidLng: centroid?.$2,
        geoCentroidLat: geoCentLat,
        geoCentroidLng: geoCentLng,
        hotpepperRestaurants: hotpepperRestaurants,
        restaurantCache: cache,
        clearError: true,
        clearLoadingMessage: true,
      );
    } on SocketException catch (e) {
      developer.log(
        'SearchNotifier: ネットワークエラー - ${e.runtimeType}',
        name: 'SearchNotifier',
        error: e,
      );
      state = state.copyWith(
        isCalculating: false,
        errorMessage: 'オフラインです。ネット接続を確認してください。',
        clearLoadingMessage: true,
      );
    } on TimeoutException catch (e) {
      developer.log(
        'SearchNotifier: タイムアウト - ${e.runtimeType}',
        name: 'SearchNotifier',
        error: e,
      );
      state = state.copyWith(
        isCalculating: false,
        errorMessage: '通信がタイムアウトしました。もう一度お試しください。',
        clearLoadingMessage: true,
      );
    } catch (e) {
      developer.log(
        'SearchNotifier: calculate failed - ${e.runtimeType}',
        name: 'SearchNotifier',
        error: e,
      );
      state = state.copyWith(
        isCalculating: false,
        errorMessage: 'エラーが発生しました。もう一度お試しください。',
        clearLoadingMessage: true,
      );
    }
  }

  void selectMeetingPoint(MeetingPoint point) {
    state = state.copyWith(selectedMeetingPoint: point);
  }

  /// タブ取得のレース対策（バグ6）: 最後に開始した取得だけが表示を更新できる
  int _tabFetchGeneration = 0;

  Future<void> selectMeetingPointAndFetch(MeetingPoint point,
      {bool forceRefresh = false}) async {
    final generation = ++_tabFetchGeneration;
    // バグ5対応: 失敗時にロールバックするため、変更前の表示状態を控える
    final prevPoint = state.selectedMeetingPoint;
    final prevLat = state.centroidLat;
    final prevLng = state.centroidLng;
    // 選択中駅の座標を centroid として更新する
    // （distanceKm・scoreRestaurants の基準点を選択駅に合わせる）
    final lat = point.lat;
    final lng = point.lng;

    // Check cache first — instant if cached（forceRefresh=false のときのみ）
    if (!forceRefresh && state.restaurantCache.containsKey(point.stationName)) {
      state = state.copyWith(
        selectedMeetingPoint: point,
        hotpepperRestaurants: state.restaurantCache[point.stationName]!,
        centroidLat: lat,
        centroidLng: lng,
        clearError: true, // バグ10対応: 成功経路で前のエラーバナーを消す
      );
      return; // instant, no network call
    }

    // Not cached — fetch with loading indicator
    state = state.copyWith(
      selectedMeetingPoint: point,
      centroidLat: lat,
      centroidLng: lng,
      isCalculating: true,
    );
    try {
      if (ApiConfig.hotpepperApiKey.isEmpty) {
        state = state.copyWith(
          isCalculating: false,
          errorMessage: '検索APIキーが設定されていません',
        );
        return;
      }
      // カテゴリが1つだけ選択されていればサーバーサイド絞り込み
      final selectedGenre = state.restaurantCategories.length == 1
          ? HotpepperService.categoryToGenreCode(state.restaurantCategories.first)
          : null;
      // Hotpepper と Google Places を並列取得してマージ
      var hpFailed = false;
      var gpFailed = false;
      List<Restaurant> hpList = const [];
      try {
        hpList = await HotpepperService.searchNearCentroid(
          apiKey: ApiConfig.hotpepperApiKey,
          lat: lat,
          lng: lng,
          genre: selectedGenre,
          maxBudget: state.maxBudget,
          privateRoom: state.showPrivateRoom,
          freeDrink: state.showFreeDrink,
          lunch: state.occasion.filterLunch || state.timeSlot == TimeSlot.lunch,
        );
      } catch (e) {
        hpFailed = true;
        developer.log('[TabFetch] Hotpepper失敗: $e', name: 'SearchNotifier');
      }
      // コスト圧縮②: HPが薄い時だけGoogleを追加
      List<Restaurant> gpList = const [];
      if (shouldFetchGoogle(hpFailed: hpFailed, hpCount: hpList.length)) {
        try {
          gpList = await GooglePlacesService.searchNearby(
            apiKey: ApiConfig.placesApiKey,
            lat: lat,
            lng: lng,
            category: state.restaurantCategories.length == 1
                ? state.restaurantCategories.first
                : null,
          );
        } catch (e) {
          gpFailed = true;
          developer.log('[TabFetch] GooglePlaces失敗: $e', name: 'SearchNotifier');
        }
      }
      final restaurants = _mergeRestaurants(hpList, gpList);
      if (restaurants.isEmpty && (hpFailed || gpFailed)) {
        // 監査E-1/D-1対応: 失敗由来の0件はエラー提示し、負のキャッシュを作らない
        // バグ5対応: 表示状態を取得前にロールバック（前の駅の店を新駅として見せない）
        state = state.copyWith(
          isCalculating: false,
          errorMessage: 'お店の取得に失敗しました。通信状況を確認してください。',
          selectedMeetingPoint: prevPoint,
          centroidLat: prevLat,
          centroidLng: prevLng,
        );
        return;
      }
      // バグ6対応: 自分より新しい取得が始まっていたら表示を触らない（後着の上書き禁止）
      if (generation != _tabFetchGeneration) return;
      // バグ8/9対応: 両API成功時のみキャッシュ（正常0件も含めて保存し、
      // 「キャッシュに無い=取得中」という誤推論で永久スケルトンにならないようにする）。
      // 部分失敗時は保存しない=次回タップで自動再試行。
      final newCache = Map<String, List<Restaurant>>.from(state.restaurantCache);
      if (!hpFailed && !gpFailed) {
        newCache[point.stationName] = restaurants;
      }
      state = state.copyWith(
        hotpepperRestaurants: restaurants,
        restaurantCache: newCache,
        isCalculating: false,
        clearError: true, // バグ10対応
      );
    } on SocketException catch (e) {
      developer.log(
        'SearchNotifier: selectMeetingPointAndFetch ネットワークエラー - ${e.runtimeType}',
        name: 'SearchNotifier',
        error: e,
      );
      state = state.copyWith(
        isCalculating: false,
        errorMessage: 'オフラインです。ネット接続を確認してください。',
        selectedMeetingPoint: prevPoint, // バグ5対応: ロールバック
        centroidLat: prevLat,
        centroidLng: prevLng,
      );
    } on TimeoutException catch (e) {
      developer.log(
        'SearchNotifier: selectMeetingPointAndFetch タイムアウト - ${e.runtimeType}',
        name: 'SearchNotifier',
        error: e,
      );
      state = state.copyWith(
        isCalculating: false,
        errorMessage: '通信がタイムアウトしました。もう一度お試しください。',
        selectedMeetingPoint: prevPoint, // バグ5対応: ロールバック
        centroidLat: prevLat,
        centroidLng: prevLng,
      );
    } catch (e) {
      developer.log(
        'SearchNotifier: selectMeetingPointAndFetch failed - ${e.runtimeType}',
        name: 'SearchNotifier',
        error: e,
      );
      state = state.copyWith(
        isCalculating: false,
        errorMessage: 'エラーが発生しました。もう一度お試しください。',
        selectedMeetingPoint: prevPoint, // バグ5対応: ロールバック
        centroidLat: prevLat,
        centroidLng: prevLng,
      );
    }
  }

  void toggleRestaurantCategory(String category) {
    final current = Set<String>.from(state.restaurantCategories);
    if (current.contains(category)) {
      current.remove(category);
    } else {
      current.add(category);
    }
    // カテゴリ変更時はFirebaseキャッシュを無効化するため検索結果もクリア
    state = state.copyWith(
      restaurantCategories: current,
      restaurantCache: const <String, List<Restaurant>>{},
    );
  }

  /// 結果画面の「ジャンルを絞り込み解除」ボタン用。
  /// 探す画面で設定した restaurantCategories と、結果画面のローカル絞り込み
  /// を合わせて解除することで、0 件時にリセットする導線として機能させる。
  void clearRestaurantCategories() {
    state = state.copyWith(clearCategory: true);
  }

  /// 0件時の救済（UX改善P1）: 絞り込み条件をすべて解除して再検索する。
  /// 対象: ジャンル・予算・個室・飲み放題・チェーン除外・予約可のみ。
  Future<void> clearAllFiltersAndRecalculate() async {
    state = state.copyWith(
      clearCategory: true,
      maxBudget: 0,
      showPrivateRoom: false,
      showFreeDrink: false,
      excludeChains: false,
      reservableOnly: false,
    );
    await calculate();
  }

  void setFemaleFriendly(bool value) {
    state = state.copyWith(showFemaleFriendly: value);
  }

  void setPrivateRoom(bool value) {
    // 改善5: サーバーサイド絞り込み条件の変更は駅別キャッシュを無効化
    // （旧条件で取得した結果をタブ切替で見せない。再検索で再取得される）
    state = state.copyWith(
        showPrivateRoom: value,
        restaurantCache: const <String, List<Restaurant>>{});
  }

  void setFreeDrink(bool value) {
    // 改善5: サーバーサイド絞り込み条件の変更は駅別キャッシュを無効化
    // （旧条件で取得した結果をタブ切替で見せない。再検索で再取得される）
    state = state.copyWith(
        showFreeDrink: value,
        restaurantCache: const <String, List<Restaurant>>{});
  }

  void setExcludeChains(bool value) {
    state = state.copyWith(excludeChains: value);
  }

  /// 予約可のみ表示のローカル絞り込みトグル
  void setReservableOnly(bool value) {
    state = state.copyWith(reservableOnly: value);
  }

  /// 集合時間を設定。null で解除。
  void setMeetingTime(TimeOfDay? time) {
    if (time == null) {
      state = state.copyWith(clearMeetingTime: true);
    } else {
      state = state.copyWith(selectedMeetingTime: time);
    }
  }

  void setPreferMajorStations(bool value) {
    state = state.copyWith(preferMajorStations: value);
  }

  void setSortOption(SortOption option) {
    state = state.copyWith(sortOption: option);
  }

  void startWithOccasion(Occasion o) {
    state = state.copyWith(occasion: o, hasCalculated: false);
  }

  void reset() {
    // nickname を single source of truth として反映（'自分' ハードコード撤廃）
    final nickname = ref.read(nicknameProvider);
    state = SearchState(
      participants: [
        Participant(
          id: '1',
          name: nickname.isEmpty ? '自分' : _clampNickname(nickname),
        ),
      ],
    );
  }

  Future<void> setParticipantsFromHistory(
    List<String> names, {
    List<String?> stations = const [],
    List<int?> stationIndices = const [],
    List<double?> lats = const [],
    List<double?> lngs = const [],
  }) async {
    // 上限9人のハードガード。9超過の保存グループ（旧データ・破損・将来仕様変更）
    // は先頭9件にクランプし、addParticipant と同じ不変条件をデータ層で統一する。
    final clamped =
        names.length > _maxParticipants ? names.take(_maxParticipants).toList() : names;
    // バグ16対応: 同名は " (2)" で一意化（updateParticipantName と同ポリシー）。
    // participantTimes は名前キーのため、同名のままだと移動時間が後勝ち上書きで消える。
    final seenNames = <String, int>{};
    final uniqueNames = clamped.map((n) {
      final count = (seenNames[n] ?? 0) + 1;
      seenNames[n] = count;
      return count == 1 ? n : '$n ($count)';
    }).toList();
    final participants = uniqueNames.asMap().entries.map((e) =>
      Participant(id: '${e.key + 1}', name: e.value),
    ).toList();
    state = state.copyWith(
      participants: participants,
      hasCalculated: false,
      clearCentroid: true,
    );
    // 保存された駅データを復元。
    // 優先順: (1) 実座標 lat/lng（最も正確）→ (2) kStations idx → (3) 駅名フォールバック。
    // 旧仕様で stationIndex に「最寄り kStations の代理値」が入っていたため、
    // 座標があれば常に座標経由で復元する（v1.0.7+）。
    for (int i = 0; i < participants.length; i++) {
      final lat = i < lats.length ? lats[i] : null;
      final lng = i < lngs.length ? lngs[i] : null;
      final sName = i < stations.length ? stations[i] : null;
      final kIdx = i < stationIndices.length ? stationIndices[i] : null;

      // (1) 座標が両方あれば setStationWithCoords で正確復元
      if (lat != null && lng != null && sName != null && sName.isNotEmpty) {
        setStationWithCoords(participants[i].id, sName, lat, lng);
        continue;
      }
      // (2) kStations idx のみあれば setStation
      if (kIdx != null && kIdx < kStations.length) {
        setStation(participants[i].id, kIdx, kStations[kIdx]);
        continue;
      }
      // (3) 駅名から kStations を逆引き
      if (sName != null) {
        final idx = kStations.indexOf(sName);
        if (idx != -1) setStation(participants[i].id, idx, sName);
      }
    }
    // 自分（先頭参加者）に駅が設定されていない場合はホーム駅を適用
    if (state.participants.isEmpty) return;
    final first = state.participants.first;
    if (first.stationIndex == null && first.stationName == null) {
      await _applyHomeStationTo(first.id); // バグ7対応: 座標優先で復元
    }
  }
}

/// Hotpepper と Google Places の検索結果をマージして重複を除去する。
/// Hotpepper の結果を優先（予約URL・個室などの詳細情報を持つため）し、
/// 同一店（名称＋おおよその座標）がある場合 Google 側は捨てる。
List<Restaurant> _mergeRestaurants(
  List<Restaurant> hotpepper,
  List<Restaurant> googlePlaces,
) {
  String key(Restaurant r) {
    final name = r.name.trim();
    // 座標を小数 3 桁（約 100m 粒度）に丸めて名前と組み合わせる
    final lat = r.lat?.toStringAsFixed(3) ?? '';
    final lng = r.lng?.toStringAsFixed(3) ?? '';
    return '$name|$lat|$lng';
  }

  final seen = <String>{};
  final merged = <Restaurant>[];
  for (final r in hotpepper) {
    if (seen.add(key(r))) merged.add(r);
  }
  for (final r in googlePlaces) {
    if (seen.add(key(r))) merged.add(r);
  }
  return merged;
}

final searchProvider = NotifierProvider<SearchNotifier, SearchState>(SearchNotifier.new);

int _priceSortKey(int priceAvg) => priceAvg == 0 ? 1 << 30 : priceAvg; // 0(不明)は最後尾へ
