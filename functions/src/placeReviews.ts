// /placeReviews エンドポイント — Google Places の口コミを取得して返す。
//
// 入力: { name: string, lat: number, lng: number }
// 出力: { reviews: Array<{ rating, text, author, publishTime }> }
//
// 設計:
//   - 店名 + 座標で Places searchText を呼び、最も近い 1 件の口コミを抽出
//   - API キーはサーバー側にのみ持たせる
//   - App Check + レートリミット必須

import * as functions from 'firebase-functions/v1';
import express, { Request, Response } from 'express';
import cors from 'cors';
import fetch from 'node-fetch';

import { verifyAppCheck } from './lib/appCheck';
import { rateLimitMiddleware } from './lib/rateLimiter';

const ALLOWED_ORIGINS = [
  'https://aimachi.jp',
  'https://app.aimachi.jp',
  'https://aimachi.app',
  'https://www.aimachi.app',
  'http://localhost:3000',
];
const ALLOWED_SUFFIXES = ['.aimachi.jp', '.aimachi.app', '.vercel.app'];

const corsHandler = cors({
  origin: (origin: string | undefined, cb: (err: Error | null, allow?: boolean) => void) => {
    if (!origin) return cb(null, true);
    if (ALLOWED_ORIGINS.includes(origin)) return cb(null, true);
    if (ALLOWED_SUFFIXES.some((s) => origin.endsWith(s))) return cb(null, true);
    return cb(new Error('CORS: origin not allowed'));
  },
});

const app = express();
app.use(corsHandler);
app.use(express.json({ limit: '4kb' }));
app.use(rateLimitMiddleware);
app.use(verifyAppCheck);

interface ReviewsRequest {
  name?: string;
  lat?: number;
  lng?: number;
}

interface PlaceReview {
  rating: number;
  text: string;
  author: string;
  authorPhotoUrl: string | null;
  publishTime: string;
}

interface ReviewsResponseBody {
  placeId: string | null;
  reviews: PlaceReview[];
}

app.post('/', async (req: Request, res: Response) => {
  const body = req.body as ReviewsRequest;
  if (!body.name || typeof body.lat !== 'number' || typeof body.lng !== 'number') {
    res.status(400).json({ error: 'name, lat, lng required' });
    return;
  }
  if (body.name.length > 80) {
    res.status(400).json({ error: 'name too long' });
    return;
  }
  if (body.lat < 24 || body.lat > 46 || body.lng < 122 || body.lng > 146) {
    res.status(400).json({ error: 'coord out of Japan range' });
    return;
  }

  const key = process.env.GOOGLE_PLACES_KEY;
  if (!key) {
    res.status(500).json({ error: 'not configured' });
    return;
  }

  const fieldMask =
    'places.id,places.displayName,places.location,' +
    'places.reviews.rating,places.reviews.text,' +
    'places.reviews.authorAttribution.displayName,' +
    'places.reviews.authorAttribution.photoUri,' +
    'places.reviews.relativePublishTimeDescription';

  try {
    const upstream = await fetch(
      'https://places.googleapis.com/v1/places:searchText',
      {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'X-Goog-Api-Key': key,
          'X-Goog-FieldMask': fieldMask,
        },
        body: JSON.stringify({
          textQuery: body.name.slice(0, 60),
          maxResultCount: 1,
          languageCode: 'ja',
          locationBias: {
            circle: {
              center: { latitude: body.lat, longitude: body.lng },
              radius: 200,
            },
          },
        }),
        timeout: 8000,
      } as never,
    );
    if (!upstream.ok) {
      res.status(upstream.status).json({ error: 'upstream' });
      return;
    }
    const json = (await upstream.json()) as PlacesTextRaw;
    const place = json.places?.[0];
    const rawReviews = place?.reviews ?? [];
    const reviews: PlaceReview[] = rawReviews
      .map((r) => ({
        rating: typeof r.rating === 'number' ? r.rating : 0,
        text: r.text?.text ?? '',
        author: r.authorAttribution?.displayName ?? '',
        authorPhotoUrl: r.authorAttribution?.photoUri ?? null,
        publishTime: r.relativePublishTimeDescription ?? '',
      }))
      .filter((r) => r.text.length > 0)
      .slice(0, 5);

    const responseBody: ReviewsResponseBody = {
      placeId: place?.id ?? null,
      reviews,
    };
    res.set('Cache-Control', 'public, max-age=3600');
    res.json(responseBody);
  } catch (err) {
    functions.logger.error('placeReviews error', err);
    res.status(500).json({ error: 'internal' });
  }
});

interface PlacesTextRaw {
  places?: {
    id?: string;
    reviews?: {
      rating?: number;
      text?: { text?: string };
      authorAttribution?: { displayName?: string; photoUri?: string };
      relativePublishTimeDescription?: string;
    }[];
  }[];
}

export const placeReviews = functions
  .region('asia-northeast1')
  .runWith({ memory: '256MB', timeoutSeconds: 15 })
  .https.onRequest(app);
