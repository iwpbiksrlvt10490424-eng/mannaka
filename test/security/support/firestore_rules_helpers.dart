// firestore.rules 系セキュリティテストの共有ヘルパー（Cycle 56）。
//
// cycle54 / cycle55 のテストが private で重複定義していた
// `_extractMatchBlock` / `_normalizeWhitespace` を、CLAUDE.md「共通処理は
// 1 箇所のみ（コピペ禁止）」に従いここへ public で集約する。

/// `match /<collection>/... { ... }` ブロックの本体（本体開き `{` から
/// 対応する `}` まで）を抜き出す。見つからなければ null。
///
/// 注意: パスは `match /restaurant_cache/{document=**} {` のように
/// パスパラメータの `{document=**}` を含むため、単純な `indexOf('{')` だと
/// パスパラメータのブレースを本体と誤認する。本体ブレースは match 文の
/// 行内で最後に現れる `{`（パスパラメータの後の本体開きブレース）なので、
/// それを起点にブレースマッチングする。コレクション名はセグメント完全一致で
/// 照合するため、部分一致（`restaurant_cache` が `restaurant_cache_v2` に
/// 当たる等）では誤マッチしない。
String? extractMatchBlock(String content, String collection) {
  // セグメント完全一致のため、前後をスラッシュで囲んだトークンを探す。
  final marker = 'match /$collection/';
  final markerIdx = content.indexOf(marker);
  if (markerIdx < 0) return null;

  // match 文の行末まで（本体開きブレースは同じ行にある）。
  final lineEnd = content.indexOf('\n', markerIdx);
  final headerEnd = lineEnd < 0 ? content.length : lineEnd;
  final headerLine = content.substring(markerIdx, headerEnd);
  final lastBraceInLine = headerLine.lastIndexOf('{');
  if (lastBraceInLine < 0) return null;
  final braceStart = markerIdx + lastBraceInLine;

  var depth = 0;
  for (var i = braceStart; i < content.length; i++) {
    final ch = content[i];
    if (ch == '{') depth++;
    if (ch == '}') {
      depth--;
      if (depth == 0) {
        return content.substring(braceStart + 1, i);
      }
    }
  }
  return null;
}

/// 空白の揺れ（`if  false` など）を吸収して許可宣言を照合するため、
/// 連続する空白・タブを 1 個の空白に正規化する。冪等。
String normalizeWhitespace(String s) =>
    s.replaceAll(RegExp(r'[ \t]+'), ' ');
