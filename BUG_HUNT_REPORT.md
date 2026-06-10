## 確定バグ（重大度順）

### 1. [Critical] Firestore共有キャッシュのキーに絞り込み条件が含まれず、フィルタ済み結果が全ユーザーに30日間配信される
- **場所**: `/Users/sasakikyoutadashi/mannaka/lib/services/restaurant_cache_service.dart:24-27` / `lib/providers/search_provider.dart:706, 722-730, 769-774`
- **コード**: キーは `'${rLat}_${rLng}_$genre'` のみ。一方取得側は `HotpepperService.searchNearCentroid(... maxBudget: state.maxBudget, privateRoom: state.showPrivateRoom, freeDrink: state.showFreeDrink, lunch: ...)` とサーバーサイド絞り込み済みの結果を同キーへ `set`。読み出し(706行)も genre のみ照合、`cached.isNotEmpty` なら API を叩かない。コレクション `restaurant_cache_v2` は全ユーザー共有・TTL 30日（`_ttlMinutes = 30 * 24 * 60`、19行）。firestore.rules でも共有コレクションとして開放されていることを確認。
- **ユーザー影響**: ある駅グリッドで最初の検索者が「個室・予算上限」付きだと、その痩せた結果が30日間その地点の正となり、無条件検索の全ユーザーにも数件しか表示されない。
- **修正**: `_cacheKey` に maxBudget/privateRoom/freeDrink/lunch を含める。またはフィルタなし取得のみキャッシュ対象にする。

### 2. [High] 片側API失敗時の不完全な結果が同じFirestoreキャッシュに30日固定される
- **場所**: `lib/providers/search_provider.dart:751-774`
- **コード**: 空ガードは `if (hotpepperRestaurants.isEmpty && (hpFailed || gpFailed))` のみ。続く `if (hotpepperRestaurants.isNotEmpty) { RestaurantCacheService.set(...).ignore(); }` は `hpFailed`/`gpFailed` を見ないため、Hotpepper失敗+Google数件のマージ結果がそのまま30日永続化される。
- **ユーザー影響**: 一時的なレート制限の瞬間に誰かが検索すると、そのエリアが「Googleの店だけ」（予約・個室・予算データ欠落）で30日間・全ユーザーに固定。
- **修正**: Firestore への set は `!hpFailed && !gpFailed` のときのみ。

### 3. [High] ローカル永続データ（履歴/グループ/訪問ログ）が1件の破損で全件非表示→次の保存で物理上書き消去
- **場所**: `lib/providers/history_provider.dart:127-144, 163-188` / `lib/providers/group_provider.dart:28-39` / `lib/providers/visit_log_provider.dart:14-28`
- **コード**: 3箇所とも全件を1つの try で `.map(fromJson)` し、catch で state=[]（history はログのみ）。`HistoryEntry.fromJson` は `j['id'] as String` / `DateTime.parse(...)` の必須キャスト。その後 `add()` が `[entry, ...state]` で prefs を丸ごと上書きするため、旧データが復元不能になる。さらに **HistoryNotifier と VisitLogNotifier は `_loadFuture` の await がない**（group_provider.dart:9-15 で「保存してもすぐ出ない」根本原因として修正済みのレースが未移植）。`saved_share_drafts_provider.dart` は要素単位 try/catch + AsyncNotifier + mutation 直列化で正しく対策済みなのに3箇所に未展開。CLAUDE.md 既知リグレッション「historyProvider フィールド追加→デシリアライズエラー」に直結。
- **修正**: 要素単位 try/catch に統一、add/remove 前に `await _loadFuture`、ロード失敗時は `_save` を抑止。

### 4. [High] TabControllerリスナーが旧resultsをクロージャ保持し、再検索後のタブ切替で前回検索の駅をフェッチする
- **場所**: `lib/screens/results_screen.dart:70-83, 211-213`
- **コード**: `_rebuildTab` は `if (_tabCount == count) return;` で、タブ数が同じ（ほぼ常に5）だとリスナー未更新。リスナーは構築時の `results` を捕捉し `notifier.selectMeetingPointAndFetch(results[idx])`。「主要駅重視」トグル(352-357行)・条件変更シート(193-195行)は `calculate()` で results を差し替えるが、TabBar 表示だけ新 results になる。タブ index も リセットされない（initState の listenManual は _tappedIds クリアのみ）。
- **ユーザー影響**: 再検索後にタブをタップすると、新しい駅名の下に前回検索の別の駅の店リストが取得・表示される。
- **修正**: リスナー内で `ref.read(searchProvider).results[idx]` を読む + isCalculating true→false 遷移で `_tab?.index = 0`。

