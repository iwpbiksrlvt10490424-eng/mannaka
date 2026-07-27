# セキュリティレビュー

## 判定: PASS

対象ブランチ: `feature/home-redesign-20260529`
（リブランド まちあい→あいまち ＋ お気に入り駅/グループ機能削除 ＋ `firestore.rules` ハードニング ＋ Web版リブランド）

CRITICAL・WARNING なし → `ISSUE` 行なし。今回の実質変更は **セキュリティ強化方向** で、独立に再検証して問題を検出しませんでした。

### CRITICAL（即時修正必須）
なし。

### WARNING（修正推奨）
なし。

### INFO

**`firestore.rules`（強化された点／検証済み）**
- 旧 `restaurant_cache`（裸・死蔵）を `allow read, write: if false` で閉塞。旧 Photo URL の公開（課金経路）と無検証 write を撤去し攻撃面を縮小。
  - `restaurant_cache_service.dart` は `restaurant_cache_v3` を使用（`_collection = 'restaurant_cache_v3'`）と確認。裸 `restaurant_cache` へのクライアント参照ゼロ → 閉塞がアプリ動作を壊さない。
- 集計5コレクション（`station_counts` / `station_demand` / `category_demand` / `reservation_leads` / `decided_restaurants`）に `keys().hasOnly([...])` ＋ カウンタ `is int` ＋ `updated_at is timestamp` を付与。read 公開ゆえのフィールド注入・非数値混入によるランキング汚染を rules 単独で遮断。
- **`analytics_service.dart` の5つの `set(merge:true)` ペイロードを実読し、全て新ルールの許可キー集合・型と厳密一致を確認**（`area` は String? のため型固定せず hasOnly のみ、も一致）。ハードニングが正規書き込みを誤ブロックしない。
- 新規セキュリティテスト（cycle80 / cycle87 ほか計42件）を独立実行 → **All tests passed!**

**横断チェック（全クリア）**
- APIキー・トークンの直書きなし。`lib/config/secrets.dart` は gitignore 済みかつ非追跡（追跡は `.example` のみ）。
- `http://`（非HTTPS）新規混入なし。
- ログへの機密/PII 出力なし（catch は `${e.runtimeType}` 方針を維持、生 `$e` へ退行なし）。
- SharedPreferences への機密保存なし（`anon_user_id` 等の非機密のみ）。
- Web版（`web-app/`）は文言リブランドのみ。APIキー・`AIza`・`dangerouslySetInnerHTML` の新規混入なし＝XSS 経路増なし。
- 新規/変更テストに APIキー・個人情報の混入なし。AndroidManifest・Info.plist は表示名等の変更のみ。

### フォローアップ（脆弱性ではない・運用判断）
1. **デプロイ前確認**: `hasOnly` は `merge:true` 適用**後のドキュメント全体**を評価する。本番の既存集計ドキュメントに旧ルール時代の余剰フィールドが残っていると、以後の increment write が拒否され `縮退OK` catch でカウンタが静かに停止しうる。ルール反映前に既存ドキュメントのキー集合を要確認（実データがなく本レビューでは未検証）。
2. 集計カウンタは依然、認証済みユーザーが形状正当な水増し（count++ の連打）を実行しうる（既存設計由来。本変更で形状・型は制限強化済み）。恒久対策は Cloud Functions 側集計への移行。

### 未確認
- Firestore emulator でのルール実挙動、および本番 deploy 後の挙動（上記フォローアップ1）は静的検証のみで未実施。
- シミュレータ/実機でのE2E動作確認は本セキュリティレビュー範囲外（未実施）。
