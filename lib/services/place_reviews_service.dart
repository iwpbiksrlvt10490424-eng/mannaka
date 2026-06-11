import 'dart:convert';
import 'dart:developer' as developer;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;

import '../utils/trusted_photo_url.dart';

/// Google Places の口コミを取得するサービス。
///
/// 詳細画面が開かれた時点で自動取得する on-load 仕様。
/// 2 段キャッシュ:
///   1) セッション内 in-memory（同セッション内の再オープン）
///   2) Firestore `place_reviews_cache` 30 日 TTL（端末間 / セッション間）
///
/// コスト: Places API (New) searchText の Reviews 含みフィールド = $0.017/req。
/// Firestore キャッシュで「同じ店を 7 日以内に再閲覧」のケースは API ヒットを
/// 完全にスキップできる。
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

  /// Firestore キャッシュコレクション。TTL 30 日。
  /// 口コミ自体は頻繁に追加されないので 7 日でも実用十分。
  /// レビューが伸びる人気店だけ早く期限切れになるが、その場合も最新数件は
  /// 含まれるためユーザー体験は問題ない。
  static const _firestoreCollection = 'place_reviews_cache';
  static const _firestoreTtlDays = 30; // コスト圧縮①: 7→30日

  /// セッション内 in-memory キャッシュ。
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
        'fetchReviews mem cache hit: $name -> ${cached.length} reviews',
        name: 'PlaceReviewsService',
      );
      return cached;
    }

    // 2 段目: Firestore キャッシュ（端末再起動 / 別ユーザー間でも共有）。
    final fsCached = await _getFromFirestore(key);
    if (fsCached != null) {
      _cache[key] = fsCached;
      developer.log(
        'fetchReviews firestore cache hit: $name -> ${fsCached.length} reviews',
        name: 'PlaceReviewsService',
      );
      return fsCached;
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
        // バグ11対応: HTTPエラーは負キャッシュしない（次回開時に再試行できる）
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
      // Firestore に書き込み（fire-and-forget）。失敗してもユーザー操作は妨げない。
      _storeInFirestore(key, result).ignore();
      return result;
    // 縮退OK: レビューは補助情報。失敗時は欄を出さないだけで本体機能を偽装しない
    } catch (e) {
      developer.log(
        'fetchReviews failed - ${e.runtimeType}',
        name: 'PlaceReviewsService',
        error: e,
      );
      // バグ11対応: 例外も負キャッシュしない（セッション中「口コミなし」固定を防ぐ）
      return const [];
    }
  }

  /// Firestore キャッシュから取り出す。TTL 切れなら null。
  /// 失敗（オフライン・rules 拒否等）は黙って null を返す（API 経路へフォール
  /// バック）。
  static Future<List<PlaceReview>?> _getFromFirestore(String key) async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection(_firestoreCollection)
          .doc(_safeDocId(key))
          .get()
          .timeout(const Duration(seconds: 3));
      if (!snap.exists) return null;
      final data = snap.data();
      if (data == null) return null;
      final cachedAt = (data['cached_at'] as Timestamp?)?.toDate();
      if (cachedAt == null) return null;
      if (DateTime.now().difference(cachedAt).inDays > _firestoreTtlDays) {
        return null;
      }
      final raw = (data['reviews'] as List?) ?? const [];
      return raw
          .map((r) => PlaceReview._fromJsonPlain(r as Map<String, dynamic>))
          .toList();
    // 縮退OK: レビューは補助情報。失敗時は欄を出さないだけで本体機能を偽装しない
    } catch (_) {
      return null;
    }
  }

  /// Firestore に書き込む（fire-and-forget）。
  static Future<void> _storeInFirestore(
      String key, List<PlaceReview> reviews) async {
    try {
      await FirebaseFirestore.instance
          .collection(_firestoreCollection)
          .doc(_safeDocId(key))
          .set({
            'cached_at': FieldValue.serverTimestamp(),
            'reviews': reviews.map((r) => r._toJsonPlain()).toList(),
          })
          .timeout(const Duration(seconds: 3));
    // 縮退OK: レビューは補助情報。失敗時は欄を出さないだけで本体機能を偽装しない
    } catch (_) {
      // 書き込み失敗は無視（次回 API ヒットで再試行される）。
    }
  }

  /// Firestore ドキュメント ID 用に安全な文字列に変換。
  /// 「店名」に / や . が入っても OK にする。
  static String _safeDocId(String key) {
    return key
        .replaceAll('/', '_')
        .replaceAll('.', '_')
        .replaceAll('#', '_')
        .replaceAll(r'$', '_')
        .replaceAll('[', '_')
        .replaceAll(']', '_');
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
    final photoUri = author?['photoUri']?.toString();
    final authorPhotoUrl = isTrustedAuthorPhotoUrl(photoUri) ? photoUri : null;
    final relativeTime = j['relativePublishTimeDescription']?.toString();
    return PlaceReview(
      rating: rating,
      text: text,
      authorName: authorName,
      authorPhotoUrl: authorPhotoUrl,
      relativeTime: relativeTime,
    );
  }

  /// Firestore キャッシュ用のフラット形式（_fromJson と互換性を保つ必要なし）。
  factory PlaceReview._fromJsonPlain(Map<String, dynamic> j) {
    final photoUrl = j['authorPhotoUrl']?.toString();
    return PlaceReview(
      rating: (j['rating'] as num?)?.toDouble() ?? 0.0,
      text: j['text']?.toString() ?? '',
      authorName: j['authorName']?.toString() ?? '匿名ユーザー',
      authorPhotoUrl: isTrustedAuthorPhotoUrl(photoUrl) ? photoUrl : null,
      relativeTime: j['relativeTime']?.toString(),
    );
  }

  Map<String, dynamic> _toJsonPlain() => {
        'rating': rating,
        'text': text,
        'authorName': authorName,
        if (authorPhotoUrl != null) 'authorPhotoUrl': authorPhotoUrl,
        if (relativeTime != null) 'relativeTime': relativeTime,
      };
}
