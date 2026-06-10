// Cycle 52（データ層クランプの積み残し）— SearchNotifier.reset() の書記素12クランプ。
//
// 背景（なぜ build()/setHomeNickname のグリーンだけでは不十分か）:
//   nickname の funnel は「1箇所集約」を謳いつつ、実際には先頭参加者の name を
//   生成/更新する経路が *3本* ある:
//     1) build():391-397   … 初期構築   → _clampNickname 済み（initial_build_test で凍結・Green）
//     2) setHomeNickname:427 … 変更反映 → _clampNickname 済み（nickname_clamp_test で凍結・Green）
//     3) reset():996-1007  … リセット   → ★ nicknameProvider を *生で* 読み、クランプを通さない
//
//   search_provider.dart:998-1003 抜粋（現状 = バグ）:
//     final nickname = ref.read(nicknameProvider);
//     state = SearchState(participants: [
//       Participant(id: '1', name: nickname.isEmpty ? '自分' : nickname), // ← _clampNickname を通らない
//     ]);
//
//   nicknameProvider は splash_screen.dart:74-78 が起動時に prefs の user_nickname を
//   *生で* seed する。legacy データに12超の user_nickname が残っていると
//   nicknameProvider が12超を保持し得る。その状態で reset()（例: 「最初からやり直す」
//   導線）を踏むと、先頭参加者（自分）の表示名が12超のまま再生成される。
//
//   build()（経路1）と setHomeNickname（経路2）は _clampNickname を通すのに、
//   reset()（経路3）だけ素通しする ＝ 同じ表示位置に「12上限 vs 無制限」の二重基準が残る。
//   CLAUDE.md「同パターンの全箇所を一括修正（過去3回以上ユーザー指摘）」に正面抵触。
//
// 方針（Engineer の Green 条件）:
//   reset() の先頭参加者生成も build()/setHomeNickname と *同じ* 書記素クランプ
//   （_clampNickname 相当 = characters.take(12)）を通す。空文字の既存仕様
//   （'自分' へ吸収）は壊さないこと。
//
// なぜ書記素（characters）単位か:
//   Flutter の TextField maxLength は書記素クラスタ単位（絵文字1個=1）。データ層を
//   substring/runes で切るとサロゲートペア・国旗・ZWJ を途中で割り、文字化け／不正な
//   UTF-16 を生む。参加者名と「同じ数え方」で揃えるため characters.take(12) 相当で切る。

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mannaka/models/participant.dart';
import 'package:mannaka/providers/profile_provider.dart';
import 'package:mannaka/providers/search_provider.dart';

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    // build() の microtask（_autoFillHomeStation/_autoFillNickname）が
    // SharedPreferences.getInstance() を呼ぶため空のモックを敷く。
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  ProviderContainer makeContainer() {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    return container;
  }

  String firstName(ProviderContainer c) =>
      c.read(searchProvider).participants.first.name;

  group('RC: reset() の書記素12クランプ（funnel 経路3の積み残し）', () {
    test('nicknameProvider が13文字のとき reset 後の先頭参加者は12文字にクランプされる', () {
      // splash_screen:74 が legacy prefs を seed した状態を再現。
      final c = makeContainer();
      c.read(nicknameProvider.notifier).state = 'a' * 13;
      final n = c.read(searchProvider.notifier);

      n.reset();

      expect(
        firstName(c),
        'a' * 12,
        reason: 'reset() も build()/setHomeNickname と同じく書記素12にクランプすること。'
            'reset だけ nicknameProvider を生で使うと12上限が破れる',
      );
    });

    test('ちょうど12文字のとき reset 後も12文字のまま（境界・1文字も欠けない）', () {
      final c = makeContainer();
      c.read(nicknameProvider.notifier).state = 'b' * 12;
      final n = c.read(searchProvider.notifier);

      n.reset();

      expect(firstName(c), 'b' * 12,
          reason: '上限ちょうどはクランプ対象外。境界で欠落させない');
    });

    test('11文字のとき reset 後もそのまま（上限未満はクランプ非作動）', () {
      final c = makeContainer();
      c.read(nicknameProvider.notifier).state = 'c' * 11;
      final n = c.read(searchProvider.notifier);

      n.reset();

      expect(firstName(c), 'c' * 11);
    });

    test('nicknameProvider が空のとき reset 後の先頭参加者は 自分（既存仕様維持）', () {
      final c = makeContainer();
      // nicknameProvider は初期値 '' のまま。
      final n = c.read(searchProvider.notifier);

      n.reset();

      expect(firstName(c), '自分',
          reason: '空入力をデフォルト名に吸収する既存仕様（reset:1003）を壊さない');
    });

    test('絵文字13個のとき reset 後はサロゲートペアを割らず先頭12個になる', () {
      final c = makeContainer();
      // '😀'(U+1F600) は UTF-16 で2コードユニット。substring(0,12) だと6個に化ける。
      c.read(nicknameProvider.notifier).state = '😀' * 13;
      final n = c.read(searchProvider.notifier);

      n.reset();

      expect(
        firstName(c),
        '😀' * 12,
        reason: '書記素クラスタ単位で12にクランプし、サロゲートペアを途中で割らない',
      );
    });

    test('ZWJ家族絵文字13個のとき reset 後は結合書記素を割らず12個になる', () {
      final c = makeContainer();
      // 👨‍👩‍👧‍👦 は ZWJ で4人を結合した1書記素。runes.take(12) だと壊れる。
      const family = '👨‍👩‍👧‍👦';
      c.read(nicknameProvider.notifier).state = family * 13;
      final n = c.read(searchProvider.notifier);

      n.reset();

      expect(
        firstName(c),
        family * 12,
        reason: 'ZWJ 結合書記素を1個として数え12書記素で切る（characters 必須）',
      );
    });
  });

  // import 済みであることのコンパイルガード（未使用 import の analyze 警告回避）。
  test('Participant 型が解決できる（コンパイルガード）', () {
    const p = Participant(id: '1', name: 'x');
    expect(p.name, 'x');
  });
}
