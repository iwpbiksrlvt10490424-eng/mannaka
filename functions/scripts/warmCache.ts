// 東京主要 30+ 駅のキャッシュをプリウォーミングするスクリプト。
//
// 目的:
//   1万 MAU 想定で月 ¥10K の Google searchNearby 課金を削減。
//   主要駅周辺はユーザーが集中するため、最初の数人で API を叩く
//   タイムロスをゼロにする。
//
// 動作:
//   - lib/stations にある major=true の駅 + 人気ジャンル組合せで
//     searchMidpoint と同じ処理（Hotpepper + Google searchNearby + merge）を実行
//   - 結果を `search_midpoint_cache_v1` に書き込む
//   - キャッシュキーは searchCache.ts の selfCacheKey() と同じ 300m 粒度
//
// 実行:
//   cd functions
//   GOOGLE_APPLICATION_CREDENTIALS=... npx ts-node scripts/warmCache.ts
//   または firebase login 済みなら admin SDK が自動認証する。

import * as admin from 'firebase-admin';
import * as dotenv from 'dotenv';
import * as path from 'path';

// .env を読み込む（HOTPEPPER_KEY / GOOGLE_PLACES_KEY）
dotenv.config({ path: path.join(__dirname, '..', '.env') });

import * as hotpepper from '../src/lib/hotpepper';
import * as googlePlaces from '../src/lib/googlePlaces';

if (admin.apps.length === 0) {
  admin.initializeApp();
}

const COLLECTION = 'search_midpoint_cache_v1';

