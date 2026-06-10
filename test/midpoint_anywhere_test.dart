// 回帰テスト:「どの駅の組み合わせでも中間地点が必ず出る」保証（1都3県・437駅）
// 背景: コリドーフィルタ全滅／路線グラフ未収録駅の除外で results=[] になるバグがあった。
// このテストは全滅フォールバック＋座標3段解決の再発防止ゲート。
import 'package:flutter_test/flutter_test.dart';
import 'package:mannaka/data/all_stations_data.dart';
import 'package:mannaka/models/participant.dart';
import 'package:mannaka/services/midpoint_service.dart';

Participant _p(String id, String station) {
  final st = kAllTokyoStations.firstWhere((s) => s.name == station);
  return Participant(
      id: id, name: id, stationName: st.name, lat: st.lat, lng: st.lng);
}

void main() {
  group('どの駅でも中間が出る（1都3県）', () {
    test('埼玉×神奈川: 大宮×横浜 → 必ず候補が出る', () {
      final r = MidpointService.calculate([_p('a', '大宮'), _p('b', '横浜')]);
      expect(r, isNotEmpty, reason: '大宮×横浜で0件は許されない');
    });

    test('千葉×東京西部: 千葉×八王子（旧: グラフ未収録で全滅していた組）', () {
      final r = MidpointService.calculate([_p('a', '千葉'), _p('b', '八王子')]);
      expect(r, isNotEmpty, reason: '八王子(座標表未収録)でも推定で出すこと');
    });

    test('3人・3県またぎ: 川越×柏×藤沢', () {
      final r = MidpointService.calculate(
          [_p('a', '川越'), _p('b', '柏'), _p('c', '藤沢')]);
      expect(r, isNotEmpty);
    });

    test('都心近接ペア: 渋谷×新宿（密集モードの絶対閾値でも全滅しない）', () {
      final r = MidpointService.calculate([_p('a', '渋谷'), _p('b', '新宿')]);
      expect(r, isNotEmpty);
    });

    test('全437駅のストライドサンプル50ペアで0件なし（プロパティテスト）', () {
      final n = kAllTokyoStations.length;
      var checked = 0;
      for (var i = 0; i < n && checked < 50; i += 17) {
        final j = (i + n ~/ 2) % n; // 反対側の駅とペアにして散らばりを作る
        final a = kAllTokyoStations[i];
        final b = kAllTokyoStations[j];
        if (a.name == b.name) continue;
        final r = MidpointService.calculate([
          Participant(id: 'a', name: 'a', stationName: a.name, lat: a.lat, lng: a.lng),
          Participant(id: 'b', name: 'b', stationName: b.name, lat: b.lat, lng: b.lng),
        ]);
        expect(r, isNotEmpty, reason: '${a.name}×${b.name} で0件');
        checked++;
      }
      expect(checked, greaterThanOrEqualTo(20));
    });

    test('主要駅限定モードでも0件にならない（大宮×横浜）', () {
      final r = MidpointService.calculate(
          [_p('a', '大宮'), _p('b', '横浜')], preferMajorStations: true);
      expect(r, isNotEmpty);
    });
  });
group('非機能要件（レイテンシ）', () {
    test('中間計算は3人・全415候補でも500ms未満（NFR回帰ゲート）', () {
      final sw = Stopwatch()..start();
      final r = MidpointService.calculate(
          [_p('a', '大宮'), _p('b', '千葉'), _p('c', '横浜')]);
      sw.stop();
      expect(r, isNotEmpty);
      expect(sw.elapsedMilliseconds, lessThan(500),
          reason: '計算が${sw.elapsedMilliseconds}msかかった（UIブロックの恐れ）');
    });
  });
}
