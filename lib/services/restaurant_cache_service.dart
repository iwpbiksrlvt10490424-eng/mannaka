import 'dart:developer' as developer;

import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/restaurant.dart';

/// Firestore-based restaurant search result cache.
/// Cache key: centroid lat/lng rounded to 3 decimal places (~100m grid).
///
/// コスト最適化: TTL を 15 分 → 30 日に延長。Aimachi のお店情報は
/// 1日で変わらないため、15分 TTL では同じ駅で日に何回も Google Places を
/// 叩き直してしまう。30日に伸ばすことで重複検索を排除する。
/// 副作用: 新規開店店舗が30日反映遅延するが、UX 上ほぼ問題ない。
class RestaurantCacheService {
  static final _db = FirebaseFirestore.instance;
  // コレクション名に v2 を付けて旧キャッシュを実質無効化。
  // 旧 restaurant_cache には 5 枚分の Photo URL が保存されているため、
  // 表示時に旧 URL が読まれて課金される問題を回避する。
  static const _collection = 'restaurant_cache_v2';
  static const _ttlMinutes = 30 * 24 * 60; // 30日 = 43200分
  static const _readTimeout = Duration(seconds: 5);
  static const _writeTimeout = Duration(seconds: 3);

  /// ~100m granularity (3 decimal places)
  static String _cacheKey(double lat, double lng, {String? genre}) {
    final rLat = (lat * 1000).round();
    final rLng = (lng * 1000).round();
    return genre != null ? '${rLat}_${rLng}_$genre' : '${rLat}_$rLng';
  }

  static Future<List<Restaurant>?> get(double lat, double lng, {String? genre}) async {
    try {
      final doc = await _db
          .collection(_collection)
          .doc(_cacheKey(lat, lng, genre: genre))
          .get()
          .timeout(_readTimeout);
      if (!doc.exists) return null;
      final data = doc.data()!;
      final cachedAt = (data['cached_at'] as Timestamp?)?.toDate();
      if (cachedAt == null) return null;
      if (DateTime.now().difference(cachedAt).inMinutes > _ttlMinutes) return null;
      final list = (data['restaurants'] as List<dynamic>?) ?? [];
      return list
          .map((e) => Restaurant.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      developer.log(
        'RestaurantCacheService.get: ${e.runtimeType}',
        name: 'RestaurantCacheService',
        error: e,
      );
      return null;
    }
  }

  static Future<void> set(double lat, double lng, List<Restaurant> restaurants, {String? genre}) async {
    try {
      await _db
          .collection(_collection)
          .doc(_cacheKey(lat, lng, genre: genre))
          .set({
            'restaurants': restaurants.map((r) => r.toJson()).toList(),
            'cached_at': FieldValue.serverTimestamp(),
          })
          .timeout(_writeTimeout);
    } catch (e) {
      developer.log(
        'RestaurantCacheService.set: ${e.runtimeType}',
        name: 'RestaurantCacheService',
        error: e,
      );
    }
  }
}
