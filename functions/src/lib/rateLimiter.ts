// シンプルなレートリミッタ。Firestore のアトミックインクリメントで実装。
//
// バケット: per-minute window をキーにする。
// キー: `rate_limit/{scope}_{identifier}_{minuteEpoch}`
// 例: `ip_192-168-1-1_29347234`, `appcheck_abc123_29347234`
//
// 上限を超えると 429。windowMillis は通常 60秒。

import * as admin from 'firebase-admin';
import { Request, Response, NextFunction } from 'express';

if (admin.apps.length === 0) {
  admin.initializeApp();
}

const db = admin.firestore;

interface LimitConfig {
  maxPerMinute: number;
  scope: 'ip' | 'appcheck';
}

const IP_LIMIT: LimitConfig = { maxPerMinute: 60, scope: 'ip' };
const APPCHECK_LIMIT: LimitConfig = { maxPerMinute: 30, scope: 'appcheck' };

export async function checkRateLimit(
  identifier: string,
  cfg: LimitConfig,
): Promise<boolean> {
  const minuteEpoch = Math.floor(Date.now() / 60_000);
  const docId = `${cfg.scope}_${sanitize(identifier)}_${minuteEpoch}`;
  const ref = db().collection('rate_limits').doc(docId);

  // 60 秒後に TTL 削除されるよう expiresAt を付与（Firestore TTL 設定が前提）
  const expiresAt = new Date((minuteEpoch + 2) * 60_000);

  const snap = await ref.get();
  const current = (snap.data()?.count as number) ?? 0;
  if (current >= cfg.maxPerMinute) {
    return false;
  }
  await ref.set(
    {
      count: admin.firestore.FieldValue.increment(1),
      expiresAt,
    },
    { merge: true },
  );
  return true;
}

/**
 * IP + App Check ID 両方でレート制限する Express ミドルウェア。
 * App Check ID は verifyAppCheck で req.appCheckId にセットされる前提
 * （現状は app_id が無いので token の hash で代用）。
 */
export async function rateLimitMiddleware(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  const ip = (req.header('X-Forwarded-For') ?? req.ip ?? 'unknown').split(',')[0].trim();
  const appCheckToken = req.header('X-Firebase-AppCheck') ?? 'anonymous';
  const appCheckId = hashTokenShort(appCheckToken);

  const ipOk = await checkRateLimit(ip, IP_LIMIT);
  if (!ipOk) {
    res.status(429).json({ error: 'rate limit exceeded (per IP)' });
    return;
  }
  const acOk = await checkRateLimit(appCheckId, APPCHECK_LIMIT);
  if (!acOk) {
    res.status(429).json({ error: 'rate limit exceeded (per app)' });
    return;
  }
  next();
}

function sanitize(s: string): string {
  // Firestore ドキュメント ID に使えない文字（/, ., __）を排除
  return s.replace(/[\/.]/g, '-').replace(/__/g, '_').slice(0, 64);
}

function hashTokenShort(token: string): string {
  // 認証トークンを長期保存しないために、短いハッシュにする。
  // セキュリティ目的でなく、レートリミット粒度のための識別子。
  let hash = 0;
  for (let i = 0; i < token.length; i++) {
    hash = (hash * 31 + token.charCodeAt(i)) >>> 0;
  }
  return hash.toString(16);
}
