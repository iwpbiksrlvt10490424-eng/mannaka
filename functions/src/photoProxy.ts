// /photo エンドポイント — Google Places の写真を取得してクライアントに返す。
//
// クライアントに Google Places の photo URL を直接渡すと、URL に API キーを
// 含める必要があり漏洩する。サーバー側で取得して画像 binary を中継する。
//
// 入力: ?ref=places/XYZ/photos/ABC&maxWidth=800
// 出力: 画像 binary（Content-Type: image/jpeg）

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
app.use(rateLimitMiddleware);
app.use(verifyAppCheck);

app.get('/', async (req: Request, res: Response) => {
  const ref = req.query.ref as string | undefined;
  const maxWidthRaw = req.query.maxWidth as string | undefined;

  // 入力検証: ref は `places/{id}/photos/{id}` 形式のみ許可
  if (!ref || !/^places\/[A-Za-z0-9_-]+\/photos\/[A-Za-z0-9_-]+$/.test(ref)) {
    res.status(400).send('invalid ref');
    return;
  }
  const maxWidth = Math.min(parseInt(maxWidthRaw ?? '800', 10) || 800, 1600);

  const key = process.env.GOOGLE_PLACES_KEY;
  if (!key) {
    res.status(500).send('not configured');
    return;
  }

  try {
    const upstream = await fetch(
      `https://places.googleapis.com/v1/${ref}/media?maxWidthPx=${maxWidth}&key=${key}`,
      { redirect: 'follow', timeout: 8000 } as never,
    );
    if (!upstream.ok) {
      res.status(upstream.status).send('upstream');
      return;
    }
    const buf = await upstream.buffer();
    res.set('Content-Type', upstream.headers.get('content-type') || 'image/jpeg');
    res.set('Cache-Control', 'public, max-age=86400'); // 1 日キャッシュ
    res.send(buf);
  } catch (err) {
    functions.logger.error('photoProxy error', err);
    res.status(500).send('error');
  }
});

export const photo = functions
  .region('asia-northeast1')
  .runWith({ memory: '256MB', timeoutSeconds: 15 })
  .https.onRequest(app);