// 東京主要 30+ 駅（web-app/lib/stations.ts の major=true と同集合）。
const MAJOR_STATIONS: { name: string; lat: number; lng: number }[] = [
  { name: '品川', lat: 35.6284, lng: 139.7387 },
  { name: '目黒', lat: 35.6335, lng: 139.7159 },
  { name: '恵比寿', lat: 35.6467, lng: 139.7133 },
  { name: '渋谷', lat: 35.6580, lng: 139.7016 },
  { name: '原宿', lat: 35.6703, lng: 139.7027 },
  { name: '新宿', lat: 35.6896, lng: 139.7006 },
  { name: '新大久保', lat: 35.7010, lng: 139.7003 },
  { name: '高田馬場', lat: 35.7127, lng: 139.7036 },
  { name: '池袋', lat: 35.7295, lng: 139.7109 },
  { name: '上野', lat: 35.7141, lng: 139.7774 },
  { name: '秋葉原', lat: 35.7026, lng: 139.7745 },
  { name: '神田', lat: 35.6916, lng: 139.7706 },
  { name: '東京', lat: 35.6812, lng: 139.7671 },
  { name: '有楽町', lat: 35.6751, lng: 139.7632 },
  { name: '新橋', lat: 35.6656, lng: 139.7583 },
  { name: '中野', lat: 35.7078, lng: 139.6636 },
  { name: '吉祥寺', lat: 35.7020, lng: 139.5796 },
  { name: '錦糸町', lat: 35.6961, lng: 139.8152 },
  { name: '赤羽', lat: 35.7778, lng: 139.7213 },
  { name: '蒲田', lat: 35.5652, lng: 139.7160 },
  { name: '川崎', lat: 35.5308, lng: 139.7028 },
  { name: '横浜', lat: 35.4660, lng: 139.6222 },
  { name: '大宮', lat: 35.9063, lng: 139.6237 },
  { name: '武蔵小杉', lat: 35.5762, lng: 139.6579 },
  { name: '中目黒', lat: 35.6438, lng: 139.6990 },
  { name: '自由が丘', lat: 35.6080, lng: 139.6675 },
  { name: '二子玉川', lat: 35.6044, lng: 139.6279 },
  { name: '町田', lat: 35.5415, lng: 139.4457 },
  { name: '赤坂見附', lat: 35.6797, lng: 139.7370 },
  { name: '銀座', lat: 35.6716, lng: 139.7647 },
  { name: '日本橋', lat: 35.6830, lng: 139.7742 },
  { name: '大手町', lat: 35.6843, lng: 139.7633 },
  { name: '北千住', lat: 35.7492, lng: 139.8050 },
  { name: '表参道', lat: 35.6654, lng: 139.7126 },
  { name: '豊洲', lat: 35.6477, lng: 139.7964 },
  { name: '六本木', lat: 35.6628, lng: 139.7315 },
  // ── 1都3県ハブ追加（どの駅でも中間が出る対応・2026-06-10） ──
  { name: '浦和', lat: 35.8575, lng: 139.6594 },
  { name: '川越', lat: 35.9234, lng: 139.4856 },
  { name: '所沢', lat: 35.7999, lng: 139.4680 },
  { name: '千葉', lat: 35.6132, lng: 140.1124 },
  { name: '船橋', lat: 35.6983, lng: 139.9835 },
  { name: '柏', lat: 35.8680, lng: 139.9752 },
  { name: '松戸', lat: 35.7883, lng: 139.9024 },
  { name: '立川', lat: 35.6978, lng: 139.4082 },
  { name: '藤沢', lat: 35.3386, lng: 139.4895 },
  { name: '新横浜', lat: 35.5075, lng: 139.6168 },
  // ── 事前ウォーム100駅化（コスト圧縮③・2026-06-11） ──
  { name: '五反田', lat: 35.6256, lng: 139.7233 },
  { name: '大崎', lat: 35.6197, lng: 139.7280 },
  { name: '田町', lat: 35.6470, lng: 139.7477 },
  { name: '浜松町', lat: 35.6556, lng: 139.7567 },
  { name: '日暮里', lat: 35.7278, lng: 139.7708 },
  { name: '王子', lat: 35.7512, lng: 139.7377 },
  { name: '板橋', lat: 35.7534, lng: 139.7092 },
  { name: '成増', lat: 35.7821, lng: 139.6453 },
  { name: '和光市', lat: 35.7891, lng: 139.6077 },
  { name: '川口', lat: 35.8072, lng: 139.7211 },
  { name: '南浦和', lat: 35.8239, lng: 139.6589 },
  { name: '武蔵浦和', lat: 35.8362, lng: 139.6502 },
  { name: 'さいたま新都心', lat: 35.8870, lng: 139.6313 },
  { name: '春日部', lat: 35.9758, lng: 139.7530 },
  { name: '越谷', lat: 35.8817, lng: 139.7919 },
  { name: '草加', lat: 35.8249, lng: 139.8077 },
  { name: '金町', lat: 35.7718, lng: 139.8627 },
  { name: '新小岩', lat: 35.7153, lng: 139.8601 },
  { name: '小岩', lat: 35.7315, lng: 139.8773 },
  { name: '市川', lat: 35.7217, lng: 139.9296 },
  { name: '本八幡', lat: 35.7017, lng: 139.9234 },
  { name: '西船橋', lat: 35.6923, lng: 139.9443 },
  { name: '津田沼', lat: 35.6804, lng: 140.0191 },
  { name: '高円寺', lat: 35.7049, lng: 139.6498 },
  { name: '阿佐ヶ谷', lat: 35.7063, lng: 139.6365 },
  { name: '荻窪', lat: 35.7038, lng: 139.6240 },
  { name: '三鷹', lat: 35.6830, lng: 139.5604 },
  { name: '国分寺', lat: 35.7008, lng: 139.4735 },
  { name: '府中', lat: 35.6680, lng: 139.4774 },
  { name: '調布', lat: 35.6655, lng: 139.5507 },
  { name: '下北沢', lat: 35.6613, lng: 139.6684 },
  { name: '三軒茶屋', lat: 35.6437, lng: 139.6699 },
  { name: '明大前', lat: 35.6754, lng: 139.6741 },
  { name: '登戸', lat: 35.6100, lng: 139.5735 },
  { name: '溝の口', lat: 35.5919, lng: 139.6086 },
  { name: 'たまプラーザ', lat: 35.5624, lng: 139.5381 },
  { name: '青葉台', lat: 35.5155, lng: 139.5198 },
  { name: '菊名', lat: 35.5078, lng: 139.6191 },
  { name: '綱島', lat: 35.5395, lng: 139.6426 },
  { name: '日吉', lat: 35.5627, lng: 139.6472 },
  { name: '関内', lat: 35.4450, lng: 139.6376 },
  { name: '桜木町', lat: 35.4536, lng: 139.6317 },
  { name: '本厚木', lat: 35.4419, lng: 139.3609 },
];

// 人気カテゴリ。各駅 × カテゴリ + カテゴリ未指定 = 駅数 × (N+1) 回ヒット。
// あまり広げすぎるとプリウォーミング自体の API 課金が嵩むので 4 件に厳選。
const CATEGORIES: (string | undefined)[] = [undefined, '居酒屋', 'カフェ', '焼肉', '和食'];

