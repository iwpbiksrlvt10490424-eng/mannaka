// Cycle 48 — リデザインで追加された参加者操作ロジックの境界値テスト。
//
// 対象（lib/providers/search_provider.dart）:
//   - SearchNotifier.addParticipant()      … 友達A〜H プール / 上限9人 / id=最大+1 /
//                                             削除後再追加で現存名と非重複
//   - SearchNotifier.removeParticipant()   … 最低1名保証
//   - SearchNotifier.updateParticipantName() … trim / 空文字保存 /
//                                               重複 (2)(3) サフィックス / 自分id除外
//
// 方針: これは「実装済みだがテスト0件」の新ロジックを凍結する特性テスト。
// 本体コードは変更しない（current_task.md の Cycle 48 スコープ）。
// 受け入れ条件は既存実装の正しい振る舞いを表すため、実装が正しければ Green になる。

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mannaka/models/participant.dart';
import 'package:mannaka/providers/search_provider.dart';

void main() {
  // build() の _autoFillHomeStation / _autoFillNickname が
  // SharedPreferences.getInstance() を呼ぶため、空のモックを用意する。
  // home_station / user_nickname が無い状態 → 初期参加者は id='1' name='自分'。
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

  group('addParticipant: 友達A〜H プール / 上限 / id 採番', () {
    test('初期は自分1名のとき 1回追加すると先頭の空き名「友達A」が付く', () {
      final c = makeContainer();
      final n = makeNotifier(c);

      expect(participantsOf(c).length, 1);
      expect(participantsOf(c).first.name, '自分');

      n.addParticipant();

      expect(participantsOf(c).length, 2);
      expect(participantsOf(c)[1].name, '友達A');
    });

    test('連続追加すると 友達A → 友達B → 友達C の順に命名される', () {
      final c = makeContainer();
      final n = makeNotifier(c);

      n.addParticipant();
      n.addParticipant();
      n.addParticipant();

      final names = participantsOf(c).map((p) => p.name).toList();
      expect(names, ['自分', '友達A', '友達B', '友達C']);
    });

    test('自分+友達A〜H の9名に達したとき それ以上は追加されない（上限9人で打ち止め）', () {
      final c = makeContainer();
      final n = makeNotifier(c);

      // 友達A〜H = 8人ぶん追加して合計9名にする
      for (var i = 0; i < 8; i++) {
        n.addParticipant();
      }
      expect(participantsOf(c).length, 9);

      // 10人目はプールが尽きるため追加されない
      n.addParticipant();
      expect(participantsOf(c).length, 9,
          reason: '友達プールはA〜Hの8つのみ。自分と合わせ最大9人で打ち止め');
    });

    test('追加される参加者の id は現在の最大 id + 1 になる', () {
      final c = makeContainer();
      final n = makeNotifier(c);

      n.addParticipant(); // 自分(1) → 友達A(2)
      expect(participantsOf(c)[1].id, '2');

      n.addParticipant(); // → 友達B(3)
      expect(participantsOf(c)[2].id, '3');
    });

    test('削除後に再追加すると id は欠番を再利用せず 最大+1 になる', () {
      final c = makeContainer();
      final n = makeNotifier(c);

      n.addParticipant(); // 友達A id=2
      n.addParticipant(); // 友達B id=3
      n.removeParticipant('2'); // 友達A を削除（残: 自分1, 友達B3）

      n.addParticipant(); // maxId=3 → 新id=4
      final added = participantsOf(c).last;
      expect(added.id, '4', reason: '削除済みの id=2 を再利用しない');
    });

    test('削除後の再追加は現存名と被らない最初の空き名を選ぶ', () {
      final c = makeContainer();
      final n = makeNotifier(c);

      n.addParticipant(); // 友達A
      n.addParticipant(); // 友達B
      n.removeParticipant('2'); // 友達A を削除（残: 自分, 友達B）

      n.addParticipant();
      // 使用中の名前は {自分, 友達B} なので空きの先頭 = 友達A
      final added = participantsOf(c).last;
      expect(added.name, '友達A',
          reason: '削除→再追加で 友達B と重複する名前を再生成しない');
    });
  });

  group('removeParticipant: 最低1名保証', () {
    test('参加者が1名のとき 削除しても1名が残る', () {
      final c = makeContainer();
      final n = makeNotifier(c);

      n.removeParticipant('1');
      expect(participantsOf(c).length, 1,
          reason: '最低1名は必ず残す（空グループを作らない）');
    });

    test('指定 id の参加者だけが削除される', () {
      final c = makeContainer();
      final n = makeNotifier(c);

      n.addParticipant(); // 友達A id=2
      n.addParticipant(); // 友達B id=3
      n.removeParticipant('2');

      final ids = participantsOf(c).map((p) => p.id).toList();
      expect(ids, ['1', '3']);
    });
  });

  group('updateParticipantName: trim / 空文字 / 一意化', () {
    test('前後の空白は trim される', () {
      final c = makeContainer();
      final n = makeNotifier(c);
      n.addParticipant(); // 友達A id=2

      n.updateParticipantName('2', '  たろう  ');
      expect(participantsOf(c)[1].name, 'たろう');
    });

    test('trim 後に空になる入力は空文字として保存される', () {
      final c = makeContainer();
      final n = makeNotifier(c);
      n.addParticipant(); // 友達A id=2

      n.updateParticipantName('2', '   ');
      expect(participantsOf(c)[1].name, '',
          reason: '空入力は空文字保存（表示側でデフォルト名に吸収）');
    });

    test('他参加者と同名のとき 末尾に (2) が付く', () {
      final c = makeContainer();
      final n = makeNotifier(c);
      n.addParticipant(); // 友達A id=2（プールから直接命名され '友達A'）

      // 既に '友達A'(id=2) がいる状態で、自分(id=1)を '友達A' に変更 → 重複回避で (2)
      n.updateParticipantName('1', '友達A');

      expect(participantsOf(c)[0].name, '友達A (2)');
    });

    test('同名が (2) まで埋まっているとき (3) が付く', () {
      final c = makeContainer();
      final n = makeNotifier(c);
      n.addParticipant(); // id=2
      n.addParticipant(); // id=3

      n.updateParticipantName('1', 'みか'); // 自分 = みか
      n.updateParticipantName('2', 'みか'); // → みか (2)
      n.updateParticipantName('3', 'みか'); // → みか (3)

      final names = participantsOf(c).map((p) => p.name).toList();
      expect(names, ['みか', 'みか (2)', 'みか (3)']);
    });

    test('自分自身の id は重複判定から除外される（同じ名前のまま保存できる）', () {
      final c = makeContainer();
      final n = makeNotifier(c);
      n.addParticipant(); // 友達A id=2

      // id=2 を現在の自分の名前ではない一意名にしたうえで、
      // 同じ名前に再設定しても (2) が付かないこと（自分のidは others に含めない）
      n.updateParticipantName('2', 'けん');
      n.updateParticipantName('2', 'けん'); // 同じ名前で再設定

      expect(participantsOf(c)[1].name, 'けん',
          reason: '自分自身の現在名を重複扱いして (2) を付けてはいけない');
    });
  });
}
