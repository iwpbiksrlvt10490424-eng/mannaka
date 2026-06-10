// Cycle 53 — Critic（review_feedback.md / Cycle 52）の ISSUES_FOUND を Red で凍結する。
//
// 背景（Cycle 52 の主張の破綻）:
//   Cycle 52 は「nickname の書記素12クランプを funnel である setHomeNickname の1本に集約」と
//   謳ったが、SearchNotifier.build()（search_provider.dart:391-397）に *第二の未クランプ経路* が
//   残っている:
//
//     final initialName = ref.read(nicknameProvider);
//     return SearchState(participants: [
//       Participant(id: '1', name: initialName.isEmpty ? '自分' : initialName), // ← クランプを通らない
//     ]);
//
//   ref.listen(:388) は build *後の変化時のみ* 発火する。splash_screen.dart:74 は
//   アプリ起動時に prefs の user_nickname を nicknameProvider.state へ seed するため、
//   searchProvider が build される時点で nicknameProvider が既に 12 超（legacy データ）を
//   保持し得る。その場合 *先頭参加者は 12 超のまま生成される*。
//
//   実証（probe 済み）:
//     - provider=13 & prefs user_nickname=13（splash 経路）: build 直後 13 → microtask の
//       _autoFillNickname が prefs を読んで 12 にクランプ（自己修復するが「1箇所集約」は未達。
//       build 直後に 13 文字が一瞬露出し、UI が build 直後に先頭名を同期参照すると 12 超が見える）。
//     - provider=13 & prefs 空（divergence）: build 直後 13 → microtask 後も **13 のまま**。
//       _autoFillNickname の prefs 読みが救済しないため永久に未クランプ（ISSUE-1 本体）。
//
//   → 「クランプを1箇所に集約」を本当に満たすには build() の初期構築経路自体でクランプする
//     必要がある（setHomeNickname と同じ書記素 take(12)）。Engineer は _clampNickname 相当を
//     抽出し build:396 と setHomeNickname:427 の双方で使うこと。
//
// なぜこのテストが必要か（ISSUE-2 = TDD の根幹欠落）:
//   既存テスト（nickname_clamp_test）は setHomeNickname を直接 / listener 経由でしか叩かず、
//   build() の初期構築経路（initialName 由来の先頭参加者）を一度も検証していない。
//   「UI maxLength だけでは prefs 復元/初期構築経路を素通しする」が データ層クランプを入れた
//   唯一の根拠なのに、その経路のテストが無い。ここで凍結する。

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
    // SharedPreferences.getInstance() を呼ぶ。モック未設定だと同期テストの完了後に
    // MissingPluginException がリークして失敗するため、空のデフォルトを敷いておく
    // （個別テストは setMockInitialValues で上書きする）。
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  ProviderContainer makeContainer() {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    return container;
  }

  String firstName(ProviderContainer c) =>
      c.read(searchProvider).participants.first.name;

  // _autoFillNickname / _autoFillHomeStation は SharedPreferences.getInstance()（async）を
  // await する。Duration.zero のマイクロタスク回しでは getInstance() の解決に届かず flaky に
  // なるため、初期構築 microtask が確実に完走する実時間（50ms）を待つ（probe で確認済み）。
  Future<void> settle() async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }

  group('IB: build() 初期構築経路の書記素12クランプ（Critic ISSUE-1/2）', () {
    test('起動時に nicknameProvider が13文字でも先頭参加者は build 直後に12文字になる', () {
      // splash_screen:74 が seed した状態を再現（searchProvider 生成より前）。
      final c = makeContainer();
      c.read(nicknameProvider.notifier).state = 'a' * 13;

      // build() を走らせ、microtask を待たずに同期参照する（＝初期構築経路そのものを検証）。
      expect(
        firstName(c),
        'a' * 12,
        reason: 'build() の初期構築でも書記素12にクランプすること。'
            'microtask の _autoFillNickname に依存して後追い修復するのは「1箇所集約」未達',
      );
    });

    test('prefs 復元値が無く nicknameProvider のみ13文字のとき microtask 後も12文字に保たれる', () async {
      // divergence: nicknameProvider=13 だが prefs user_nickname は空。
      // _autoFillNickname は prefs を読むため救済せず、build:396 が唯一の防衛線になる。
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final c = makeContainer();
      c.read(nicknameProvider.notifier).state = 'b' * 13;
      c.read(searchProvider); // build をトリガ（initialName=13 で先頭参加者を構築）

      // build → microtask（_autoFillNickname は prefs 空で何もしない）まで待つ。
      await settle();

      expect(
        firstName(c),
        'b' * 12,
        reason: 'prefs に裏付けが無い provider 値でも先頭参加者は永久に12を超えてはいけない'
            '（ISSUE-1: 現状は13のまま未クランプで残る）',
      );
    });

    test('prefs の user_nickname が13文字のとき復元後の先頭参加者は12文字になる', () async {
      // ISSUE-2 が要求した prefs 復元経路の直接検証。_autoFillNickname → setHomeNickname。
      // 既存実装でクランプされるはず（不変条件として凍結）。
      SharedPreferences.setMockInitialValues(<String, Object>{
        'user_nickname': 'c' * 13,
      });
      final c = makeContainer();
      c.read(searchProvider); // build をトリガ → _autoFillNickname を schedule

      await settle();

      expect(
        firstName(c),
        'c' * 12,
        reason: 'prefs に保存された legacy 12超 nickname は復元時に12へクランプされること',
      );
    });
  });

  group('IB-ZWJ: ZWJ 結合絵文字を書記素単位で割らない（Critic ISSUE-3）', () {
    test('ZWJ家族絵文字13個のとき結合書記素を割らず先頭12個にクランプされる', () {
      final c = makeContainer();
      final n = c.read(searchProvider.notifier);

      // 👨‍👩‍👧‍👦 は ZWJ で4人を結合した *1書記素*（複数コードポイント）。
      // runes.take(12) だと結合が壊れて化ける。characters.take(12) でのみ「12個」になる。
      const family = '👨‍👩‍👧‍👦';
      n.setHomeNickname(family * 13);

      // family * 12 と完全一致 ＝ ZWJ シーケンスを途中で割らず家族絵文字12個ぴったり。
      // codepoint/runes 単位で切ると壊れた部分シーケンスになり、この等値は成立しない。
      expect(
        firstName(c),
        family * 12,
        reason: 'ZWJ 結合書記素を1個として数え、12書記素で切る（途中で割らない）',
      );
    });
  });

  // 参加者モデルが import 済みであることを担保（未使用 import の analyze 警告回避）。
  test('Participant 型が解決できる（コンパイルガード）', () {
    const p = Participant(id: '1', name: 'x');
    expect(p.name, 'x');
  });
}
