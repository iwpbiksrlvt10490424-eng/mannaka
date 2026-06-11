/// ホスト許可リスト判定の共通ヘルパー（共通処理は 1 箇所のみ）。
///
/// `reservation_url.dart` / `trusted_photo_url.dart` に同型で分散していた
/// 「scheme == https かつ host が許可 apex のドット境界配下」判定を集約する。
/// 判定強化（IDN 正規化等）は本ファイルのみに入れる。
library;

/// [url] が https かつ [allowedApexHosts] のいずれかの apex 自体、
/// またはそのドット境界サブドメインのとき true を返す。
///
/// 許可条件（AND）:
///   1. url が null でなくパース可能
///   2. scheme == 'https'
///   3. host（小文字化後）が apex 完全一致、または `.{apex}` で終わる
///
/// 前提: [allowedApexHosts] は小文字 apex ドメインのみ。
bool isHttpsHostAllowed(String? url, Set<String> allowedApexHosts) {
  if (url == null) return false;
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https') return false;
  final host = uri.host.toLowerCase();
  return allowedApexHosts
      .any((apex) => host == apex || host.endsWith('.$apex'));
}
