// Firebase App Check (reCAPTCHA Enterprise v3) 初期化。
// クライアントから Cloud Functions を叩く前に必ずトークン発行する。
// dev 時は debug token を使う（Firebase Console > App Check > デバッグトークンで発行）。

'use client';

import {
  initializeAppCheck,
  ReCaptchaEnterpriseProvider,
  getToken,
  AppCheck,
} from 'firebase/app-check';
import { getFirebaseApp } from './firebase';

let appCheck: AppCheck | null = null;

export function initAppCheck(): AppCheck {
  if (typeof window === 'undefined') {
    throw new Error('App Check must run client-side');
  }
  if (appCheck) return appCheck;

  // dev 時のデバッグトークン設定
  // (process.env.NODE_ENV !== 'production') ? デバッグ token を使う
  const debugToken = process.env.NEXT_PUBLIC_APPCHECK_DEBUG_TOKEN;
  if (debugToken && process.env.NODE_ENV !== 'production') {
    // @ts-expect-error - Firebase の global debug フラグ
    self.FIREBASE_APPCHECK_DEBUG_TOKEN = debugToken;
  }

  const siteKey = process.env.NEXT_PUBLIC_RECAPTCHA_SITE_KEY ?? '';
  if (!siteKey) {
    throw new Error(
      'NEXT_PUBLIC_RECAPTCHA_SITE_KEY が未設定（.env.local を確認）',
    );
  }

  appCheck = initializeAppCheck(getFirebaseApp(), {
    provider: new ReCaptchaEnterpriseProvider(siteKey),
    isTokenAutoRefreshEnabled: true,
  });
  return appCheck;
}

/** Cloud Functions 呼出用のトークン取得 */
export async function getAppCheckToken(): Promise<string> {
  const ac = initAppCheck();
  const res = await getToken(ac, /* forceRefresh */ false);
  return res.token;
}
