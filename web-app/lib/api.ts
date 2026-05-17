// Cloud Functions プロキシのクライアント。
//
// すべての外部 API 呼出はここを通る。App Check トークンを必ず付与し、
// API キーは絶対にクライアントに置かない。

'use client';

import { getAppCheckToken } from './appCheck';
import type {
  PlaceReviewsResponse,
  SearchRequest,
  SearchResponse,
} from './types';

const BASE_URL =
  process.env.NEXT_PUBLIC_FUNCTIONS_BASE_URL ??
  'https://asia-northeast1-mannnaka.cloudfunctions.net';

/**
 * 中間地点 + 食事のお店検索を呼ぶ。
 * 失敗時は throw（呼出側で catch して UI に出す）。
 */
export async function searchMidpoint(req: SearchRequest): Promise<SearchResponse> {
  const token = await getAppCheckToken();
  const res = await fetch(`${BASE_URL}/searchMidpoint`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'X-Firebase-AppCheck': token,
    },
    body: JSON.stringify(req),
  });
  if (!res.ok) {
    const text = await res.text().catch(() => '');
    throw new Error(`searchMidpoint failed (${res.status}): ${text}`);
  }
  return (await res.json()) as SearchResponse;
}

/** Google Places の写真を `<img src>` から直接読めるよう App Check token を付けた URL を返す */
export async function buildPhotoUrl(ref: string, maxWidth = 800): Promise<string> {
  const token = await getAppCheckToken();
  return `${BASE_URL}/photo?ref=${encodeURIComponent(ref)}&maxWidth=${maxWidth}&token=${encodeURIComponent(token)}`;
}

/** 店舗の Google 口コミを取得（店名 + 座標で fuzzy 検索） */
export async function fetchPlaceReviews(
  name: string,
  lat: number,
  lng: number,
): Promise<PlaceReviewsResponse> {
  const token = await getAppCheckToken();
  const res = await fetch(`${BASE_URL}/placeReviews`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'X-Firebase-AppCheck': token,
    },
    body: JSON.stringify({ name, lat, lng }),
  });
  if (!res.ok) {
    const text = await res.text().catch(() => '');
    throw new Error(`placeReviews failed (${res.status}): ${text}`);
  }
  return (await res.json()) as PlaceReviewsResponse;
}
