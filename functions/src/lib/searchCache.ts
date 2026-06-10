// 検索結果の Firestore キャッシュ。
//
// 目的: 同じエリア+条件の検索を再利用し、Google searchNearby ($0.032/call) を
//   ほぼ叩かない状態にする。
//
// v1.0.9+6 設計:
//   - 自前コレクション: `search_midpoint_cache_v1`
//   - 粒度: ~300m（緯度経度を `*333` で丸める）。100m から粗くして共有率を上げる
//   - TTL: 90 日（30 → 90 で命中率向上）
//   - 加えて、iOS の `restaurant_cache_v3`（粒度 100m, List<Restaurant> JSON）を
//     副次キャッシュとして読み、ヒットしたら MergedShop に変換して返す。
//     これで iOS と Web がキャッシュを共有する効果が出る（書き込みは別系統）。

import * as admin from 'firebase-admin';

const SELF_COLLECTION = 'search_midpoint_cache_v1';
// v3: iOS側がキャッシュキーに絞り込み条件を含める修正(2026-06-10)に伴い世代交代。
// Webは無条件検索のみなので、フラグなしのベースキー（従来形式）がそのまま一致する。
const IOS_COLLECTION = 'restaurant_cache_v3';
const TTL_MS = 90 * 24 * 60 * 60 * 1000; // 90 日

/**
 * 自前コレクション用のキー。~300m 粒度。
 * 100m よりキャッシュ共有率が上がる（同一駅徒歩圏は同じキーになりやすい）。
 */
function selfCacheKey(lat: number, lng: number, category?: string): string {
  const rLat = Math.round(lat * 333);
  const rLng = Math.round(lng * 333);
  const safeCategory = (category ?? '').trim();
  return safeCategory ? `${rLat}_${rLng}_${safeCategory}` : `${rLat}_${rLng}`;
}

/**
 * iOS 側コレクション用のキー（粒度 100m）。互換用にそのまま 100m で読む。
 * iOS が書いたキー形式 `_cacheKey(lat, lng, genre)` と一致させる必要あり。
 */
function iosCacheKey(lat: number, lng: number, category?: string): string {
  const rLat = Math.round(lat * 1000);
  const rLng = Math.round(lng * 1000);
  const safeCategory = (category ?? '').trim();
  return safeCategory ? `${rLat}_${rLng}_${safeCategory}` : `${rLat}_${rLng}`;
}

export async function getCached(
  lat: number,
  lng: number,
  category?: string,
): Promise<unknown | null> {
  // 1) 自前キャッシュ（Web の応答型でそのまま返せる）
  const self = await readSelf(lat, lng, category);
  if (self) return self;
  // 2) iOS のキャッシュを変換して使う（コスト共有）
  return await readIosAndConvert(lat, lng, category);
}

async function readSelf(
  lat: number,
  lng: number,
  category?: string,
): Promise<unknown | null> {
  try {
    const doc = await admin
      .firestore()
      .collection(SELF_COLLECTION)
      .doc(selfCacheKey(lat, lng, category))
      .get();
    if (!doc.exists) return null;
    const data = doc.data();
    if (!data) return null;
    const cachedAt = (data.cachedAt as admin.firestore.Timestamp | undefined)?.toDate?.();
    if (!cachedAt) return null;
    if (Date.now() - cachedAt.getTime() > TTL_MS) return null;
    return data.response ?? null;
  } catch {
    return null;
  }
}

/**
 * 予約 URL として再配信を許可するかを返す。
 *
 * 許可条件は Dart 版 `isReservationUrlAllowed`（lib/utils/reservation_url.dart）と
 * 同一の文言:
 *   1. scheme == 'https'
 *   2. host が `hotpepper.jp` 自体、または `.hotpepper.jp` で終わる
 *
 * ただしパーサが異なる（本実装は WHATWG `new URL`、Dart は `Uri.tryParse`）ため、
 * 一部のエッジ入力で判定が割れる。先頭空白・host 内のタブ/改行は `new URL` が
 * トリム/除去して ALLOW にするが、Dart は DENY になる（server がより寛容）。
 * いずれも解決後の host は正規の `hotpepper.jp` のままで、evil host へのスプライス
 * 偽装（`hotpepper.jp\t@evil.com` 等）は両者とも DENY されるため向きは安全側。
 * この差分は characterization テスト
 * （test/searchCacheReservationUrlParseEdgeCycle59.test.ts）で凍結している。
 *
 * `new URL` は userinfo（`hotpepper.jp@evil.com`）を hostname=`evil.com` に分離し、
 * パース不能文字列では throw するため、偽装をまとめて弾ける。
 */
function isReservationUrlAllowed(url: string): boolean {
  let parsed: URL;
  try {
    parsed = new URL(url);
  } catch {
    return false;
  }
  if (parsed.protocol !== 'https:') return false;
  const host = parsed.hostname.toLowerCase();
  return host === 'hotpepper.jp' || host.endsWith('.hotpepper.jp');
}

interface IosRestaurantJson {
  id?: string;
  name?: string;
  category?: string;
  priceLabel?: string;
  priceAvg?: number;
  address?: string;
  lat?: number;
  lng?: number;
  hotpepperUrl?: string | null;
  hasPrivateRoom?: boolean;
}

async function readIosAndConvert(
  lat: number,
  lng: number,
  category?: string,
): Promise<unknown | null> {
  try {
    const doc = await admin
      .firestore()
      .collection(IOS_COLLECTION)
      .doc(iosCacheKey(lat, lng, category))
      .get();
    if (!doc.exists) return null;
    const data = doc.data();
    if (!data) return null;
    const cachedAt = (data.cached_at as admin.firestore.Timestamp | undefined)?.toDate?.();
    if (!cachedAt) return null;
    if (Date.now() - cachedAt.getTime() > TTL_MS) return null;
    const restaurants = (data.restaurants as IosRestaurantJson[] | undefined) ?? [];
    if (restaurants.length === 0) return null;

    // iOS Restaurant → Web MergedShop へ簡易変換。
    // 写真関連フィールドは Web では使わないので除外。
    const shops = restaurants
      .filter((r) => typeof r.lat === 'number' && typeof r.lng === 'number')
      .map((r) => ({
        id: r.id ?? '',
        name: r.name ?? '',
        category: r.category ?? '',
        budget: r.priceLabel ?? '',
        priceAvg: r.priceAvg ?? 0,
        address: r.address ?? '',
        lat: r.lat as number,
        lng: r.lng as number,
        hotpepperUrl:
          r.hotpepperUrl && isReservationUrlAllowed(r.hotpepperUrl)
            ? r.hotpepperUrl
            : null,
        hasPrivateRoom: !!r.hasPrivateRoom,
        photoRefs: [],
        photoUrl: null,
        rating: null,
        reviewCount: null,
      }));

    return {
      centroid: { lat, lng },
      shops,
      counts: {
        hotpepper: shops.length,
        googlePlaces: 0,
        merged: shops.length,
      },
      source: 'ios_cache',
    };
  } catch {
    return null;
  }
}

export async function setCached(
  lat: number,
  lng: number,
  category: string | undefined,
  response: unknown,
): Promise<void> {
  try {
    await admin
      .firestore()
      .collection(SELF_COLLECTION)
      .doc(selfCacheKey(lat, lng, category))
      .set({
        cachedAt: admin.firestore.FieldValue.serverTimestamp(),
        response,
      });
  } catch {
    // 失敗無視（次回再書き込み）
  }
}
