# Aimachi Cloud Functions

Aimachi の Web 版・ネイティブ版が共有する **中間地点 + 食事のお店検索 API**。
API キー漏洩防止 + App Check + レートリミット + 入力検証を一手に担う。

## エンドポイント

すべて `asia-northeast1` (東京) リージョン。

### `POST /searchMidpoint`

**Aimachi の中核 API**: 参加者の出発駅座標から中間地点を計算し、その周辺の食事のお店を返す。

**Headers (必須)**:
- `X-Firebase-AppCheck`: App Check トークン
- `Content-Type`: `application/json`

**Body**:
```json
{
  "participants": [
    {"lat": 35.6896, "lng": 139.7006},
    {"lat": 35.6580, "lng": 139.7016}
  ],
  "category": "和食",
  "hasPrivateRoom": false,
  "hasFreeDrink": false
}
```

**Response**:
```json
{
  "centroid": {"lat": 35.6738, "lng": 139.7011},
  "shops": [
    {
      "id": "hp_xyz",
      "source": "hotpepper",
      "name": "お店名",
      "address": "東京都...",
      "lat": 35.67, "lng": 139.70,
      "rating": 4.2, "reviewCount": 123,
      "photoUrl": "https://imgfp.hotp.jp/...",
      "photoRefs": ["places/abc/photos/def"],
      "hotpepperUrl": "https://...",
      "hasPrivateRoom": true,
      "budget": "¥3,000〜¥4,000"
    }
  ],
  "counts": {"hotpepper": 20, "googlePlaces": 18, "merged": 32}
}
```

### `GET /photo?ref=places/XYZ/photos/ABC&maxWidth=800`

Google Places の写真を中継して返す（クライアントから API キーを叩かせない）。

## 開発

```bash
cd functions
npm install
npm run build
npm test
```

## デプロイ

事前に環境変数を設定:

```bash
firebase functions:config:set \
  hotpepper.key="..." \
  google_places.key="..." \
  --project mannnaka
```

または Cloud Functions v2 / Secret Manager:

```bash
firebase functions:secrets:set HOTPEPPER_KEY
firebase functions:secrets:set GOOGLE_PLACES_KEY
```

デプロイ:

```bash
npm run deploy
```

## セキュリティ

`SECURITY.md` 参照。要点:

- API キーは **環境変数のみ**、クライアントに返さない
- App Check 検証必須（401 で拒否）
- レートリミット: IP 60/min, App Check ID 30/min
- CORS: `aimachi.app` + dev のみ
- 入力検証: 座標は日本領域内、participants 最大 10 人
- 写真は reference 形式のみクライアントに返す（または `/photo` 経由で binary 中継）

## 監視

```bash
firebase functions:log --only searchMidpoint
```

ログには個人情報（氏名・生 GPS）を残さない設計。
