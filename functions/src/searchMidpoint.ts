// /searchMidpoint エンドポイント。
//
// Aimachi の中核 API：
//   入力: 参加者の緯度経度のリスト + ジャンル / 予算 / こだわり
//   1. 中間地点（重心）を計算
//   2. その周辺で Hotpepper + Google Places を呼び、お店を取得
//   3. 結合・並び替えてクライアントに返す
//
// セキュリティ:
//   - App Check トークン検証
//   - IP / App Check ID 単位のレートリミット
//   - 入力検証（座標範囲・件数上限）
//   - API キーはサーバー側にのみ保持（クライアントには返さない）

import * as functions from 'firebase-functions/v1';
import express, { Request, Response } from 'express';
import cors from 'cors';

import { calculateCentroid, ParticipantCoord } from './lib/midpoint';
import * as hotpepper from './lib/hotpepper';
import * as googlePlaces from './lib/googlePlaces';
import * as searchCache from './lib/searchCache';
import { verifyAppCheck } from './lib/appCheck';
import { rateLimitMiddleware } from './lib/rateLimiter';

interface SearchRequest {
  participants: ParticipantCoord[];
  category?: string;
  budget?: number;
  hasPrivateRoom?: boolean;
  hasFreeDrink?: boolean;
}

const ALLOWED_ORIGINS = [
  'https://aimachi.jp',
  'https://app.aimachi.jp',
  'https://aimachi.app',
  'https://www.aimachi.app',
  'http://localhost:3000', // dev
];

// 許可する追加ドメインのサフィックス（preview 用 Vercel デプロイにも対応）
const ALLOWED_SUFFIXES = ['.aimachi.jp', '.aimachi.app', '.vercel.app'];

const corsHandler = cors({
  origin: (origin: string | undefined, cb: (err: Error | null, allow?: boolean) => void) => {
    if (!origin) return cb(null, true); // mobile native (no Origin header)
    if (ALLOWED_ORIGINS.includes(origin)) return cb(null, true);
    if (ALLOWED_SUFFIXES.some((s) => origin.endsWith(s))) return cb(null, true);
    return cb(new Error('CORS: origin not allowed'));
  },
  credentials: false,
});

const app = express();
app.use(corsHandler);
app.use(express.json({ limit: '32kb' }));
app.use(rateLimitMiddleware);
app.use(verifyAppCheck);

app.post('/', async (req: Request, res: Response) => {
  try {
    const body = req.body as SearchRequest;
    const validation = validate(body);
    if (!validation.ok) {
      res.status(400).json({ error: validation.error });
      return;
    }

    const centroid = calculateCentroid(body.participants);
    if (!centroid) {
      res.status(400).json({ error: '参加者の座標が不正です' });
      return;
    }

    // Firestore キャッシュチェック（30 日 TTL、~100m 粒度）。
    // 同じ centroid + category の検索は再 API 課金せずに返す。
    // この経路を通る限り Google searchNearby ($0.032/call) は呼ばれない。
    const cached = await searchCache.getCached(
      centroid.lat,
      centroid.lng,
      body.category,
    );
    if (cached) {
      res.set('X-Cache', 'HIT');
      res.json(cached);
      return;
    }

    // コスト最適化(iOS整合): Hotpepper(無料)を先に取得し、薄い時だけ Google(有料)を追加。
    // Hotpepper が十分(>=10件)なら Google searchNearby ($0.032/call) は呼ばない。
    const hpShops = await hotpepper
      .searchNearby({
        lat: centroid.lat,
        lng: centroid.lng,
        range: 2,
        count: 20,
        privateRoom: body.hasPrivateRoom,
        freeDrink: body.hasFreeDrink,
      })
      .catch(() => [] as hotpepper.HotpepperShop[]);

    const MIN_SHOPS_BEFORE_GOOGLE = 10;
    let gpShops: googlePlaces.GooglePlaceShop[] = [];
    if (hpShops.length < MIN_SHOPS_BEFORE_GOOGLE) {
      gpShops = await googlePlaces
        .searchNearby({
          lat: centroid.lat,
          lng: centroid.lng,
          radiusMeters: 500,
          category: body.category,
          maxCount: 20,
        })
        .catch(() => [] as googlePlaces.GooglePlaceShop[]);
    }

    // 結合: Hotpepper を優先しつつ、Google 側で評価情報を補強する
    const merged = mergeShops(hpShops, gpShops);

    const responseBody = {
      centroid,
      shops: merged,
      counts: {
        hotpepper: hpShops.length,
        googlePlaces: gpShops.length,
        merged: merged.length,
      },
    };

    // 書き込みは fire-and-forget。失敗してもレスポンス成功は維持。
    searchCache
      .setCached(centroid.lat, centroid.lng, body.category, responseBody)
      .catch(() => {});

    res.set('X-Cache', 'MISS');
    res.json(responseBody);
  } catch (err) {
    functions.logger.error('searchMidpoint error', err);
    res.status(500).json({ error: 'internal' });
  }
});

