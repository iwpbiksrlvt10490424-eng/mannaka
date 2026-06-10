import '../config/secrets.dart';
import '../utils/photo_ref.dart';

class ReservedRestaurant {
  const ReservedRestaurant({
    required this.id,
    required this.restaurantName,
    required this.category,
    required this.reservedAt,
    this.address = '',
    this.hotpepperUrl,
    this.imageUrl,
    this.photoRefs = const [],
    this.lat,
    this.lng,
    this.nearestStation = '',
    this.groupNames = const [],
    this.plannedDate,
    this.memo,
  });

  final String id;
  final String restaurantName;
  final String category;
  final DateTime reservedAt;
  final String address;
  final String? hotpepperUrl;
  final String? imageUrl;

  /// 複数枚写真の参照（API キーを含まない形）。
  /// 表示時に Secrets.placesApiKey で URL 化する。
  final List<String> photoRefs;
  final double? lat;
  final double? lng;
  final String nearestStation; // 最寄り駅名（シェア用）
  final List<String> groupNames;

  /// 実際に行く予定日（ユーザーが手動で設定）。
  /// null の場合は「日付未設定」として扱う。日記化のメイン軸。
  final DateTime? plannedDate;

  /// 自由記述メモ（誰と・楽しみなど）。日記感の演出。
  final String? memo;

  ReservedRestaurant copyWith({
    DateTime? plannedDate,
    String? memo,
    bool clearPlannedDate = false,
    bool clearMemo = false,
  }) {
    return ReservedRestaurant(
      id: id,
      restaurantName: restaurantName,
      category: category,
      reservedAt: reservedAt,
      address: address,
      hotpepperUrl: hotpepperUrl,
      imageUrl: imageUrl,
      photoRefs: photoRefs,
      lat: lat,
      lng: lng,
      nearestStation: nearestStation,
      groupNames: groupNames,
      plannedDate: clearPlannedDate ? null : (plannedDate ?? this.plannedDate),
      memo: clearMemo ? null : (memo ?? this.memo),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'restaurantName': restaurantName,
        'category': category,
        'reservedAt': reservedAt.toIso8601String(),
        'address': address,
        'hotpepperUrl': hotpepperUrl,
        'imageUrl': imageUrl == null ? null : PhotoRef.toRef(imageUrl!),
        if (photoRefs.isNotEmpty) 'photoRefs': photoRefs,
        'lat': lat,
        'lng': lng,
        'nearestStation': nearestStation,
        'groupNames': groupNames,
        if (plannedDate != null)
          'plannedDate': plannedDate!.toIso8601String(),
        if (memo != null && memo!.isNotEmpty) 'memo': memo,
      };

  factory ReservedRestaurant.fromJson(Map<String, dynamic> j) =>
      ReservedRestaurant(
        id: j['id'] as String,
        restaurantName: j['restaurantName'] as String,
        category: j['category'] as String? ?? '',
        reservedAt: DateTime.parse(j['reservedAt'] as String),
        address: j['address'] as String? ?? '',
        hotpepperUrl: j['hotpepperUrl'] as String?,
        imageUrl: (j['imageUrl'] as String?) == null
            ? null
            : PhotoRef.toUrl(j['imageUrl'] as String,
                googleApiKey: Secrets.placesApiKey),
        photoRefs: (j['photoRefs'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
        lat: (j['lat'] as num?)?.toDouble(),
        lng: (j['lng'] as num?)?.toDouble(),
        nearestStation: j['nearestStation'] as String? ?? '',
        groupNames: List<String>.from(j['groupNames'] as List? ?? []),
        plannedDate: (j['plannedDate'] as String?) == null
            ? null
            : DateTime.parse(j['plannedDate'] as String),
        memo: j['memo'] as String?,
      );
}
