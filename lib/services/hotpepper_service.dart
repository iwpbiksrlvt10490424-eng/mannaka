import 'dart:convert';
import 'dart:io';
import 'dart:developer' as developer;
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../models/restaurant.dart';
import '../services/location_service.dart';

class HotpepperService {
  static const String _base =
      'https://webservice.recruit.co.jp/hotpepper/gourmet/v1/';

  /// カテゴリ名 → Hotpepper ジャンルコードのマッピング
  static const Map<String, String> _categoryToGenre = {
    '居酒屋': 'G001',
    'バー': 'G002',
    '和食': 'G004',
    '洋食': 'G005',
    'イタリアン': 'G006',
    '中華': 'G007',
    '焼肉': 'G008',
    '韓国料理': 'G009',
    'ラーメン': 'G013',
    'カフェ': 'G016',
    'フレンチ': 'G036',
  };

  /// カテゴリ名からHotpepperジャンルコードを返す（未対応なら null）
  static String? categoryToGenreCode(String category) =>
      _categoryToGenre[category];

  /// Hotpepper予算コード（budget param 用）
  /// 参考: https://webservice.recruit.co.jp/doc/hotpepper/reference.html#budget
  /// - B010: 〜500円 / B009: 501〜1000円 / B011: 1001〜1500円
  /// - B001: 1501〜2000円 / B002: 2001〜3000円 / B003: 3001〜4000円
  /// - B008: 4001〜5000円 / B004: 5001〜7000円 / B005: 7001〜10000円
  /// - B006: 10001〜15000円 / B012: 15001〜20000円 / B013: 20001〜30000円 / B014: 30001円〜
  ///
  /// [maxBudget] は UI の選択値（円）で、以下の規約:
  /// - 正の数 → その金額以下を意味（例: 3000 → 3000円以下のバンドを全て含める）
  /// - 負の数 → その絶対値以上を意味（例: -10000 → 10000円以上）
  /// - 0 → 指定なし
  static String? maxBudgetToCodes(int maxBudget) {
    if (maxBudget == 0) return null;
    if (maxBudget > 0) {
      // 以下: 低価格帯から maxBudget を含むバンドまで
      if (maxBudget <= 1500) return 'B010,B009,B011';
      if (maxBudget <= 3000) return 'B010,B009,B011,B001,B002';
      if (maxBudget <= 5000) return 'B010,B009,B011,B001,B002,B003,B008';
      if (maxBudget <= 10000) {
        return 'B010,B009,B011,B001,B002,B003,B008,B004,B005';
      }
      // それ以上は全帯
      return null;
    }
    // 以上（maxBudget = -10000 は 10000円以上）
    final minBudget = maxBudget.abs();
    if (minBudget >= 30000) return 'B014';
    if (minBudget >= 20000) return 'B013,B014';
    if (minBudget >= 15000) return 'B012,B013,B014';
    if (minBudget >= 10000) return 'B006,B012,B013,B014';
    return null;
  }

