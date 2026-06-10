// Cloud Functions プロキシのクライアント。
//
// すべての外部 API 呼出はここを通る。App Check トークンを必ず付与し、
// API キーは絶対にクライアントに置かない。

'use client';

import { getAppCheckToken } from './appCheck';
import type {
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

// v1.0.9+6: buildPhotoUrl も廃止（Google Place Photos 月¥150K削減）。
// Web UI は写真自体を出さない方針（プレースホルダーも非表示）。
// 詳細は予算・予約導線・住所のみで成立させる。
// fetchPlaceReviews（口コミ）は前回廃止済み（Google マップ誘導で代替）。
