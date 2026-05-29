import 'dart:developer' as developer;
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmap;
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/search_provider.dart';
import '../providers/ad_provider.dart';
import '../models/ad.dart';
import '../theme/app_theme.dart';
import '../data/station_data.dart';
import '../services/location_service.dart';
import '../providers/profile_provider.dart';
import '../config/secrets.dart';
import '../models/restaurant.dart';
import '../services/google_places_service.dart';
import 'restaurant_detail_screen.dart';

typedef NavigateCallback = void Function(int tabIndex, {Occasion? occasion});

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, this.onNavigate});
  final NavigateCallback? onNavigate;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final DraggableScrollableController _sheetCtrl =
      DraggableScrollableController();
  gmap.GoogleMapController? _mapController;
  // 最寄り駅に変換した座標（カメラ移動・ホーム駅自動設定に使用）
  gmap.LatLng? _nearestStationLatLng;
  // 生のGPS座標 — 「現在地から 800m 圏のお店検索」専用に保持。
  // 検索 API には GPS をそのまま渡すため、プライバシー観点で必要最小限の経路のみで使う。
  gmap.LatLng? _rawGpsLatLng;
  ProviderSubscription<HomeStationData?>? _homeStationSub;
  // マイページでホーム駅が変更されたとき用 — Offstage中でもアニメーション漏れを防ぐ
  gmap.LatLng? _pendingCameraLatLng;

  double _lastSize = 0;

  // 動的にボトムシートのスナップ位置を決める。
  // _sheetContentKey でコンテンツの実測高さを取り、画面高に対する比率を計算。
  // 計算前は静的フォールバック 0.65 を使う（ユーザー FB により段階的に拡張）。
  final GlobalKey _sheetContentKey = GlobalKey();
  double _expandedSnap = 0.65;

  // 近隣のおすすめ店舗 — 地図ピン表示に使う。_NearbyRecommendation から
  // コールバックで受け取り、build() でマーカーを生成する。
  List<Restaurant> _nearbyRestaurants = const [];

  // ピンをタップしたときに地図上部にプレビュー表示する店舗。
  // null のときは非表示。タップで詳細画面へ遷移する導線も兼ねる。
  Restaurant? _previewRestaurant;

  // 「位置情報を更新」ボタン用。タップでGPSを再取得し _NearbyRecommendation
  // を強制再フェッチさせるためのカウンタ。
  int _locationRefreshCounter = 0;
  bool _refreshing = false;

  /// GPS取得 → 最寄駅に変換 → 駅座標のみを保持
  /// 生の緯度経度は外部に露出しない
  /// [saveAsHome] = true のとき、ホーム駅として保存してマイページ・検索にも反映する
  void _updateToNearestStation(double lat, double lng, {bool saveAsHome = false}) {
    final idx = LocationService.nearestStationIndex(lat, lng);
    final (sLat, sLng) = kStationLatLng[idx];
    final stationLoc = gmap.LatLng(sLat, sLng);
    if (mounted) {
      setState(() {
        _nearestStationLatLng = stationLoc;
      });
      if (saveAsHome) _saveAsHomeStation(idx, sLat, sLng);
    }
  }

  /// 最寄駅をホーム駅としてSharedPreferences・プロバイダに保存する。
  /// ホーム駅が未設定のときのみ保存（手動設定を上書きしない）。
  /// 参加者の駅は変更しない（_autoFillHomeStation に任せる）。
  Future<void> _saveAsHomeStation(int idx, double lat, double lng) async {
    final prefs = await SharedPreferences.getInstance();
    // 既にホーム駅が設定されていれば上書きしない
    if (prefs.getInt('home_station') != null) return;
    await prefs.setInt('home_station', idx);
    await prefs.setString('home_station_name', kStations[idx]);
    await prefs.setDouble('home_station_lat', lat);
    await prefs.setDouble('home_station_lng', lng);
    if (!mounted) return;
    ref.read(homeStationProvider.notifier).state = idx;
    ref.read(homeStationDataProvider.notifier).state =
        HomeStationData(name: kStations[idx], lat: lat, lng: lng);
  }

  // Phase 1: getLastKnownPosition（即座）→ 最寄駅ピン表示
  // Phase 2: getCurrentPosition（バックグラウンド）→ より正確な最寄駅に更新
  Future<void> _fetchLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    developer.log('[GPS] serviceEnabled=$serviceEnabled', name: 'HomeScreen');
    if (!serviceEnabled) return;

    var permission = await Geolocator.checkPermission();
    developer.log('[GPS] permission(initial)=$permission', name: 'HomeScreen');
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      developer.log('[GPS] permission(after request)=$permission',
          name: 'HomeScreen');
    }
    if (permission != LocationPermission.always &&
        permission != LocationPermission.whileInUse) {
      return;
    }

    // Phase 1: キャッシュ位置を即座に取得 → 最寄駅に変換
    try {
      final last = await Geolocator.getLastKnownPosition();
      developer.log(
          '[GPS] lastKnown=${last?.latitude},${last?.longitude}',
          name: 'HomeScreen');
      if (last != null) {
        if (!mounted) return;
        setState(() => _rawGpsLatLng =
            gmap.LatLng(last.latitude, last.longitude));
        _updateToNearestStation(last.latitude, last.longitude);
      }
    } catch (e) {
      developer.log('[GPS] lastKnown error: $e', name: 'HomeScreen');
    }

    // Phase 2: バックグラウンドで精度の高い現在地を取得 → 最寄駅を再確定 → ホーム駅として保存
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.medium),
      ).timeout(const Duration(seconds: 10));
      developer.log('[GPS] current=${pos.latitude},${pos.longitude}',
          name: 'HomeScreen');
      if (!mounted) return;
      setState(
          () => _rawGpsLatLng = gmap.LatLng(pos.latitude, pos.longitude));
      _updateToNearestStation(pos.latitude, pos.longitude, saveAsHome: true);
      // ホーム駅が手動設定済みの場合はGPSによるカメラ移動をスキップする
      // （マイページで選択した駅のピンが画面外に押し出されるのを防ぐ）
      final existingHome = ref.read(homeStationDataProvider);
      if (existingHome == null && _nearestStationLatLng != null) {
        _mapController?.animateCamera(
          gmap.CameraUpdate.newLatLngZoom(_nearestStationLatLng!, 14.0),
        );
      }
    } catch (e) {
      developer.log('[GPS] current error: $e', name: 'HomeScreen');
    }
  }

  /// 右上「位置情報を更新」ボタンから呼ばれる。
  /// GPS を高精度で再取得し、地図カメラを現在地に移動、_NearbyRecommendation を
  /// 強制再フェッチする。同地点で連打されても確実に再検索する。
  Future<void> _refreshCurrentLocation() async {
    if (_refreshing) return;
    HapticFeedback.selectionClick();
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('位置情報サービスが OFF です')),
        );
      }
      return;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.always &&
        permission != LocationPermission.whileInUse) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('位置情報の権限がありません')),
        );
      }
      return;
    }

    if (mounted) setState(() => _refreshing = true);
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.high),
      ).timeout(const Duration(seconds: 10));
      if (!mounted) return;
      setState(() {
        _rawGpsLatLng = gmap.LatLng(pos.latitude, pos.longitude);
        _locationRefreshCounter++;
      });
      _updateToNearestStation(pos.latitude, pos.longitude);
      _mapController?.animateCamera(
        gmap.CameraUpdate.newLatLngZoom(
          gmap.LatLng(pos.latitude, pos.longitude),
          15.5,
        ),
      );
    } catch (e) {
      developer.log('[GPS] refresh error: $e', name: 'HomeScreen');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('現在地を取得できませんでした')),
        );
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  /// 位置設定アプリを開く（OS の位置情報サービス自体が OFF のとき用）。
  /// 戻ってきたら再取得を試みる。
  Future<void> _openLocationSettings() async {
    HapticFeedback.selectionClick();
    await Geolocator.openLocationSettings();
    // 少し待ってから再取得（ユーザーが ON にして戻ってくる前提）
    await Future.delayed(const Duration(milliseconds: 800));
    if (mounted) _fetchLocation();
  }


  void _onSheetChanged() {
    final size = _sheetCtrl.size;
    final snapPoints = [0.04, 0.09, _expandedSnap];
    for (final snap in snapPoints) {
      if ((_lastSize - snap).abs() > 0.01 && (size - snap).abs() < 0.01) {
        HapticFeedback.selectionClick();
        break;
      }
    }
    _lastSize = size;
  }

  /// ボトムシート内コンテンツの実測高さから expanded snap 比率を決める。
  /// post-frame で _sheetContentKey の RenderBox を取り、画面高で割って比率を出す。
  /// 推定が極端なときはフォールバック 0.45 を維持する。
  void _measureSheetContent() {
    final ctx = _sheetContentKey.currentContext;
    if (ctx == null) return;
    final box = ctx.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final screenH = MediaQuery.of(context).size.height;
    if (screenH <= 0) return;
    // コンテンツが過不足なく収まる高さ。
    // 「高さは良い」FB を保ちつつ「中でスクロールできない」を成立させるには、
    // sheet >= content +α が必須。content 末尾余白を別途削って content 自体を
    // 縮めることで sheet 全体も小さく見せる（中身が縮むと sheet も縮む）。
    final desired = (box.size.height + 16) / screenH;
    final clamped = desired.clamp(0.45, 0.85);
    if ((clamped - _expandedSnap).abs() > 0.01) {
      setState(() => _expandedSnap = clamped);
      // 既に展開状態ならそのまま新しい snap へ滑らかに遷移
      if (_sheetCtrl.isAttached && _sheetCtrl.size > 0.4) {
        _sheetCtrl.animateTo(
          clamped,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    }
  }

  /// SharedPreferences からホーム駅を読み込んで homeStationDataProvider を設定する。
  /// SettingsScreen._loadPrefs() と競合しないよう、未設定の場合のみ実行する。
  Future<void> _loadHomeStationIfNeeded() async {
    if (ref.read(homeStationDataProvider) != null) return;
    final prefs = await SharedPreferences.getInstance();
    final homeStation = prefs.getInt('home_station');
    if (homeStation == null) return;
    if (!mounted) return;
    final homeStationName = prefs.getString('home_station_name');
    final homeStationLat = prefs.getDouble('home_station_lat');
    final homeStationLng = prefs.getDouble('home_station_lng');
    double? lat = homeStationLat;
    double? lng = homeStationLng;
    String? name = homeStationName;
    if (lat == null || lng == null) {
      if (homeStation < kStationLatLng.length) {
        final fallback = kStationLatLng[homeStation];
        lat = fallback.$1;
        lng = fallback.$2;
      } else {
        return;
      }
    }
    name ??= homeStation < kStations.length ? kStations[homeStation] : '最寄り駅';
    if (!mounted) return;
    ref.read(homeStationProvider.notifier).state = homeStation;
    ref.read(homeStationDataProvider.notifier).state = HomeStationData(
      name: name, lat: lat, lng: lng,
    );
  }

  @override
  void initState() {
    super.initState();
    _sheetCtrl.addListener(_onSheetChanged);
    _fetchLocation();
    _loadHomeStationIfNeeded();
    // ホーム駅の変更を監視してカメラを移動（マーカーはbuild()内のwatchで自動更新）
    _homeStationSub = ref.listenManual<HomeStationData?>(homeStationDataProvider, (prev, next) {
      if (next == null) return;
      developer.log(
        '[HomeScreen] homeStationData変更: ${next.name} (${next.lat}, ${next.lng})',
        name: 'HomeScreen',
      );
      final target = gmap.LatLng(next.lat, next.lng);
      // カメラ移動を複数回リトライ（IndexedStackのOffstage対策）
      for (final delay in [300, 800, 1500]) {
        Future.delayed(Duration(milliseconds: delay), () {
          if (!mounted || _mapController == null) return;
          _mapController!.animateCamera(
            gmap.CameraUpdate.newLatLngZoom(target, 15.0),
          );
        });
      }
    });
  }

  @override
  void dispose() {
    _homeStationSub?.close();
    _sheetCtrl.removeListener(_onSheetChanged);
    _sheetCtrl.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final searchState = ref.watch(searchProvider);

    final hasResult = searchState.hasCentroid &&
        searchState.sortedRestaurants.isNotEmpty;
    final homeStationData = ref.watch(homeStationDataProvider);

    // ホーム駅が設定されている場合はそちらを優先
    final lat = homeStationData?.lat
        ?? searchState.centroidLat
        ?? _nearestStationLatLng?.latitude
        ?? 35.6812;
    final lng = homeStationData?.lng
        ?? searchState.centroidLng
        ?? _nearestStationLatLng?.longitude
        ?? 139.7671;

    // Google Maps SDK for iOS: $7/1,000 map loads.
    // $200/month free credit → ~28,500 loads/month.
    // API key should be restricted to iOS bundle ID `com.example.mannaka`
    // in Google Cloud Console → APIs & Services → Credentials.

    // Build Google Maps markers
    // - ホーム駅: 緑マーカー（位置の基準点）
    // - 近隣のおすすめ店: オレンジマーカー（タップで詳細画面へ）
    final gmapMarkers = <gmap.Marker>{};
    final effectiveHomeMarker = homeStationData != null
        ? gmap.Marker(
            markerId: const gmap.MarkerId('home_station'),
            position: gmap.LatLng(homeStationData.lat, homeStationData.lng),
            icon: gmap.BitmapDescriptor.defaultMarkerWithHue(
                gmap.BitmapDescriptor.hueGreen),
          )
        : null;
    if (effectiveHomeMarker != null) gmapMarkers.add(effectiveHomeMarker);
    for (final r in _nearbyRestaurants) {
      final lat = r.lat;
      final lng = r.lng;
      if (lat == null || lng == null) continue;
      gmapMarkers.add(
        gmap.Marker(
          markerId: gmap.MarkerId('nearby_${r.id}'),
          position: gmap.LatLng(lat, lng),
          icon: gmap.BitmapDescriptor.defaultMarkerWithHue(
              gmap.BitmapDescriptor.hueOrange),
          // タップでプレビューカード表示。さらにカードをタップで詳細画面へ。
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _previewRestaurant = r);
            _mapController?.animateCamera(
              gmap.CameraUpdate.newLatLng(gmap.LatLng(lat, lng)),
            );
          },
          // InfoWindow も保険として残す（タップでも同じ動作）
          infoWindow: gmap.InfoWindow(
            title: r.name,
            snippet: r.category,
            onTap: () {
              setState(() => _previewRestaurant = r);
            },
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // ─── 全画面地図 ───────────────────────────────────────
          Positioned.fill(
            child: gmap.GoogleMap(
              initialCameraPosition: gmap.CameraPosition(
                target: gmap.LatLng(lat, lng),
                zoom: homeStationData != null ? 15.0 : (hasResult ? 15.5 : 13.5),
              ),
              markers: gmapMarkers,
              myLocationEnabled: true,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              mapType: gmap.MapType.normal,
              onMapCreated: (controller) {
                _mapController = controller;
                // ホーム駅選択中 or 選択済みのとき、初期カメラをホーム駅に移動
                final pending = _pendingCameraLatLng;
                if (pending != null) {
                  _pendingCameraLatLng = null;
                  Future.microtask(() {
                    if (mounted) {
                      controller.animateCamera(
                        gmap.CameraUpdate.newLatLngZoom(pending, 14.5),
                      );
                    }
                  });
                } else {
                  final homeData = ref.read(homeStationDataProvider);
                  if (homeData != null && !ref.read(searchProvider).hasCentroid) {
                    Future.microtask(() {
                      if (mounted) {
                        controller.animateCamera(
                          gmap.CameraUpdate.newLatLngZoom(
                            gmap.LatLng(homeData.lat, homeData.lng), 14.5,
                          ),
                        );
                      }
                    });
                  }
                }
              },
            ),
          ),

          // ─── トップバー（浮き） ───────────────────────────────
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                  20, MediaQuery.of(context).padding.top + 10, 20, 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.55),
                    Colors.transparent,
                  ],
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.15),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Text(
                      'Aimachi',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  const Spacer(),
                  // 「位置情報を更新」ボタン — タップで現在地を再取得し、
                  // 地図を移動して周辺のお店を再検索する。
                  Material(
                    color: Colors.white.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(20),
                    elevation: 0,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: _refreshing ? null : _refreshCurrentLocation,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.15),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _refreshing
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor:
                                          AlwaysStoppedAnimation<Color>(
                                              AppColors.primary),
                                    ),
                                  )
                                : const Icon(
                                    Icons.my_location_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                            const SizedBox(width: 5),
                            const Text(
                              '現在地',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                                letterSpacing: -0.2,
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
          ),

          // ─── マスコットキャラ（全画面Stackで移動） ───────────
          Positioned.fill(
            child: _MascotButton(onNavigate: widget.onNavigate),
          ),

          // ─── ピンタップ時のお店プレビューカード ─────────────────
          // 地図上、ボトムシートの上に重ねて表示する。
          // カード本体タップ → 詳細画面、× タップ → 閉じる。
          if (_previewRestaurant != null)
            Positioned(
              left: 12,
              right: 12,
              top: MediaQuery.of(context).padding.top + 70,
              child: _NearbyPreviewCard(
                restaurant: _previewRestaurant!,
                onTap: () {
                  final r = _previewRestaurant!;
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => RestaurantDetailScreen(restaurant: r),
                    ),
                  );
                },
                onClose: () => setState(() => _previewRestaurant = null),
              ),
            ),

          // ─── Draggable Bottom Sheet ───────────────────────────
          // 高さは _expandedSnap で動的に決まる（_measureSheetContent で実測）。
          // 計算前の初期値は 0.45。コンテンツが描画された後で _expandedSnap が
          // 更新され、シートが滑らかに新しい高さに遷移する。
          DraggableScrollableSheet(
            controller: _sheetCtrl,
            initialChildSize: _expandedSnap,
            minChildSize: 0.04,
            maxChildSize: _expandedSnap,
            snap: true,
            snapSizes: [0.04, 0.09, _expandedSnap],
            builder: (ctx, scrollCtrl) {
              // 1 回描画させてからコンテンツ実測 → snap 更新。
              WidgetsBinding.instance
                  .addPostFrameCallback((_) => _measureSheetContent());
              return Container(
                decoration: const BoxDecoration(
                  color: Color(0xFFF7F7F7),
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(28)),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black26,
                        blurRadius: 16,
                        offset: Offset(0, -4)),
                  ],
                ),
                child: CustomScrollView(
                  controller: scrollCtrl,
                  // ClampingScrollPhysics に戻す。
                  // NeverScrollableScrollPhysics だとシート自体の折りたたみ（ドラッグで閉じる）
                  // も効かなくなるため。代わりに下のコンテンツ末尾余白を大幅に削って
                  // コンテンツがシート高さ内に収まるようにする → スクロール余地が消える。
                  physics: const ClampingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(
                        key: _sheetContentKey,
                        children: [
                          // ドラッグハンドル
                          const SizedBox(height: 10),
                          Container(
                            width: 36,
                            height: 4,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade300,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          // タイトル
                          const Padding(
                            padding: EdgeInsets.fromLTRB(20, 10, 20, 0),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'みんなが集まりやすい真ん中のお店を探そう',
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                    letterSpacing: -0.7,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 4),
                                // ─── メインCTA ─────────────────────
                                Semantics(
                                  label: '真ん中のお店を探す',
                                  button: true,
                                  child: GestureDetector(
                                    onTap: () {
                                      HapticFeedback.mediumImpact();
                                      widget.onNavigate?.call(1);
                                    },
                                    child: Container(
                                      width: double.infinity,
                                      height: 56,
                                      decoration: BoxDecoration(
                                        color: AppColors.primary,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: const Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.people_alt_rounded,
                                              color: Colors.white, size: 20),
                                          SizedBox(width: 8),
                                          Text(
                                            '真ん中のお店を探す',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: -0.3,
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
                          // ─── 現在地周辺のおすすめ ─────────────
                          // 「集まりの種類を選んでください」+ OccasionGrid を撤去し、
                          // 位置情報が取れている場合は現在地周辺で Google 評価順に
                          // 表示する。カテゴリチップで絞り込める。
                          const SizedBox(height: 16),
                          _NearbyRecommendation(
                            // 生 GPS を最優先（実際の現在地から 800m 圏で検索）。
                            // GPS が無いときのみ最寄駅 / ホーム駅にフォールバック。
                            lat: _rawGpsLatLng?.latitude ??
                                _nearestStationLatLng?.latitude ??
                                homeStationData?.lat,
                            lng: _rawGpsLatLng?.longitude ??
                                _nearestStationLatLng?.longitude ??
                                homeStationData?.lng,
                            refreshSignal: _locationRefreshCounter,
                            onOpenLocationSettings: _openLocationSettings,
                            onResultsChanged: (list) {
                              if (!mounted) return;
                              setState(() => _nearbyRestaurants = list);
                            },
                          ),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}



// ─── 現在地周辺のおすすめ（Google 評価順） ─────────────────────────────────
//
// 位置情報（GPS or ホーム駅）がある場合に、その座標周辺で Google Places を
// 呼んで評価順に表示する。カテゴリチップで絞り込み可能。
//
// コスト最適化: state にキャッシュして、ホーム表示中の再フェッチを避ける。
// （タブ切替で home が rebuild されても state は維持される）

class _NearbyRecommendation extends ConsumerStatefulWidget {
  const _NearbyRecommendation({
    required this.lat,
    required this.lng,
    required this.refreshSignal,
    required this.onOpenLocationSettings,
    required this.onResultsChanged,
  });
  final double? lat;
  final double? lng;
  // 「位置情報を更新」ボタンから増えるカウンタ。値の変化を検出して強制再フェッチする。
  final int refreshSignal;
  // 位置情報サービスがOFFのときに設定アプリへ飛ばすコールバック
  final VoidCallback onOpenLocationSettings;
  // 取得した店舗リストを親に通知する。親は地図ピンとして描画する。
  final ValueChanged<List<Restaurant>> onResultsChanged;

  @override
  ConsumerState<_NearbyRecommendation> createState() =>
      _NearbyRecommendationState();
}

class _NearbyRecommendationState extends ConsumerState<_NearbyRecommendation> {
  // 「すべて」+ よく使う 6 ジャンル（探す画面のチップ初期表示と揃える）
  static const _categories = [
    null,
    '居酒屋',
    'カフェ',
    '焼肉',
    'イタリアン',
    '和食',
    '韓国料理',
  ];

  String? _selected; // null = すべて
  // キャッシュ: 同じ (lat,lng,category) でフェッチを再実行しない
  String? _lastKey;
  List<Restaurant> _results = const [];
  bool _loading = false;

  String _keyFor(double lat, double lng, String? cat) =>
      '${lat.toStringAsFixed(3)}_${lng.toStringAsFixed(3)}_${cat ?? ''}';

  Future<void> _fetch() async {
    final lat = widget.lat;
    final lng = widget.lng;
    if (lat == null || lng == null) return;
    final key = _keyFor(lat, lng, _selected);
    if (key == _lastKey) return;
    setState(() => _loading = true);
    final apiKey = Secrets.placesApiKey;
    try {
      final list = await GooglePlacesService.searchNearby(
        apiKey: apiKey,
        lat: lat,
        lng: lng,
        radiusMeters: 800,
        category: _selected,
      );
      list.sort((a, b) => (b.rating ?? 0).compareTo(a.rating ?? 0));
      if (!mounted) return;
      setState(() {
        _results = list;
        _lastKey = key;
      });
      // 親に通知して地図ピンとして描画させる（最大 10 件）
      widget.onResultsChanged(list.take(10).toList());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetch());
  }

  @override
  void didUpdateWidget(_NearbyRecommendation oldWidget) {
    super.didUpdateWidget(oldWidget);
    final refreshed = oldWidget.refreshSignal != widget.refreshSignal;
    if (oldWidget.lat != widget.lat ||
        oldWidget.lng != widget.lng ||
        refreshed) {
      // 位置情報が null になった場合は親側の地図ピンもクリアする
      if (widget.lat == null || widget.lng == null) {
        widget.onResultsChanged(const []);
      } else {
        // ボタンからの強制更新では同地点でも再フェッチさせるためキャッシュキーを破棄
        if (refreshed) _lastKey = null;
        _fetch();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.lat == null || widget.lng == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Material(
          color: AppColors.primaryLight,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: widget.onOpenLocationSettings,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.primaryBorder),
              ),
              child: Row(
                children: [
                  const Icon(Icons.location_on_outlined,
                      size: 22, color: AppColors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          '位置情報を ON にしてください',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'タップして設定を開く・周辺のおすすめのお店を表示します',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded,
                      size: 20, color: AppColors.primary),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            '現在地周辺のおすすめ',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 8),
        // カテゴリチップ
        SizedBox(
          height: 32,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, i) {
              final c = _categories[i];
              final selected = c == _selected;
              return GestureDetector(
                onTap: () {
                  if (_selected == c) return;
                  setState(() => _selected = c);
                  _fetch();
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.primary
                        : AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: selected
                          ? AppColors.primary
                          : const Color(0xFFD1D5DB),
                    ),
                  ),
                  child: Text(
                    c ?? 'すべて',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        // 結果リスト（横スクロールの薄いカード列）
        SizedBox(
          height: 110,
          child: _loading
              ? const Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : _results.isEmpty
                  ? Center(
                      child: Text(
                        '近くにおすすめが見つかりませんでした',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    )
                  : ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding:
                          const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _results.length.clamp(0, 10),
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (_, i) {
                        final r = _results[i];
                        return _NearbyCard(restaurant: r);
                      },
                    ),
        ),
      ],
    );
  }
}

class _NearbyCard extends StatelessWidget {
  const _NearbyCard({required this.restaurant});
  final Restaurant restaurant;

  @override
  Widget build(BuildContext context) {
    final r = restaurant;
    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => RestaurantDetailScreen(restaurant: r),
          ),
        );
      },
      child: Container(
        width: 180,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              r.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                height: 1.2,
              ),
            ),
            Row(
              children: [
                const Icon(Icons.star_rounded,
                    size: 14, color: Color(0xFFF5B301)),
                const SizedBox(width: 2),
                Text(
                  (r.rating ?? 0).toStringAsFixed(1),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (r.reviewCount > 0) ...[
                  const SizedBox(width: 3),
                  Text(
                    '(${r.reviewCount})',
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
                const Spacer(),
                Text(
                  r.category,
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─── ピンタップ時に出すプレビューカード ────────────────────────────────────
// 画像・店名・カテゴリ・★評価・住所をリッチに表示し、カードタップで詳細画面へ。
class _NearbyPreviewCard extends StatelessWidget {
  const _NearbyPreviewCard({
    required this.restaurant,
    required this.onTap,
    required this.onClose,
  });
  final Restaurant restaurant;
  final VoidCallback onTap;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final r = restaurant;
    return Material(
      elevation: 8,
      borderRadius: BorderRadius.circular(16),
      color: Colors.white,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
          child: Row(
            children: [
              // サムネ画像（無いときはカテゴリアイコン）
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: (r.imageUrl != null && r.imageUrl!.isNotEmpty)
                      ? Image.network(
                          r.imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            color: AppColors.primaryLight,
                            alignment: Alignment.center,
                            child: const Icon(Icons.restaurant_rounded,
                                color: AppColors.primary, size: 28),
                          ),
                        )
                      : Container(
                          color: AppColors.primaryLight,
                          alignment: Alignment.center,
                          child: const Icon(Icons.restaurant_rounded,
                              color: AppColors.primary, size: 28),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      r.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(Icons.star_rounded,
                            size: 14, color: Color(0xFFF5B301)),
                        const SizedBox(width: 2),
                        Text(
                          (r.rating ?? 0).toStringAsFixed(1),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (r.reviewCount > 0) ...[
                          const SizedBox(width: 3),
                          Text(
                            '(${r.reviewCount})',
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ],
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            r.category,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (r.address.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        r.address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Row(
                      children: const [
                        Text(
                          '詳細を見る',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        SizedBox(width: 2),
                        Icon(Icons.chevron_right_rounded,
                            size: 14, color: AppColors.primary),
                      ],
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onClose();
                },
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.close_rounded,
                      size: 18, color: AppColors.textTertiary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── マスコットキャラクター ────────────────────────────────────────────────
class _MascotButton extends StatefulWidget {
  const _MascotButton({this.onNavigate});
  final NavigateCallback? onNavigate;

  @override
  State<_MascotButton> createState() => _MascotButtonState();
}

class _MascotButtonState extends State<_MascotButton>
    with TickerProviderStateMixin {
  late final AnimationController _blinkCtrl;
  late final Animation<double> _blinkAnim;
  late AnimationController _wanderCtrl;
  late Animation<double> _wanderX;
  late Animation<double> _wanderY;

  double _posX = -1;
  double _posY = -1;
  double _fromX = 0;
  double _fromY = 0;
  double _toX = 0;
  double _toY = 0;
  bool _dragging = false;
  bool _pauseWander = false;

  static const _size = 70.0;

  @override
  void initState() {
    super.initState();

    _blinkCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 120));
    _blinkAnim = Tween<double>(begin: 1.0, end: 0.05).animate(
      CurvedAnimation(parent: _blinkCtrl, curve: Curves.easeInOut),
    );
    _scheduleBlink();

    _wanderCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 3000));
    _wanderX = Tween<double>(begin: 0, end: 0).animate(_wanderCtrl);
    _wanderY = Tween<double>(begin: 0, end: 0).animate(_wanderCtrl);
    _wanderCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_pauseWander && mounted) {
        _pickNewTarget();
      }
    });
  }

  void _initPositionIfNeeded(double screenW, double screenH) {
    if (_posX < 0) {
      _posX = screenW - _size - 20;
      _posY = (screenH - _size) / 2;
      _fromX = _posX;
      _fromY = _posY;
      _toX = _posX;
      _toY = _posY;
      Future.delayed(const Duration(milliseconds: 500), _pickNewTarget);
    }
  }

  void _pickNewTarget() {
    if (!mounted || _pauseWander) return;
    final screenW = MediaQuery.of(context).size.width;
    final screenH = MediaQuery.of(context).size.height;
    final rng = math.Random();
    final currentX = _wanderCtrl.isAnimating ? _wanderX.value : _toX;
    final currentY = _wanderCtrl.isAnimating ? _wanderY.value : _toY;
    _fromX = currentX;
    _fromY = currentY;
    _toX = (_fromX + (rng.nextDouble() - 0.5) * 120).clamp(0.0, screenW - _size);
    _toY = (_fromY + (rng.nextDouble() - 0.5) * 100).clamp(screenH * 0.12, screenH * 0.82 - _size - 8);
    _wanderX = Tween<double>(begin: _fromX, end: _toX).animate(
      CurvedAnimation(parent: _wanderCtrl, curve: Curves.easeInOut),
    );
    _wanderY = Tween<double>(begin: _fromY, end: _toY).animate(
      CurvedAnimation(parent: _wanderCtrl, curve: Curves.easeInOut),
    );
    _wanderCtrl.forward(from: 0);
  }

  void _scheduleBlink() {
    Future.delayed(Duration(seconds: 3 + math.Random().nextInt(4)), () {
      if (!mounted) return;
      _blinkCtrl.forward().then((_) {
        if (!mounted) return;
        _blinkCtrl.reverse();
      }).then((_) {
        if (!mounted) return;
        Future.delayed(const Duration(milliseconds: 100), () {
          if (!mounted) return;
          _blinkCtrl.forward().then((_) {
            if (!mounted) return;
            _blinkCtrl.reverse();
          }).then((_) {
            if (!mounted) return;
            _scheduleBlink();
          });
        });
      });
    });
  }

  @override
  void dispose() {
    _blinkCtrl.dispose();
    _wanderCtrl.dispose();
    super.dispose();
  }

  void _onTap(BuildContext context) {
    HapticFeedback.mediumImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _MascotSheet(onNavigate: widget.onNavigate),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.of(context).size.width;
    final screenH = MediaQuery.of(context).size.height;
    _initPositionIfNeeded(screenW, screenH);

    return AnimatedBuilder(
      animation: Listenable.merge([_blinkAnim, _wanderCtrl]),
      builder: (context, child) {
        final x = _dragging ? _posX : (_wanderCtrl.isAnimating ? _wanderX.value : _toX);
        final y = _dragging ? _posY : (_wanderCtrl.isAnimating ? _wanderY.value : _toY);

        return Stack(
          children: [
            Positioned(
              left: x,
              top: y,
              child: Semantics(
                label: 'まんちゃん',
                button: true,
                child: GestureDetector(
                  onTap: () => _onTap(context),
                  onPanStart: (_) {
                  _wanderCtrl.stop();
                  setState(() {
                    _dragging = true;
                    _pauseWander = true;
                    _posX = _wanderCtrl.isAnimating ? _wanderX.value : _toX;
                    _posY = _wanderCtrl.isAnimating ? _wanderY.value : _toY;
                  });
                },
                onPanUpdate: (details) {
                  setState(() {
                    _posX = (_posX + details.delta.dx).clamp(0.0, screenW - _size);
                    _posY = (_posY + details.delta.dy).clamp(0.0, screenH - _size);
                  });
                },
                onPanEnd: (_) {
                  setState(() {
                    _dragging = false;
                    _fromX = _posX;
                    _fromY = _posY;
                    _toX = _posX;
                    _toY = _posY;
                  });
                  Future.delayed(const Duration(seconds: 2), () {
                    if (!mounted) return;
                    setState(() => _pauseWander = false);
                    _pickNewTarget();
                  });
                },
                child: AnimatedScale(
                  scale: _dragging ? 1.15 : 1.0,
                  duration: const Duration(milliseconds: 150),
                  child: CustomPaint(
                    size: const Size(_size, _size),
                    painter: _MascotPainter(blinkAmount: _blinkAnim.value),
                  ),
                ),
              ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MascotPainter extends CustomPainter {
  const _MascotPainter({required this.blinkAmount});
  final double blinkAmount;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;

    // ─ ボディ（丸っこいピン形）
    final bodyPaint = Paint()..color = AppColors.primary;
    final bodyPath = ui.Path()
      ..addOval(Rect.fromCircle(center: Offset(cx, cy - 6), radius: 26));
    canvas.drawPath(bodyPath, bodyPaint);

    // ピンの先端
    final pinPaint = Paint()..color = AppColors.primary;
    final pinPath = ui.Path()
      ..moveTo(cx - 10, cy + 14)
      ..lineTo(cx, cy + 26)
      ..lineTo(cx + 10, cy + 14)
      ..close();
    canvas.drawPath(pinPath, pinPaint);

    // ─ 顔の白い丸
    final facePaint = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(cx, cy - 8), 18, facePaint);

    // ─ 目（左右）
    final eyePaint = Paint()..color = const Color(0xFF333333);
    final eyeH = 5.0 * blinkAmount;
    // 左目
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx - 6, cy - 10), width: 5, height: math.max(eyeH, 0.8)),
        const Radius.circular(3),
      ),
      eyePaint,
    );
    // 右目
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx + 6, cy - 10), width: 5, height: math.max(eyeH, 0.8)),
        const Radius.circular(3),
      ),
      eyePaint,
    );

    // ─ ほっぺ
    final cheekPaint = Paint()
      ..color = const Color(0xFFFFB3C1).withValues(alpha: 0.7);
    canvas.drawCircle(Offset(cx - 11, cy - 5), 5, cheekPaint);
    canvas.drawCircle(Offset(cx + 11, cy - 5), 5, cheekPaint);

    // ─ 口（笑顔の弧）
    final mouthPaint = Paint()
      ..color = const Color(0xFF333333)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    final mouthPath = ui.Path();
    mouthPath.moveTo(cx - 6, cy - 1);
    mouthPath.quadraticBezierTo(cx, cy + 5, cx + 6, cy - 1);
    canvas.drawPath(mouthPath, mouthPaint);

    // ─ 小さな星（アクセント）
    _drawStar(canvas, Offset(cx + 22, cy - 22), 5, const Color(0xFFF59E0B));
  }

  void _drawStar(Canvas canvas, Offset center, double r, Color color) {
    final paint = Paint()..color = color;
    final path = ui.Path();
    for (int i = 0; i < 5; i++) {
      final angle = -math.pi / 2 + i * (2 * math.pi / 5);
      final x = center.dx + r * math.cos(angle);
      final y = center.dy + r * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      final innerAngle = angle + math.pi / 5;
      path.lineTo(
        center.dx + r * 0.4 * math.cos(innerAngle),
        center.dy + r * 0.4 * math.sin(innerAngle),
      );
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_MascotPainter old) => old.blinkAmount != blinkAmount;
}

// ─── マスコット吹き出しシート ───────────────────────────────────────────────
class _MascotSheet extends ConsumerWidget {
  const _MascotSheet({this.onNavigate});
  final NavigateCallback? onNavigate;

  static const _tips = [
    '今日、みんなどこ行く',
    '駅を入れるだけで、\nぴったりなお店が見つかる。',
    '予約できるお店を\n優先的に表示してるよ',
    'よく使う駅を\n登録しておくと便利！',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tip = _tips[DateTime.now().second % _tips.length];
    final ads = ref.watch(adsProvider);

    return DraggableScrollableSheet(
      initialChildSize: 0.55,
      minChildSize: 0.4,
      maxChildSize: 0.85,
      expand: false,
      builder: (ctx, scrollCtrl) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: ListView(
          controller: scrollCtrl,
          padding: EdgeInsets.zero,
          children: [
            const SizedBox(height: 12),
            Center(
              child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            // キャラクターと吹き出し
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Column(
                    children: [
                      CustomPaint(
                        size: const Size(64, 64),
                        painter: const _MascotPainter(blinkAmount: 1.0),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'マチみちゃん',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(4),
                          topRight: Radius.circular(16),
                          bottomLeft: Radius.circular(16),
                          bottomRight: Radius.circular(16),
                        ),
                      ),
                      child: Text(
                        tip,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            // クイックアクション
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  _QuickAction(
                    icon: Icons.search_rounded,
                    label: '真ん中のお店を探す',
                    color: AppColors.primary,
                    onTap: () {
                      Navigator.pop(context);
                      onNavigate?.call(1);
                    },
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _QuickAction(
                          icon: Icons.celebration_rounded,
                          label: '女子会',
                          color: const Color(0xFFEC4899),
                          onTap: () {
                            Navigator.pop(context);
                            onNavigate?.call(1, occasion: Occasion.girlsNight);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _QuickAction(
                          icon: Icons.restaurant_rounded,
                          label: 'ランチ',
                          color: const Color(0xFFF59E0B),
                          onTap: () {
                            Navigator.pop(context);
                            onNavigate?.call(1, occasion: Occasion.lunch);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _QuickAction(
                          icon: Icons.favorite_rounded,
                          label: 'デート',
                          color: const Color(0xFFEF4444),
                          onTap: () {
                            Navigator.pop(context);
                            onNavigate?.call(1, occasion: Occasion.date);
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // ─── お店からのお知らせ（広告）───────────────────
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Row(
                children: [
                  const Icon(Icons.campaign_rounded,
                      size: 14, color: AppColors.textSecondary),
                  const SizedBox(width: 5),
                  Text(
                    'お店からのお知らせ',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade500),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 160,
              child: ads.isNotEmpty
                  ? ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: ads.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (_, i) => _AdCard(ad: ads[i]),
                    )
                  : const _AdPlaceholder(),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _AdCard extends StatelessWidget {
  const _AdCard({required this.ad});
  final AppAd ad;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.pop(context);
        // 広告URLへ遷移（将来的にはRestaurantDetailScreenへ）
      },
      child: Container(
        width: 220,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 画像
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(16)),
              child: Image.network(
                ad.imageUrl,
                height: 90,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  height: 90,
                  color: AppColors.primaryLight,
                  alignment: Alignment.center,
                  child: const Icon(Icons.restaurant_rounded,
                      color: AppColors.primary, size: 32),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          ad.restaurantName,
                          style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          ad.discount,
                          style: const TextStyle(
                              fontSize: 9,
                              color: Colors.white,
                              fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    ad.title,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 広告スロット未契約時の告知プレースホルダー。
/// 将来的に飲食店と提携してここにおすすめ店舗を掲載する予定であることをユーザーに伝え、
/// 同時に店舗オーナーには掲載枠があることを示す。
class _AdPlaceholder extends StatelessWidget {
  const _AdPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.25),
              width: 1,
              style: BorderStyle.solid),
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.storefront_rounded,
                  color: AppColors.primary, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('まもなく おすすめ店舗 掲載開始',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary)),
                  const SizedBox(height: 4),
                  Text(
                    'Aimachi 厳選のお店情報をこの枠でお届けします',
                    style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                        height: 1.4),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── 初回利用ガイド ────────────────────────────────────────────────────────



