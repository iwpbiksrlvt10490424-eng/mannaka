// 守護テスト: 「失敗を空/nullで偽装する」クラスのバグを機械的に禁止する。
// 背景: catch { return []; } が通信失敗を「0件」に偽装し、負のキャッシュ経由で
// 新宿タブが永久0件になる実害を起こした（2026-06-10）。再発をルールでなく機械で防ぐ。
//
// 合格条件: lib/services/ と lib/providers/ の catch ブロック内の
// 「return []/null/{}/const []」は、(a) rethrow を伴う、または
// (b) 直近に「縮退OK:」注釈（理由つき）がある、のどちらかでなければならない。
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('catchブロックで失敗を空値に偽装していない（縮退OK注釈なしの握りつぶし禁止）', () {
    final targets = [
      ...Directory('lib/services').listSync().whereType<File>(),
      ...Directory('lib/providers').listSync().whereType<File>(),
    ].where((f) => f.path.endsWith('.dart'));

    final violations = <String>[];
    final catchRe = RegExp(r'catch\s*\([^)]*\)\s*\{');
    final emptyReturnRe =
        RegExp(r'return\s+(\[\]|null|\{\}|const\s+\[\]|<[^>]+>\[\])\s*;');

    for (final f in targets) {
      final src = f.readAsStringSync();
      final lines = src.split('\n');
      for (final m in catchRe.allMatches(src)) {
        // catch の開き括弧から対応する閉じ括弧までを素朴に走査
        var depth = 0;
        var i = src.indexOf('{', m.start);
        final start = i;
        while (i < src.length) {
          if (src[i] == '{') depth++;
          if (src[i] == '}') {
            depth--;
            if (depth == 0) break;
          }
          i++;
        }
        final block = src.substring(start, i + 1);
        if (!emptyReturnRe.hasMatch(block)) continue;
        if (block.contains('rethrow')) continue;
        // 注釈は catch ブロック内 or 直前5行のどちらかにあれば良い
        final lineNo = src.substring(0, m.start).split('\n').length;
        final ctxAbove = lines
            .sublist((lineNo - 6).clamp(0, lines.length), lineNo)
            .join('\n');
        if (block.contains('縮退OK') || ctxAbove.contains('縮退OK')) continue;
        violations.add('${f.path}:$lineNo');
      }
    }

    expect(violations, isEmpty, reason: '''
失敗を空値で偽装している catch を検出:
${violations.join('\n')}

修正方法（どちらか）:
1. rethrow して呼び出し側でエラー表示する（原則こちら）
2. 本当に縮退が正しい場合のみ、catch直前に「// 縮退OK: <理由>」を書く
''');
  });
}
