// 中間地点計算 — Aimachi の中核ロジック。
//
// ネイティブの `lib/services/midpoint_service.dart` を最小に移植。
// 入力: 参加者の緯度経度のリスト
// 出力: 重心座標（lat, lng）
//
// 中間地点 = 単純な算術平均（Haversine 球面平均ではない）。
// 東京エリアの 30km 圏なら誤差は誤差は 100m 未満で十分実用。
// 食事のお店検索の半径（500m〜800m）に対しては無視できる精度。

export interface ParticipantCoord {
  lat: number;
  lng: number;
}

export interface Centroid {
  lat: number;
  lng: number;
}

/**
 * 参加者座標の重心（中間地点）を返す。
 * 1 人なら本人の座標、2 人以上なら平均。
 * 空配列は null を返す（呼出側で 400 にする）。
 */
export function calculateCentroid(participants: ParticipantCoord[]): Centroid | null {
  const valid = participants.filter(
    (p) => Number.isFinite(p.lat) && Number.isFinite(p.lng),
  );
  if (valid.length === 0) return null;
  const sumLat = valid.reduce((acc, p) => acc + p.lat, 0);
  const sumLng = valid.reduce((acc, p) => acc + p.lng, 0);
  return {
    lat: sumLat / valid.length,
    lng: sumLng / valid.length,
  };
}

/**
 * Haversine 距離（km）。半径フィルタや「最寄り駅」探索で使う。
 */
export function haversineKm(
  lat1: number,
  lng1: number,
  lat2: number,
  lng2: number,
): number {
  const earthRadiusKm = 6371;
  const dLat = toRad(lat2 - lat1);
  const dLng = toRad(lng2 - lng1);
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRad(lat1)) *
      Math.cos(toRad(lat2)) *
      Math.sin(dLng / 2) *
      Math.sin(dLng / 2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return earthRadiusKm * c;
}

function toRad(deg: number): number {
  return (deg * Math.PI) / 180;
}
