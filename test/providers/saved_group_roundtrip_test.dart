// SavedGroup の保存→復元ラウンドトリップが座標を保持するかを確認するテスト。
//
// バグ仕様: setStationWithCoords は kAllTokyoStations の駅を選んだとき、
// stationIndex に「最寄り kStations の代理値」を入れる。
// これを保存して復元すると、stationIndex が優先されて駅名が代理駅にすり替わる。
//
// 修正: SavedGroup に memberStationLats / memberStationLngs を追加し、
// 復元側は座標が利用可能なら座標経由で正確に駅を再現する。

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:mannaka/models/saved_group.dart';

void main() {
  group('SavedGroup JSON roundtrip — 座標フィールドが保持される', () {
    test('toJson/fromJson で lat/lng がそのまま戻る', () {
      final original = SavedGroup(
        id: 'g1',
        name: '金曜会',
        memberNames: const ['自分', '田中'],
        createdAt: DateTime(2026, 5, 17),
        memberStations: const ['青山一丁目', '新宿'],
        memberStationIndices: const [12, 3], // 12 は最寄りプロキシ
        memberStationLats: const [35.6724, 35.6896],
        memberStationLngs: const [139.7237, 139.7006],
      );
      final json = jsonEncode(original.toJson());
      final restored =
          SavedGroup.fromJson(jsonDecode(json) as Map<String, dynamic>);

      expect(restored.memberNames, original.memberNames);
      expect(restored.memberStations, original.memberStations);
      expect(restored.memberStationIndices, original.memberStationIndices);
      expect(restored.memberStationLats, original.memberStationLats);
      expect(restored.memberStationLngs, original.memberStationLngs);
    });

    test('null を含む座標も保持される', () {
      final original = SavedGroup(
        id: 'g2',
        name: 'チーム',
        memberNames: const ['A', 'B'],
        createdAt: DateTime(2026, 5, 17),
        memberStationLats: const [35.6724, null],
        memberStationLngs: const [139.7237, null],
      );
      final restored = SavedGroup.fromJson(
          jsonDecode(jsonEncode(original.toJson())) as Map<String, dynamic>);

      expect(restored.memberStationLats[0], closeTo(35.6724, 1e-6));
      expect(restored.memberStationLats[1], isNull);
      expect(restored.memberStationLngs[1], isNull);
    });

    test('旧版 JSON（lat/lng フィールドが無い）も後方互換でデコードできる', () {
      // v1.0.6 までは memberStationLats/Lngs を保存していなかった
      const legacyJson = '''
{
  "id": "old1",
  "name": "旧グループ",
  "memberNames": ["自分", "田中"],
  "createdAt": "2026-04-01T12:00:00.000",
  "memberStations": ["渋谷", "新宿"],
  "memberStationIndices": [0, 1]
}
''';
      final restored = SavedGroup.fromJson(
          jsonDecode(legacyJson) as Map<String, dynamic>);

      expect(restored.id, 'old1');
      expect(restored.memberNames, ['自分', '田中']);
      expect(restored.memberStationLats, isEmpty,
          reason: '旧データには lat/lng が無いので空配列で OK');
      expect(restored.memberStationLngs, isEmpty);
      // 旧データは indices/names で復元するフォールバック経路に乗る
      expect(restored.memberStationIndices, [0, 1]);
    });

    test('Integer の座標も double として読める（JSON 数値の自動変換）', () {
      // JSON decode で 35 のような整数が int として返るケース
      const json = '''
{
  "id": "g3",
  "name": "x",
  "memberNames": ["A"],
  "createdAt": "2026-05-17T00:00:00.000",
  "memberStationLats": [35],
  "memberStationLngs": [139]
}
''';
      final restored = SavedGroup.fromJson(
          jsonDecode(json) as Map<String, dynamic>);
      expect(restored.memberStationLats.first, 35.0);
      expect(restored.memberStationLngs.first, 139.0);
    });
  });
}
