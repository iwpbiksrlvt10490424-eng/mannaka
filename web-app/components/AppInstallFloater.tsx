'use client';

import { useEffect, useState } from 'react';

const STORAGE_KEY = 'aimachi-app-install-dismissed';
const APP_STORE_URL = 'https://apps.apple.com/jp/app/aimachi/id6761008332';

/**
 * 左下にずっと出るアプリインストール CTA。バツボタンで消せる。
 * dismissed 状態は localStorage に記録し、再訪時は出さない。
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
      // localStorage 不可（プライベートブラウジング等）でも黙って閉じる
    }
  };

  if (!visible) return null;

  return (
    <div className="fixed bottom-4 left-4 z-50 max-w-[280px]">
      <div className="bg-white shadow-xl rounded-2xl border border-gray-200 p-3 flex items-center gap-3">
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img
          src="/aimachi-icon.png"
          alt="Aimachi"
          className="w-12 h-12 rounded-xl flex-shrink-0"
        />
        <div className="flex-1 min-w-0">
          <p className="text-xs text-muted leading-tight">
            さらに便利な
          </p>
          <p className="text-sm font-bold text-ink leading-tight mt-0.5">
            iOS アプリ版
          </p>
          <a
            href={APP_STORE_URL}
            target="_blank"
            rel="noopener noreferrer"
            className="inline-block mt-1.5 px-3 py-1 bg-primary text-white text-xs font-bold rounded-full"
          >
            App Store で開く
          </a>
        </div>
        <button
          type="button"
          onClick={dismiss}
          aria-label="閉じる"
          className="self-start text-muted hover:text-ink text-base leading-none w-5 h-5 flex items-center justify-center flex-shrink-0"
        >
          ✕
        </button>
      </div>
    </div>
  );
}
