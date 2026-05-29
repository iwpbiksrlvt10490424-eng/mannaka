import 'dart:convert';
import 'dart:developer' as developer;

import 'package:http/http.dart' as http;

/// Google Places の口コミを取得するサービス。
///
/// 詳細画面で「口コミを見る」を開いた時に呼ぶ on-demand 仕様。
/// セッション内 in-memory キャッシュで同じ店を 2 回叩かない。
///
/// コスト: Places API (New) searchText の Reviews 含みフィールド = $0.017/req 相当。
class PlaceReviewsService {
  PlaceReviewsService._();

  static const _endpoint =
      'https://places.googleapis.com/v1/places:searchText';

  /// Reviews を含む field mask。Google の規約上、attribution（投稿者名・写真）
  /// と publishTime も併記する。
  static const _fieldMask =
      'places.id,places.displayName,places.location,'
      'places.reviews.rating,places.reviews.text,'
      'places.reviews.authorAttribution.displayName,'
      'places.reviews.authorAttribution.photoUri,'
      'places.reviews.relativePublishTimeDescription';

  /// セッション内キャッシュ。キーは「店名|lat_lng」。
  /// `_NoMatch` センチネルでマッチ失敗もキャッシュし、再 fetch を防ぐ。
  static final Map<String, List<PlaceReview>> _cache = {};

  static String _cacheKey(String name, double lat, double lng) =>
      '$name|${lat.toStringAsFixed(3)}_${lng.toStringAsFixed(3)}';

  /// 店名 + 座標から口コミを取得。マッチしなければ空リスト。
  static Future<List<PlaceReview>> fetchReviews({
    required String apiKey,
    required String name,
    required double lat,
    required double lng,
  }) async {
    if (apiKey.isEmpty || name.isEmpty) {
      developer.log(
        'fetchReviews skipped: apiKey empty=${apiKey.isEmpty} name empty=${name.isEmpty}',
        name: 'PlaceReviewsService',
      );
      return const [];
    }
    final key = _cacheKey(name, lat, lng);
    final cached = _cache[key];
    if (cached != null) {
      developer.log(
        'fetchReviews cache hit: $name -> ${cached.length} reviews',
        name: 'PlaceReviewsService',
      );
      return cached;
    }

    final safeName = name.length > 60 ? name.substring(0, 60) : name;
    final body = jsonEncode({
      'textQuery': safeName,
      'maxResultCount': 1,
      'languageCode': 'ja',
      'locationBias': {
        'circle': {
          'center': {'latitude': lat, 'longitude': lng},
          'radius': 200.0,
        },
      },
    });

    try {
      final res = await http
          .post(
            Uri.parse(_endpoint),
            headers: {
              'Content-Type': 'application/json',
              'X-Goog-Api-Key': apiKey,
              'X-Goog-FieldMask': _fieldMask,
            },
            body: body,
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) {
        developer.log(
          'fetchReviews HTTP ${res.statusCode} for "$name" body=${res.body.substring(0, res.body.length.clamp(0, 200))}',
          name: 'PlaceReviewsService',
        );
        _cache[key] = const [];
        return const [];
      }
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final places = (data['places'] as List?) ?? const [];
      if (places.isEmpty) {
        developer.log(
          'fetchReviews no place matched: "$name" at ($lat,$lng)',
          name: 'PlaceReviewsService',
        );
        _cache[key] = const [];
        return const [];
      }
      final reviewsRaw = ((places.first as Map<String, dynamic>)['reviews']
              as List?) ??
          const [];
      final result = reviewsRaw
          .map((r) => PlaceReview._fromJson(r as Map<String, dynamic>))
          .toList();
      developer.log(
        'fetchReviews ok: "$name" -> ${result.length} reviews',
        name: 'PlaceReviewsService',
      );
      _cache[key] = result;
      return result;
    } catch (e) {
      developer.log(
        'fetchReviews failed - ${e.runtimeType}',
        name: 'PlaceReviewsService',
        error: e,
      );
      _cache[key] = const [];
      return const [];
    }
  }
}

/// Google Places の口コミを 1 件表すモデル。
///
/// 規約: Google の口コミは原文のまま表示し、投稿者名・写真（attribution）も
/// 同時に表示する。本クラスのフィールドはその attribution を保持する。
class PlaceReview {
  const PlaceReview({
    required this.rating,
    required this.text,
    required this.authorName,
    this.authorPhotoUrl,
    this.relativeTime,
  });

  final double rating;
  final String text;
  final String authorName;
  final String? authorPhotoUrl;
  final String? relativeTime;

  factory PlaceReview._fromJson(Map<String, dynamic> j) {
    final ratingRaw = j['rating'];
    final rating = ratingRaw is num ? ratingRaw.toDouble() : 0.0;
    final text = (j['text'] as Map?)?['text']?.toString() ?? '';
    final author = j['authorAttribution'] as Map?;
    final authorName =
        author?['displayName']?.toString() ?? '匿名ユーザー';
    final authorPhotoUrl = author?['photoUri']?.toString();
    final relativeTime = j['relativePublishTimeDescription']?.toString();
    return PlaceReview(
      rating: rating,
      text: text,
      authorName: authorName,
      authorPhotoUrl: authorPhotoUrl,
      relativeTime: relativeTime,
    );
  }
}
