// 主要駅データ。SEO 駅別 LP 生成と StationPicker の選択肢に使う。
// 座標は Wikipedia / Google Maps の駅口で確認した近似値。
// 将来は kAllTokyoStations (~600 駅) 全部から JSON 生成するが、
// 初期 SEO は人気駅 50 程度で十分。
//
// 注意: kStations (35駅) と一致させる必要は無い（Web 側は座標があれば動く）。

import type { Station } from './types';

export const STATIONS: Station[] = [
  // 山手線（メジャー）
  { name: '東京', lat: 35.6812, lng: 139.7671, major: true },
  { name: '有楽町', lat: 35.6749, lng: 139.7634 },
  { name: '新橋', lat: 35.6655, lng: 139.7585, major: true },
  { name: '浜松町', lat: 35.6555, lng: 139.7569 },
  { name: '田町', lat: 35.6457, lng: 139.7475 },
  { name: '品川', lat: 35.6285, lng: 139.7387, major: true },
  { name: '大崎', lat: 35.6196, lng: 139.7286 },
  { name: '五反田', lat: 35.6258, lng: 139.7234 },
  { name: '目黒', lat: 35.6339, lng: 139.7158, major: true },
  { name: '恵比寿', lat: 35.6469, lng: 139.7100, major: true },
  { name: '渋谷', lat: 35.6580, lng: 139.7016, major: true },
  { name: '原宿', lat: 35.6702, lng: 139.7027, major: true },
  { name: '代々木', lat: 35.6830, lng: 139.7022 },
  { name: '新宿', lat: 35.6896, lng: 139.7006, major: true },
  { name: '新大久保', lat: 35.7011, lng: 139.7000, major: true },
  { name: '高田馬場', lat: 35.7126, lng: 139.7036 },
  { name: '目白', lat: 35.7211, lng: 139.7064 },
  { name: '池袋', lat: 35.7295, lng: 139.7109, major: true },
  { name: '大塚', lat: 35.7316, lng: 139.7286 },
  { name: '巣鴨', lat: 35.7335, lng: 139.7392 },
  { name: '駒込', lat: 35.7367, lng: 139.7466 },
  { name: '田端', lat: 35.7382, lng: 139.7611 },
  { name: '日暮里', lat: 35.7281, lng: 139.7707 },
  { name: '上野', lat: 35.7137, lng: 139.7773, major: true },
  { name: '秋葉原', lat: 35.6984, lng: 139.7731, major: true },
  { name: '神田', lat: 35.6918, lng: 139.7710 },

  // 中央線・総武線
  { name: '御茶ノ水', lat: 35.6997, lng: 139.7644 },
  { name: '四ツ谷', lat: 35.6859, lng: 139.7305 },
  { name: '中野', lat: 35.7064, lng: 139.6660, major: true },
  { name: '吉祥寺', lat: 35.7032, lng: 139.5797, major: true },
  { name: '三鷹', lat: 35.7028, lng: 139.5605 },
  { name: '荻窪', lat: 35.7044, lng: 139.6202 },

  // 副都心線・東横線・東上線
  { name: '北千住', lat: 35.7491, lng: 139.8047, major: true },
  { name: '錦糸町', lat: 35.6961, lng: 139.8137 },
  { name: '門前仲町', lat: 35.6722, lng: 139.7960 },
  { name: '六本木', lat: 35.6627, lng: 139.7314, major: true },
  { name: '赤坂見附', lat: 35.6770, lng: 139.7370 },
  { name: '青山一丁目', lat: 35.6724, lng: 139.7237 },
  { name: '表参道', lat: 35.6657, lng: 139.7124, major: true },
  { name: '銀座', lat: 35.6717, lng: 139.7649, major: true },
  { name: '日本橋', lat: 35.6826, lng: 139.7740 },
  { name: '築地', lat: 35.6660, lng: 139.7707 },

  // 城南
  { name: '中目黒', lat: 35.6443, lng: 139.6996, major: true },
  { name: '自由が丘', lat: 35.6076, lng: 139.6685, major: true },
  { name: '二子玉川', lat: 35.6118, lng: 139.6286 },
  { name: '蒲田', lat: 35.5621, lng: 139.7158 },
  { name: '横浜', lat: 35.4660, lng: 139.6224, major: true },

  // 城東・千葉
  { name: '東京駅丸の内', lat: 35.6812, lng: 139.7671 },
  { name: '豊洲', lat: 35.6549, lng: 139.7964 },
  { name: 'お台場', lat: 35.6262, lng: 139.7732 },
];

/**
 * 駅名から Station を取得（部分一致でも返す。完全一致 > 前方一致 の順）。
 */
export function findStation(query: string): Station | null {
  const q = query.trim();
  if (!q) return null;
  const exact = STATIONS.find((s) => s.name === q);
  if (exact) return exact;
  const prefix = STATIONS.find((s) => s.name.startsWith(q));
  if (prefix) return prefix;
  const contain = STATIONS.find((s) => s.name.includes(q));
  return contain ?? null;
}

/**
 * SEO 駅別 LP を生成する対象（major === true）。
 */
export function majorStations(): Station[] {
  return STATIONS.filter((s) => s.major);
}
