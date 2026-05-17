// Cloud Functions entry point for Aimachi.
//
// 公開エンドポイント:
//   searchMidpoint   — 参加者座標から中間地点 + 周辺のお店を返す（中核 API）
//   photo            — Google Places の写真を中継（API キー漏洩防止）
//   placeReviews     — 店名 + 座標から Google の口コミを取得
//
// すべて `asia-northeast1` (東京) リージョンにデプロイ。

export { searchMidpoint } from './searchMidpoint';
export { photo } from './photoProxy';
export { placeReviews } from './placeReviews';
