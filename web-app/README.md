# Aimachi Web

Aimachi の Web 版（Next.js 14 App Router）。
**中間地点 + 食事のお店検索を SEO 流入経路として展開**するための実装。

## アーキテクチャ

```
[Web ユーザー] → [Next.js (静的SSG + クライアント API)]
                       ↓ App Check token
                 [Cloud Functions /searchMidpoint]
                       ↓
                 [Hotpepper + Google Places]
```

- **SEO**: トップ + 駅別 LP は静的生成（SSG）、Google にフルクロール対応
- **インタラクティブ機能**: `/search` でクライアントから Cloud Functions を呼ぶ
- **セキュリティ**: API キーはサーバー側のみ。App Check で入口検証

## セットアップ

### 1. 依存をインストール

```bash
cd web-app
npm install
```

### 2. 環境変数を設定

`.env.example` をコピーして `.env.local` を作成し、Firebase Console の値を入れる。

```bash
cp .env.example .env.local
```

埋める値:
- `NEXT_PUBLIC_FIREBASE_API_KEY`: Firebase Console > プロジェクト設定 > 全般 > Web アプリ
- `NEXT_PUBLIC_FIREBASE_APP_ID`: 同上
- `NEXT_PUBLIC_RECAPTCHA_SITE_KEY`: Firebase App Check で reCAPTCHA Enterprise 設定後
- `NEXT_PUBLIC_APPCHECK_DEBUG_TOKEN`: 開発時のみ（後述）

### 3. App Check（dev 用デバッグトークン）

Firebase Console > App Check > Web アプリ > デバッグトークン管理 で発行。
発行したトークンを `.env.local` の `NEXT_PUBLIC_APPCHECK_DEBUG_TOKEN` に貼る。

### 4. ローカル起動

```bash
npm run dev
```

http://localhost:3000 で確認。

## デプロイ

### Vercel（推奨）

```bash
npm i -g vercel
vercel
```

または GitHub 連携で自動デプロイ。

### Firebase Hosting

```bash
npm run build
firebase deploy --only hosting
```

`firebase.json` に hosting セクション追加が必要（別途実装）。

## SEO

- 全ページに OG / Twitter / canonical / JSON-LD（WebApplication + MobileApplication schema）
- `/sitemap.xml` / `/robots.txt` 自動生成
- 駅別 LP (`/stations/[name]`) は人気駅を SSG、その他は ISR
- `next.config.mjs` で X-Frame-Options / HSTS / Referrer-Policy 等のセキュリティヘッダ

## セキュリティ

`SECURITY.md` に準拠。主な事項:
- API キーをクライアント側コードに置かない（Cloud Functions プロキシ経由）
- App Check 全クライアント呼出で必須
- CSP / HSTS / X-Frame-Options を Next.js Middleware で設定

## ディレクトリ

```
app/
  page.tsx              トップ（SEO 価値訴求）
  layout.tsx            メタデータ + JSON-LD
  globals.css           Tailwind
  search/page.tsx       中間地点検索 UI（インタラクティブ）
  stations/[name]/page.tsx  駅別 LP（SSG / 動的フォールバック）
  sitemap.ts            sitemap.xml 生成
  robots.ts             robots.txt 生成
lib/
  types.ts              共通型
  stations.ts           駅データ + ヘルパー
  firebase.ts           Firebase Web SDK 初期化
  appCheck.ts           App Check トークン取得
  api.ts                Cloud Functions クライアント
components/
  StationPicker.tsx     駅入力（候補表示）
  RestaurantCard.tsx    お店カード
```

## 次のステップ（Phase 3+）

- Firebase Hosting / Vercel に本番デプロイ + ドメイン (`aimachi.app`)
- reCAPTCHA Enterprise セットアップ + App Check 本番有効化
- Google Search Console / Bing Webmaster に sitemap 登録
- 記事（`/blog/[slug]/page.tsx`）追加で長尾 SEO
- AdSense 申請（DAU が増えた後）
