// Cycle 52（データ層クランプの積み残し）— settings の _loadPrefs が legacy 12超 nickname を
// ロード時にクランプする（UI maxLength を素通しする永続経路を塞ぐ）。
//
// 背景（なぜ UI の maxLength: 12 だけでは不十分か）:
//   settings_screen.dart の nickname TextField は maxLength: 12 を持つ（ML テストで凍結済み）。
//   しかし maxLength は *これから打つ* キー入力しか制限しない。アプリ更新前に保存された
//   user_nickname（12超の legacy 値）は initState → _loadPrefs（settings_screen.dart:42-74）で
//   *生のまま* 復元される:
//
//     final name = prefs.getString('user_nickname') ?? '';   // 例: 13文字
//     _nameCtrl.text = name;                                 // ← 13文字を生で表示
//     ref.read(nicknameProvider.notifier).state = name;      // ← 13文字を生で provider へ
//
//   結果として:
//     - 編集欄に12超が表示され、参加者名（maxLength:12）と二重基準になる。
//     - nicknameProvider が12超を保持 → reset()（生読み経路）や share の hostName 等
//       下流が12超を素通しする。
//
//   「UI maxLength だけでは prefs 復元経路を素通しする」が データ層クランプを入れた唯一の
//   根拠なので、その復元経路（_loadPrefs）を書記素12でクランプして凍結する。
//
// 方針（Engineer の Green 条件）:
//   _loadPrefs で読み出した user_nickname を、参加者名と *同じ数え方*（書記素 characters
//   単位の先頭12）にクランプしてから _nameCtrl.text / nicknameProvider に反映する。
//   12以下はそのまま（境界で欠落させない）。

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mannaka/providers/profile_provider.dart';
import 'package:mannaka/screens/settings_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ProviderContainer> pumpSettings(WidgetTester tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    // _loadPrefs は initState から起動する async（SharedPreferences.getInstance）。
    // 解決と setState 反映まで実時間で待つ。
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    return container;
  }

  /// nickname を編集する TextField（controller: _nameCtrl）の現在テキストを取得する。
  /// その TextField には Icons.edit_rounded が leading に並ぶ（settings_screen.dart:145）ため、
  /// edit アイコンと同じ Row 内の TextField を当てにせず、全 TextField から
  /// controller.text が非空のものを拾う（_loadPrefs 後は nickname 欄だけが値を持つ）。
  String nicknameFieldText(WidgetTester tester) {
    final fields = tester.widgetList<TextField>(find.byType(TextField));
    for (final f in fields) {
      final t = f.controller?.text ?? '';
      if (t.isNotEmpty) return t;
    }
    return '';
  }

  group('LP: _loadPrefs の legacy nickname 書記素12クランプ', () {
    testWidgets('legacy user_nickname が13文字のとき編集欄は12文字で復元される', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'user_nickname': 'a' * 13,
      });

      await pumpSettings(tester);

      expect(
        nicknameFieldText(tester),
        'a' * 12,
        reason: 'legacy 12超は復元時に書記素12へクランプして表示する'
            '（maxLength は復元値を制限しない）',
      );
    });

    testWidgets('legacy user_nickname が13文字のとき nicknameProvider も12文字になる', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'user_nickname': 'a' * 13,
      });

      final container = await pumpSettings(tester);

      expect(
        container.read(nicknameProvider),
        'a' * 12,
        reason: 'provider は single source of truth。12超を保持すると reset/share 等の'
            '下流が素通しする',
      );
    });

    testWidgets('legacy 絵文字13個のときサロゲートペアを割らず12個で復元される', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'user_nickname': '😀' * 13,
      });

      final container = await pumpSettings(tester);

      expect(container.read(nicknameProvider), '😀' * 12,
          reason: '書記素単位でクランプし絵文字を途中で割らない');
    });

    testWidgets('user_nickname がちょうど12文字のとき欠落せず12文字のまま復元される', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'user_nickname': 'b' * 12,
      });

      final container = await pumpSettings(tester);

      expect(nicknameFieldText(tester), 'b' * 12,
          reason: '境界ちょうどはクランプ対象外。1文字も欠けてはいけない');
      expect(container.read(nicknameProvider), 'b' * 12);
    });
  });
}