function validate(body: SearchRequest): { ok: true } | { ok: false; error: string } {
  if (!Array.isArray(body?.participants) || body.participants.length === 0) {
    return { ok: false, error: 'participants is required' };
  }
  if (body.participants.length > 10) {
    return { ok: false, error: 'participants max 10' };
  }
  for (const p of body.participants) {
    if (typeof p?.lat !== 'number' || typeof p?.lng !== 'number') {
      return { ok: false, error: 'participant must have lat/lng numbers' };
    }
    // 日本領域の範囲（おおよそ）
    if (p.lat < 24 || p.lat > 46 || p.lng < 122 || p.lng > 146) {
      return { ok: false, error: 'coord out of Japan range' };
    }
  }
  if (body.category && typeof body.category !== 'string') {
    return { ok: false, error: 'category must be string' };
  }
  if (body.category && body.category.length > 16) {
    return { ok: false, error: 'category too long' };
  }
  return { ok: true };
}

interface MergedShop {
  id: string;
  source: 'hotpepper' | 'google_places';
  name: string;
  address: string;
  lat: number;
  lng: number;
  rating: number | null;
  reviewCount: number | null;
  photoUrl: string | null;
  photoRefs: string[];
  hotpepperUrl: string | null;
  hasPrivateRoom: boolean;
  budget: string;
}

function mergeShops(
  hp: hotpepper.HotpepperShop[],
  gp: googlePlaces.GooglePlaceShop[],
): MergedShop[] {
  const merged: MergedShop[] = [];

  for (const h of hp) {
    merged.push({
      id: `hp_${h.id}`,
      source: 'hotpepper',
      name: h.name,
      address: h.address,
      lat: h.lat,
      lng: h.lng,
      rating: null, // Hotpepper には rating が無いので Google で別途補強する余地
      reviewCount: null,
      photoUrl: h.photoUrl,
      photoRefs: [],
      hotpepperUrl: h.hotpepperUrl,
      hasPrivateRoom: h.hasPrivateRoom,
      budget: h.budget,
    });
  }

  // Google 側で同一っぽい店（名前 + 200m 以内）は Hotpepper に rating を merge
  for (const g of gp) {
    const match = merged.find(
      (m) =>
        nameSimilar(m.name, g.name) &&
        distMeters(m.lat, m.lng, g.lat, g.lng) < 200,
    );
    if (match) {
      match.rating = g.rating;
      match.reviewCount = g.reviewCount;
      // Google 写真も持ち込む（reference のみ）
      match.photoRefs = g.photoRefs;
    } else {
      merged.push({
        id: `gp_${g.id}`,
        source: 'google_places',
        name: g.name,
        address: g.address,
        lat: g.lat,
        lng: g.lng,
        rating: g.rating,
        reviewCount: g.reviewCount,
        photoUrl: null,
        photoRefs: g.photoRefs,
        hotpepperUrl: null,
        hasPrivateRoom: false,
        budget: '',
      });
    }
  }

  // 評価が高い順に並び替え（null は最後）
  merged.sort((a, b) => {
    const ra = a.rating ?? -1;
    const rb = b.rating ?? -1;
    return rb - ra;
  });

  return merged;
}

function nameSimilar(a: string, b: string): boolean {
  const na = a.trim().toLowerCase();
  const nb = b.trim().toLowerCase();
  if (na === nb) return true;
  // ブランド頭 4 文字一致で同店扱い
  return na.slice(0, 4) === nb.slice(0, 4) && na.length >= 4;
}

function distMeters(lat1: number, lng1: number, lat2: number, lng2: number): number {
  const R = 6371000;
  const dLat = ((lat2 - lat1) * Math.PI) / 180;
  const dLng = ((lng2 - lng1) * Math.PI) / 180;
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos((lat1 * Math.PI) / 180) *
      Math.cos((lat2 * Math.PI) / 180) *
      Math.sin(dLng / 2) ** 2;
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return R * c;
}

export const searchMidpoint = functions
  .region('asia-northeast1')
  .runWith({ memory: '512MB', timeoutSeconds: 30 })
  .https.onRequest(app);
