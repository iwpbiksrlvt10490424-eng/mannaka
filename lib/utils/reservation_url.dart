/// 予約 URL ガード（共通処理は 1 箇所のみ）。
///
/// 正規の予約 URL 生成元は Hotpepper API `urls.pc`（= www.hotpepper.jp）のみ。
/// scheme と host 許可リストの AND で判定し、フィッシング誘導を閉じる。
library;

import 'host_allowlist.dart';

/// 予約 URL として開くことを許可するかを返す。
///
/// 許可条件（AND）:
///   1. scheme == 'https'
///   2. host が `hotpepper.jp` 自体、または `.hotpepper.jp` で終わる
bool isReservationUrlAllowed(String url) =>
    isHttpsHostAllowed(url, const {'hotpepper.jp'});
