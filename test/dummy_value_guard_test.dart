// 守護テスト: ダミー値（取得不能データを固定値で埋める）を機械的に禁止する。
// 根本原因＝「変更時に固定値フォールバックを書いて嘘の値を表示する」を再発防止。
// 背景(2026-06): 徒歩時間を解析不能時に「5分」固定、Google評価を「0.0」埋め＝
// 存在しない情報を断言しLINEにも配信していた。CLAUDE.md「ダミー値禁止」をコードで強制。
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ダミー値ガード（固定値フォールバック禁止）', () {
    final services = ['hotpepper_service.dart', 'google_places_service.dart'];

    test('distanceMinutes を1以上の固定リテラルで埋めない（0=不明のみ可）', () {
      for (final f in services) {
        final src = File('lib/services/$f').readAsStringSync();
        // distanceMinutes: 5 のような固定値を禁止。0 と 変数/式 は許可。
        final bad = RegExp(r'distanceMinutes:\s*[1-9]\d*\b').hasMatch(src);
        expect(bad, isFalse,
            reason: '$f: distanceMinutes を固定値で埋めている（不明は0にすること）');
      }
    });

    test('rating/averageRating を非nullの数値で埋めない（?? null か未指定のみ可）', () {
      for (final f in services) {
        final src = File('lib/services/$f').readAsStringSync();
        // 行単位で判定。rating(評価値)を ?? 数値 で埋めるのを禁止。
        // userRatingCount等の「件数(Count)」は0=0件で正当なので除外。
        for (final line in src.split('\n')) {
          final low = line.toLowerCase();
          if (!low.contains('rating')) continue;
          if (low.contains('count')) continue; // 件数は別概念
          final bad = RegExp(r'\?\?\s*[0-9]').hasMatch(line);
          expect(bad, isFalse,
              reason: '$f: rating を固定値で埋めている → "$line"（不明はnullに）');
        }
      }
    });

    test('徒歩時間の正規表現は「約」も解析できる（取りこぼし防止）', () {
      final src = File('lib/services/hotpepper_service.dart').readAsStringSync();
      // 徒歩(\d+)分 のような"約"非対応の正規表現が無いこと
      final hasWalkRegex = src.contains('徒歩');
      if (hasWalkRegex) {
        final tooNarrow = RegExp(r"徒歩\\\(\\d\+\\\)分|徒歩\(\\d\+\)分").hasMatch(src);
        // 緩く: 「徒歩約?」を含むこと（約対応済み）を確認
        expect(src.contains('徒歩約?'), isTrue,
            reason: 'hotpepper: 徒歩時間の正規表現が「約N分」を取りこぼす（徒歩約?(\\d+)分 にする）');
      }
    });
  });
}
