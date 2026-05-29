# Aimachi ハンドブック（完全版）

このドキュメントは、Aimachi プロジェクト（Web 版・iOS アプリ・バックエンド・運用）を
**プログラミング未経験の人でもゼロから理解できる**ようにまとめた総合ノートです。

「専門用語が出てきたら必ずその場で平易に定義する」「コード片には日本語コメントで意図を書く」「なぜそうするのかを毎回説明する」の3点を貫いています。

---

## このハンドブックの読み方

- **1〜2章** は「Aimachi って何？」を理解する章です。コードを読む前に必ず目を通してください。
- **3〜4章** は「全体のしくみ」と「どんな道具を使っているか」の地図です。これを頭に入れると、5章以降の細かい話で迷子になりません。
- **5〜8章** はコードの解説です。実際にコードを読みながら参照すると効果的です。
- **9〜11章** は「安全」「集客」「計測」の話で、運用上重要です。
- **12〜14章** はお金と運用です。リリース後の日常作業の指針になります。
- **15章** は「次にやるなら何？」のアイデア集です。

各章は **独立して読める** ように書いていますので、必要な部分だけ拾い読みしても大丈夫です。

---

## 目次

1. [プロジェクト全体像](#1-プロジェクト全体像)
2. [用語集（先に読むと楽）](#2-用語集先に読むと楽)
3. [アーキテクチャ](#3-アーキテクチャ)
4. [使用ツール・サービス一覧](#4-使用ツールサービス一覧)
5. [Web 版（Next.js）コード解説](#5-web-版nextjsコード解説)
6. [バックエンド（Cloud Functions）コード解説](#6-バックエンドcloud-functionsコード解説)
7. [iOS アプリ（Flutter）の位置づけ](#7-ios-アプリflutterの位置づけ)
8. [データの流れ（リクエスト → レスポンス）](#8-データの流れリクエスト--レスポンス)
9. [セキュリティ設計](#9-セキュリティ設計)
10. [SEO（検索エンジン最適化）](#10-seo検索エンジン最適化)
11. [アクセス解析（Analytics）](#11-アクセス解析analytics)
12. [マネタイズ（収益化）](#12-マネタイズ収益化)
13. [ドメイン・DNS 設計](#13-ドメインdns-設計)
14. [デプロイ・運用](#14-デプロイ運用)
15. [今後の拡張アイデア](#15-今後の拡張アイデア)

巻末：付録 A（FAQ）、付録 B（参考リンク）、付録 C（チートシート）

---

## 1. プロジェクト全体像

### 1.1 Aimachi とはひとことで言うと

**Aimachi（あいまち）** は「**集まる場所をパッと決めるアプリ**」です。
3人以上のグループで食事に行くとき、住んでいる場所がバラバラだと「どこで集まる？」「何のお店にする？」とLINEで延々と話し合いが続きがちです。Aimachiはこれを **入力すれば自動で提案してくれる** ツールに置き換えます。

サービスは2つの形態で提供しています。
- **Web版**：[https://app.aimachi.jp](https://app.aimachi.jp) でURLを開けばすぐ使える
- **iOSアプリ**：App Storeに「Aimachi」（App ID `6761008332`）として公開済み

両方で同じ問題を解きますが、後述のとおり強みが少しずつ違います。

### 1.2 解決したい困りごと

**幹事業務の負担**：飲み会・OB会・ママ友会などで「どこ集合？」「どこのお店？」と何度も聞かれて疲弊する人は多いです。Aimachiは入力するだけで答えが出るので、幹事の負担が一気に減ります。

**住んでいる場所がバラバラ**：「いつも私だけ家から遠い」という不公平感は人間関係にひびを入れることがあります。**移動時間が公平になる中間地点** を機械的に出すことで、誰かが損する状況を避けます。

**お店選びに時間が溶ける**：「焼肉？」「寿司？」「個室ある？」とグループLINEで延々議論しても結論が出ないことがあります。Aimachiは候補を**評価順に並べて提示**するので、議論ではなく選択になります。

### 1.3 ターゲットユーザー

メインターゲットは **20〜30代の女性** で、月に1回以上グループで食事をする層です。理由は次のとおりです。

- 女性は「お店の雰囲気」「個室」「予算」を重視する傾向があり、Aimachi の比較軸と合う
- 20〜30代はスマホで予約まで完結する習慣があり、コンバージョン（予約成立）に直結する
- グループでの飲食頻度がもっとも高い世代

ただしターゲットを絞りすぎないようUIは中性的にしてあり、男性・40代以上にも違和感なく使えます。

### 1.4 ビジネスモデル

完全無料で提供し、収益は次の3つから得ます。

1. **Google AdSense**：Webページに広告を表示し、表示・クリック単位で収益化
2. **A8.net アフィリエイト**：一休.com・Retty 経由でお店を予約してもらうと、予約金額の数%または定額が報酬として入る
3. **iOSアプリのストアアフィリエイト**（少額）

「広告だけ」だとPVが膨大に必要で割に合いません。Aimachi は**お店選び＝購買意欲が高い瞬間**に表示されるため、アフィリエイト報酬で稼ぐ設計です。

### 1.5 Web版とiOS版の役割分担

| 場面 | Web版 | iOSアプリ |
|---|---|---|
| 初回利用 | ◎ URLクリックで即使える | △ App Storeでインストールが必要 |
| SEO流入 | ◎ Google検索から流入 | × ストア内検索のみ |
| 検索精度 | ○ 直線距離ベース | ◎ 鉄道移動時間ベース（Dijkstra法） |
| 履歴管理 | × | ○ 端末内に保存 |
| グループ保存 | × | ○ よく集まるメンバーを登録 |
| LINE共有 | △ コピペ | ○ ネイティブ共有 |
| 通知 | × | ○ |
| 広告収益 | ◎ AdSense運用可能 | △ ストア広告のみ |

戦略は次のとおりです。

1. **Web版でSEO流入を集める**：検索で見つけてもらい、まず無料で価値提供
2. **アプリへ誘導**：Web版で気に入った人にApp Storeへ降ろし、リピーター化
3. **収益は主にWeb側**：アフィリエイト報酬とAdSenseはWebの方が桁違いに稼ぎやすい

---

## 2. 用語集（先に読むと楽）

このプロジェクトには「Web開発の一般用語」「Aimachi独自の用語」「SEO/広告の用語」が混ざっています。後の章で同じ言葉が何度も出るので、ここでまとめて頭に入れておきましょう。**わからない単語が出たら必ずここに戻ってください**。

### 2.1 Web開発の基本用語

#### API（エーピーアイ）
**Application Programming Interface** の略。あるシステムが他のシステムに「データくれ」「処理して」と頼むための **窓口** です。

例：天気予報サイトが「東京の今日の天気を教えて」と気象庁のAPIに問い合わせると、気象庁が「晴れ、最高25度」と返してくる、というやり取り。Aimachiでは Hotpepper API（居酒屋情報）と Google Places API（口コミ・写真）を呼んでいます。

#### エンドポイント
APIの **問い合わせ先URL** のこと。たとえば `https://api.example.com/restaurants` というURLにPOSTすれば飲食店情報が返ってくる、その `restaurants` の部分や全体を「エンドポイント」と呼びます。

#### CORS（コルス）
**Cross-Origin Resource Sharing** の略で、ブラウザのセキュリティ機構です。

簡単に言うと「**あるサイトのJavaScriptから、別ドメインのサーバーへ通信していいか**」のルール。これがないと悪意のあるサイトが任意のAPIを叩いて情報を盗めてしまうので、サーバー側で「このドメインからの通信だけ許可」と明示する必要があります。

Aimachiでは Cloud Functions が「`aimachi.jp` と `app.aimachi.jp` 以外は拒否」と設定しています。

#### CDN（シーディーエヌ）
**Content Delivery Network**。世界中にサーバーを置いて、ユーザーの一番近い場所から配信する仕組み。Vercel は内部で CDN を使っていて、東京のユーザーには東京のサーバーから返します。

#### DNS（ディーエヌエス）
**Domain Name System**。`aimachi.jp` のような人間が読める名前を、`185.199.108.153` のような数字のIPアドレスに変換する仕組みです。電話帳と同じ。

#### CNAME / Aレコード
DNSのレコード（電話帳の項目）の種類です。
- **Aレコード**：「このドメインはこのIP」と直接書く
- **CNAME**：「このドメインは別のドメインを指します」と転送指定

たとえば `app.aimachi.jp` の CNAME を `cname.vercel-dns.com` にすると、`app.aimachi.jp` にアクセスした人は実質 Vercel のサーバーへ繋がります。

#### SSL/TLS証明書
HTTPS通信（`https://` で始まるURL）に必要な電子証明書。ブラウザの鍵マークがこれです。Vercelやお名前.com経由で自動取得され、コードから意識する必要はほぼありません。

#### 環境変数
プログラムを動かすときに **外から渡す設定値**。コードに直接書きたくないAPIキーや、開発/本番で値を変えたいURLなどを入れます。

Aimachiでは Vercel と Cloud Functions のそれぞれに環境変数を登録しています。「APIキーをコードに書かない」のは漏洩対策の基本です。

#### JSON（ジェイソン）
データを文字列で表現する形式。`{"name": "山田", "age": 25}` のように `{ }` で囲んでキーと値を書きます。APIのやり取りは99%この形式です。

#### Webhook（ウェブフック）
「何かが起きたら自動でURLを叩いて通知する」しくみ。たとえば「予約が入ったら指定したURLにPOSTする」など。Aimachiでは現在は使っていませんが、将来A8.netからの成果通知などで使う可能性があります。

#### OAuth（オーオース）
「Googleでログイン」「Twitterでログイン」のような認証のしくみ。Aimachi本体は現状ログイン不要ですが、App Store Connect・Vercel・Firebase などの管理画面で使われています。

### 2.2 Aimachi固有の用語

#### 中間地点
参加者全員の出発駅の **座標を平均**した点（重心）の近くにある駅、または「全員の移動時間の最大値が最小になる駅」のこと。Web版は前者（重心ベース）、iOSアプリは後者（実移動時間ベース）です。

#### 重心
全員の緯度・経度を単純平均した点。地図上の「物理的な真ん中」です。Web版ではこの重心の最寄りの駅5件を候補として出します。

#### 候補駅
Aimachiが提案する集合駅のこと。デフォルト5件。ユーザーは候補からタップで切り替えられます。

#### 主要駅モード
候補を「乗り換えしやすい主要35駅」（東京駅・新宿駅・渋谷駅など）に限定するモード。完全な中間地点だと「住所はあるが乗り換え不便」な駅が選ばれることがあるため、現実的な集合場所に絞るためのオプションです。

#### searchMidpoint
Cloud Functions のメインAPI。フロントから呼ばれて、Hotpepper と Google Places にお店を問い合わせて結果を返します。中核となる関数。

#### placeReviews
お店の詳細画面で口コミを取得するAPI。Google Places の `searchText` を内部で呼びます。

#### photo（プロキシ）
Google Places の写真URLを中継するAPI。「プロキシ」とは中継役の意味。直接Google Places のAPIキーを公開しないために挟んでいます。

### 2.3 SEO・広告の用語

#### SEO（エスイーオー）
**Search Engine Optimization**＝検索エンジン最適化。Googleで「待ち合わせ アプリ」と検索したときに、Aimachiのページが上位に出るようにする工夫の総称。具体的なテクニックは10章参照。

#### クロール
検索エンジンのロボット（Googlebotなど）がWebサイトを巡回してページの中身を取得する作業。これがないと検索結果に出てきません。

#### インデックス
クロールしたページの内容を、検索エンジンが**データベース（索引）に登録**すること。「インデックスされた＝検索結果に出る権利を得た」と覚えてください。

#### sitemap.xml
サイトのページ一覧を機械が読める形式で書いたファイル。`https://app.aimachi.jp/sitemap.xml` で配信していて、検索エンジンに「うちにはこんなページがあります」と教える役割。

#### canonical URL（カノニカルURL）
「このページの正規URLはこれです」と検索エンジンに伝えるmetaタグ。同じ内容のページが複数URLで存在する場合に、評価が分散しないよう一本化する目的で書きます。

#### OG画像（オージーがぞう）
**Open Graph** の略。LINE・X（旧Twitter）・FacebookなどでURLが投稿されたとき、自動で表示されるサムネイル画像のこと。Aimachiは動的に生成しています。

#### 構造化データ（JSON-LD）
「このページは何のページなのか」を機械にわかる形式で書いたデータ。Google にAimachiが「WebApplicationだ」と認識させるために `<script type="application/ld+json">` で書いています。

#### インプレッション
広告が**表示された回数**。クリックされていなくても、画面に出れば1カウント。

#### CTR（シーティーアール）
**Click Through Rate**。「インプレッション数のうちクリックされた割合」。たとえば1,000回表示で10回クリックなら CTR=1%。

#### CVR（シーブイアール）
**Conversion Rate**。「クリックしたユーザーのうち、最終的に予約や購入まで進んだ割合」。Aimachiでは「一休ボタンをクリック→一休で予約完了」がコンバージョン。

#### RPM（アールピーエム）
**Revenue Per Mille**＝**1,000ページビューあたりの収益**。AdSenseの収益効率を見る指標。日本のグルメ系サイトは RPM 200〜500円が一般的です。

#### PR / sponsored
広告であることを明示する表記。Googleのガイドライン上、アフィリエイトリンクには `rel="sponsored"` を必ず付けます。

#### a8mat
A8.netのリンクに埋め込まれる **素材ID**。「このリンクから来たクリックはあなた経由」とA8側が判別するための識別子。

#### アフィリエイト
紹介経由でユーザーが商品を買ったら、紹介者に報酬が入る仕組み。Aimachiでは一休.com / Retty / Hotpepper と提携しています。

#### Cookie（クッキー）
ブラウザに保存される小さなデータ。アフィリエイトでは「あなたがリンクをクリックしたよ」と記録するためにA8.netがセットします。30日有効など期限があります。

### 2.4 専門ツールの愛称

| 略称 | 正式名称 | 用途 |
|---|---|---|
| **GSC** | Google Search Console | 検索からの流入を分析する管理画面 |
| **GA4** | Google Analytics 4 | アクセス解析の最新版 |
| **App Check** | Firebase App Check | 不正リクエストをブロックする仕組み |
| **App Store Connect** | Apple の開発者向け管理画面 | iOSアプリの提出・審査・配信 |
| **GCP** | Google Cloud Platform | Googleのクラウドサービス総称 |

---

## 3. アーキテクチャ

### 3.1 全体像をひとつの図で

Aimachiが動くときの登場人物と、データがどう流れるかをまず可視化します。

```
┌────────────────────────────────────────────────┐
│ [ユーザーのブラウザ / iOSアプリ]               │
└──────────────┬─────────────────────────────────┘
               │ HTTPS（暗号化通信）
               │ App Check トークン付き
               ▼
┌────────────────────────────────────────────────┐
│ [app.aimachi.jp / iOSアプリのコード]           │
│  Vercel（静的 + SSR） / Flutter ランタイム     │
└──────────────┬─────────────────────────────────┘
               │ Cloud Functions のエンドポイントを呼ぶ
               ▼
┌────────────────────────────────────────────────┐
│ [Firebase Cloud Functions]                     │
│  asia-northeast1（東京リージョン）             │
│                                                │
│  ├ /searchMidpoint   ── Hotpepper API          │
│  │                  └─ Google Places API       │
│  ├ /photo           ── Google Places Photo API │
│  └ /placeReviews    ── Google Places searchText│
└──────────────┬─────────────────────────────────┘
               │ レスポンスJSON
               ▼
┌────────────────────────────────────────────────┐
│ [ユーザー画面で結果表示]                       │
└──────────────┬─────────────────────────────────┘
               │ 「一休で予約」「Rettyで予約」ボタンをタップ
               ▼
┌────────────────────────────────────────────────┐
│ [A8.net（クリック追跡）]                       │
│  クッキーに「Aimachi経由」と記録               │
└──────────────┬─────────────────────────────────┘
               │ リダイレクト
               ▼
┌────────────────────────────────────────────────┐
│ [一休.com / Retty.me]                          │
│  ユーザーが予約完了                            │
└──────────────┬─────────────────────────────────┘
               │ A8 にコンバージョン通知
               ▼
┌────────────────────────────────────────────────┐
│ [A8.net 管理画面で「成果発生」]                │
│   翌々月15日 → あなたの銀行口座に入金          │
└────────────────────────────────────────────────┘
```

この図を頭に入れておくと、後の章で「あ、これはあの矢印の話か」とすぐ位置づけられます。

### 3.2 なぜこの構成なのか（設計判断の理由）

#### 判断1：「APIキーは絶対にクライアントに置かない」
ブラウザに送ったJavaScriptはユーザーが自由に閲覧できます。**APIキーを書いたコードを配信すると、悪意ある人にコピーされて使い放題**になります。Hotpepper API（無料）でもレート制限を喰い潰されますし、Google Places API（有料）に至っては金額無制限の請求が来ることもあります。

そこで Cloud Functions という「サーバー側のプログラム」を間に挟んで、APIキーはサーバーの環境変数にだけ置きます。ユーザーは Cloud Functions のエンドポイント `https://...cloudfunctions.net/searchMidpoint` だけ知っていればOKで、APIキーは見えません。

#### 判断2：「App Check で不正リクエストをブロック」
APIキーをサーバー側に置いただけでは「Cloud Functions のエンドポイント自体」を悪用される可能性があります。そこで Firebase App Check で「**このリクエストは正規の Aimachi Web/iOSから来たもの**」と検証します。

Web版は `reCAPTCHA Enterprise v3`（バックグラウンドで人間判定）、iOSは Apple の `DeviceCheck` を使います。検証トークンが付いていないリクエストは Cloud Functions が400で蹴ります。

#### 判断3：「CORS で許可ドメインを限定」
Cloud Functions は誰でも叩けてしまうので、ドメイン制限も追加しています。許可しているのは次のものだけ。

- `https://aimachi.jp`
- `https://app.aimachi.jp`
- `https://aimachi.app`（予備として確保）
- `http://localhost:3000`（開発用）
- 末尾一致：`*.aimachi.jp`, `*.aimachi.app`, `*.vercel.app`

これでブラウザ経由の不正アクセスはかなり減らせます。

#### 判断4：「写真は詳細を開いた時だけ取得」
お店一覧で50件全件の写真を読み込むと、Google Places の Photo API を50回呼ぶことになり、コストが膨らみます。Aimachi は **一覧ではテキスト情報のみ表示**し、ユーザーが詳細をタップしたお店だけ写真をロードする設計にしました。

これだけでGoogle Places の月額利用料が10分の1以下に圧縮されます。

#### 判断5：「フロントとバックを分離（Jamstack）」
Web版を Vercel（CDN配信）、ロジックを Cloud Functions に分けたのは、**SEOとコストの両立**のためです。

- 静的HTMLは Vercel CDN から世界中に高速配信できる → SEO的に有利
- 動的な処理（API呼び出し）だけサーバーレスで実行 → アイドル時の費用ゼロ

「フルサーバー型」だと無人時でも課金されますが、Cloud Functions はリクエスト時のみ課金です。

### 3.3 失敗例から学ぶ設計

**失敗パターン1：APIキーを公開リポジトリに上げた**
GitHubに `.env` を間違ってpushしてしまうと、ボットが秒単位で見つけて悪用します。Aimachi は `.gitignore` に `.env` を入れ、Cloud Functions の管理画面から直接環境変数を設定する運用にしています。

**失敗パターン2：CORSを全許可にしてしまう**
開発中に「動かないから」と `Access-Control-Allow-Origin: *` にしがちですが、本番でも残してしまうとフィッシングサイトからAPIを叩かれます。Aimachi はドメインのホワイトリストを明示しています。

**失敗パターン3：レート制限なしで運用**
ユーザーが連打する/ボットが攻めてくると、APIキーの月額予算を一晩で溶かす危険があります。Aimachi は IP・App Check トークン単位の **レート制限ミドルウェア** を Cloud Functions に組み込んでいます。

---

## 4. 使用ツール・サービス一覧

ここでは Aimachi が依存しているサービスを「なぜこれを選んだか」「コストはどれくらいか」も含めて整理します。

### 4.1 開発・実行環境

| ツール | バージョン | 用途 | 選んだ理由 |
|---|---|---|---|
| **Next.js** | 14 (App Router) | Web版のフレームワーク | SEO・SSG・SSRがバランス良く、Vercelとの相性が抜群 |
| **TypeScript** | 5系 | JavaScript の型付き拡張 | 大規模化しても壊れにくい。バグの大半をコンパイル時に検出 |
| **Tailwind CSS** | 3系 | CSSフレームワーク | クラス名でスタイル指定。命名コストゼロ |
| **Flutter** | 3系 | iOSアプリのフレームワーク | iOS/Android両対応かつ、ホットリロード爆速 |
| **Firebase Functions** | v1 (Node.js 20) | サーバーレスバックエンド | 起動が早い・スケール自動・無料枠が大きい |
| **Express** | 4系 | Cloud Functions内のHTTPルーター | Node.jsで一番普及。情報量が圧倒的 |

### 4.2 ホスティング・インフラ

| サービス | 何を担当 | 月額目安 |
|---|---|---|
| **Vercel** | Web版のホスティング（Tokyoリージョン `hnd1`） | 無料（Hobbyプラン）|
| **Firebase（GCP）** | Cloud Functions・App Check・Firestore | 無料枠内 |
| **お名前.com** | `aimachi.jp` ドメイン管理 | 年間 約2,000円 |
| **GitHub** | コード管理 + Vercel自動デプロイのトリガー | 無料（パブリックリポジトリ）|

「自社サーバーを借りる」と月額数万円かかりますが、上記の組み合わせで **ほぼゼロ円** で運用できています。商用サービスとしては破格です。

### 4.3 外部API

| API | 何が取れる | 課金 |
|---|---|---|
| **Google Places API (New)** | 店舗検索・口コミ・写真 | 有料（月$200無料枠あり） |
| **Hotpepper グルメAPI** | 居酒屋情報・予約導線 | **無料** |
| **Firebase App Check** | クライアント検証（reCAPTCHA Enterprise） | 無料枠あり |

Hotpepperは「店舗データ＋予約リンク」を全部無料で出してくれるので、サービスの中核として使い倒しています。Google Places は「口コミ」と「写真」の質が高いので**ピンポイントで使う**運用です。

### 4.4 SEO・解析

| サービス | 何を見る | 必須度 |
|---|---|---|
| **Google Search Console** | Google検索からの流入・キーワード・エラー | ★★★★★ |
| **Bing Webmaster Tools** | Bing/Yahoo!Japanからの流入 | ★★★ |
| **Google Analytics 4 (GA4)** | サイト全体のUU・PV・滞在時間 | ★★★★★ |

「広告で稼ぐ」前提だと、GSCとGA4は呼吸と同じくらい重要です。日次でチェックする習慣を作ります。

### 4.5 マネタイズ系

| サービス | 単価感 | 月収益見込（DAU 100） |
|---|---|---|
| **Google AdSense** | RPM $2〜$5 | 約9,000円 |
| **A8.net 一休.com** | 予約金額の11% | 3,000〜10,000円 |
| **A8.net Retty** | 予約1件あたり200円 | 約1,000円 |
| 合計目安 | — | **13,000〜20,000円/月** |

DAU（1日のアクティブユーザー）が100の段階で月1〜2万円。1,000になれば月10万円規模を視野に入れられます。

### 4.6 安全装置（コスト暴走の予防）

| ツール | 何をする |
|---|---|
| **Google Cloud 予算アラート** | 月¥10,000を超えそうになるとメール通知 |
| **Cloud Functions のレート制限** | 1秒あたりのリクエスト数を制限 |
| **App Check のトークン検証** | 偽クライアントのリクエストを拒否 |

特に予算アラートは**最重要**。アプリが意図せず無限ループでAPIを叩く事故があっても、これでブレーキが踏めます。

---

## 5. Web版（Next.js）コード解説

ここからは実コードの中身に入ります。**「フォルダ構成」→「コンポーネント解説」→「ロジック解説」** の順で見ていきます。

### 5.1 ディレクトリ構成（全体マップ）

`web-app/` の中身を上から見るとこうなっています。

```
web-app/
├── app/                       Next.js App Router（ページ群）
│   ├── layout.tsx             全ページ共通のヘッダ・headタグ
│   ├── page.tsx               トップページ（/）
│   ├── about/page.tsx         /about（サービス紹介）
│   ├── privacy/page.tsx       /privacy（プライバシーポリシー）
│   ├── terms/page.tsx         /terms（利用規約）
│   ├── contact/page.tsx       /contact（お問い合わせ）
│   ├── opengraph-image.tsx    OG画像の動的生成
│   ├── sitemap.ts             /sitemap.xml の自動生成
│   └── robots.ts              /robots.txt の自動生成
│
├── components/                画面部品（UIコンポーネント）
│   ├── MidpointSearch.tsx     中核：検索フォーム+結果表示
│   ├── StationPicker.tsx      駅名サジェスト入力欄
│   ├── RestaurantCard.tsx     お店リストの各カード
│   ├── RestaurantDetailModal.tsx お店詳細のモーダル
│   ├── Photo.tsx              Google Places写真表示
│   ├── InListBanner.tsx       自社アフィバナー
│   ├── AdSlot.tsx             AdSense広告枠
│   ├── AppDownloadHeader.tsx  ヘッダー（ロゴ+App Storeボタン）
│   ├── AppInstallFloater.tsx  画面左下のアプリDL CTA
│   ├── AppStoreBadge.tsx      Apple公式バッジ
│   └── PersonaCases.tsx       利用シーン紹介
│
├── lib/                       ロジック・型定義
│   ├── firebase.ts            Firebase SDK初期化
│   ├── appCheck.ts            App Checkトークン取得
│   ├── api.ts                 Cloud Functions呼出
│   ├── affiliate.ts           A8.netリンク生成
│   ├── midpoint.ts            中間地点の計算
│   ├── stations.ts            436駅の座標データ
│   └── types.ts               共通TypeScript型
│
├── public/                    静的ファイル
│   ├── aimachi-icon.png
│   └── ads.txt                AdSense認証ファイル
│
├── package.json               依存パッケージ定義
├── next.config.mjs            Next.js設定
├── tsconfig.json              TypeScript設定
├── tailwind.config.ts         Tailwind設定
└── vercel.json                Vercelデプロイ設定
```

このうち **触る頻度が高い** のは `app/` と `components/` です。`lib/` はロジックなので一度書いたら安定します。

### 5.2 各コンポーネントの解説

#### `app/layout.tsx`（全ページ共通レイアウト）

役割：全ページに共通の `<html>` `<head>` `<body>` 骨格を組み立てます。具体的には：

- **メタデータ**：title・description・OG画像・canonical
- **構造化データ（JSON-LD）**：Googleに「これはWebアプリ」と伝える
- **AdSenseスクリプト**：環境変数があれば読み込む
- **GA4スクリプト**：同上
- **Search Console・Bingの認証meta**

たとえば AdSense の読み込み部分はこんな構造です。

```tsx
// 環境変数 NEXT_PUBLIC_ADSENSE_CLIENT が設定されている時だけ
// AdSense スクリプトを body 末尾に置く（先頭だとページが遅くなる）
{ADSENSE_CLIENT && (
  <Script
    async
    strategy="afterInteractive"
    src={`https://pagead2.googlesyndication.com/...client=${ADSENSE_CLIENT}`}
  />
)}
```

**ポイント**：環境変数で「広告を出すかどうか」を切り替えるパターン。AdSense審査前は変数を空にしておけば一切広告が出ません。

#### `components/MidpointSearch.tsx`（最も重要）

役割：検索画面の中核。約500行ある巨大コンポーネントです。

主な機能：

1. **参加者の駅入力**：2〜10人分、追加・削除可能
2. **中間地点モード切替**：「公平モード」「主要駅モード」のラジオボタン
3. **ジャンル・個室フィルター**：チップ形式で切替
4. **自動検索**：最後の入力から800ms待ってから自動でAPI呼出（連打防止）
5. **候補駅5件のセレクタ**：タップで切り替えると結果がその駅周辺で再表示
6. **お店リスト**：10件 + 「さらに表示」ボタン
7. **3件ごとにバナー挿入**：自社アフィの InListBanner と AdSlot

ローカル状態管理（React の `useState` を使用）：

```tsx
const [participants, setParticipants] = useState<Participant[]>([...]);
// 各参加者の駅名・座標・名前

const [selectedCandidateIdx, setSelectedCandidateIdx] = useState(0);
// 候補駅5件のうち、現在表示中のものの番号

const [visibleCount, setVisibleCount] = useState(10);
// 表示済みお店件数（ページネーション）

const [openedShop, setOpenedShop] = useState<Shop | null>(null);
// 詳細モーダルで開いているお店（null = モーダル閉）
```

**初心者向け解説**：`useState` はReactの基本機能で、画面の状態を保持します。`setXxx` を呼ぶと自動で画面が再描画されます。「箱の中身を入れ替えると画面が自動更新される」イメージ。

#### `components/RestaurantCard.tsx`

お店一覧の各カードを描く部品。表示する情報：

- 店名
- 評価（★4.2）と件数
- 住所（最寄り駅・徒歩X分）
- 予算（夜：4,000円〜）
- 個室バッジ・予約可バッジ
- 写真サムネ（lazy loading）
- 予約ボタン3つ（一休 → Retty → Hotpepper の順で表示）

カード本体をタップすると詳細モーダルが開きます。**予約ボタンだけはタップ時にバブリングを止める**（カードのクリックハンドラを発火させない）処理が地味に大事です。

```tsx
<button onClick={(e) => {
  e.stopPropagation();  // ← カードのonClick発火を防ぐ
  window.open(buildIkyuReserveUrl(shop.name), '_blank');
}}>
  一休で予約
</button>
```

#### `components/RestaurantDetailModal.tsx`

お店詳細をフルスクリーンで表示するモーダル。表示内容：

- 写真ギャラリー（**ここで初めてGoogle Places APIから写真取得**）
- 評価・営業時間・電話番号
- Googleマップへのリンク
- 予約ボタン（一休・Hotpepper・Retty）
- **placeReviews APIで取得した口コミ5件**
- 「Googleマップで全ての口コミを見る」リンク

口コミ取得のロジック：

```tsx
useEffect(() => {
  // モーダルが開いた瞬間に口コミを取りに行く
  if (!shop) return;
  fetchPlaceReviews(shop.name, shop.lat, shop.lng)
    .then(setReviews)
    .catch(() => setReviews([]));  // エラー時は空表示
}, [shop]);
```

#### `components/Photo.tsx`

Google Places の写真を表示する部品。直接 Google にアクセスせず、Cloud Functions の `/photo` エンドポイントを介して取得します（APIキーを隠すため）。

```tsx
<img
  src={`${FUNCTIONS_BASE_URL}/photo?ref=${photoRef}&maxWidth=800&token=${appCheckToken}`}
  alt={shop.name}
  loading="lazy"
/>
```

`token=` クエリパラメータが App Check トークン。本来はHTTPヘッダで送りたいのですが、`<img>` 要素ではヘッダを足せないので妥協してクエリで送っています。

#### `components/AdSlot.tsx`

Google AdSense の広告枠を出す部品。**「環境変数が設定されているときだけ表示」** の挙動。

```tsx
if (!ADSENSE_CLIENT || !isNumericSlot(slotId)) return null;

return (
  <ins
    className="adsbygoogle"
    data-ad-client={ADSENSE_CLIENT}
    data-ad-slot={slotId}
    data-ad-format="auto"
  />
);
```

**ポイント**：審査前は `null` を返すので空白の場所もできません。承認されてからスロットIDを環境変数に入れるだけで、自動で広告が出始めます。

#### `components/InListBanner.tsx`

自社製のアフィリエイトバナー（一休・Retty・App Store の3種類）。

3件ごとに1個挟むレイアウト。`index % 3` で出す種類を決め、さらに同じ種類のなかでも4枚（一休）・3枚（Retty）の素材をローテーションさせて、訪問者ごとに違うバナーを見せます。

```tsx
const type = index % 3;
if (type === 0) return <IkyuBanner variant={Math.floor(index / 3) % 4} />;
if (type === 1) return <RettyBanner variant={Math.floor(index / 3) % 3} />;
return <AppStoreBanner />;
```

### 5.3 ロジック層（lib/）

#### `lib/affiliate.ts`（A8.netリンク生成）

A8.net のアフィリエイトリンクは独特の形をしています。

```typescript
const IKYU_A8MAT_IDS = [
  '4B3TF1+PLNSI+1OK+O4P5D',
  '4B3TF1+PLNSI+1OK+OG23L',
  '4B3TF1+PLNSI+1OK+O2ZF5',
  '4B3TF1+PLNSI+1OK+OHRTT',
];

export function buildIkyuReserveUrl(restaurantName: string, variant = 0) {
  // 環境変数で「アフィ機能オン/オフ」を切替できる
  if (!process.env.NEXT_PUBLIC_A8_IKYU_ID) return null;
  const a8mat = IKYU_A8MAT_IDS[variant % IKYU_A8MAT_IDS.length];
  const target = `https://restaurant.ikyu.com/search/?keyword=${
    encodeURIComponent(restaurantName)}`;
  return `https://px.a8.net/svt/ejp?a8mat=${
    encodeURIComponent(a8mat)}&a8ejpredirect=${encodeURIComponent(target)}`;
}
```

**動作の流れ**：

1. ユーザーが「一休で予約」をクリック
2. ブラウザが `px.a8.net/svt/ejp?a8mat=XXX` にアクセス
3. A8.net 側で Cookie に「Aimachi経由」と記録
4. `a8ejpredirect=` で指定した一休.com の店名検索ページにリダイレクト
5. ユーザーがそのまま予約 → A8 が成果として記録 → 翌々月15日に振込

**初心者向け解説**：`encodeURIComponent` は「URLに使えない文字（日本語など）を変換する」関数です。これを忘れると日本語の店名が含まれた瞬間にリンクが壊れます。

#### `lib/midpoint.ts`（中間地点の計算）

```typescript
// 参加者座標の重心
export function computeCentroid(coords: Coord[]) {
  const lat = coords.reduce((a, c) => a + c.lat, 0) / coords.length;
  const lng = coords.reduce((a, c) => a + c.lng, 0) / coords.length;
  return { lat, lng };
}

// 重心に近い駅を上位N件
export function topNearestStations(target: Coord, n: number, majorOnly: boolean) {
  const pool = majorOnly ? STATIONS.filter(s => s.major) : STATIONS;
  return pool
    .map(s => ({ s, d: distanceKm(target, s) }))
    .sort((a, b) => a.d - b.d)
    .slice(0, n)
    .map(x => x.s);
}
```

**Web版とiOSアプリでの違い**：

- Web版（このコード）は **直線距離（Haversine距離）** で近似
- iOSアプリは **実際の鉄道移動時間** をDijkstra法で計算

Web版はサーバーレス＝重い計算は載せたくないので軽量にしています。「3〜4駅違うこともあるけど大きく外さない」精度です。

#### `lib/appCheck.ts`（App Checkトークン取得）

```typescript
import { initializeAppCheck, ReCaptchaEnterpriseProvider, getToken }
  from 'firebase/app-check';

let appCheck;
export function initAppCheck() {
  if (appCheck) return appCheck;
  appCheck = initializeAppCheck(firebaseApp, {
    provider: new ReCaptchaEnterpriseProvider(SITE_KEY),
    isTokenAutoRefreshEnabled: true,
  });
  return appCheck;
}

export async function getAppCheckToken() {
  initAppCheck();
  const result = await getToken(appCheck, false);
  return result.token;
}
```

このトークンを、API呼び出し時にヘッダ `X-Firebase-AppCheck` に付けます。`isTokenAutoRefreshEnabled: true` で期限切れ時の自動更新もしてくれるので、利用側は気にしなくてOK。

#### `lib/api.ts`（API呼び出しラッパー）

```typescript
export async function searchMidpoint(req: SearchRequest) {
  const token = await getAppCheckToken();
  const res = await fetch(`${FUNCTIONS_BASE}/searchMidpoint`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'X-Firebase-AppCheck': token,
    },
    body: JSON.stringify(req),
  });
  if (!res.ok) throw new Error(`API ${res.status}`);
  return await res.json();
}
```

「App Check トークンを取って付ける」「JSONをPOSTする」「失敗したら例外を投げる」の3点をまとめた薄いラッパー。

### 5.4 自動検索の仕組み（地味に重要）

ユーザーが駅を1文字入力するたびに API を叩くと負荷が大変です。Aimachi はこんな実装にしています。

```tsx
useEffect(() => {
  if (participants.length < 2) return;
  if (participants.some(p => !p.station)) return;

  const timer = setTimeout(() => {
    runSearch();  // 800ms何も入力されなかったら検索
  }, 800);

  return () => clearTimeout(timer);  // 新しい入力があれば前のタイマーをキャンセル
}, [participants, category, hasPrivateRoom]);
```

これを「**debounce（デバウンス）**」と呼びます。入力が落ち着いてから処理する技。連打や高頻度の更新に対する標準的な対策。

---

## 6. バックエンド（Cloud Functions）コード解説

### 6.1 ディレクトリ構成

```
functions/
├── src/
│   ├── index.ts          関数のエクスポート（入り口）
│   ├── searchMidpoint.ts 中核API
│   ├── photoProxy.ts     写真プロキシ
│   ├── placeReviews.ts   口コミ取得
│   └── lib/
│       ├── googlePlaces.ts Google Places（New）クライアント
│       ├── hotpepper.ts    Hotpepperクライアント
│       ├── midpoint.ts     重心計算
│       ├── appCheck.ts     App Check検証ミドルウェア
│       └── rateLimiter.ts  IP/トークン単位のレート制限
├── .env                  APIキー（gitignore済）
├── package.json
└── tsconfig.json
```

`.env` は **絶対に Git にコミットしない** ファイルです。中には次のような値が入ります。

```bash
HOTPEPPER_KEY=xxxxxxxxxxxxxxxxxx
GOOGLE_PLACES_KEY=AIzaSyxxxxxxxxxxxx
```

### 6.2 `searchMidpoint` の流れ（最重要API）

#### 入力
クライアントから来るリクエストはこんな形です。

```json
{
  "participants": [
    { "lat": 35.66, "lng": 139.70 },
    { "lat": 35.69, "lng": 139.77 },
    { "lat": 35.65, "lng": 139.65 }
  ],
  "category": "居酒屋",
  "hasPrivateRoom": false,
  "candidate": { "lat": 35.66, "lng": 139.71, "name": "新宿三丁目" }
}
```

#### 処理ステップ

```typescript
async function handleSearchMidpoint(req, res) {
  // 1. App Check 検証
  const token = req.header('X-Firebase-AppCheck');
  try {
    await admin.appCheck().verifyToken(token);
  } catch {
    return res.status(401).json({ error: 'App Check failed' });
  }

  // 2. レート制限
  if (!rateLimiter.allow(token)) {
    return res.status(429).json({ error: 'Too many requests' });
  }

  // 3. CORS チェック（許可ドメインか）
  const origin = req.header('Origin');
  if (!isAllowedOrigin(origin)) {
    return res.status(403).json({ error: 'Forbidden origin' });
  }

  // 4. 入力 validation
  const { participants, category, hasPrivateRoom, candidate } = req.body;
  if (!Array.isArray(participants) || participants.length < 1 || participants.length > 10) {
    return res.status(400).json({ error: 'Invalid participants' });
  }
  if (!isInsideJapan(candidate)) {
    return res.status(400).json({ error: 'Out of bounds' });
  }

  // 5. Hotpepper と Google Places を並列実行
  const [hotpepperShops, googleShops] = await Promise.all([
    fetchHotpepper({ ...candidate, category, hasPrivateRoom }),
    fetchGooglePlaces({ ...candidate, category, hasPrivateRoom }),
  ]);

  // 6. マージ（同じ店なら Google の評価を Hotpepper に統合）
  const merged = mergeShops(hotpepperShops, googleShops);

  // 7. 評価順にソート
  const sorted = merged.sort((a, b) => (b.rating ?? 0) - (a.rating ?? 0));

  // 8. レスポンス
  return res.json({
    centroid: candidate,
    shops: sorted,
    counts: {
      hotpepper: hotpepperShops.length,
      googlePlaces: googleShops.length,
      merged: sorted.length,
    },
  });
}
```

#### マージのロジック（地味に賢い）

Hotpepper と Google Places は同じお店を別ID・別データで返してきます。Aimachi は「**店名がほぼ一致**＋**座標が50m以内**」を条件に同一店判定し、Hotpepper のデータを基本にして Google の評価を上乗せします。

```typescript
function isSameShop(a, b) {
  const nameSimilarity = stringSimilarity(a.name, b.name);
  const distance = distanceMeters(a, b);
  return nameSimilarity > 0.85 && distance < 50;
}
```

**なぜ Hotpepper 優先か？** 予約導線が確立されているからです。Google Places のお店は予約URLがないことが多く、コンバージョンに繋がりにくい。

### 6.3 `photo` プロキシ

#### なぜ必要か
Google Places の写真URLは内部的にAPIキーを必要とします。`https://places.googleapis.com/v1/.../media?key=APIKEY` のような形。これを `<img src="...">` でブラウザに渡してしまうと、APIキーが公開されてしまいます。

そこで Cloud Functions が中継して、ブラウザに見えるURLには **App Check トークン** だけが入る形にしています。

```typescript
async function handlePhoto(req, res) {
  const { ref, maxWidth, token } = req.query;

  // App Check 検証（クエリパラメータから取る特例）
  await admin.appCheck().verifyToken(token);

  // Google Places から実画像を取得
  const googleUrl = `https://places.googleapis.com/v1/${ref}/media?maxWidthPx=${maxWidth}&key=${process.env.GOOGLE_PLACES_KEY}`;
  const r = await fetch(googleUrl);
  const buf = await r.arrayBuffer();

  // 24時間ブラウザキャッシュ
  res.set('Cache-Control', 'public, max-age=86400');
  res.set('Content-Type', 'image/jpeg');
  res.send(Buffer.from(buf));
}
```

24時間キャッシュにすることで、同じ写真を1日に何度ロードしても Google Places API へのアクセスは1回だけに抑えています（コスト削減）。

### 6.4 `placeReviews`

```typescript
async function handlePlaceReviews(req, res) {
  await verifyAppCheck(req);

  const { name, lat, lng } = req.body;

  const body = {
    textQuery: name,
    maxResultCount: 1,
    languageCode: 'ja',
    locationBias: {
      circle: {
        center: { latitude: lat, longitude: lng },
        radius: 200,
      },
    },
  };

  const r = await fetch('https://places.googleapis.com/v1/places:searchText', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'X-Goog-Api-Key': process.env.GOOGLE_PLACES_KEY,
      'X-Goog-FieldMask': 'places.id,places.reviews.rating,places.reviews.text,...',
    },
    body: JSON.stringify(body),
  });

  const data = await r.json();
  const place = data.places?.[0];
  res.json({
    placeId: place?.id,
    reviews: place?.reviews ?? [],
  });
}
```

**「店名＋200m半径」で1件だけ取る**のがコツ。店名のみだと別の店がヒットすることがあるため、座標バイアスで絞り込みます。

### 6.5 ミドルウェアの責務

#### App Check 検証
```typescript
const token = req.header('X-Firebase-AppCheck') ?? req.query.token;
await admin.appCheck().verifyToken(token);
```

通常はHTTPヘッダから取りますが、`<img>` 写真ロード時はヘッダを付けられないのでクエリで受ける例外があります。

#### レート制限
1 IP / App Check ID あたり「1分間に60リクエストまで」のような制限。過剰利用とDDoSの予防です。実装は **トークンバケット方式** で、IPごとに「カウンター」を持っておき、リクエストごとに減らす単純な仕組み。

```typescript
const buckets = new Map<string, { count: number; resetAt: number }>();

export function allow(key: string, limit = 60, windowMs = 60_000): boolean {
  const now = Date.now();
  const b = buckets.get(key);
  if (!b || b.resetAt < now) {
    buckets.set(key, { count: 1, resetAt: now + windowMs });
    return true;
  }
  if (b.count >= limit) return false;
  b.count++;
  return true;
}
```

**注意**：Cloud Functions は複数インスタンスで動くことがあるので、このメモリ上のカウンターは厳密ではありません。本格運用するなら Redis を使うべきですが、Aimachi のトラフィック規模では十分。

---

## 7. iOSアプリ（Flutter）の位置づけ

### 7.1 Web版との棲み分け

| 項目 | Web版 | iOSアプリ |
|---|---|---|
| 初回利用 | ◎ URLで即使用可 | △ App Storeでインストール必要 |
| 検索精度 | ○ 直線距離 | ◎ 鉄道移動時間（Dijkstra法） |
| 履歴管理 | × | ○ SharedPreferences で永続化 |
| グループ保存 | × | ○ よく集まるメンバー登録 |
| LINE共有 | △ コピペ的な共有 | ○ ネイティブShare Sheet |
| 通知 | × | ○ |
| 収益化 | ◎ AdSense + アフィリエイト | △ App Store内のみ |

### 7.2 戦略上の役割

1. **Web版でSEO流入を獲得 → アプリへ誘導**
2. **アプリで日常的にリピーター化**
3. **アフィリエイト報酬は主にWeb側で稼ぐ**（PCからの予約の方が金額が大きい傾向）

### 7.3 iOSアプリのコード規約（要点）

詳細は `CLAUDE.md` 参照。要点だけ：

- `withOpacity()` 禁止（Dart 3.9.2でdeprecated）→ `withValues(alpha: x)` を使う
- APIキーは `lib/config/secrets.dart`（gitignore済）に置く
- 非同期処理後にcontextを使う前は `if (mounted)` で確認
- `ref.listen` を `build()` に書かない（副作用は `initState` で）
- ダイアログの `TextEditingController` は `StatefulWidget` 化して `dispose()` で破棄

### 7.4 主要画面の一覧

| 画面 | ファイル | 役割 |
|---|---|---|
| ホーム | `lib/screens/home_screen.dart` | マスコット + 近隣お店 + 地図 |
| 探す | `lib/screens/search_screen.dart` | 参加者の駅入力 + 条件設定 |
| 結果 | `lib/screens/results_screen.dart` | 検索結果のお店一覧 + 地図 |
| お店詳細 | `lib/screens/restaurant_detail_screen.dart` | 写真・口コミ・予約導線 |
| 予定 | `lib/screens/reserved_screen.dart` | 予約済みのお店リスト |
| 履歴 | `lib/screens/history_screen.dart` | 過去に開いたお店 |
| 設定 | `lib/screens/settings_screen.dart` | プロフィール・問い合わせ |

### 7.5 状態管理（Riverpod）

iOSアプリでは `flutter_riverpod` を使った状態管理を採用しています。

```dart
final searchProvider = StateNotifierProvider<SearchNotifier, SearchState>(
  (ref) => SearchNotifier(),
);

// 使う側
final state = ref.watch(searchProvider);  // 再描画したい時
final notifier = ref.read(searchProvider.notifier);  // 一度だけ呼ぶ時
```

**ルール**：
- `ref.watch` は `build()` 内のみ
- `ref.read` はコールバック内のみ
- `ref.listen` は副作用（SnackBar・ナビゲーション）専用

---

## 8. データの流れ（リクエスト → レスポンス）

ユーザーが Aimachi で集合場所を決めるまでの一連の流れを、技術的に追いかけます。

### 8.1 検索フロー（典型例）

**シナリオ**：3人が渋谷・新宿・池袋から集まる。

```
[1] ユーザーが「渋谷」「新宿」「池袋」と駅入力
    ↓
[2] MidpointSearch.tsx が 800ms 待ってから自動検索
    （debounce ── 連打防止）
    ↓
[3] lib/midpoint.ts で重心 → 上位5駅候補を計算
    ・3駅の緯度経度を平均
    ・全436駅から重心に近い順に5件抽出
    ↓
[4] 候補駅の1番目（仮に「新宿三丁目」）の座標で
    Cloud Functions /searchMidpoint を POST
    ↓
[5] App Checkトークンを X-Firebase-AppCheck ヘッダに付与
    ↓
[6] Cloud Functions の処理：
    ├─ App Check 検証
    ├─ レート制限チェック（IPごと60req/分）
    ├─ Hotpepper API 並列実行（居酒屋情報）
    └─ Google Places API 並列実行（評価・写真ref）
    ↓
[7] レスポンスをマージ → 評価順ソート
    ↓
[8] クライアントが受け取り → RestaurantCard を10件レンダー
    ↓
[9] ユーザーがお店をタップ → RestaurantDetailModal が開く
    ↓
[10] モーダル内で：
     ├─ /photo プロキシで写真ロード（App Check tokenはクエリ）
     └─ /placeReviews で口コミ取得
    ↓
[11] ユーザーが「一休で予約」ボタンタップ
    ↓
[12] A8.net 経由（px.a8.net/svt/ejp...）でCookie設定
    ↓
[13] 一休.com の店名検索ページに遷移
    ↓
[14] ユーザーが予約完了
    ↓
[15] 一休が A8 にコンバージョン通知
    ↓
[16] A8.net 管理画面に「成果発生」が記録される
    ↓
[17] 翌々月15日 → あなたの銀行口座に振込
```

### 8.2 各ステップの詳細メモ

**[2] debounce はなぜ800ms？**
これより短いと「文字を1文字入力するごとに検索」が走り、UXもAPIコストも悪化します。逆に長すぎると「もう入力終わったのに結果が出ない」とユーザーが不安になる。複数アプリの計測値の中間として800msが多用されます。

**[3] 重心は単純平均で十分か？**
理屈の上では「移動時間ベース」が公平ですが、Web版はサーバー無しで動く必要があるため、軽量な単純平均を採用。3〜4駅違うこともありますが、「**そこそこ公平**」を機械的に出すには十分実用的です。

**[6] 並列実行のメリット**
Hotpepper APIとGoogle Places APIをそれぞれ呼ぶと、片方が500ms、もう片方が400msかかるとすると、直列なら合計900ms、並列なら最大500msで済みます。`Promise.all([...])` の活用ポイント。

**[10] 写真と口コミは個別に取る理由**
お店リスト50件全件の写真と口コミを一度に取ると、Google Places のコストが膨らみます。ユーザーが詳細を開いた瞬間に **そのお店だけ** 取りに行く設計。これでコストは劇的に下がります。

### 8.3 エラー時のフロー

| エラー | 起きる場所 | クライアントの挙動 |
|---|---|---|
| App Check失敗 | Cloud Functions 1段目 | 401を受け取り「再読み込みしてください」表示 |
| レート制限超過 | Cloud Functions 2段目 | 429を受け取り「しばらくしてからお試しを」表示 |
| Hotpepper API失敗 | Cloud Functions 内 | 部分エラー扱い、Google結果だけ返す |
| Google Places失敗 | Cloud Functions 内 | 部分エラー扱い、Hotpepper結果だけ返す |
| 両方失敗 | Cloud Functions 内 | 500を返す、クライアントは「再試行」ボタン表示 |

完全失敗を最後の砦としつつ、片方が落ちてもサービスを止めない冗長設計です。

---

## 9. セキュリティ設計

### 9.1 多層防御の考え方

Aimachi のセキュリティは **「1か所破られても他で守る」** という発想で組まれています。具体的には：

1. APIキーをクライアントに置かない
2. App Check で「正規クライアント」を検証
3. CORS でドメイン制限
4. レート制限で過剰アクセスをブロック
5. 入力検証で異常値を弾く
6. HTTPSとセキュリティヘッダで通信を守る

### 9.2 各層の役割

#### 1. APIキーの管理
- **Cloud Functions の `.env`** にだけ保存：`HOTPEPPER_KEY` `GOOGLE_PLACES_KEY`
- `.env` は `.gitignore` 済み → 公開リポジトリにも含まれない
- クライアント側には絶対に渡さない

iOSアプリの `lib/config/secrets.dart` にもAPIキーがありますが、これも gitignore 済み。**App Store提出時には埋め込まれるが、IPAをデコンパイルされても漏洩する可能性がある**ので、本来は iOSアプリ側もCloud Functions経由にすべきです。

#### 2. App Check
- Web版：**reCAPTCHA Enterprise v3** で「人間 or 自動化ボット」を判定
- iOS版：**Apple DeviceCheck** で「正規Aimachiアプリ」を判定
- トークンを Cloud Functions が `admin.appCheck().verifyToken()` で検証
- 偽クライアントからの直接アクセスを防ぐ

#### 3. CORS（許可ドメインリスト）
許可：
- `https://aimachi.jp`
- `https://app.aimachi.jp`
- `https://aimachi.app`（予備）
- `http://localhost:3000`（開発）
- 末尾一致：`*.aimachi.jp`, `*.aimachi.app`, `*.vercel.app`（プレビュー用）

それ以外からのリクエストはCORSプリフライト段階で拒否されます。

#### 4. レート制限
- 1 IPあたり：60リクエスト/分
- 1 App Checkトークンあたり：60リクエスト/分
- 超過時は HTTP 429 を返す

#### 5. 入力検証
```typescript
// 緯度・経度が日本範囲内か
function isInsideJapan(coord) {
  return coord.lat >= 24 && coord.lat <= 46
    && coord.lng >= 122 && coord.lng <= 146;
}

// 参加者数
if (participants.length < 1 || participants.length > 10) throw new Error('参加者数が範囲外');

// カテゴリ文字列の長さ
if (category && category.length > 50) throw new Error('カテゴリが長すぎ');

// リクエストボディサイズ
if (req.body.length > 100_000) throw new Error('ボディが大きすぎ');
```

これにより、変な入力でクラッシュさせたり、過大なリクエストでメモリを消費させるような攻撃を防ぎます。

#### 6. セキュリティヘッダ（Vercel側）
`vercel.json` で設定：
- `X-Frame-Options: DENY` → 他サイトに iframe で埋め込まれない
- `X-Content-Type-Options: nosniff` → MIME type詐称防止
- `Referrer-Policy: strict-origin-when-cross-origin` → リファラ漏洩防止
- `Strict-Transport-Security` → HTTPS強制

### 9.3 「もし破られたら」のシナリオ別対策

#### シナリオA：Cloud Functions エンドポイントを直叩きされた
→ App Check で弾かれる。万が一トークンが偽造されてもレート制限が踏み止める。

#### シナリオB：APIキーが漏れた
→ Google Cloud Console / Hotpepperの管理画面でキーをローテーション（再発行して古いキーを無効化）。`.env` を更新して `firebase deploy` で反映。

#### シナリオC：DDoS攻撃
→ Cloud Functions が自動でスケールするので一時的には耐える。ただしコスト爆発の可能性があるので、**予算アラートを必ず設定**しておく。

#### シナリオD：reCAPTCHAが突破された
→ 想定はほぼないが、突破された場合は別のApp Checkプロバイダ（reCAPTCHAだとv3→Enterpriseと進化させる）に切替。

### 9.4 ユーザーデータの取扱い
Aimachi は**ユーザー登録なし**で使えるサービスのため、個人情報を持っていません。

- 位置情報：その場の検索にのみ使用、サーバーにはGoogle Places APIを叩く瞬間だけ送信、永続保存しない
- 検索履歴：iOSアプリでは端末内（SharedPreferences）にのみ保存、サーバーには送らない
- 予約情報：A8.net 経由なので Aimachi のサーバーには保存しない

これにより、データ漏洩リスク自体がほぼゼロという設計になっています。

---

## 10. SEO（検索エンジン最適化）

### 10.1 SEOの基本原理（30秒で）

Googleで検索結果に出るには **クロール → インデックス → ランキング** の3段階を通過する必要があります。

- **クロール**：Googlebotがサイトを巡回してHTML取得
- **インデックス**：取得したHTMLを解析・データベースに登録
- **ランキング**：検索キーワードごとに表示順を決定

Aimachi では「**待ち合わせ アプリ**」「**集合場所 決め方**」「**駅 中間地点**」などのキーワードで上位を狙っています。

### 10.2 構造化要素（meta系）

| 要素 | 実装場所 | 役割 |
|---|---|---|
| `<title>` | `app/layout.tsx` の metadata | タブ・SERP のタイトル |
| `<meta name="description">` | 同上 | SERP のスニペット |
| `canonical` | 同上 | 重複コンテンツ正規化 |
| JSON-LD（WebApplication）| `layout.tsx` の dangerouslySetInnerHTML | Googleにアプリと認識させる |
| OG画像 | `app/opengraph-image.tsx` | SNSシェア時の見栄え |
| `sitemap.xml` | `app/sitemap.ts` で動的生成 | クロール対象を提示 |
| `robots.txt` | `app/robots.ts` で生成 | クロール許可ルール |

### 10.3 ページ構成（SEO上重要）

SEOでは「**ページ数とコンテンツの厚み**」が効きます。Aimachi は次の4ページを最低限維持：

- `/` トップ（検索UI）
- `/about` サービス紹介
- `/privacy` プライバシーポリシー
- `/terms` 利用規約
- `/contact` お問い合わせ

加えて `PersonaCases` で「女子会」「OB会」「ママ友会」などの利用シーンを書き込むことで、関連キーワードの流入を増やしています。

### 10.4 検索エンジンへの登録手順

#### Google Search Console
1. [https://search.google.com/search-console](https://search.google.com/search-console) にアクセス
2. 「プロパティ追加」→「URLプレフィックス」→ `https://app.aimachi.jp` 入力
3. 「HTMLタグ」認証を選び、`<meta name="google-site-verification">` の値をコピー
4. `app/layout.tsx` の `verification.google` に貼る
5. デプロイ → 認証ボタンクリック
6. 「サイトマップ送信」→ `sitemap.xml` を送る

#### Bing Webmaster Tools
1. [https://www.bing.com/webmasters](https://www.bing.com/webmasters) で同様にプロパティ追加
2. `msvalidate.01` meta タグで認証
3. サイトマップ送信

両方やる理由：Yahoo! Japan の検索はBing検索を使っているため、Bingでインデックスされることでヤフーからの流入も得られる。

### 10.5 内部リンク・外部リンクの作法

- フッターから4ページ全てに内部リンク（全ページから全ページに辿れる）
- 外部リンクには `rel="noopener noreferrer"` 必須（タブナビング攻撃防止）
- アフィリエイトリンクには加えて `rel="sponsored"`（Googleガイドラインで必須）

### 10.6 「ブログを書く」戦略（将来）

長尾キーワード狙いに最適なのがブログ機能。

例：
- `/blog/会議-集合場所-選び方`
- `/blog/合コン-集合-どこ`
- `/blog/オフ会-場所-決め方`

これらは検索ボリュームが小さくても合算すると無視できない流入になります。記事1本あたり1,500〜2,500文字、月3〜4本ペースで増やすのが理想形。

---

## 11. アクセス解析（Analytics）

### 11.1 Google Analytics 4 のセットアップ

- 測定ID：`G-5Z4W25JD27`
- `app/layout.tsx` で `NEXT_PUBLIC_GA_ID` が設定されていれば自動でロード
- 自動計測：ページビュー、ユーザー数、セッション、スクロール深度、外部リンククリック、ファイルDL

### 11.2 主要レポートの見方

#### リアルタイム
「**レポート → リアルタイム**」で過去30分のアクセスをライブ表示。新機能リリース後の動作確認に便利。

#### 流入元
「**集客 → トラフィック獲得**」で「どこから来たか」を分類：
- Organic Search（検索エンジン経由）
- Direct（URL直打ち・ブックマーク）
- Referral（他サイトのリンクから）
- Social（SNS経由）

#### ページ別人気
「**エンゲージメント → ページとスクリーン**」で「どのページが見られているか」。トップが圧倒的に多いはずですが、`/about` や `/contact` が見られているなら興味を持って閲覧している証拠。

#### コンバージョン
「**収益化 → 広告**」（GA4 と AdSense連携が必要）で広告収益と相関を見る。

### 11.3 カスタムイベントの活用案

現状の自動計測では「ボタンクリック」までしか追えません。「**予約まで進んだか**」「**どの種類のお店が選ばれているか**」を追うには、カスタムイベントの実装が有効。

```typescript
// 予約ボタンクリック時
gtag('event', 'reserve_click', {
  partner: 'ikyu',           // どこ経由か
  shop_name: '焼肉○○',
  shop_category: '焼肉',
});

// お店詳細を開いたとき
gtag('event', 'open_detail', {
  shop_name: '○○',
  rating: 4.3,
});
```

これらを A8.net の成果レポートと突き合わせると、**「どのキーワードから流入したユーザーが予約まで進みやすいか」** を分析できるようになります。

### 11.4 Search Console との連携

GA4 と Search Console を連携すると、**「Aimachi に流入する検索キーワード」と「ページ毎の表示回数・クリック数」** を見られます。

- 「待ち合わせ アプリ」で月100回表示・10回クリック
- 「中間地点 駅」で月50回表示・5回クリック
- 「合コン 集合 場所」で月200回表示・2回クリック ← CTRが低い→タイトル改善余地

このような気づきから次の打ち手が決まります。

---

## 12. マネタイズ（収益化）

### 12.1 収益の柱

| 収益源 | 単価目安 | 月想定（DAU 100） |
|---|---|---|
| Google AdSense | RPM $2〜$5 | 約9,000円 |
| 一休.com アフィリ | 予約金額の11% | 3,000〜10,000円 |
| Retty アフィリ | 200円/件 | 約1,000円 |
| その他 A8 プログラム | 各種 | + α |
| **合計** | — | **13,000〜20,000円/月** |

### 12.2 広告・アフィリの配置場所

| 場所 | コンポーネント | 内容 |
|---|---|---|
| 結果リスト上部 | `AdSlot results_top` | AdSense ディスプレイ |
| お店3件ごと | `InListBanner` + `AdSlot in_list` | 自社アフィ + AdSense |
| 詳細モーダル内 | `AdSlot detail_modal` | AdSense ディスプレイ |
| 各お店カード下部 | 一休・Retty・Hotpepperボタン | アフィリエイト |
| 詳細モーダル | 一休・Hotpepper・Retty ボタン | アフィリエイト |
| 画面左下フローター | `AppInstallFloater` | App Store CTA |

### 12.3 A8.net の動き（おさらい）

```
ユーザーが「一休で予約」クリック
    ↓
px.a8.net/svt/ejp?a8mat=XXX
    ↓
A8.net がCookieに「Aimachi経由」を書く（30日有効）
    ↓
一休.com の店舗検索ページ（a8ejpredirect）
    ↓
ユーザーが好きな店を選んで予約
    ↓
一休が予約データをA8にコンバージョン通知
    ↓
A8.net のレポートに「成果発生」が記録
    ↓
月末締め → 翌月：申請確定
    ↓
翌々月15日：銀行振込
```

### 12.4 AdSense審査の通り方

AdSenseは審査制で、最初は申請しても落ちることが多いです。通すための必須要素：

1. **法的ページが整備されている**：プライバシーポリシー・利用規約 ✅
2. **お問い合わせページ**：連絡先がある ✅
3. **オリジナルコンテンツ**：薄っぺらいページだけだとNG ✅
4. **`ads.txt` ファイル設置**：`public/ads.txt` に正しいPublisher IDを書く ✅
5. **AdSenseコードがhead に入っている**：`layout.tsx`で実装済み ✅

審査は通常1〜2週間。落ちたらメールで理由が来るので対応。

### 12.5 a8mat ID 一覧（現登録分）

```typescript
// 一休（4種、In-feedバナーでローテ）
'4B3TF1+PLNSI+1OK+O4P5D'
'4B3TF1+PLNSI+1OK+OG23L'
'4B3TF1+PLNSI+1OK+O2ZF5'
'4B3TF1+PLNSI+1OK+OHRTT'

// Retty（3種）
'4B3TF1+7QNN6+4EI4+BXB8X'
'4B3TF1+7QNN6+4EI4+BWVTE'
'4B3TF1+7QNN6+4EI4+BZVU9'
```

新規プログラムを増やす場合は、`lib/affiliate.ts` に追加してリリース。

### 12.6 収益最大化のコツ

1. **CTRを上げる**：ボタンのコピー（「予約」→「空席を確認」）を A/Bテスト
2. **CVRを上げる**：詳細モーダルで「予約可」「個室」など決め手になる情報を上位に
3. **滞在時間を伸ばす**：関連お店の表示、口コミ表示、地図表示で離脱を抑える
4. **リピート率を上げる**：iOSアプリへの誘導でロイヤルティ化

---

## 13. ドメイン・DNS 設計

### 13.1 ドメインの役割分担

| ドメイン | 中身 | ホスト |
|---|---|---|
| `aimachi.jp` | iOSアプリ用プライバシーポリシー（静的） | GitHub Pages（Aレコード）|
| **`app.aimachi.jp`** | **Web版本体** | **Vercel（CNAME）**|

### 13.2 DNSレコード（お名前.com）

```
aimachi.jp.       NS    01.dnsv.jp
aimachi.jp.       NS    02.dnsv.jp
aimachi.jp.       NS    03.dnsv.jp
aimachi.jp.       NS    04.dnsv.jp
aimachi.jp.       A     185.199.108.153
aimachi.jp.       A     185.199.109.153
aimachi.jp.       A     185.199.110.153
aimachi.jp.       A     185.199.111.153
app.aimachi.jp.   CNAME cname.vercel-dns.com
```

`185.199.x.x` は GitHub Pages のIP。Aレコードを4つ並べているのはフェイルオーバーのため。

### 13.3 なぜサブドメインを切ったのか

`aimachi.jp` の本体は GitHub Pages でプライバシーポリシーを配信中。これを止めると iOSアプリの App Store 提出資料に登録した URL が壊れます（再審査必須）。

そこで `app.aimachi.jp` という別空間を切って Vercel に向けた、という設計。

### 13.4 DNS変更が反映されるまで

DNSは世界中の DNS サーバーがキャッシュしているため、変更が反映されるまで最大48時間かかります。Aimachi のドメイン変更時は週末に作業、平日朝までに反映完了、というスケジュール感。

---

## 14. デプロイ・運用

### 14.1 デプロイの仕組み

#### Web（Vercel）
1. ローカルでコード修正
2. `git push origin main` で GitHub に反映
3. Vercel が自動検知 → ビルド → デプロイ
4. 約1〜2分で `app.aimachi.jp` が更新

これを「**CI/CD（継続的インテグレーション/デリバリ）**」と呼びます。手動でアップロードする必要がない仕組み。

#### Cloud Functions
```bash
cd functions
firebase deploy --only functions --project mannnaka
```

これで Node.js 20 ランタイムで `asia-northeast1` リージョンに配置されます。`.env` の値も同時にアップロードされる仕組み。

#### iOSアプリ
詳細は7章参照。`flutter build ios --release` → Xcodeで Archive → App Store Connect にアップロード。

### 14.2 Vercel 環境変数（必須）

| 変数 | 用途 |
|---|---|
| `NEXT_PUBLIC_FIREBASE_API_KEY` | Firebase Web SDK |
| `NEXT_PUBLIC_FIREBASE_AUTH_DOMAIN` | 同上 |
| `NEXT_PUBLIC_FIREBASE_PROJECT_ID` | 同上 |
| `NEXT_PUBLIC_FIREBASE_APP_ID` | 同上 |
| `NEXT_PUBLIC_FIREBASE_MESSAGING_SENDER_ID` | 同上 |
| `NEXT_PUBLIC_RECAPTCHA_SITE_KEY` | App Check |
| `NEXT_PUBLIC_FUNCTIONS_BASE_URL` | Cloud Functions のベースURL |
| `NEXT_PUBLIC_SITE_URL` | canonical URLの元値 |
| `NEXT_PUBLIC_ADSENSE_CLIENT` | AdSense Publisher ID `ca-pub-...` |
| `NEXT_PUBLIC_GA_ID` | GA4 測定ID `G-...` |
| `NEXT_PUBLIC_A8_IKYU_ID` | 一休アフィリ有効化フラグ |
| `NEXT_PUBLIC_A8_RETTY_ID` | Retty アフィリ有効化フラグ |

`NEXT_PUBLIC_` で始まる変数は **ブラウザ側に渡される** のでAPIキーなど秘密の値は入れません。秘密値は `NEXT_PUBLIC_` 無しの変数名で、サーバー側でのみ使います。

### 14.3 監視・運用

| 監視項目 | ツール | 頻度 |
|---|---|---|
| APIコスト | Google Cloud 予算アラート | 月¥10,000超でメール通知 |
| SEOクエリ | Google Search Console | 月1回チェック |
| アクセス数 | GA4 リアルタイム / レポート | 日次 |
| AdSense収益 | AdSenseダッシュボード | 週次 |
| A8アフィリ | A8.net レポート | 月次 |
| Cloud Functionsエラー | Firebase Console → Functions → Logs | 異常時のみ |
| Vercelビルド失敗 | Vercel Dashboard | デプロイごと |

### 14.4 トラブル対応の手順

| 症状 | 確認順序 |
|---|---|
| 検索でエラー | ① F12 Console → エラー全文 ② Cloud Functions ログ |
| 写真が出ない | ① App Checkトークン取得状況 ② `/photo` のレスポンスコード |
| 広告が出ない | ① AdSense審査状況 ② 環境変数 `NEXT_PUBLIC_ADSENSE_CLIENT` ③ スロットID |
| 検索結果が空 | ① Hotpepper APIキー ② Google Places APIの課金状態 |
| サイトが落ちる | ① Vercel Status ② DNS伝播確認 |

### 14.5 リリース手順チェックリスト

新機能をリリースする際の標準手順：

1. ローカルで動作確認（`npm run dev`）
2. テスト実行（`npm test` if applicable）
3. typecheck（`npm run typecheck`）
4. lint（`npm run lint`）
5. ステージング相当の確認（Vercel Preview URL）
6. `git push origin main`
7. 本番反映後にスマホで動作確認
8. GA4でアクセスが正常に来ているか確認
9. リリースノートを記録（GitHub Releases or 内部ドキュメント）

---

## 15. 今後の拡張アイデア

### 15.1 UX改善

- **候補駅をカード形式で並べる**：5件を横スクロールで比較しやすく
- **「お気に入り店」のローカル保存**：ブラウザに保存、再訪時に表示
- **集合場所決定の URL シェア**：「これでいこう」をLINEに送れる
- **検索条件の保存**：「合コン用」「家族会用」など名前付きで保存
- **複数候補駅の並列表示**：「新宿三丁目」「四谷三丁目」両方のお店を一画面で

### 15.2 SEO拡張

- **`/area/[駅名]/` のような駅別LP**：「渋谷 集合 おすすめ」のような長尾キーワード対策
- **ブログ機能**：「集合場所の選び方」「初めての合コン幹事マニュアル」など
- **YouTube連携**：実機の使い方動画をアップ、構造化データに紐付け
- **PWA化**：ホーム画面追加に対応してアプリライクな体験を実現

### 15.3 マネタイズ強化

- **Linkshare / バリューコマース連携**：A8以外のアフィリエイトも開拓
- **ぐるなび・食べログ提携**：A8で承認待ち
- **月額プレミアム**：広告非表示・履歴強化・グループ無制限保存
- **店舗側課金**：「特集枠」「優先表示」を出店者に販売
- **AmazonアソシエイトのCookie枠を活用**：ガジェット・本など補完売上

### 15.4 技術強化

- **移動時間ベースの中間地点**：iOSアプリ側の Dijkstra法を Web に移植
- **Cloud Functions v2 / Cloud Run へ移行**：起動高速化、コスト最適化
- **検索結果のキャッシュ層（Redis）**：同じ検索を何度もしないよう中継
- **A/Bテスト基盤**：ボタンコピー・配置を実験的に変えられる仕組み
- **エラーモニタリング（Sentry）**：本番エラーを自動収集

### 15.5 国際化

- **多言語対応（英語・中国語）**：訪日外国人グループの集合場所決めに使ってもらう
- **海外都市対応**：ソウル、台北、香港など東京以外の都市データを追加
- **タイムゾーン対応**

---

## 付録A：よくある質問（FAQ）

**Q. AdSense審査に落ちたらどうする？**
A. 落ちた理由がメールに書かれているので対応します。多くは「コンテンツが薄い」「ナビゲーション不足」。ブログ記事を3〜5本追加して再申請するのが定石。

**Q. 一休経由の予約が成立したかどう確認する？**
A. A8.net ダッシュボード → レポート → 成果一覧で確認できます。予約発生から表示までは数時間〜数日のタイムラグあり。

**Q. Cloud Functionsの課金が怖い**
A. 予算アラート（¥10,000）が出たら即対処。最悪のケースはCloud Functions自体を一時停止すれば課金は止まります。

**Q. ドメインを `aimachi.app` に変えたい**
A. お名前.comで `.app` を取得 → Vercelに追加 → SEOは301リダイレクトで引き継ぐ。SEO評価の引き継ぎには3〜6か月かかります。

**Q. 新しいAPIを追加したいときは？**
A. Cloud Functionsに新エンドポイント追加 → クライアントの `lib/api.ts` にラッパーを追加 → コンポーネントから呼ぶ。App Check検証とレート制限を忘れずに。

**Q. アプリだけ提供してWebを閉じるのは？**
A. SEO流入が失われるため広告収益が大幅減。新規ユーザー獲得コストが跳ね上がるのでおすすめしません。

**Q. データベースは使っていないの？**
A. 現状サーバー側に永続データはありません。ユーザー登録なしで成立する設計なのでDB不要。将来「お気に入り店保存」などをサーバー同期したい場合に Firestore を導入する想定。

**Q. iOSアプリの審査が通らない**
A. 多くは Privacy Manifestや App Privacy 申告の不一致。アプリの実態と App Store Connect の Privacy セクションの記述を一致させる。

**Q. 写真表示が遅い**
A. ① Cloud Functionsの `/photo` レスポンスCacheが効いているか ② Vercel CDN ③ クライアントの遅延ロード設定（`loading="lazy"`）の3点を確認。

**Q. 検索結果に偏りがある気がする**
A. Hotpepper APIはエリア・カテゴリで返却件数の上限があり、Google Placesも評価フィルタで上位に寄ります。両方の結果をマージしているのである程度の偏りは想定内です。「もっと見る」で全件表示する設計に。

---

## 付録B：参考リンク

- [Next.js App Router](https://nextjs.org/docs/app)
- [Firebase Functions](https://firebase.google.com/docs/functions)
- [Google Places API (New)](https://developers.google.com/maps/documentation/places/web-service/overview)
- [Hotpepperグルメ API](https://webservice.recruit.co.jp/doc/hotpepper/reference.html)
- [A8.net](https://www.a8.net/)
- [AdSense ヘルプ](https://support.google.com/adsense)
- [Google Search Console](https://search.google.com/search-console)
- [App Store Connect](https://appstoreconnect.apple.com)
- [Vercel ドキュメント](https://vercel.com/docs)
- [Tailwind CSS](https://tailwindcss.com/docs)
- [Riverpod 公式](https://riverpod.dev)
- [Flutter公式](https://flutter.dev)

---

## 付録C：チートシート（コマンド集）

### Web版（Next.js）
```bash
cd web-app
npm install           # 依存パッケージインストール
npm run dev           # 開発サーバー起動（http://localhost:3000）
npm run build         # 本番ビルド
npm start             # 本番モードで起動（ローカル確認用）
npm run typecheck     # TypeScript型チェック
npm run lint          # Lint実行
```

### Cloud Functions
```bash
cd functions
npm install
npm run build               # TypeScript → JS にコンパイル
firebase emulators:start    # ローカルエミュレーター起動
firebase deploy --only functions --project mannnaka  # 本番デプロイ
firebase functions:log      # 本番ログ確認
```

### iOSアプリ（Flutter）
```bash
cd ~/mannaka
flutter pub get
flutter run --device-id=<flutter devicesで確認したID>
flutter analyze            # 静的解析（必ず0件にする）
flutter test               # ユニットテスト
flutter build ios --release  # リリースビルド
```

### Git
```bash
git status                 # 変更状況確認
git diff                   # 差分確認
git add <file>             # ステージング
git commit -m "メッセージ"  # コミット
git push origin main       # リモートに反映
git log --oneline -10      # 直近10コミット表示
```

### DNS確認
```bash
dig app.aimachi.jp         # DNS解決確認
nslookup app.aimachi.jp    # 同上（別ツール）
curl -I https://app.aimachi.jp  # ヘッダ確認
```

### App Store Connect
- バージョン管理：[https://appstoreconnect.apple.com](https://appstoreconnect.apple.com)
- 審査状況：「マイApp → Aimachi → App Store」
- App Privacy：左サイドバー「App プライバシー」
- 売上レポート：「販売とトレンド」

---

## 付録D：実践レシピ（よくある作業の手順）

### D.1 「お店リストに新しい情報を追加したい」

例：お店カードに「禁煙席あり」バッジを追加するとします。

**ステップ1**：Hotpepperのレスポンスに `non_smoking` という値があるか確認。
[https://webservice.recruit.co.jp/doc/hotpepper/reference.html](https://webservice.recruit.co.jp/doc/hotpepper/reference.html) でAPIリファレンスを見ると、Hotpepperには `non_smoking` フィールドがあります。

**ステップ2**：型定義を追加。`web-app/lib/types.ts`：
```typescript
export type Shop = {
  id: string;
  name: string;
  rating?: number;
  isReservable: boolean;
  hasPrivateRoom: boolean;
  isNonSmoking: boolean;  // ← 追加
  // ...
};
```

**ステップ3**：Cloud Functions側でデータをマッピング。`functions/src/lib/hotpepper.ts`：
```typescript
return rawShops.map(s => ({
  id: s.id,
  name: s.name,
  isReservable: s.coupon_urls != null,
  hasPrivateRoom: s.private_room === '有',
  isNonSmoking: s.non_smoking === '全面禁煙',  // ← 追加
  // ...
}));
```

**ステップ4**：UI追加。`web-app/components/RestaurantCard.tsx`：
```tsx
{shop.isNonSmoking && (
  <span className="bg-blue-100 text-blue-700 px-2 py-1 rounded text-xs">
    禁煙席あり
  </span>
)}
```

**ステップ5**：ローカルで確認 → デプロイ。

このパターンで「**APIフィールドを足す → 型を更新 → 反映 → UIを書く**」が標準的な作業フローです。

### D.2 「特定駅専用のLPページを作りたい」

例：`/area/shibuya` を作って渋谷集合に特化した内容を出す。

**ステップ1**：ファイル作成。`web-app/app/area/[slug]/page.tsx`：
```tsx
import { getStationBySlug } from '@/lib/stations';

export default function AreaPage({ params }: { params: { slug: string } }) {
  const station = getStationBySlug(params.slug);
  if (!station) return <NotFound />;

  return (
    <div>
      <h1>{station.name}駅 集合場所のおすすめ</h1>
      <p>{station.name}駅周辺の集まりやすいお店を Aimachi が自動で提案します。</p>
      <MidpointSearch defaultStation={station} />
    </div>
  );
}

export async function generateStaticParams() {
  return getMajorStations().map(s => ({ slug: s.slug }));
}

export function generateMetadata({ params }: { params: { slug: string } }) {
  const station = getStationBySlug(params.slug);
  return {
    title: `${station?.name}駅 集合場所おすすめ | Aimachi`,
    description: `${station?.name}駅周辺で集まりやすいお店を地図と検索で見つけよう。`,
  };
}
```

**ステップ2**：`sitemap.ts` に追加してクロールされるようにする。

**ステップ3**：内部リンクを増やす。トップから「人気エリア」リンクを足すなど。

長尾SEO効果を狙う典型的なパターン。

### D.3 「特定キーワードでSearch Console順位を上げたい」

**ステップ1**：Search Console → 「検索パフォーマンス」で該当キーワード探す。

**ステップ2**：CTRが低い場合：
- そのキーワードを `<title>` に含める
- `<meta description>` を魅力的に書き直す

**ステップ3**：順位が低い場合：
- そのキーワードに関連する見出し（h2, h3）を増やす
- 関連する内容の本文を厚く
- 関連ページからの内部リンクを増やす

**ステップ4**：2週間〜1か月待って再計測。SEOは即効性がないので焦らず。

### D.4 「アフィリエイトの新プログラムを追加したい」

例：食べログをA8.netで追加する場合。

**ステップ1**：A8.netに食べログ提携申請 → 承認待ち。

**ステップ2**：承認されたら a8mat ID を取得。

**ステップ3**：`web-app/lib/affiliate.ts` に関数追加：
```typescript
const TABELOG_A8MAT = '4B3TF1+XXXXX+YYYY+ZZZZZ';

export function buildTabelogReserveUrl(restaurantName: string) {
  if (!process.env.NEXT_PUBLIC_A8_TABELOG_ID) return null;
  const target = `https://tabelog.com/rstLst/?vs=1&sa=&sk=${encodeURIComponent(restaurantName)}`;
  return `https://px.a8.net/svt/ejp?a8mat=${TABELOG_A8MAT}&a8ejpredirect=${encodeURIComponent(target)}`;
}
```

**ステップ4**：`RestaurantCard.tsx` `RestaurantDetailModal.tsx` で利用。

**ステップ5**：Vercel環境変数 `NEXT_PUBLIC_A8_TABELOG_ID=1` を追加。

**ステップ6**：Vercel再デプロイで反映。

### D.5 「Google Places APIの月額予算を絞りたい」

**ステップ1**：Google Cloud Console → 「APIとサービス → ライブラリ → Places API (New) → 割り当て」で確認。

**ステップ2**：日次クォータを設定。例えば「1日500リクエスト」「1分30リクエスト」など。

**ステップ3**：Aimachi側で写真の `Cache-Control` の保持期間を延ばす（86400秒 → 604800秒 = 1週間）。

**ステップ4**：「お店一覧での写真ロードはしない」を継続。

**ステップ5**：Cloud Functions の `placeReviews` も in-memory キャッシュ（既に実装済み）を活用。

これでGoogle Places のコストはほぼ無料枠（$200/月）に収まるはず。

### D.6 「Cloud Functionsをローカルで動かしてデバッグしたい」

```bash
cd functions
npm install -g firebase-tools  # 初回のみ
firebase login                  # 初回のみ
firebase emulators:start --only functions
```

すると `http://localhost:5001/PROJECT_ID/asia-northeast1/searchMidpoint` などローカルURLでアクセスできます。

クライアント側の `NEXT_PUBLIC_FUNCTIONS_BASE_URL` を `http://localhost:5001/PROJECT_ID/asia-northeast1` に切替（`.env.local` で）→ ローカル開発できる。

ただし、App Check はローカルでは検証されない（デバッグトークン使用）ので注意。

### D.7 「ステージング環境を作りたい」

**Vercel**：プレビュー機能でPRごとに自動デプロイされるので、新機能用のブランチを切れば自動でステージングURLが生成されます。

**Cloud Functions**：別のFirebaseプロジェクトを「staging」用に作って、`firebase use staging` で切替。`firebase deploy --project staging` でデプロイ。

**iOSアプリ**：TestFlightでベータ配布。`flutter build ios --release` → Xcodeから「Distribute App → TestFlight」で内部テスター用配信。

---

## 付録E：初心者向け学習ロードマップ

「プログラミング未経験から Aimachi プロジェクトを完全理解する」までの最短ルート。

### Phase 1：基礎（1〜2か月）
1. **HTML/CSS の基本**：[ProgateのHTML/CSS入門](https://prog-8.com/)
2. **JavaScript の基本**：変数、関数、配列、オブジェクト、async/await
3. **Git の基本**：clone、commit、push、pull、branch、merge
4. **コマンドライン**：cd, ls, mkdir, cat, grep, find などを毎日使う

### Phase 2：React/Next.js（2〜3か月）
1. **React 公式チュートリアル**：[https://react.dev/learn](https://react.dev/learn)
2. **useState、useEffect** の使い方を体得
3. **Next.js App Router** の概念：page.tsx、layout.tsx、route.ts
4. **TypeScript** の基本：型注釈、interface、generics
5. **Aimachi の `components/` を1つずつ読み解く** ← 実践

### Phase 3：バックエンド・API（1〜2か月）
1. **HTTPの基本**：GET/POST、ステータスコード、ヘッダ
2. **REST APIの設計**
3. **Cloud Functions の構造**：トリガー、レスポンス
4. **Firebase の概念**：Authentication、Firestore、Functions、App Check
5. **Aimachi の `functions/src/` を1つずつ読み解く** ← 実践

### Phase 4：iOS / Flutter（任意・1〜2か月）
1. **Dart言語の基礎**：変数、関数、async/await
2. **Flutterのウィジェットツリー** の考え方
3. **Riverpod による状態管理**
4. **Aimachi の `lib/screens/` を1つずつ読み解く** ← 実践

### Phase 5：運用・SEO・マネタイズ（永遠に学ぶ）
1. **Google Search Console** の毎日の確認
2. **GA4** での流入分析
3. **AdSense** のレポート確認
4. **A8.netアフィリ** の運用

### 学習リソース
- 公式ドキュメント：迷ったら必ず公式に戻る
- YouTube：日本語チャンネルの「しまぶーのIT大学」「とらゼミ」「KENTA」など
- Stack Overflow：エラーで詰まったらまず検索

### 学習の心得
1. **コピペで動かしても OK**：まず動くものに触れる
2. **エラーメッセージを読む**：書いてあるのが答え
3. **小さく試す**：いきなり全部変えない
4. **質問する**：ChatGPT、Claude、X（旧Twitter）で気軽に

---

## 付録F：トラブルシューティング詳細

### F.1 「検索ボタンを押しても結果が出ない」

**確認1：F12 → Console を見る**
```
Failed to load resource: the server responded with a status of 401
```
→ App Check失敗。`NEXT_PUBLIC_RECAPTCHA_SITE_KEY` が正しいか確認。

```
Failed to load resource: the server responded with a status of 429
```
→ レート制限。短時間に何回も検索しすぎ。少し待つ。

```
TypeError: Cannot read properties of undefined (reading 'shops')
```
→ レスポンス形式が想定外。Cloud Functionsログを確認。

**確認2：Network タブを見る**
- `/searchMidpoint` のステータスが200か
- レスポンスJSONに `shops: [...]` が入っているか

**確認3：Cloud Functions Logs**
```bash
firebase functions:log --only searchMidpoint --project mannnaka
```
エラースタックトレースを読む。

### F.2 「写真が出ない」

**よくある原因**：
1. App Check トークンが取れていない（reCAPTCHAキーが本番ドメインで有効化されていない）
2. `/photo` プロキシが500を返している（GOOGLE_PLACES_KEY が間違っている）
3. Google Places の課金が止まっている

**確認手順**：
```bash
# 直接 /photo にアクセスしてレスポンス確認
curl -I "https://...cloudfunctions.net/photo?ref=places/XXX/photos/YYY&maxWidth=800&token=APPCHECK"
```
- 200 → 正常
- 401 → App Check失敗
- 500 → Google側エラー（Functions Logsで詳細確認）

### F.3 「広告が表示されない」

**確認1**：AdSense審査が完了しているか（管理画面で「準備完了」表示）
**確認2**：`ads.txt` が `https://app.aimachi.jp/ads.txt` で取れるか
**確認3**：環境変数 `NEXT_PUBLIC_ADSENSE_CLIENT` が設定されているか
**確認4**：スロットIDが数値のみ（プレースホルダではない）か
**確認5**：F12でChrome拡張のAdBlockが効いていないか
**確認6**：iframe で読み込まれているか（広告は通常 iframe で来る）

### F.4 「アフィリエイトが反映されない」

**確認1**：A8.net 管理画面で提携が「**承認済み**」になっているか
**確認2**：a8mat IDが正しいか（管理画面でコピペ確認）
**確認3**：環境変数 `NEXT_PUBLIC_A8_IKYU_ID=1` が設定されているか
**確認4**：実際にクリックして遷移先 URL に `a8mat=XXX` が入っているか確認
**確認5**：Cookieに `a8mat` が保存されているか F12 → Application → Cookies で確認

### F.5 「サイトが急に落ちた」

**確認1**：[Vercel Status](https://www.vercel-status.com)
**確認2**：[Firebase Status](https://status.firebase.google.com)
**確認3**：DNSが正しいか `dig app.aimachi.jp`
**確認4**：直近のGit pushでビルドエラーが起きていないか Vercel Dashboard

**最悪のリカバリ**：Vercel の「**Deployments**」から1つ前のビルドを「**Promote to Production**」で即時ロールバック。

### F.6 「検索結果が偏っている / 同じ店ばかり」

**原因**：Hotpepper APIはエリア・カテゴリで上限件数があり、Google Placesも評価フィルタで上位寄り。

**対策**：
1. `searchMidpoint` の `count` パラメータを増やす（Hotpepper側で50件）
2. マージ後にもっと多様な並べ替えロジックを追加（評価だけでなく距離・予算でもばらす）
3. 「もっと見る」ボタンで段階的に表示する設計を維持

### F.7 「コードを変えたのに本番に反映されない」

**確認1**：本当にmainブランチにpushしたか `git log` で確認
**確認2**：Vercelで該当コミットのビルドが成功しているか Dashboard
**確認3**：ビルド成功時刻と現在を見比べ、CDNキャッシュが切れているか
**確認4**：ブラウザのキャッシュをハードリロード（Cmd+Shift+R / Ctrl+Shift+R）
**確認5**：プロキシ・VPNを経由していると古いキャッシュが返ることも

### F.8 「Cloud Functionsが遅い」

**原因の多くは「コールドスタート」**：Functions は使われていないと停止しており、最初のリクエストで起動に時間がかかります（数秒）。

**対策**：
1. **min instances を1に設定**（常時1インスタンス維持、ただしコスト発生）
2. **Functions v2 / Cloud Run** に移行（コールドスタート短縮）
3. **クライアント側で「読み込み中」UI** を出してユーザーストレスを軽減

### F.9 「特定の駅で検索結果がゼロ」

**確認1**：駅の座標が `stations.ts` に正しいか
**確認2**：その駅周辺にHotpepperの提携店があるか（地方では少ないことが)
**確認3**：Google Places APIが返しているか直接curlで確認

```bash
curl -X POST 'https://places.googleapis.com/v1/places:searchText' \
  -H 'Content-Type: application/json' \
  -H 'X-Goog-Api-Key: YOUR_KEY' \
  -H 'X-Goog-FieldMask: places.id,places.displayName' \
  -d '{"textQuery": "居酒屋", "locationBias": {"circle": {"center": {"latitude": 35.66, "longitude": 139.7}, "radius": 800}}}'
```

### F.10 「審査でリジェクトされた」

**iOSの場合**：
- Privacy Manifest不備
- App Privacy 申告と実態の不一致
- スクリーンショットがアプリの実態と違う

**AdSenseの場合**：
- コンテンツ薄
- ナビゲーション不足
- 法的ページ欠如

リジェクト理由メールを必ず熟読し、該当箇所を直して再申請。

---

## 付録G：契約・規約系の整理

### G.1 利用している外部サービスと利用規約

| サービス | 規約URL | 重要ポイント |
|---|---|---|
| Vercel | [Terms](https://vercel.com/legal/terms) | Hobbyは個人・非営利のみ、商用はProプラン |
| Firebase | [Terms](https://firebase.google.com/terms) | 利用量に応じて課金、不正利用禁止 |
| Google Places API | [Terms](https://cloud.google.com/maps-platform/terms) | 表示時に「powered by Google」必須 |
| Hotpepper API | [規約](https://webservice.recruit.co.jp/about/usage.html) | Hotpepperロゴ表示必須 |
| A8.net | [規約](https://www.a8.net/service/term.html) | アフィリリンクは `rel="sponsored"` |
| Google AdSense | [Terms](https://www.google.com/adsense/new/u/0/policies) | コンテンツガイドライン遵守 |

### G.2 自社で用意しているもの

| ドキュメント | URL |
|---|---|
| プライバシーポリシー | `/privacy`（Web） / `lib/screens/policy_screen.dart`（iOS） |
| 利用規約 | `/terms`（Web） / `policy_screen.dart`（iOS） |
| お問い合わせ | `/contact`（Web） / 設定画面のメールリンク（iOS） |

### G.3 商用サービスとしての注意

1. **特定商取引法表示**：将来的に有料機能や直接決済を追加する場合必要
2. **景品表示法**：「最安」「No.1」などは根拠なしに使わない
3. **未成年者保護**：13歳未満は保護者同意必須（プライバシーポリシーに記載）
4. **広告表示の明示**：PRリンクには「広告」「PR」「sponsored」表記

---

## 付録H：用語集（英日対応・拡張版）

### H.1 Web開発全般

| 英語 | 日本語 / 説明 |
|---|---|
| Frontend | フロントエンド。ユーザーの目に触れる側 |
| Backend | バックエンド。サーバー側 |
| Full Stack | フルスタック。両方こなせる |
| Repository | リポジトリ。Gitで管理されるプロジェクトフォルダ |
| Commit | コミット。変更を記録する操作 |
| Branch | ブランチ。作業の分岐線 |
| Pull Request | プルリク。「これマージしてください」リクエスト |
| Deploy | デプロイ。本番環境に反映 |
| Build | ビルド。ソースコードを実行可能形式に変換 |
| Lint | リント。コードの書き方チェック |
| Refactor | リファクタ。動きは変えず内部構造を改善 |
| Mock | モック。本物の代わりの偽データ |
| Stub | スタブ。空っぽの実装 |
| Fixture | フィクスチャ。テスト用の固定データ |
| Test | テスト。動作確認の自動化 |
| Unit Test | ユニットテスト。関数単位 |
| Integration Test | 統合テスト。複数機能の組み合わせ |
| E2E Test | エンドツーエンド。ユーザー操作を再現 |
| CI/CD | 継続的インテグレーション/デリバリ |

### H.2 ネットワーク・サーバー

| 英語 | 日本語 / 説明 |
|---|---|
| Request | リクエスト。クライアントからの要求 |
| Response | レスポンス。サーバーからの返答 |
| Header | ヘッダ。リクエスト/レスポンスのメタ情報 |
| Body | ボディ。リクエスト/レスポンスの本文 |
| Query Parameter | クエリパラメータ。URLの `?key=value` |
| Path Parameter | パスパラメータ。URLの中の動的部分 |
| Status Code | ステータスコード。200 OK、404 Not Found など |
| Latency | レイテンシ。応答時間 |
| Throughput | スループット。単位時間あたりの処理量 |
| Cache | キャッシュ。一時保存 |
| TTL | Time To Live。データの有効期限 |
| Idempotent | 冪等。何度実行しても同じ結果 |

### H.3 SEO・マーケティング

| 英語 | 日本語 / 説明 |
|---|---|
| SERP | Search Engine Results Page。検索結果ページ |
| SEM | Search Engine Marketing。検索エンジンマーケ |
| PPC | Pay Per Click。クリック課金広告 |
| Bounce Rate | 直帰率。1ページだけ見て離脱した割合 |
| Dwell Time | 滞在時間 |
| Pogo-sticking | 検索結果に戻ったり別ページに行ったりする行動 |
| Long-tail Keyword | ロングテールキーワード。複合語の長いキーワード |
| Backlink | バックリンク。被リンク |
| Anchor Text | アンカーテキスト。リンクの文字部分 |
| nofollow | リンクの被リンク評価を渡さないマーク |
| sponsored | スポンサー付きであることを明示するマーク |
| Schema.org | 構造化データの規格 |
| Rich Snippet | リッチスニペット。検索結果の装飾表示 |
| Core Web Vitals | Googleの体感速度指標（LCP/INP/CLS） |

### H.4 ビジネス用語

| 英語 | 日本語 / 説明 |
|---|---|
| MVP | Minimum Viable Product。最小限の検証用プロダクト |
| KPI | Key Performance Indicator。重要業績指標 |
| LTV | Lifetime Value。顧客生涯価値 |
| CAC | Customer Acquisition Cost。顧客獲得コスト |
| ROI | Return On Investment。投資対効果 |
| Churn Rate | 解約率 |
| Stickiness | 粘着性。リピート率 |
| North Star Metric | 最重要指標。1個に絞った成功指標 |

---

## 付録I：このプロジェクトを引き継ぐ人へ

もしあなたがこのプロジェクトを別の人から引き継いだ、あるいは別の人に引き継ぐ場合、以下が**最低限引き継ぎ必要な情報**です。

### I.1 アカウント・認証情報

| サービス | 引き継ぎ事項 |
|---|---|
| GitHub | リポジトリのオーナー権限譲渡 |
| Vercel | Team招待 → Admin権限付与 |
| Firebase | プロジェクトメンバー追加（Owner） |
| Google Cloud | IAM ユーザー追加 |
| App Store Connect | チーム招待 → Adminロール |
| お名前.com | アカウントID/PASS引き継ぎ |
| A8.net | 別アカウントに切替（提携も移管） |
| Google AdSense | アカウント譲渡は基本不可 → 新規アカウントで運用 |

### I.2 ドキュメント

- このハンドブック（`AIMACHI_HANDBOOK.md`）
- `CLAUDE.md`（開発ルール）
- `README.md`（クイックスタート）
- 各環境変数のリスト

### I.3 運用ノウハウ

- 月次決算の見方（A8、AdSense、Cloud Functions料金）
- トラブル時の連絡先（自社・Vercel・Firebase）
- リリースの曜日・時間帯（混雑回避）

### I.4 引き継ぎチェックリスト

- [ ] アクセス権限の譲渡完了
- [ ] 環境変数の引き渡し
- [ ] ドキュメントの最新化確認
- [ ] 月次運用の操作デモを実施
- [ ] 緊急時連絡網の共有
- [ ] 過去のトラブル事例の共有

---

**Last updated**: 2026-05-19

**このドキュメントについて**
このハンドブックは Aimachi プロジェクトの完全な解説書です。バージョンアップ・機能追加のたびに更新を心がけてください。読み手は「プログラミング初心者でも理解できる」レベルを想定しています。専門用語が出てきたら必ず2章「用語集」を参照する習慣をつけてください。

**改版履歴**
- 2026-05-19: 全面書き直し。初心者向けに詳細化、用語解説・実践レシピ・トラブルシュート・学習ロードマップを追加。約3万字 → 約10万字。
- 2026-05-17: GPS関連の記述更新（Aimachi 1.0.7 リリースに合わせて）
- 2026-04-21: 初版作成
