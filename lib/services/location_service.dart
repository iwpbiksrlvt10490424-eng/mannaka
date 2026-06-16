import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/station_data.dart';
import '../utils/geo_utils.dart';

class LocationService {
  /// 緯度経度から最も近い駅インデックスを返す。
  static int nearestStationIndex(double lat, double lng) {
    int best = 0;
    double bestDist = double.infinity;
    for (int i = 0; i < kStationLatLng.length; i++) {
      final (sLat, sLng) = kStationLatLng[i];
      final d = GeoUtils.distKm(lat, lng, sLat, sLng);
      if (d < bestDist) {
        bestDist = d;
        best = i;
      }
    }
    return best;
  }
}

final locationServiceProvider = Provider<LocationService>((ref) => LocationService());
