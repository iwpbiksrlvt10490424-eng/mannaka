// クライアントサイドの中間地点計算 + 主要駅スナップ。
//
// API 側でも同じ計算をしているが、Web からは「中間地点 vs 主要駅」を
// 切り替えるために、まずクライアントで重心を出し、主要駅モードなら
// 最寄りの主要駅にスナップしてから API に渡す。

import { STATIONS } from './stations';
import type { Coord, Station } from './types';

/** 参加者座標の重心を返す */
export function computeCentroid(coords: Coord[]): Coord | null {
  if (coords.length === 0) return null;
  const lat = coords.reduce((a, c) => a + c.lat, 0) / coords.length;
  const lng = coords.reduce((a, c) => a + c.lng, 0) / coords.length;
  return { lat, lng };
}

/** Haversine 距離（km）。最寄り駅検索用 */
export function distanceKm(a: Coord, b: Coord): number {
  const R = 6371;
  const dLat = ((b.lat - a.lat) * Math.PI) / 180;
  const dLng = ((b.lng - a.lng) * Math.PI) / 180;
  const lat1 = (a.lat * Math.PI) / 180;
  const lat2 = (b.lat * Math.PI) / 180;
  const h =
    Math.sin(dLat / 2) ** 2 +
    Math.sin(dLng / 2) ** 2 * Math.cos(lat1) * Math.cos(lat2);
  return 2 * R * Math.asin(Math.sqrt(h));
}

/**
 * 重心に最も近い主要駅を返す。主要駅が無い場合は最寄りの駅。
 * ネイティブアプリの「主要駅重視」モード相当。
 */
export function nearestMajorStation(target: Coord): Station | null {
  const pool = STATIONS.filter((s) => s.major) ;
  if (pool.length === 0) return null;
  let best: { s: Station; d: number } | null = null;
  for (const s of pool) {
    const d = distanceKm(target, { lat: s.lat, lng: s.lng });
    if (best === null || d < best.d) best = { s, d };
  }
  return best?.s ?? null;
}

/** 重心に最も近い駅（全駅対象）を返す。「中間地点」モードでの集合駅表示用 */
export function nearestStation(target: Coord): Station | null {
  let best: { s: Station; d: number } | null = null;
  for (const s of STATIONS) {
    const d = distanceKm(target, { lat: s.lat, lng: s.lng });
    if (best === null || d < best.d) best = { s, d };
  }
  return best?.s ?? null;
}

/**
 * 中間地点に近い駅を上位 N 件返す。
 * majorOnly=true なら主要駅のみ（行きやすい駅モード相当）。
 *
 * ネイティブアプリの MidpointService.calculate は移動時間マトリクスベースで
 * スコアリングするが、Web 版では簡易版として距離ベースで近似する。
 * 移動時間ベースに揃えるには transit graph データの移植が別途必要。
 */
export function topNearestStations(
  target: Coord,
  n: number,
  majorOnly: boolean,
): Station[] {
  const pool = majorOnly ? STATIONS.filter((s) => s.major) : STATIONS;
  const scored = pool.map((s) => ({
    s,
    d: distanceKm(target, { lat: s.lat, lng: s.lng }),
  }));
  scored.sort((a, b) => a.d - b.d);
  return scored.slice(0, n).map((x) => x.s);
}
