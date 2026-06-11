/// 口コミ投稿者写真 URL ガード（共通処理は 1 箇所のみ）。
///
/// 公開キャッシュ `place_reviews_cache` は攻撃者が任意の `authorPhotoUrl` を
/// 注入できるため、読み取り側でホスト許可リスト検証を行う。
/// Google Places attribution の photoUri 配信元は googleusercontent.com /
/// ggpht.com の 2 ドメインのみ。判定本体は host_allowlist.dart に委譲する。
library;

import 'host_allowlist.dart';

/// 口コミ投稿者写真としてロードを許可するかを返す。
///
/// 許可条件（AND）:
///   1. url が null でなくパース可能
///   2. scheme == 'https'
///   3. host が `googleusercontent.com` / `ggpht.com` 自体、
///      またはそのドット境界サブドメイン
bool isTrustedAuthorPhotoUrl(String? url) =>
    isHttpsHostAllowed(url, const {'googleusercontent.com', 'ggpht.com'});