### 5. [High] タブ取得失敗時に selectedMeetingPoint/centroid を巻き戻さず、前の駅の店が新タブの店として表示される
- **場所**: `lib/providers/search_provider.dart:874-879, 923-931, 942-972` / `lib/screens/results_screen.dart:643-650`
- **コード**: フェッチ前に `state = state.copyWith(selectedMeetingPoint: point, centroidLat: lat, ...)` と先行変更し、失敗 return / 全 catch 節で `hotpepperRestaurants`（前駅のリスト）も selectedMeetingPoint も復元しない。`_baseRestaurants()` は `selectedMeetingPoint?.stationName == name` なら `state.hotpepperRestaurants` を返すため、失敗した新タブに前駅の店が流入。`hotpepperRestaurants` 非空のため `_isLoading`(759-766行) も false。
- **ユーザー影響**: 通信失敗時、B駅タブにA駅の店がB駅からの距離計算付きで表示され、誤った店で予約・集合し得る。
- **修正**: フェッチ前の point/centroid を控えて失敗全経路でロールバック、または selectedMeetingPoint 更新を成功後へ移す。

### 6. [High] タブ連打時のレース: 遅着レスポンスが現在タブの店リストを上書き
- **場所**: `lib/providers/search_provider.dart:921-941`
- **コード**: `await Future.wait([hpFuture, gpFuture])` の後、`state.selectedMeetingPoint` が依然自分の point かを検証せず `state = state.copyWith(hotpepperRestaurants: restaurants, ...)`。世代トークンなし。
- **ユーザー影響**: 未キャッシュタブ B→C を素早くタップすると、B のレスポンスが後着した場合 C タブに B 駅の店が表示される。
- **修正**: 世代カウンタを控えて await 後に不一致なら表示更新を中止（キャッシュ書込は継続可）。

### 7. [High] ホーム駅の自動復元が保存済みGeocoding座標を無視し、kStations最寄り駅の代理値で誤った駅をセット
- **場所**: `lib/providers/search_provider.dart:407-415, 1111-1118` / 保存側 `lib/screens/settings_screen.dart:581, 616-619`
- **コード**: 保存側は `prefs.setInt('home_station', idx)`（idx は `result.kIndex ?? nearestStationIndex(...)` の**代理値**）に加え `home_station_name`/`home_station_lat`/`home_station_lng` を保存する。しかし `_autoFillHomeStation()` と `setParticipantsFromHistory` 末尾は `prefs.getInt('home_station')` のみ読んで `setStation(first.id, homeIdx, kStations[homeIdx])` で kStations の駅名・座標に上書き。CLAUDE.md「保存された Geocoding 座標を最優先」「setParticipantsFromHistory 後の home station 再適用」の既知クラスに直撃。
- **ユーザー影響**: kStations 外の駅（例: 中目黒）をホーム駅にしたユーザーは、起動・グループ復元のたび「自分」の駅が最寄り主要駅（例: 恵比寿）に静かにすり替わり、中間地点が毎回ズレる。
- **修正**: name/lat/lng が揃っていれば `setStationWithCoords` で復元、int は旧データ用フォールバックに格下げ。

### 8. [High] 正常0件のタブが永久スケルトン表示になる（負キャッシュ禁止修正の副作用）
- **場所**: `lib/providers/search_provider.dart:932-936` + `lib/screens/results_screen.dart:759-766`
- **コード**: 正常0件は `if (restaurants.isNotEmpty)` でキャッシュされず、`_isLoading` は `selectedMeetingPoint一致 && hotpepperRestaurants.isEmpty && !restaurantCache.containsKey(name)` で「キャッシュにない=取得中」と推論するため、正常0件成功後に恒久 true。空状態・条件解除ボタンに到達しない。なお calculate() 側(779-782行)は空でも1位駅をキャッシュするため1位タブだけ挙動が異なる（方針不統一）。
- **修正**: `fetchedStations: Set<String>` を SearchState に持たせ、_isLoading をキャッシュ有無の推論から分離。

