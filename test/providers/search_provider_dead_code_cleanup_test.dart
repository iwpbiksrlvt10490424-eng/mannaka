// Cycle 51 — dead code `restoreFromHistoryPoint` を削除し、
//            「参加者上限を全生成経路で統一」を真に成立させる構造ガード。
//
// 背景（Cycle 50 Critic ISSUES_FOUND / current_task.md）:
//   Cycle 50 は setParticipantsFromHistory に上限9人クランプを入れ「データ層の
//   参加者生成を全経路で統一した」と報告した。だが search_provider.dart には
//   同じ「名前リスト→participants 無クランプ生成」パターンを持つ
//   restoreFromHistoryPoint が残っており、これは上限ガードが無い未クランプ経路。
//   さらに repo 全域 grep で呼び出しゼロの dead code。
//   → CLAUDE.md「呼出ゼロの関数/Widget は即削除」「同パターンの全箇所を一括修正」
//     に正面抵触し、Cycle 50 の「全経路統一」報告は不正確だった。
//
// 方針（削除＝Engineer の Green 条件）:
//   restoreFromHistoryPoint（コメント〜本体）を丸ごと削除する。削除すれば
//   未クランプ経路と二重メンテが同時に消え、名前リストからの一括生成は
//   上限ガード付きの setParticipantsFromHistory 1本に収束する。
//
//   - G1 は現状 *Red*（restoreFromHistoryPoint がソースに残っている）。
//     Engineer が定義ごと削除すると Green。
//   - G2 は現状 *Red*（名前リスト一括生成パターンがソースに2箇所ある）。
//     削除後は setParticipantsFromHistory の1箇所のみで Green。
//   - G3 は現状 *Red*（一括生成2に対しクランプ1で、未クランプ経路が1本残る）。
//     削除後は 一括生成1 = クランプ1 で「未クランプ経路ゼロ」が成立し Green。
//   - G4 は現状の正しい不変条件（上限定数は単一・両生成経路が参照）を凍結する
//     特性テスト。実装が正しければ Green のまま。
//
// 補足: これらはソース文字列ベースの構造ガード。削除済みメソッドはコンパイル時に
//   参照できないため、振る舞いではなくソース定義の存在/不在で凍結する。
//   参加者上限の *振る舞い* 側は search_provider_participant_cap_test.dart が担保する。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  // テスト実行時の CWD はパッケージルート（flutter test の仕様）。
  final source =
      File('lib/providers/search_provider.dart').readAsStringSync();

  // 名前リストから participants を一括生成するパターン。
  // restoreFromHistoryPoint / setParticipantsFromHistory が共有していた形。
  final bulkGenPattern = RegExp(r"Participant\(id: '\$\{e\.key \+ 1\}', name:");
  // 上限9人で名前リストを切り詰めるクランプ。
  final clampPattern = RegExp(r'\.take\(_maxParticipants\)');

  group('G1: dead code restoreFromHistoryPoint の削除', () {
    test('restoreFromHistoryPoint はソースから削除されている', () {
      expect(
        source.contains('restoreFromHistoryPoint'),
        isFalse,
        reason: '呼び出しゼロの dead code（未クランプ生成経路）は定義ごと削除すること',
      );
    });
  });

  group('G2: 名前リストからの一括生成は1経路のみ', () {
    test('一括生成パターンはソース内に1箇所だけ存在する', () {
      final count = bulkGenPattern.allMatches(source).length;
      expect(
        count,
        1,
        reason: '名前リスト→participants の一括生成は '
            'setParticipantsFromHistory の1本に収束させる'
            '（restoreFromHistoryPoint 削除で2→1）',
      );
    });
  });

  group('G3: 一括生成のたびに上限クランプが伴う（未クランプ経路ゼロ）', () {
    test('一括生成パターン数と _maxParticipants クランプ数が一致する', () {
      final bulkGen = bulkGenPattern.allMatches(source).length;
      final clamp = clampPattern.allMatches(source).length;

      expect(clamp, greaterThan(0),
          reason: 'クランプが1つも無ければ上限ガードが効いていない');
      expect(
        bulkGen,
        clamp,
        reason: 'すべての一括生成経路が _maxParticipants でクランプされること'
            '（未クランプ経路が1本でも残るとここが不一致になる）',
      );
    });
  });

  group('G4: 参加者上限は単一定数 + 両生成経路が参照（凍結）', () {
    test('上限定数 _maxParticipants = 9 が単一の真実として宣言されている', () {
      expect(
        RegExp(r'static const _maxParticipants = 9;').hasMatch(source),
        isTrue,
        reason: '上限はマジックナンバーでなく単一定数で持つ',
      );
    });

    test('addParticipant が件数ガードで _maxParticipants を参照する', () {
      expect(
        source.contains('state.participants.length >= _maxParticipants'),
        isTrue,
        reason: '追加経路（addParticipant）は件数で上限を打ち止める',
      );
    });

    test('setParticipantsFromHistory が take(_maxParticipants) でクランプする', () {
      expect(
        clampPattern.hasMatch(source),
        isTrue,
        reason: '復元経路（setParticipantsFromHistory）は名前リストを上限で切り詰める',
      );
    });
  });
}
