// TDD Red フェーズ
// Cycle 56: firestore.rules 系セキュリティテストの重複ヘルパー
//           `_extractMatchBlock` / `_normalizeWhitespace` を共有モジュールへ集約。
//
// 背景:
//   `firestore_rules_restaurant_cache_v2_cycle54_test.dart`（4 件）と
//   `firestore_rules_cache_guards_cycle55_test.dart`（8 件）が
//   同一ロジックの `_extractMatchBlock` を private で**重複定義**しており、
//   cycle55 のコメントが `// cycle54 test の _extractMatchBlock と同方式` と
//   重複を自認している（CLAUDE.md「共通処理は 1 箇所のみ（コピペ禁止）」違反）。
//   `_normalizeWhitespace` も cycle55 にのみ存在。
//
// 修正方針（Engineer 向け）:
//   両ヘルパーを単一の共有ファイル
//   `test/security/support/firestore_rules_helpers.dart` に
//   **public** で集約し、cycle54 / cycle55 はそこから import して使う。
//   2 つの `_extractMatchBlock` 実装は同一だが、`indexOf('{')` ではなく
//   match 行内の `lastIndexOf('{')` を起点にブレースマッチングする
//   cycle54/55 版（`{document=**}` パスパラメータの誤認なし）を正とする。
//   `firestore.rules` / `lib/` / `functions/` には一切触れない。
//
// このファイルは共有ヘルパーの**判別力を凍結**する単体テスト:
//   - extractMatchBlock: 正常抽出 / 未存在 null /
//                        `{document=**}` ネストブレース誤認なし /
//                        サブコレクション（入れ子 match）も全体抽出 /
//                        セグメント完全一致（部分一致で誤マッチしない）
//   - normalizeWhitespace: 連続空白の畳み込み / 冪等性
//
// 共有ファイルが未存在のため、本テストは import 解決に失敗して Red になる。

import 'package:flutter_test/flutter_test.dart';

import 'firestore_rules_helpers.dart';

void main() {
  group('extractMatchBlock', () {
    const rules = '''
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /restaurant_cache_v2/{document=**} {
      allow read: if true;
      allow write: if request.auth != null;
    }

    match /voting_sessions/{sessionId} {
      allow read: if true;
      match /votes/{voteId} {
        allow write: if false;
      }
    }
  }
}
''';

    test('対象コレクションがあるとき本体を抽出して返す', () {
      final block = extractMatchBlock(rules, 'restaurant_cache_v2');
      expect(block, isNotNull);
      expect(block, contains('allow read: if true;'));
      expect(block, contains('allow write: if request.auth != null;'));
    });

    test('対象コレクションが無いとき null を返す', () {
      final block = extractMatchBlock(rules, 'does_not_exist');
      expect(block, isNull);
    });

    test('パスパラメータ {document=**} の開きブレースを本体と誤認しない', () {
      // 単純な indexOf('{') 実装だと {document=**} の `{` を本体開始とみなし、
      // 中身が空文字（"document=**" 直後で閉じる）になってしまう。
      final block = extractMatchBlock(rules, 'restaurant_cache_v2');
      expect(block, isNotNull);
      // 本体には許可宣言が含まれ、パスパラメータ文字列は本体外なので含まれない。
      expect(block, contains('allow read'));
      expect(block!.contains('document=**'), isFalse);
    });

    test('入れ子 match（サブコレクション）を含む親ブロックを最後まで抽出する', () {
      // ブレースマッチングが入れ子の match まで正しく対応 } を取れること。
      final block = extractMatchBlock(rules, 'voting_sessions');
      expect(block, isNotNull);
      expect(block, contains('match /votes/{voteId}'));
      expect(block, contains('allow write: if false;'));
    });

    test('セグメント完全一致で照合し部分一致では誤マッチしない', () {
      // `restaurant_cache` を探したとき `restaurant_cache_v2` に誤マッチしない。
      const onlyV2 = '''
match /restaurant_cache_v2/{document=**} {
  allow read: if true;
}
''';
      final block = extractMatchBlock(onlyV2, 'restaurant_cache');
      expect(block, isNull);
    });
  });

  group('normalizeWhitespace', () {
    test('連続する空白・タブを 1 個の空白に畳み込む', () {
      expect(normalizeWhitespace('if  false'), 'if false');
      expect(normalizeWhitespace('allow\t\tread:   if true'),
          'allow read: if true');
    });

    test('冪等である（2 回適用しても結果が変わらない）', () {
      const input = 'allow   write:\t\tif request.auth   != null';
      final once = normalizeWhitespace(input);
      final twice = normalizeWhitespace(once);
      expect(twice, once);
    });
  });
}