### 9. [Medium] セッションキャッシュにも部分失敗の結果が保存され、再試行されない
- **場所**: `lib/providers/search_provider.dart:923-936, 779-782`
- **コード**: `if (restaurants.isNotEmpty) { newCache[point.stationName] = restaurants; }` は hpFailed/gpFailed を見ない。calculate() 側 781行 `cache[results.first.stationName] = hotpepperRestaurants;` は部分失敗リストも無条件キャッシュ。
- **ユーザー影響**: 片側API失敗で開いたタブはセッション中ずっと不完全な店リストのまま（キャッシュヒットで即 return、再取得なし）。
- **修正**: 保存条件を `isNotEmpty && !hpFailed && !gpFailed` に統一。

### 10. [Medium] errorMessage がタブ取得成功・キャッシュヒット経路でクリアされず、エラーバナー残留＋空状態が「通信失敗」と偽表示
- **場所**: `lib/providers/search_provider.dart:863-871, 937-941`（copyWith: 365行）/ UI側 `results_screen.dart:308, 366, 848`
- **コード**: cache-hit 分岐と成功分岐の copyWith に `clearError: true` がない（calculate 成功時 812行のみあり）。UI は `state.errorMessage != null` で赤バナー常時表示、`_EmptyState(failed: errorMessage != null)` で空状態文言も失敗扱いに切替。
- **修正**: 両経路の copyWith に `clearError: true` を追加。

### 11. [Medium] 口コミ取得のHTTPエラー/例外を空配列として負キャッシュ→セッション中「口コミが見つかりませんでした」と偽表示
- **場所**: `lib/services/place_reviews_service.dart:110-111, 143-144`（正当な負キャッシュは115-121行の「placeマッチなし」のみ）/ 表示側 `lib/screens/restaurant_detail_screen.dart:1579, 1659-1663`
- **コード**: 非200・catch の両方で `_cache[key] = const [];`。60-67行のメモリキャッシュヒットがこれを即返し、詳細画面は `_attempted` フラグで再取得も抑止、`_reviews.isEmpty` → 「口コミが見つかりませんでした」。
- **修正**: 失敗時は `_cache` に書かない。戻り値を nullable にして失敗と0件を区別し再試行導線を出す。

### 12. [Medium] 駅検索: API失敗が「『◯◯』は見つかりませんでした」になる＋デバウンス後の古い応答が新結果を上書き
- **場所**: `lib/services/station_search_service.dart:26, 47-49` / `lib/widgets/station_search_sheet.dart:137-144, 445-447, 478-490`
- **コード**: `if (res.statusCode != 200) return [];` と `catch (_) { return []; }` で通信失敗が0件と区別不能。シート側は `merged.isEmpty && !_isSearching && hasQuery` で「見つかりませんでした」断言。さらにデバウンスコールバックは `value.trim() != _query` の一致ガードなしで `_apiResults = results; _isSearching = false;` を適用（発火済みタイマーの在空中HTTPは cancel 不能）。
- **修正**: search() は失敗を null/rethrow で返しシート側で通信エラー表示を分離。応答適用前に `if (value.trim() != _query.trim()) return;`。

### 13. [Medium] 行ったお店/予約済みのFirestore失敗が完全無音 ＋ 匿名認証失敗時のダミーUIDフォールバックが全失敗を隠蔽
- **場所**: `lib/providers/visited_restaurants_provider.dart:26-33, 44-50` / `lib/providers/reserved_restaurants_provider.dart:26-34, 45-52` / `lib/providers/auth_provider.dart:15-23`
- **コード**: _load/add の catch は `developer.log` のみ（rethrow・戻り値・state なし）。`ensureUid` は catch で `'device_${millisecondsSinceEpoch}'` を返すが、firestore.rules 実物を確認した結果 `match /users/{userId} { allow read, write: if request.auth != null && request.auth.uid == userId; }` のため、認証なしのこのUIDでは**必ず permission-denied**。機能上意味のない嘘の値で、下流の握りつぶしと合わさり全クラウド機能が無音失敗する。
- **ユーザー影響**: 通信不良/認証失敗時、タブが偽の「0件」表示。保存ボタンは成功した風に見えて保存されず、再起動後に消えていることに気づく。
- **修正**: AsyncNotifier 化でロード失敗を表示、add は rethrow/bool で通知。ensureUid は rethrow（フォールバック削除はユーザー合意の上で）。

