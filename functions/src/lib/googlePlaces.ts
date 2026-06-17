// Google Places API (New) クライアント（サーバーサイド）。
//
// API キーは Cloud Functions の環境変数（`GOOGLE_PLACES_KEY`）から読む。
// クライアントには絶対に返さない。
// photo の URL も「reference 形式」（places/.../photos/...）のみ返し、
// クライアントが直接 maps.googleapis.com を叩く際に API キーを混入させない設計。
//
// 公式 docs: https://developers.google.com/maps/documentation/places/web-service/search-text

import fetch from 'node-fetch';

export interface GooglePlaceShop {
  id: string;
  name: string;
  address: string;
  lat: number;
  lng: number;
  rating: number | null;
  reviewCount: number | null;
  priceLevel: number | null;
  /** 写真は reference 文字列のみ返す（API キーを混ぜない） */
  photoRefs: string[];
}

export interface NearbyOptions {
  lat: number;
  lng: number;
  /** 検索半径（メートル）。デフォルト 500 */
  radiusMeters?: number;
  /** ジャンル（Places primary type）。例: 'japanese_restaurant', 'italian_restaurant' */
  category?: string;
  /** 取得件数（最大 20） */
  maxCount?: number;
}

export async function searchNearby(opts: NearbyOptions): Promise<GooglePlaceShop[]> {
  const key = process.env.GOOGLE_PLACES_KEY;
  if (!key) {
    throw new Error('GOOGLE_PLACES_KEY is not configured on Cloud Functions');
  }

  // コスト最適化(iOS整合): rating/userRatingCount/priceLevel は Enterprise SKU を
  // 発動させ無料枠が月1,000回に制限される。これらは Web 表示に未使用(★非表示・
  // budget は Google 由来店では空)のため除外し Pro SKU に下げる(無料枠5,000回・単価減)。
  const fieldMask =
    'places.id,places.displayName,places.location,places.types,' +
    'places.formattedAddress,places.photos';

  const body = {
    includedPrimaryTypes: categoryToTypes(opts.category),
    maxResultCount: Math.min(opts.maxCount ?? 20, 20),
    locationRestriction: {
      circle: {
        center: { latitude: opts.lat, longitude: opts.lng },
        radius: opts.radiusMeters ?? 500,
      },
    },
    languageCode: 'ja',
  };

  const res = await fetch('https://places.googleapis.com/v1/places:searchNearby', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'X-Goog-Api-Key': key,
      'X-Goog-FieldMask': fieldMask,
    },
    body: JSON.stringify(body),
    timeout: 8000,
  } as never);

  if (!res.ok) {
    throw new Error(`Google Places HTTP ${res.status}`);
  }
  const json = (await res.json()) as GooglePlacesRaw;
  return (json.places ?? []).map(toShop).filter((s): s is GooglePlaceShop => s !== null);
}

interface GooglePlacesRaw {
  places?: GooglePlaceRaw[];
}

interface GooglePlaceRaw {
  id?: string;
  displayName?: { text?: string };
  location?: { latitude?: number; longitude?: number };
  rating?: number;
  userRatingCount?: number;
  priceLevel?: string;
  formattedAddress?: string;
  photos?: { name?: string }[];
}

function toShop(raw: GooglePlaceRaw): GooglePlaceShop | null {
  if (!raw.id || !raw.displayName?.text) return null;
  return {
    id: raw.id,
    name: raw.displayName.text,
    address: raw.formattedAddress || '',
    lat: raw.location?.latitude ?? 0,
    lng: raw.location?.longitude ?? 0,
    rating: typeof raw.rating === 'number' ? raw.rating : null,
    reviewCount:
      typeof raw.userRatingCount === 'number' ? raw.userRatingCount : null,
    priceLevel: priceLevelToInt(raw.priceLevel),
    // コスト削減: photoRefs を 1 件に制限。クライアントが Place Photos
    // 経由で実画像を取得するたびに $0.007 課金されるので、
    // サーバー側で返す枚数自体を絞る。iOS 側と同じ方針。
    photoRefs: (raw.photos ?? [])
      .map((p) => p.name)
      .filter((n): n is string => typeof n === 'string')
      .slice(0, 1),
  };
}

function priceLevelToInt(level: string | undefined): number | null {
  switch (level) {
    case 'PRICE_LEVEL_FREE':
      return 0;
    case 'PRICE_LEVEL_INEXPENSIVE':
      return 1;
    case 'PRICE_LEVEL_MODERATE':
      return 2;
    case 'PRICE_LEVEL_EXPENSIVE':
      return 3;
    case 'PRICE_LEVEL_VERY_EXPENSIVE':
      return 4;
    default:
      return null;
  }
}

/**
 * カテゴリ日本語名 → Google Places primary types。
 * 単純対応表。未知の値は restaurant フォールバック。
 */
function categoryToTypes(category: string | undefined): string[] {
  if (!category) return ['restaurant'];
  switch (category) {
    case '居酒屋':
      return ['bar', 'restaurant'];
    case 'カフェ':
      return ['cafe'];
    case '焼肉':
      return ['barbecue_restaurant', 'korean_restaurant'];
    case 'イタリアン':
      return ['italian_restaurant'];
    case '和食':
      return ['japanese_restaurant'];
    case '韓国料理':
      return ['korean_restaurant'];
    case 'フレンチ':
      return ['french_restaurant'];
    case 'ラーメン':
      return ['ramen_restaurant'];
    case '中華':
      return ['chinese_restaurant'];
    default:
      return ['restaurant'];
  }
}