function selfCacheKey(lat: number, lng: number, category?: string): string {
  const rLat = Math.round(lat * 333);
  const rLng = Math.round(lng * 333);
  const safeCategory = (category ?? '').trim();
  return safeCategory ? `${rLat}_${rLng}_${safeCategory}` : `${rLat}_${rLng}`;
}

interface HotpepperShop {
  id: string;
  name: string;
  address: string;
  lat: number | null;
  lng: number | null;
  category: string;
  budget: string | null;
  priceAvg: number | null;
  hotpepperUrl: string;
  hasPrivateRoom: boolean;
  hasFreeDrink: boolean;
  photoRefs: string[];
  photoUrl: string | null;
  rating: number | null;
  reviewCount: number | null;
  source: 'hotpepper';
}

interface GooglePlaceShop {
  id: string;
  name: string;
  address: string;
  lat: number | null;
  lng: number | null;
  category: string;
  budget: string | null;
  priceAvg: number | null;
  hotpepperUrl: null;
  hasPrivateRoom: boolean;
  hasFreeDrink: boolean;
  photoRefs: string[];
  photoUrl: null;
  rating: number | null;
  reviewCount: number | null;
  source: 'google';
}

// searchMidpoint.ts と同じマージロジック（簡略版）。
function mergeShops(
  hp: HotpepperShop[],
  gp: GooglePlaceShop[],
): (HotpepperShop | GooglePlaceShop)[] {
  const seen = new Set<string>();
  const result: (HotpepperShop | GooglePlaceShop)[] = [];
  for (const s of hp) {
    const k = `${s.name}|${s.lat?.toFixed?.(3)}|${s.lng?.toFixed?.(3)}`;
    if (seen.has(k)) continue;
    seen.add(k);
    result.push(s);
  }
  for (const s of gp) {
    const k = `${s.name}|${s.lat?.toFixed?.(3)}|${s.lng?.toFixed?.(3)}`;
    if (seen.has(k)) continue;
    seen.add(k);
    result.push(s);
  }
  return result;
}

async function warmOne(lat: number, lng: number, category?: string) {
  const key = selfCacheKey(lat, lng, category);
  const ref = admin.firestore().collection(COLLECTION).doc(key);
  const existing = await ref.get();
  if (existing.exists) {
    return { key, status: 'skipped' as const };
  }

  const [hpShops, gpShops] = await Promise.all([
    hotpepper.searchNearby({ lat, lng, range: 2, count: 20 }).catch(() => []),
    googlePlaces
      .searchNearby({ lat, lng, radiusMeters: 500, category, maxCount: 20 })
      .catch(() => []),
  ]);

  const merged = mergeShops(
    hpShops as unknown as HotpepperShop[],
    gpShops as unknown as GooglePlaceShop[],
  );

  const responseBody = {
    centroid: { lat, lng },
    shops: merged,
    counts: {
      hotpepper: hpShops.length,
      googlePlaces: gpShops.length,
      merged: merged.length,
    },
    source: 'warmup',
  };

  await ref.set({
    cachedAt: admin.firestore.FieldValue.serverTimestamp(),
    response: responseBody,
  });
  return { key, status: 'cached' as const, count: merged.length };
}

async function main() {
  console.log(
    `Prewarm targets: ${MAJOR_STATIONS.length} 駅 × ${CATEGORIES.length} カテゴリ = ${MAJOR_STATIONS.length * CATEGORIES.length} ドキュメント`,
  );
  let skipped = 0;
  let cached = 0;
  let totalShops = 0;
  for (const st of MAJOR_STATIONS) {
    for (const cat of CATEGORIES) {
      try {
        const r = await warmOne(st.lat, st.lng, cat);
        if (r.status === 'skipped') {
          skipped++;
        } else {
          cached++;
          totalShops += r.count;
        }
        const label = cat ?? '（全件）';
        process.stdout.write(`  ${st.name} ${label} -> ${r.status}\n`);
      } catch (e) {
        process.stderr.write(`  ${st.name} ${cat ?? '-'}: error ${String(e)}\n`);
      }
      // 連続呼び出しの優しさ
      await new Promise((r) => setTimeout(r, 300));
    }
  }
  console.log(
    `\nDone. cached=${cached} skipped=${skipped} totalShops=${totalShops}`,
  );
}

main().then(() => process.exit(0)).catch((e) => {
  console.error(e);
  process.exit(1);
});
