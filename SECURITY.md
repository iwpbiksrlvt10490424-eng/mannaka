# セキュリティチェックリスト（常時実施）

## 🔴 現在の既知リスク

### 1. Firebase設定のハードコード
- **場所**: `lib/firebase_options.dart`
- **内容**: APIキー、プロジェクトID等
- **リスク**: Firebaseキーは公開が前提（Firebase Security Rulesで制御）だが、Rulesを適切に設定しないと全データが読み書き可能
- **対応策**: Firebase Security Rulesを必ず設定・定期レビューする

---

## ✅ 毎回コード変更時にチェックする項目

### APIキー・シークレット
- [ ] 新しいAPIキー・トークン・パスワードをコードに直書きしていないか
- [ ] `.env`や`secrets.dart`などのファイルが`.gitignore`に含まれているか
- [ ] `git log`に過去のキーが残っていないか

### 入力バリデーション
- [ ] ユーザー入力（駅名・名前等）に最大文字数制限があるか
- [ ] URLやディープリンクのパラメータをサニタイズしているか
- [ ] `url_launcher`で開くURLは`http/https/mailto`のみ許可しているか

### 通信セキュリティ
- [ ] HTTPSのみ使用（HTTPは禁止）
- [ ] 外部APIレスポンスのエラーハンドリングが適切か（クラッシュしないか）
- [ ] タイムアウトが設定されているか（無限待機を防ぐ）

### データ保存
- [ ] `SharedPreferences`に機密情報（パスワード等）を保存していないか
- [ ] `debugPrint`でAPIキーや個人情報をログ出力していないか
- [ ] Firestoreに不要な個人情報を書き込んでいないか

### 位置情報
- [ ] GPS座標を第三者サービスに送信する場合はユーザーへの説明があるか
- [ ] 位置情報の使用はプライバシーポリシーに記載されているか

### 依存パッケージ
- [ ] `flutter pub outdated`で既知の脆弱性があるパッケージをチェック
- [ ] 不要なパッケージ（使っていないのにpubspecに残っているもの）がないか

---

## 🔧 推奨改善（優先度順）

1. **高**: Foursquareキーをバックエンドプロキシ経由に移行
2. **高**: Firebase Security Rulesの設定・確認
3. **中**: `flutter_secure_storage`パッケージ導入（センシティブデータの暗号化保存）
4. **中**: ログ出力の整理（本番ビルドでは`debugPrint`を無効化）
5. **低**: 証明書ピンニング（高セキュリティが必要な場合）

---

## 🌐 Web 版 / Cloud Functions / 広告セキュリティ（2026-05-17 追加）

Aimachi の Web 展開・SEO 流入・広告マネタイズに伴う**追加要件**。
ネイティブと共有する Cloud Functions プロキシを前提とする。

### A. シークレット配置（絶対ルール）

| 区分 | 配置 | クライアント可否 |
|---|---|---|
| Hotpepper / Google Places / Foursquare API キー | Cloud Functions 環境変数のみ | **NG** |
| Google Maps SDK（地図描画）| Web HTML / Info.plist | 可（HTTP Referer / Bundle ID 制限必須） |
| Firebase API キー | クライアント可 | 可（App Check で悪用防止） |

**Flutter Web ビルドの絶対事実**:
- `lib/config/secrets.dart` の文字列は `flutter build web` で **JS バンドルに平文で含まれる**
- 難読化しても reverse engineering で必ず漏れる
- → 外部 API は**すべて Cloud Functions プロキシ経由**

### B. Cloud Functions プロキシ

```
[Client (Web/Native)] → [Firebase App Check] → [Cloud Functions] → [外部 API]
                                                     ↑
                                       API キーは環境変数で管理
```

- 各 endpoint は **App Check トークン**を必須化、検証失敗で 401
- Web: reCAPTCHA Enterprise v3 / iOS: DeviceCheck / Android: Play Integrity
- レートリミット: IP あたり 60 req/min、App Check ID あたり 30 req/min（超過は 429 + 60 秒クール）
- 実装: Firestore atomic counter or Cloud Tasks

### C. CORS

許可 Origin:
- `https://aimachi.app`, `https://*.aimachi.app`
- `http://localhost:3000`（dev only、本番ビルドでは除外）

それ以外は全拒否。`Access-Control-Allow-Credentials` は使わない（Cookie 認証を持たない設計）。

### D. Content Security Policy（Web）

```
default-src 'self';
script-src 'self' https://www.gstatic.com https://www.google.com https://pagead2.googlesyndication.com;
style-src 'self' 'unsafe-inline';
img-src 'self' data: https://maps.googleapis.com https://places.googleapis.com https://imgfp.hotp.jp https://pagead2.googlesyndication.com;
connect-src 'self' https://*.cloudfunctions.net https://firebase.googleapis.com;
frame-src https://googleads.g.doubleclick.net;
frame-ancestors 'none';
```

