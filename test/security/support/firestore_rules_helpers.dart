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

/// firestore.rules から voting_sessions セクション
/// （先頭の `//` コメント連続行＋match ブロック全体）を `<<VOTING_SECTION>>`
/// プレースホルダ 1 個に置換して返す。
///
/// cycle38/39/40 に三重コピペされていた private `_exciseVotingSection` を
/// CLAUDE.md「共通処理は 1 箇所のみ（コピペ禁止）」に従い集約したもの。
/// voting_sessions セクションが存在しない入力はそのまま返すため冪等。
String extractNonVotingContent(String content) {
  final lines = content.split('\n');
  final matchIdx = lines.indexWhere(
    (l) => RegExp(r'match\s*/voting_sessions/').hasMatch(l),
  );
  if (matchIdx < 0) return content;

  var startIdx = matchIdx;
  while (startIdx - 1 >= 0 && lines[startIdx - 1].trimLeft().startsWith('//')) {
    startIdx--;
  }

  final matchLine = lines[matchIdx];
  final blockOpenCol = matchLine.lastIndexOf('{');
  if (blockOpenCol < 0) return content;

  var depth = 1;
  var endIdx = matchIdx;
  var done = false;
  for (var i = matchIdx; i < lines.length && !done; i++) {
    final line = lines[i];
    final startCol = (i == matchIdx) ? blockOpenCol + 1 : 0;
    for (var j = startCol; j < line.length; j++) {
      final ch = line[j];
      if (ch == '{') {
        depth++;
      } else if (ch == '}') {
        depth--;
        if (depth == 0) {
          endIdx = i;
          done = true;
          break;
        }
      }
    }
  }

  final excised = <String>[
    ...lines.sublist(0, startIdx),
    '<<VOTING_SECTION>>',
    ...lines.sublist(endIdx + 1),
  ];
  return excised.join('\n');
}

/// voting_sessions セクション以外の firestore.rules content（snapshot）。
/// voting 以外の正当な rules 変更時は、cycle38/39/40 の 3 ファイルではなく
/// この 1 定数だけを追従させる。
const String kExpectedNonVotingSnapshot = r'''rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // デフォルト deny — 明示的に許可されていないパスは全て拒否
    match /{document=**} {
      allow read, write: if false;
    }
    // ユーザーデータ: 本人のみ読み書き可能
    match /users/{userId}/{document=**} {
      allow read, write: if request.auth != null
          && request.auth.uid == userId;
    }
<<VOTING_SECTION>>
    // 位置情報セッション:
    // - create は本人（host）のみ
    // - update（位置情報の送信）は **招待された相手** のみ可
    //   （owner 本人が自分のセッションに送れないよう明示的に弾く）
    // - delete は host のみ
    match /location_sessions/{sessionId} {
      allow read: if request.auth != null;
      allow create: if request.auth != null
          && request.auth.uid == request.resource.data.ownerUid;
      allow update: if request.auth != null
          && request.auth.uid != resource.data.ownerUid;
      allow delete: if request.auth != null
          && request.auth.uid == resource.data.ownerUid;
    }
    // 旧 飲食店検索キャッシュ（死蔵）。クライアント・Functions とも v3 へ移行済みで
    // 裸 restaurant_cache 参照は 0 件。旧 Photo URL 公開（課金経路）と無検証 write を
    // 残さないため if false 閉塞（撤去せず温存し、閉塞の意図を rules 上で明示）。
    match /restaurant_cache/{document=**} {
      allow read, write: if false;
    }
    // 飲食店検索結果のキャッシュ v3（公開情報、service/Functions のリネーム先）
    // write は top-level キー形状 + 型を固定し、想定外フィールド注入と
    // restaurants への list 以外の書込（reader のパース破壊）を遮断する。
    match /restaurant_cache_v3/{document=**} {
      allow read: if true;
      allow write: if request.auth != null
          && request.resource.data.keys().hasOnly(['restaurants', 'cached_at'])
          && request.resource.data.restaurants is list
          && request.resource.data.cached_at is timestamp;
    }
    // Cloud Functions 専用検索キャッシュ（admin SDK 経由のみアクセス）。
    // 一般クライアントからの直接アクセスは拒否。
    match /search_midpoint_cache_v1/{document=**} {
      allow read, write: if false;
    }
    // LINE 共有開始ログ（分析用、書き込みのみ・読み取り無し）
    match /line_share_initiated/{docId} {
      allow create: if true;
      allow read: if false;
      allow update: if false;
      allow delete: if false;
    }
    // 集計データ（まんなか指数ランキング・時間帯需要等）
    // 読み取りは公開（ランキング表示用）、書き込みは認証済みユーザー。
    // write は top-level キー形状を正規 writer（analytics_service.dart）の set
    // ペイロードに固定し、集計カウンタ・updated_at を型固定する。read が公開なので
    // 想定外フィールド注入やカウンタへの非数値混入が全クライアントのランキングを
    // 汚染するのを rules 単独で遮断する（restaurant_cache_v3 と同パターン）。
    // area は String? で null 書き込みが正規（logReservationTap /
    // logRestaurantDecided）なので hasOnly に含めるのみで型固定しない。
    match /station_counts/{document=**} {
      allow read: if true;
      allow write: if request.auth != null
          && request.resource.data.keys().hasOnly(['station_name', 'station_index', 'count', 'updated_at'])
          && request.resource.data.count is int
          && request.resource.data.updated_at is timestamp;
    }
    match /station_demand/{document=**} {
      allow read: if true;
      allow write: if request.auth != null
          && request.resource.data.keys().hasOnly(['station_name', 'time_slot', 'day_of_week', 'count', 'updated_at'])
          && request.resource.data.count is int
          && request.resource.data.updated_at is timestamp;
    }
    match /category_demand/{document=**} {
      allow read: if true;
      allow write: if request.auth != null
          && request.resource.data.keys().hasOnly(['category', 'click_count', 'updated_at'])
          && request.resource.data.click_count is int
          && request.resource.data.updated_at is timestamp;
    }
    match /reservation_leads/{document=**} {
      allow read: if true;
      allow write: if request.auth != null
          && request.resource.data.keys().hasOnly(['restaurant_name', 'category', 'area', 'lead_count', 'updated_at'])
          && request.resource.data.lead_count is int
          && request.resource.data.updated_at is timestamp;
    }
    match /decided_restaurants/{document=**} {
      allow read: if true;
      allow write: if request.auth != null
          && request.resource.data.keys().hasOnly(['restaurant_name', 'category', 'area', 'decided_count', 'updated_at'])
          && request.resource.data.decided_count is int
          && request.resource.data.updated_at is timestamp;
    }
    // 個別行動ログ（書き込みのみ、読みは Admin SDK 経由）
    // create のみ許可、read/update/delete はクライアントからは不可
    match /search_logs/{document=**} {
      allow create: if request.auth != null;
    }
    match /restaurant_clicks/{document=**} {
      allow create: if request.auth != null;
    }
    match /reservation_logs/{document=**} {
      allow create: if request.auth != null;
    }
    match /share_logs/{document=**} {
      allow create: if request.auth != null;
    }
    match /filter_logs/{document=**} {
      allow create: if request.auth != null;
    }
    match /sort_logs/{document=**} {
      allow create: if request.auth != null;
    }
    match /decision_logs/{document=**} {
      allow create: if request.auth != null;
    }
  }
}
''';
