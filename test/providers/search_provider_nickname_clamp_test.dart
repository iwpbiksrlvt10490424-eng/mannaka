// Cycle 52 — settings 画面の nickname に文字数上限12を適用し、参加者名と統一する。
//            本ファイルは「データ層クランプ」の *振る舞い* を Red→Green で凍結する。
//
// 背景（Cycle 51 Security carry-over WARNING / current_task.md）:
//   参加者名 TextField は search_screen.dart:2201 で maxLength: 12。一方 settings の
//   nickname TextField（settings_screen.dart:259）は maxLength も inputFormatters も無く
//   無制限入力できる。この nickname は _saveName → setHomeNickname を通じて
//   「探す画面の先頭参加者（自分）」の表示名にも反映される（search_provider.dart:422）。
//   つまり *同じ表示位置* で「12文字上限 vs 無制限」の二重基準が混在している。
//   → CLAUDE.md「同パターンの全箇所を一括修正（過去3回以上ユーザー指摘）」に正面抵触。
//
// なぜ UI の maxLength だけでは不十分か（＝なぜ "データ層" クランプを要求するか）:
//   nickname が先頭参加者へ流れ込む funnel は setHomeNickname の1本。これは
//     1) settings の onChanged（nicknameProvider listener 経由）
//     2) アプリ起動時の prefs 復元（_autoFillNickname → setHomeNickname）
//   の双方が通る。UI の maxLength は (1) のタイピングしか防げず、(2) の「旧データに
//   12超の user_nickname が保存されている」経路を素通しする。先頭参加者の表示名を
//   12書記素に保証するには、funnel である setHomeNickname 自体でクランプする必要がある。
//
// なぜ書記素（characters）単位か:
//   Flutter の TextField maxLength は書記素クラスタ単位で数える（絵文字1個＝1）。
//   データ層を substring/runes で切るとサロゲートペアや国旗・ZWJ 絵文字を途中で割り、
//   文字化け・不正な UTF-16 を生む。参加者名と「同じ数え方」で揃えるため
//   `characters.take(12)` 相当（書記素単位の先頭12）でクランプすること。
//
// 方針（Engineer の Green 条件）:
//   setHomeNickname が「先頭参加者の name を書記素12でクランプして」反映する。
//   - NC-C1（13文字 ASCII）        現状 *Red*（13文字のまま反映）→ クランプで12に。
//   - NC-C2（12文字ちょうど）      境界。クランプ非作動で12のまま（1文字も欠けない）。
//   - NC-C3（11文字）              境界下。そのまま反映。
//   - NC-C4（絵文字13個 😀）       書記素単位。先頭12個（substring だと6個になり Red のまま）。
//   - NC-C5（国旗絵文字13個 🇯🇵）  複数コードポイント1書記素。runes 単位だと割れる → characters 必須。
//   - NC-C6（空文字）              既存仕様維持。空は反映せず先頭参加者は '自分' のまま。
//   - NC-C7（nicknameProvider 経由・層またぎ伝播） 12超を流すと先頭参加者名が12にクランプ。

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mannaka/models/participant.dart';
import 'package:mannaka/providers/profile_provider.dart';
import 'package:mannaka/providers/search_provider.dart';

void main() {
  // build() の _autoFillHomeStation / _autoFillNickname が
  // SharedPreferences.getInstance() を呼ぶため、空のモックを用意する。
  // user_nickname が無い状態 → 初期の先頭参加者は id='1' name='自分'。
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

  String firstName(ProviderContainer c) => participantsOf(c).first.name;

  group('NC: setHomeNickname のデータ層クランプ（書記素12上限）', () {
    test('13文字のとき先頭12文字にクランプして反映される', () {
      final c = makeContainer();
      final n = makeNotifier(c);

      n.setHomeNickname('a' * 13);

      expect(firstName(c), 'a' * 12,
          reason: '12超は先頭12文字に切り詰める（参加者名 maxLength: 12 と統一）');
    });

    test('ちょうど12文字のときはクランプされず12文字のまま反映される', () {
      final c = makeContainer();
      final n = makeNotifier(c);

      n.setHomeNickname('b' * 12);

      expect(firstName(c), 'b' * 12,
          reason: '上限ちょうどは対象外（境界で1文字も欠けてはいけない）');
    });

    test('11文字のときはそのまま反映される', () {
      final c = makeContainer();
      final n = makeNotifier(c);

      n.setHomeNickname('c' * 11);

      expect(firstName(c), 'c' * 11,
          reason: '上限未満はクランプ非作動');
    });

    test('絵文字13個のときサロゲートペアを割らず先頭12個にクランプされる', () {
      final c = makeContainer();
      final n = makeNotifier(c);

      // '😀'(U+1F600) は UTF-16 で2コードユニット。substring(0,12) だと6個に化ける。
      // 書記素単位の characters.take(12) でのみ「絵文字12個」になる。
      n.setHomeNickname('😀' * 13);

      expect(firstName(c), '😀' * 12,
          reason: '書記素クラスタ単位で12にクランプし、サロゲートペアを途中で割らない');
    });

    test('国旗絵文字13個のとき複数コードポイントの書記素を割らず12個にクランプされる', () {
      final c = makeContainer();
      final n = makeNotifier(c);

      // '🇯🇵' は地域表示記号2個（U+1F1EF U+1F1F5）で1書記素。
      // runes.take(12) だと6個に割れる。characters.take(12) でのみ12個になる。
      n.setHomeNickname('🇯🇵' * 13);

      expect(firstName(c), '🇯🇵' * 12,
          reason: '複数コードポイントで1書記素の絵文字も書記素単位で数えて割らない');
    });

    test('空文字のときは反映されず先頭参加者は 自分 のまま（既存仕様維持）', () {
      final c = makeContainer();
      final n = makeNotifier(c);

      expect(firstName(c), '自分');
      n.setHomeNickname('');

      expect(firstName(c), '自分',
          reason: '空入力はデフォルト名に吸収する既存仕様を壊さない');
    });
  });

  group('NC-C7: 層またぎ伝播（nicknameProvider → 先頭参加者）のクランプ', () {
    test('nicknameProvider に13文字を流すと先頭参加者名が12文字にクランプされる', () async {
      final c = makeContainer();
      // build() で nicknameProvider への listen が登録される。先に生成しておく。
      makeNotifier(c);
      expect(firstName(c), '自分');

      // settings の onChanged 相当（nicknameProvider 更新）→ listener が setHomeNickname を呼ぶ。
      c.read(nicknameProvider.notifier).state = 'd' * 13;
      // listener は次のマイクロタスクで発火し得るため待つ。
      await Future<void>.microtask(() {});

      expect(firstName(c), 'd' * 12,
          reason: '探す画面に流れ込む経路でも12書記素にクランプされること（funnel は setHomeNickname 1本）');
    });
  });
}
