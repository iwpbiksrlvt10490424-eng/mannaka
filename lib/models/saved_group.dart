class SavedGroup {
  const SavedGroup({
    required this.id,
    required this.name,
    required this.memberNames,
    required this.createdAt,
    this.memberStations = const [],
    this.memberStationIndices = const [],
    this.memberStationLats = const [],
    this.memberStationLngs = const [],
  });

  final String id;
  final String name;
  final List<String> memberNames;
  final DateTime createdAt;
  /// 各メンバーの駅名（null = 未設定）
  final List<String?> memberStations;
  /// 各メンバーの kStations インデックス（null = kStations 未収録）
  ///
  /// 注意: setStationWithCoords は kAllTokyoStations の駅を選んだとき、ここに
  /// 「最寄り kStations idx」というプロキシ値を入れる。復元の主軸は lat/lng で、
  /// このフィールドは後方互換用フォールバックとしてのみ使う（v1.0.7+）。
  final List<int?> memberStationIndices;
  /// 各メンバーの駅の実座標（v1.0.7+ で追加）。kAllTokyoStations 駅でも正確に復元できる。
  final List<double?> memberStationLats;
  final List<double?> memberStationLngs;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'memberNames': memberNames,
        'createdAt': createdAt.toIso8601String(),
        'memberStations': memberStations,
        'memberStationIndices': memberStationIndices,
        'memberStationLats': memberStationLats,
        'memberStationLngs': memberStationLngs,
      };

  factory SavedGroup.fromJson(Map<String, dynamic> j) => SavedGroup(
        id: j['id'] as String,
        name: j['name'] as String,
        memberNames: List<String>.from(j['memberNames'] as List),
        createdAt: DateTime.parse(j['createdAt'] as String),
        memberStations: j['memberStations'] != null
            ? List<String?>.from(j['memberStations'] as List)
            : const [],
        memberStationIndices: j['memberStationIndices'] != null
            ? List<int?>.from((j['memberStationIndices'] as List)
                .map((e) => e as int?))
            : const [],
        // v1.0.7 で追加。古い保存データは空配列でデコードされ、復元時は
        // 旧フォールバックで動く（後方互換）。
        memberStationLats: j['memberStationLats'] != null
            ? List<double?>.from((j['memberStationLats'] as List)
                .map((e) => (e as num?)?.toDouble()))
            : const [],
        memberStationLngs: j['memberStationLngs'] != null
            ? List<double?>.from((j['memberStationLngs'] as List)
                .map((e) => (e as num?)?.toDouble()))
            : const [],
      );
}