- AdSense / AdMob を入れるときは `script-src` / `frame-src` に限定して追加
- `frame-ancestors 'none'` でクリックジャッキング防止

### E. 入力 sanitization

Cloud Functions 側で **必ず検証**（クライアント検証だけに依存しない）:
- 駅名: `kStations` / `kAllTokyoStations` の許可リストに含まれるもののみ
- 参加者名: 12 文字以内、HTML タグ・スクリプト混入を弾く（`<`, `>`, `&lt;` 等を escape）
- 緯度経度: 日本領域内のみ（lat 24〜46, lng 122〜146）
- 文字種: Unicode カテゴリで日本語＋英数記号のみ

### F. HTTPS / HSTS

- 本番ドメイン: HSTS 有効（max-age=31536000, includeSubDomains, preload）
- HTTP → HTTPS 301 リダイレクト
- TLS 1.2 以上のみ許可

### G. SEO 用ランディング

- 静的生成（Next.js SSG / Astro）で**ビルド時にコンテンツ確定**
- 動的データ（駅別おすすめ）は **ISR で 1 日 1 回更新**
- ランディング自体は API キー不要（事前生成済み）
- 構造化データ（JSON-LD: WebApplication, BreadcrumbList）必須
- `sitemap.xml` + `robots.txt` 配置、Google Search Console 登録

### H. 広告連携時のセキュリティ

#### AdMob（ネイティブ）
- ATT 同意フローを **必ず**実装（UMP SDK 経由）
- 子ども向けタグなし（COPPA 対象外を明示）
- Test Ad ID で開発、本番ビルド時のみ Production Ad ID
- `Info.plist` の SKAdNetworkItems 最新化

#### AdSense（Web）
- 自動広告 (Auto Ads) は使わない（CSP / レイアウト破綻防止）
- 手動配置のみ、`<ins class="adsbygoogle">` 単位
- 「広告」ラベル必須（景品表示法、JIAA ガイドライン）
- ユーザー追跡 cookie は GDPR/CCPA 対応で同意取得

### I. 環境分離

- **dev**: 別 Firebase プロジェクト、`dev.aimachi.app`、テスト用 API キー
- **prod**: 本番 Firebase、`aimachi.app`、本番 API キー
- `.env.local` `.env.production` で完全分離
- Cloud Functions の env vars も環境別に管理

### J. 監査ログ（90 日保管）

- 外部 API 呼出: App Check ID（IP マスク済）, クエリ, ステータス
- App Check 検証失敗
- レートリミット超過
- Firestore Security Rules 違反
- **個人情報（氏名・メール・生座標）はログにも残さない**

### K. インシデント対応

#### API キー漏洩を検知したとき
1. Google Cloud Console / Hotpepper 管理画面でキーを即ローテート
2. 旧キーで動作する古いビルドは Force Update を促す
3. インシデント記録: 漏洩経緯・影響・対応を本書「チェック実施記録」に追記

#### Cloud Functions 異常アクセス
1. Firebase Cloud Logging で対象 App Check ID 特定
2. App Check token revoke + IP 一時ブロック（Cloud Armor）
3. ログを 90 日保管、必要なら警察相談

### L. CI チェック必須項目

- `flutter analyze` 0 issues
- `flutter test` 全パス
- `npm run lint && npm run test`（Web 側追加）
- secrets スキャン: `gitleaks detect --source . --redact`
- 通らないと main マージ禁止

### M. Web 版実装ロードマップ（セキュリティ視点）

- [ ] Cloud Functions プロキシ実装（既存タスク #69 と統合）
- [ ] App Check を Web/Native 同時導入
- [ ] ネイティブの `lib/config/secrets.dart` から外部 API キーを撤去
- [ ] Web 版立ち上げ時に CSP / HSTS を最初から有効化
- [ ] Firestore Security Rules 監査
- [ ] reCAPTCHA Enterprise v3 セットアップ（Web）

---

## 📋 チェック実施記録

| 日付 | 実施者 | 変更内容 | 問題発見 |
|------|--------|----------|---------|
| 2026-03-11 | Claude | 初回チェック | Foursquare APIキーハードコード検出 |
| 2026-03-18 | Claude (Engineer) | HotpepperService debugPrint $e → ${e.runtimeType} に修正 | APIキーログ漏洩リスク対応 |
| 2026-03-19 | Claude (Engineer) | voting_sessions Firestoreルール強化 + hostName/voterName バリデーション追加 + Foursquareキー secrets.dart 移行確認・既知リスク削除 | Cycle 13 セキュリティ強化 |
| 2026-05-17 | Claude (Engineer) | Web 版立ち上げに向けたセキュリティ要件を追記（Cloud Functions プロキシ / App Check / CORS / CSP / 入力 sanitization / 広告連携 / 監査ログ等） | Web 機能拡張前の事前固定 |