  static Future<List<Restaurant>> searchNearCentroid({
    required String apiKey,
    required double lat,
    required double lng,
    // 3 = 1km。Hotpepper は有料掲載のみで店舗密度が低いため、
    // 500m だと予約可能な店が極端に少なくなる。1km の徒歩圏を取り
    // 予約動線のあるお店を確保する。Google 側はエリア純度のため 500m に
    // 絞っており、役割分担で両立させる設計。
    int range = 3,
    int count = 100,  // 最大100件取得
    String? genre,         // カテゴリ（Hotpepperジャンルコード）
    int maxBudget = 0,     // 予算（円、上記 maxBudgetToCodes 参照）
    bool privateRoom = false,  // 個室あり
    bool freeDrink = false,    // 飲み放題あり
    bool freeFood = false,     // 食べ放題あり
    bool lunch = false,        // ランチあり
    bool nonSmoking = false,   // 禁煙席あり
    bool course = false,       // コースあり
    bool card = false,         // カード可
  }) async {
    // maxBudget は Hotpepper API に渡さず、クライアント側 priceAvg で絞る。
    // Hotpepper の budget パラメータは複数コードを並べると 0 件を返すバグ
    // （例: B010,B009,B011,B001,B002 → 0件）があるため、
    // 使わずに取得しクライアント側で priceAvg <= maxBudget で除外する。
    final params = <String, String>{
      'key': apiKey,
      'lat': lat.toString(),
      'lng': lng.toString(),
      'range': range.toString(),
      'count': count.toString(),
      'format': 'json',
      if (genre != null) 'genre': genre,
      if (privateRoom) 'private_room': '1',
      if (freeDrink) 'free_drink': '1',
      if (freeFood) 'free_food': '1',
      if (lunch) 'lunch': '1',
      if (nonSmoking) 'non_smoking': '1',
      if (course) 'course': '1',
      if (card) 'card': '1',
    };
    final uri = Uri.parse(_base).replace(queryParameters: params);

    try {
      final res = await http.get(uri).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) {
        developer.log(
          '[HotpepperService] HTTP ${res.statusCode}: ${res.body.substring(0, min(200, res.body.length))}',
          name: 'HotpepperService',
        );
        // 監査E-1対応: サーバエラーは「0件」ではない。握りつぶすと
        // 空配列が負のキャッシュとして固定される（新宿0件バグの真因）。
        throw HttpException('Hotpepper HTTP ${res.statusCode}');
      }
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      final shops = ((json['results'] as Map?)?['shop'] as List?) ?? [];
      developer.log(
        '[HotpepperService] 取得: ${shops.length}件 (lat=$lat, lng=$lng, range=$range)',
        name: 'HotpepperService',
      );
      return shops.map((s) => _mapShop(s as Map<String, dynamic>)).toList();
    } catch (e) {
      developer.log(
        'HotpepperService: searchNearCentroid failed - ${e.runtimeType}',
        name: 'HotpepperService',
        error: e,
      );
      rethrow; // 監査E-1対応: 失敗は呼び出し側でエラー表示する（空配列で偽装しない）
    }
  }

  static Restaurant _mapShop(Map<String, dynamic> s) {
    final double? shopLat = double.tryParse(s['lat']?.toString() ?? '');
    final double? shopLng = double.tryParse(s['lng']?.toString() ?? '');

    final genreCode = (s['genre'] as Map?)?['code'] ?? '';
    final genreName = (s['genre'] as Map?)?['name'] ?? 'その他';
    final category = _genreToCategory(genreCode, genreName);

    // Hotpepper budget.code → 円換算平均値（各レンジの中央値）
    final budgetCode =
        (s['budget'] as Map?)?['code']?.toString() ?? '';
    final budgetAvg = _budgetCodeToAvg(budgetCode);
    final budgetName =
        (s['budget'] as Map?)?['name']?.toString() ?? '';
    // 実額文章(例「ランチ2000円/ディナー4000円」)。一部店のみ・空はnull(ダミー値禁止)
    final budgetAverageRaw = (s['budget'] as Map?)?['average']?.toString() ?? '';
    final budgetDetail = budgetAverageRaw.isNotEmpty ? budgetAverageRaw : null;

    final privateRoom =
        (s['private_room']?.toString() ?? '') == 'あり';
    final card = (s['card']?.toString() ?? '').contains('利用可');
    final hotpepperUrl =
        (s['urls'] as Map?)?['pc']?.toString() ?? '';

    final stationIdx = (shopLat != null && shopLng != null)
        ? LocationService.nearestStationIndex(shopLat, shopLng)
        : 0;

    // Hotpepper API は rating を返さないので必ず null。
    // ダミー値（過去 3.5/3.0）は禁止ルール違反のため撤去。
    // 評価は Google Places enrichment で別途取得する。
    const double? rating = null;

    // v1.0.11: Hotpepper の店舗写真を復活。
    // 旧撤去理由は「Google写真とトーンを揃える」だったが、そのGoogle写真
    // (RatingEnrichment)自体を廃止済みのため理由が消滅し、全店プレース
    // ホルダーになっていた。HP写真はCDN直URLでAPI課金ゼロ。
    final photoL = ((s['photo'] as Map?)?['pc'] as Map?)?['l']?.toString();
    final imageUrls = <String>[
      if (photoL != null && photoL.isNotEmpty) photoL,
    ];

    // アクセス情報から徒歩時間を解析。「徒歩約N分」の"約"も拾う。
    // 解析不能時は 0(=不明)。固定値5分のダミーを出さない（ダミー値禁止）。
    final access = s['access']?.toString() ?? '';
    final distMatch = RegExp(r'徒歩約?(\d+)分').firstMatch(access);
    final distanceMinutes =
        distMatch != null ? (int.tryParse(distMatch.group(1) ?? '') ?? 0) : 0;

    // 新フィールド
    final stationName = s['station_name']?.toString() ?? '';
    final closeDay = s['close']?.toString() ?? '';
    final nonSmoking = (s['non_smoking']?.toString() ?? '').contains('禁煙');
    final freeDrink = (s['free_drink']?.toString() ?? '') == 'あり';
    final freeFood = (s['free_food']?.toString() ?? '') == 'あり';
    final lunchFromApi = (s['lunch']?.toString() ?? '') == 'あり';
    final wifi = (s['wifi']?.toString() ?? '') == 'あり';
    final course = (s['course']?.toString() ?? '') == 'あり';

    final tags = <String>[
      if (privateRoom) '個室あり',
      if (card) 'カード可',
      if (freeDrink) '飲み放題',
      if (freeFood) '食べ放題',
      if (lunchFromApi) 'ランチあり',
      if (wifi) 'Wi-Fi',
      if (course) 'コースあり',
      if (nonSmoking) '禁煙',
      if ((s['catch']?.toString() ?? '').isNotEmpty) s['catch'].toString(),
    ].where((t) => t.isNotEmpty).toList();

    return Restaurant(
      // 改善: id欠落時は''で衝突させず決定的な代替キーを生成（LINE選択・履歴の誤連動防止）
      id: (s['id']?.toString().isNotEmpty ?? false)
          ? s['id'].toString()
          : 'hp_${s['lat']}_${s['lng']}_${(s['name'] ?? '').hashCode}',
      name: s['name']?.toString() ?? '',
      stationIndex: stationIdx,
      category: category,
      rating: rating,
      reviewCount: 0,
      priceLabel: budgetName,
      priceAvg: budgetAvg,
      budgetDetail: budgetDetail,
      tags: tags,
      emoji: _genreEmoji(genreCode),
      description: s['catch']?.toString() ?? '',
      distanceMinutes: distanceMinutes,
      address: s['address']?.toString() ?? '',
      openHours: s['open']?.toString() ?? '',
      isReservable: hotpepperUrl.isNotEmpty,
      hasPrivateRoom: privateRoom,
      lat: shopLat,
      lng: shopLng,
      hotpepperUrl: hotpepperUrl.isNotEmpty ? hotpepperUrl : null,
      imageUrl: null,
      imageUrls: imageUrls,
      accessInfo: access,
      stationName: stationName,
      closeDay: closeDay,
      nonSmoking: nonSmoking,
      freeDrink: freeDrink,
      freeFood: freeFood,
      lunchFromApi: lunchFromApi,
      wifi: wifi,
      course: course,
      sourceApi: 'hotpepper',
      confidenceLevel: 'high',
      ratingConfidence: 'unknown',
      reviewConfidence: 'known',
      planInfoConfidence: 'known',
    );
  }

  static String _genreToCategory(String code, String name) =>
      switch (code) {
        'G001' => '居酒屋',
        'G002' => 'バー',
        'G004' => '和食',
        'G005' => '洋食',
        'G006' => 'イタリアン',
        'G007' => '中華',
        'G008' => '焼肉',
        'G009' => '韓国料理',
        'G013' => 'ラーメン',
        'G015' => 'お好み焼き', // Hotpepper: お好み焼き・もんじゃ
        'G016' => 'カフェ',
        'G025' => '和食',
        'G036' => 'フレンチ',
        _ => name.length > 6 ? name.substring(0, 6) : name,
      };

  /// budget.code (B001〜B014) を円換算の中央値に変換する。
  /// `budget.average` フィールドは "夜10000〜14999円(税込)" のような
  /// フリーテキストで int としてパースできないため、安定したコードから算出する。
  static int _budgetCodeToAvg(String code) => switch (code) {
        'B010' => 300,     // 〜500円
        'B009' => 750,     // 501〜1000円
        'B011' => 1250,    // 1001〜1500円
        'B001' => 1750,    // 1501〜2000円
        'B002' => 2500,    // 2001〜3000円
        'B003' => 3500,    // 3001〜4000円
        'B008' => 4500,    // 4001〜5000円
        'B004' => 6000,    // 5001〜7000円
        'B005' => 8500,    // 7001〜10000円
        'B006' => 12500,   // 10001〜15000円
        'B012' => 17500,   // 15001〜20000円
        'B013' => 25000,   // 20001〜30000円
        'B014' => 35000,   // 30001円〜
        _ => 0,            // 不明時は 0（フィルタで素通り）
      };

  static String _genreEmoji(String code) => switch (code) {
        'G001' => '🍺',
        'G002' => '🍸',
        'G004' => '🍱',
        'G005' => '🍽️',
        'G006' => '🍝',
        'G007' => '🥟',
        'G008' => '🥩',
        'G009' => '🥘',
        'G013' => '🍜',
        'G016' => '☕',
        'G025' => '🍣',
        'G036' => '🥂',
        _ => '🍴',
      };
}

final hotpepperServiceProvider = Provider<HotpepperService>((ref) => HotpepperService());
