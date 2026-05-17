// Hotpepper グルメ API クライアント（サーバーサイド）。
//
// API キーは Cloud Functions の環境変数（`HOTPEPPER_KEY`）からのみ読む。
// クライアントには絶対に返さない。
//
// 公式 docs: https://webservice.recruit.co.jp/doc/hotpepper/reference.html

import fetch from 'node-fetch';

export interface HotpepperShop {
  id: string;
  name: string;
  address: string;
  lat: number;
  lng: number;
  genre: string;
  budget: string;
  budgetCode: string;
  access: string;
  open: string;
  close: string;
  photoUrl: string | null;
  thumbUrl: string | null;
  hotpepperUrl: string;
  hasPrivateRoom: boolean;
  hasFreeDrink: boolean;
  hasFreeFood: boolean;
  hasCourse: boolean;
  nonSmoking: boolean;
}

export interface SearchOptions {
  /** 緯度（必須） */
  lat: number;
  /** 経度（必須） */
  lng: number;
  /** Hotpepper の range 値: 1=300m, 2=500m, 3=1000m, 4=2000m, 5=3000m */
  range?: 1 | 2 | 3 | 4 | 5;
  /** 取得件数（最大 100） */
  count?: number;
  /** ジャンルコード（任意、Hotpepper 仕様）。複数 OK */
  genres?: string[];
  /** 個室あり */
  privateRoom?: boolean;
  /** 飲み放題あり */
  freeDrink?: boolean;
  /** 食べ放題あり */
  freeFood?: boolean;
  /** 予算上限（円） */
  budget?: number;
}

/**
 * 中間地点座標を中心に Hotpepper グルメ API を叩いて店舗を取得する。
 * API キーが環境変数に無ければエラーを投げる（呼出側で 500 にする）。
 */
export async function searchNearby(opts: SearchOptions): Promise<HotpepperShop[]> {
  const key = process.env.HOTPEPPER_KEY;
  if (!key) {
    throw new Error('HOTPEPPER_KEY is not configured on Cloud Functions');
  }

  const params = new URLSearchParams({
    key,
    lat: opts.lat.toString(),
    lng: opts.lng.toString(),
    range: (opts.range ?? 2).toString(),
    count: (opts.count ?? 20).toString(),
    format: 'json',
  });

  if (opts.privateRoom) params.append('private_room', '1');
  if (opts.freeDrink) params.append('free_drink', '1');
  if (opts.freeFood) params.append('free_food', '1');
  if (opts.genres) opts.genres.forEach((g) => params.append('genre', g));
  // budget は Hotpepper の budget コードに変換が必要だが、簡略化のため省略
  // 必要なら lib/budget.ts に切り出す

  const url = `https://webservice.recruit.co.jp/hotpepper/gourmet/v1/?${params.toString()}`;

  const res = await fetch(url, { timeout: 8000 } as never);
  if (!res.ok) {
    throw new Error(`Hotpepper API HTTP ${res.status}`);
  }
  const json = (await res.json()) as HotpepperRaw;
  const shops = json?.results?.shop ?? [];

  return shops.map(toShop);
}

interface HotpepperRaw {
  results?: { shop?: HotpepperRawShop[] };
}

interface HotpepperRawShop {
  id: string;
  name: string;
  address: string;
  lat: string;
  lng: string;
  genre?: { name?: string };
  budget?: { name?: string; code?: string };
  access: string;
  open: string;
  close: string;
  photo?: { mobile?: { l?: string }; pc?: { l?: string } };
  urls?: { pc?: string };
  private_room?: string;
  free_drink?: string;
  free_food?: string;
  course?: string;
  non_smoking?: string;
}

function toShop(raw: HotpepperRawShop): HotpepperShop {
  const photoL = raw.photo?.mobile?.l || raw.photo?.pc?.l || null;
  return {
    id: raw.id,
    name: raw.name,
    address: raw.address,
    lat: parseFloat(raw.lat),
    lng: parseFloat(raw.lng),
    genre: raw.genre?.name || '',
    budget: raw.budget?.name || '',
    budgetCode: raw.budget?.code || '',
    access: raw.access || '',
    open: raw.open || '',
    close: raw.close || '',
    photoUrl: photoL,
    thumbUrl: photoL,
    hotpepperUrl: raw.urls?.pc || '',
    hasPrivateRoom: raw.private_room === 'あり',
    hasFreeDrink: raw.free_drink === 'あり',
    hasFreeFood: raw.free_food === 'あり',
    hasCourse: raw.course === 'あり',
    nonSmoking: raw.non_smoking === '全面禁煙',
  };
}
