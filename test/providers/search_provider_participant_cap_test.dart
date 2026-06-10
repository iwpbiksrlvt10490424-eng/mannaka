// Cycle 49 — addParticipant のデータ層「上限9人」ハードガード +
//            層をまたぐ不変条件（空名→id フォールバック）の凍結。
//
// 背景（Cycle 48 Critic ISSUE-2 / ISSUE-3）:
//   現状の addParticipant の打ち止めは「友達A〜H プール（8件）の枯渇＝
//   freeName.isEmpty」であって *件数* ではない。プール名を改名で空けると
//   件数9を超えて10人目が追加できてしまう（UI の length<9 頼みでデータ層が弱い）。
//
// 方針:
//   - C1 は現状 *Red*（10人目が追加されてしまう）。Engineer が addParticipant
//     冒頭に件数ガードを入れると Green になる。
//   - C3 は現状の正しい振る舞い（midpoint_service.dart:104 の id フォールバック）
//     を凍結する特性テスト。実装が正しければ Green。
//
// Cycle 50 — 上限9人の不変条件を setParticipantsFromHistory（保存グループ復元経路）
//            にも適用し、データ層の参加者生成を全経路で統一する。
//
// 背景（Cycle 49 Critic NOTE / current_task.md）:
//   setParticipantsFromHistory は group.memberNames から件数チェックなしで
//   participants を直接生成する（search_provider.dart:1059 の
//   names.asMap().entries.map(...)）。Cycle 49 でデータ層に入れた「上限9人」が
//   この経路だけ素通しのため、9超過の保存グループ（旧データ・将来仕様変更・破損）
//   が来ると 10人以上が生成され、MidpointService（少人数前提）でスコア・性能が崩れ得る。
//
// 方針:
//   - SH-C1 は現状 *Red*（10件渡すと10人生成される）。Engineer が
//     setParticipantsFromHistory 冒頭で names を9件にクランプすると Green になる。
//   - SH-C2 は境界（9 / 未満）。9 はそのまま、未満は素通しでクランプ非作動。
//   - SH-C3 は駅復元の非退行（クランプしても残った参加者の駅復元が壊れない）。
//   - SH-C4 は両生成経路（addParticipant / setParticipantsFromHistory）が
//     共通の上限9人で揃う契約の明文化。

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mannaka/data/station_data.dart';
import 'package:mannaka/models/participant.dart';
import 'package:mannaka/providers/search_provider.dart';
import 'package:mannaka/services/midpoint_service.dart';

