'use client';

import { useEffect, useState } from 'react';
import AppStoreBadge from './AppStoreBadge';

const STORAGE_KEY = 'aimachi-app-install-dismissed';
const APP_STORE_URL =
  'https://apps.apple.com/jp/app/aimachi/id6761008332';

/**
 * 左下に常時表示するアプリ DL CTA。「✕」で閉じられ localStorage で永続化。
 * 「いつでも使えるアプリ版」というメッセージで日常使いを訴求。
 */
export default function AppInstallFloater() {
  const [visible, setVisible] = useState(false);

  useEffect(() => {
    if (typeof window === 'undefined') return;
    const dismissed = window.localStorage.getItem(STORAGE_KEY);
    if (!dismissed) setVisible(true);
  }, []);

  const dismiss = () => {
    setVisible(false);
    try {
      window.localStorage.setItem(STORAGE_KEY, '1');
    } catch {
      /* localStorage 不可（プライベートブラウジング）でも黙って閉じる */
    }
  };

  if (!visible) return null;

  return (
    <div className="fixed bottom-5 left-5 z-50 max-w-[360px]">
      <div className="bg-white shadow-2xl rounded-2xl border border-gray-200 p-4 flex items-center gap-3 relative">
        <button
          type="button"
          onClick={dismiss}
          aria-label="閉じる"
          className="absolute top-2 right-2 text-muted hover:text-ink text-base leading-none w-6 h-6 flex items-center justify-center rounded-full hover:bg-gray-100"
        >
          ✕
        </button>
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img
          src="/aimachi-icon.png"
          alt="Aimachi"
          className="w-16 h-16 rounded-2xl flex-shrink-0 shadow-sm"
        />
        <div className="flex-1 min-w-0 pr-4">
          <p className="text-sm font-extrabold text-ink leading-tight">
            日常で使うなら
            <br />
            アプリ版が便利
          </p>
          <p className="text-[11px] text-muted mt-1 leading-tight">
            履歴・グループ保存・LINE 共有
          </p>
          <div className="mt-2">
            <AppStoreBadge href={APP_STORE_URL} size="sm" />
          </div>
        </div>
      </div>
    </div>
  );
}
