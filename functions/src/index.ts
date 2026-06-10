// Cloud Functions entry point for Aimachi.
//
// 公開エンドポイント:
//   searchMidpoint   — 参加者座標から中間地点 + 周辺のお店を返す（中核 API）
//
// v1.0.9+5: placeReviews エンドポイントを廃止。
// Web frontend は既に呼んでおらず、Google マップ誘導 (Web UI) で代替。
//
// v1.0.9+6: photo エンドポイントを廃止。
// Web UI は写真機能を全廃（月¥150K の Place Photos 課金を撤去）。
// プレースホルダー画像も出さず、店名・予算・予約導線のみで成立させる。
//
// すべて `asia-northeast1` (東京) リージョンにデプロイ。

export { searchMidpoint } from './searchMidpoint';
