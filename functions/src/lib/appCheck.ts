// Firebase App Check 検証ミドルウェア。
//
// Web (reCAPTCHA Enterprise v3) / iOS (DeviceCheck/App Attest) / Android (Play Integrity)
// すべてに対応する。検証失敗は 401 で即返す。
//
// 公式: https://firebase.google.com/docs/app-check/cloud-functions

import * as admin from 'firebase-admin';
import { Request, Response, NextFunction } from 'express';

if (admin.apps.length === 0) {
  admin.initializeApp();
}

/**
 * `X-Firebase-AppCheck` ヘッダのトークンを検証する Express ミドルウェア。
 * dev 環境 (NODE_ENV !== 'production') では検証をスキップする選択肢を
 * 残してあるが、本番では必ず有効になる。
 */
export async function verifyAppCheck(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  // ヘッダ優先、`<img src>` から呼ぶ場合に限りクエリ `?token=...` も受ける
  const token =
    req.header('X-Firebase-AppCheck') ?? (req.query.token as string | undefined);
  if (!token) {
    res.status(401).json({ error: 'App Check token missing' });
    return;
  }
  try {
    await admin.appCheck().verifyToken(token);
    next();
  } catch (err) {
    res.status(401).json({ error: 'App Check token invalid' });
  }
}