### 14. [Medium] VotingScreen が build() 内で毎回新規 Firestore ストリームを生成し、setState のたびに再購読・ローディング点滅
- **場所**: `lib/screens/voting_screen.dart:125-126`（`stream: VotingService.watchSession(widget.sessionId)`）/ `lib/services/voting_service.dart:55-56`（呼ぶたび `snapshots()` 新規生成）
- **コード**: ホストの候補タップ(211行 `setState(() => _selectedForDecision = id)`)、投票フラグ(26/35/46行)、postFrame setState(156-160行)で setState が頻発し、StreamBuilder が毎回再購読 → `!snapshot.hasData` → スピナー。
- **修正**: initState で `late final _stream` を1回生成して渡す。

### 15. [Medium] タブ内スコアキャッシュのハッシュキーが不完全（コメント「すべての要素を含める」と不一致）
- **場所**: `lib/screens/results_screen.dart:658-669`
- **コード**: hash は `base.length` + participants + occasion + categories + groupRelation + maxBudget + showPrivateRoom + showFreeDrink + excludeChains のみ。直後の `scoreRestaurants` 呼び出し(673-694行)が使う `showFemaleFriendly`(687行)・`timeSlot`(691行、midpoint_service.dart:533-541 でハードフィルタ)・`selectedDate`(693行)・`centroidLat/Lng`(675-676行) が欠落。特に centroid は全タブ共有のグローバル state なので、キャッシュ済みタブをスワイプ中に構築→centroid 更新後も hash 一致でスコア・距離が**別の駅基準のまま**残り得る。
- **修正**: hash に timeSlot.index・selectedDate・showFemaleFriendly・centroidLat/Lng を追加し、`base.length` を内容ベースに置換。

### 16. [Low] setParticipantsFromHistory が重複名を一意化せず復元し、移動時間・公平性スコアが壊れる
- **場所**: `lib/providers/search_provider.dart:1074-1078` / `lib/services/midpoint_service.dart:128-129`
- **コード**: `Participant(id: '${e.key + 1}', name: e.value)` で一意化なし。`updateParticipantName`(500-523行)は「participantTimes が名前キーで衝突して壊れる」と明記して " (2)" 一意化済みなのに、この経路だけ素通し。midpoint 側は `times[label] = t;` で後勝ち上書き。
- **影響**: 一意化導入前の旧保存グループ/履歴に同名がいると、1人分の移動時間が消え総和・平均・標準偏差が歪む。
- **修正**: 復元時も同じ一意化ロジックを共通関数で適用。

## 改善提案（バグではないが直す価値あり）

1. **mounted チェック漏れ2箇所**: `settings_screen.dart:704-726 _addFavoriteStation`（await showModalBottomSheet 後に ref 使用）と `search_screen.dart:564-602 _pickStation`（584-601行で ref 使用）。同ファイルの `_pickHomeStation`(606行) は正しくガード済み。CLAUDE.md違反、稀に StateError クラッシュ。
2. **詳細画面 push の連打ガードなし**: `results_screen.dart:898-906 openDetail()`。二重 push で戻る2回＋口コミAPI二重取得（in-memoryキャッシュで実害は軽微）。
3. **日付指定の嘘コメント**: `search_provider.dart:237`「日付指定時は予約可能店舗のみ表示」/ `midpoint_service.dart:478-479` doc に対し、実装(542-546行)は「ハード除外にしない」と明記してフィルタしない。コメントを実装に合わせる。
4. **Hotpepper 店舗 id の空文字フォールバック**: `hotpepper_service.dart:202` `id: s['id']?.toString() ?? ''`。'' が複数店で衝突すると LINE 候補選択(`results_screen.dart:42-66`)・履歴重複防止(125行)が別の店と連動。スキップか決定的代替キーに。
5. **結果画面フィルタの整合性がシート閉鎖時の再検索に依存**: `setMaxBudget`/`setPrivateRoom`/`setFreeDrink` 自体はキャッシュをクリアせず、`_showConditionEditSheet`(results_screen.dart:163-196) の serverSideChanged 判定→`calculate()` だけが救済している。setter 単体でも安全なよう、サーバー条件変更 setter で restaurantCache をクリアするのが恒久策。