void main() {
  // build() の _autoFillHomeStation / _autoFillNickname が
  // SharedPreferences.getInstance() を呼ぶため、空のモックを用意する。
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
  });

  ProviderContainer makeContainer() {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    return container;
  }

  SearchNotifier makeNotifier(ProviderContainer c) =>
      c.read(searchProvider.notifier);

  List<Participant> participantsOf(ProviderContainer c) =>
      c.read(searchProvider).participants;

  group('C1: addParticipant の件数ハードガード（上限9人）', () {
    test('9人のとき友達Aを改名してプール名を空けても10人目は追加されない', () {
      final c = makeContainer();
      final n = makeNotifier(c);

      // 自分 + 友達A〜H = 9人（友達プール枯渇）
      for (var i = 0; i < 8; i++) {
        n.addParticipant();
      }
      expect(participantsOf(c).length, 9);

      // 友達A(id=2) を任意のカスタム名へ改名 → プールの '友達A' が空く
      n.updateParticipantName('2', 'たろう');
      expect(participantsOf(c).any((p) => p.name == '友達A'), isFalse,
          reason: 'プールの友達A が空いた状態を作る（実バグ再現の前提）');

      // この状態で addParticipant すると、件数ガードが無ければ
      // freeName='友達A' が選ばれて 10 人目が追加されてしまう（実バグ経路）。
      n.addParticipant();

      expect(participantsOf(c).length, 9,
          reason: '改名でプール名が空いても、件数9のハードガードで打ち止めること');
    });

    test('9人のとき複数のプール名を空けても10人を超えて追加されない', () {
      final c = makeContainer();
      final n = makeNotifier(c);

      for (var i = 0; i < 8; i++) {
        n.addParticipant();
      }
      expect(participantsOf(c).length, 9);

      // 友達A(id=2)・友達B(id=3) を改名し、プールに2枠空ける
      n.updateParticipantName('2', 'たろう');
      n.updateParticipantName('3', 'はなこ');

      // 何度呼んでも 9 を超えない
      n.addParticipant();
      n.addParticipant();
      n.addParticipant();

      expect(participantsOf(c).length, 9,
          reason: 'プールに空きがあっても件数9を超えて追加してはいけない');
    });
  });

  group('C3: 層をまたぐ不変条件 — 空名参加者の id フォールバック（凍結）', () {
    test('空名2名でも participantTimes が id フォールバックで衝突せず2件になる', () {
      const participants = [
        Participant(id: '1', name: '', stationIndex: 0, stationName: '渋谷'),
        Participant(id: '2', name: '', stationIndex: 4, stationName: '東京'),
      ];

      final results = MidpointService.calculate(participants);
      expect(results, isNotEmpty);

      for (final r in results) {
        expect(r.participantTimes.length, 2,
            reason: '空名同士が空文字キーで衝突して1件に潰れてはいけない');
        expect(r.participantTimes.keys, containsAll(['1', '2']),
            reason: '空名のときは id をキーにフォールバックする');
      }
    });

    test('名前あり1名・空名1名が混在しても participantTimes は2件に分かれる', () {
      const participants = [
        Participant(id: '1', name: 'Alice', stationIndex: 0, stationName: '渋谷'),
        Participant(id: '2', name: '', stationIndex: 4, stationName: '東京'),
      ];

      final results = MidpointService.calculate(participants);
      expect(results, isNotEmpty);

      for (final r in results) {
        expect(r.participantTimes.length, 2);
        expect(r.participantTimes.keys, containsAll(['Alice', '2']),
            reason: '名前ありは名前キー・空名は id キーで衝突しない');
      }
    });
  });

  group('SH-C1: setParticipantsFromHistory の件数ハードガード（上限9人）', () {
    test('10件の名前で復元しても participants は9人にクランプされる', () async {
      final c = makeContainer();
      final n = makeNotifier(c);

      // 9超過の保存グループ（旧データ・破損・将来仕様変更）を想定。
      final names = List.generate(10, (i) => 'M${i + 1}');
      await n.setParticipantsFromHistory(names);

      expect(participantsOf(c).length, 9,
          reason: '9超過の保存グループは先頭9件にクランプして生成する（addParticipant と同じ上限）');
    });

    test('20件の名前で復元しても participants は9人を超えない', () async {
      final c = makeContainer();
      final n = makeNotifier(c);

      final names = List.generate(20, (i) => 'M${i + 1}');
      await n.setParticipantsFromHistory(names);

      expect(participantsOf(c).length, 9,
          reason: 'どれだけ多くても上限9人で打ち止める');
    });

    test('クランプ後も残る9人は先頭から順（M1〜M9）になる', () async {
      final c = makeContainer();
      final n = makeNotifier(c);

      final names = List.generate(12, (i) => 'M${i + 1}');
      await n.setParticipantsFromHistory(names);

      final kept = participantsOf(c).map((p) => p.name).toList();
      expect(kept, ['M1', 'M2', 'M3', 'M4', 'M5', 'M6', 'M7', 'M8', 'M9'],
          reason: '末尾を切り捨て、先頭9件を保持する（take(9) 相当）');
    });
  });

  group('SH-C2: setParticipantsFromHistory の境界（9 / 未満）', () {
    test('ちょうど9件のときはクランプされず9人すべて生成される', () async {
      final c = makeContainer();
      final n = makeNotifier(c);

      final names = List.generate(9, (i) => 'M${i + 1}');
      await n.setParticipantsFromHistory(names);

      expect(participantsOf(c).length, 9,
          reason: '上限ちょうどはクランプ対象外（境界で1人欠けない）');
      expect(participantsOf(c).map((p) => p.name).toList(),
          ['M1', 'M2', 'M3', 'M4', 'M5', 'M6', 'M7', 'M8', 'M9']);
    });

    test('9未満（3件）のときはそのまま3人生成される', () async {
      final c = makeContainer();
      final n = makeNotifier(c);

      await n.setParticipantsFromHistory(['田中', '鈴木', '佐藤']);

      expect(participantsOf(c).length, 3,
          reason: '上限未満はクランプ非作動で全件生成');
      expect(participantsOf(c).map((p) => p.name).toList(),
          ['田中', '鈴木', '佐藤']);
    });

    test('id は先頭から 1..9 で連番採番される（クランプ後も欠番なし）', () async {
      final c = makeContainer();
      final n = makeNotifier(c);

      final names = List.generate(10, (i) => 'M${i + 1}');
      await n.setParticipantsFromHistory(names);

      expect(participantsOf(c).map((p) => p.id).toList(),
          ['1', '2', '3', '4', '5', '6', '7', '8', '9'],
          reason: 'id 採番（index + 1）はクランプ後の生成にも一貫して適用される');
    });
  });

  group('SH-C3: 駅復元の非退行（クランプしても駅情報が壊れない）', () {
    test('9未満で stationIndices を渡すと各参加者の駅が正しく復元される', () async {
      final c = makeContainer();
      final n = makeNotifier(c);

      // kStations[0]=渋谷, [1]=新宿, [4]=東京
      await n.setParticipantsFromHistory(
        ['自分', '田中', '鈴木'],
        stationIndices: const [0, 1, 4],
      );

      final ps = participantsOf(c);
      expect(ps.length, 3);
      expect(ps[0].stationIndex, 0);
      expect(ps[0].stationName, '渋谷');
      expect(ps[1].stationIndex, 1);
      expect(ps[1].stationName, '新宿');
      expect(ps[2].stationIndex, 4);
      expect(ps[2].stationName, '東京',
          reason: 'クランプ非作動時の駅復元は従来どおり（非退行）');
    });

    test('10件をクランプしても残った9人の駅が名前と同じindexで揃う', () async {
      final c = makeContainer();
      final n = makeNotifier(c);

      // 先頭9人に駅を割り当て、10人目は切り捨てられる。
      // index 0..8 = 渋谷,新宿,池袋,上野,東京,品川,秋葉原,横浜,北千住
      final names = List.generate(10, (i) => 'M${i + 1}');
      final indices = List<int?>.generate(10, (i) => i);
      await n.setParticipantsFromHistory(names, stationIndices: indices);

      final ps = participantsOf(c);
      expect(ps.length, 9);
      // 駅配列と名前配列の対応がクランプでズレないこと
      expect(ps[0].stationName, kStations[0]);
      expect(ps[8].stationName, kStations[8],
          reason: 'クランプ後も station[i] と name[i] の対応が保たれる');
    });
  });

  group('SH-C4: 両生成経路が共通の上限9人で揃う契約', () {
    test('setParticipantsFromHistory で9人復元後に addParticipant しても9人のまま', () async {
      final c = makeContainer();
      final n = makeNotifier(c);

      final names = List.generate(9, (i) => 'M${i + 1}');
      await n.setParticipantsFromHistory(names);
      expect(participantsOf(c).length, 9);

      // 復元経路で満杯のあと、追加経路でも上限を破れない（不変条件の統一）。
      n.addParticipant();
      expect(participantsOf(c).length, 9,
          reason: 'どの生成経路でも参加者は最大9人（データ層の単一不変条件）');
    });
  });
}