## 誤検知として却下した所見と理由

1. **「結果画面の絞り込みトグル（予算・個室・飲み放題）が駅別キャッシュを無効化せず旧条件データが残り続ける」（severity: high）** — 却下。これらの setter は結果画面では `_ConditionEditSheet` のチップ(results_screen.dart:2169-2190)からのみ呼ばれ、シートを閉じると `_showConditionEditSheet`(163-196行)が maxBudget/privateRoom/freeDrink/timeSlot/categories の変化を検出して `await notifier.calculate()` を実行する。calculate() は L811 で `restaurantCache: cache`（新規Map）に**全置換**するため、旧条件の駅別キャッシュは破棄され、主張された「タブ切替で旧条件データが出続ける」は発生しない。設計の脆さとして改善提案5に降格。
2. **「`.then((_)=>dispose)` の grep 1件ヒット」** — 所見自身が認定する通り `search_screen.dart:665-666` のドキュメンテーションコメントであり実コード違反なし。TextEditingController 6箇所はすべて State 所有 + dispose() 破棄を確認（例: `search_screen.dart:637-661 _ParticipantRowState`、`station_search_sheet.dart:155-159`）。非バグ。
3. **却下ではないが訂正**: 「正常0件タブが**永久**スケルトン」は、タブを離れて戻ると再フェッチ自体は走る（キャッシュ未登録のためリスナーが再取得）。ただし結果が0件である限りスケルトンに戻るため、ユーザー視点で「空状態に到達できない」点は事実。
4. レンズ1指定の除外対象（precacheImage の catchError、saved_share_drafts の チェーン用 catchError、main.dart:41 先行 ensureUid、geocoding/restaurant_cache の null 縮退）はいずれも正当な縮退であることをコードで確認済み（saved_share_drafts_provider.dart:27-33 は mutation チェーン保護として正しい実装）。

## 修正の推奨順序

1. **Firestore キャッシュ（バグ1+2）**: キーに絞り込み条件を追加 + `!hpFailed && !gpFailed` ガード。全ユーザー×30日に波及する汚染源を最初に止める（既存の汚染ドキュメントはコレクション名 v3 化で無効化するのが安全）。
2. **ローカル永続データ全滅（バグ3）**: 要素単位 try/catch + `_loadFuture` await + ロード失敗時の保存抑止。不可逆なデータ消去の防止を最優先群に。
3. **selectMeetingPointAndFetch の一括修正（バグ5+6+9+10）**: 同一メソッド内なので1コミットで、失敗時ロールバック・世代トークン・キャッシュ保存条件・clearError をまとめて直す。
4. **タブ同期（バグ4+8）**: リスナーの最新 results 参照 + index リセット + `fetchedStations` 導入で `_isLoading` 推論を廃止。3と合わせて results_screen の E2E（再検索→タブ切替→失敗→復帰）を回帰確認。
5. **ホーム駅復元（バグ7）**: 保存済み座標優先の復元に修正。
6. **失敗の可視化（バグ11+12+13）**: 口コミ負キャッシュ、駅検索エラー分離+クエリガード、visited/reserved+ensureUid（フォールバック削除はユーザー合意を取る）。
7. **残り（バグ14+15+16、改善提案1〜5）**: VotingScreen ストリーム、スコアハッシュ、重複名一意化、mounted/連打ガード/コメント修正。

各段階で `flutter analyze` 0 issues / `flutter test` 全パス + 該当 E2E の目視確認（CLAUDE.md 回帰チェックリスト準拠）。