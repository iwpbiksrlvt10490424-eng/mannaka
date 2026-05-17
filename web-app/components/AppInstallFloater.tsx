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
    <div className="fixed bottom-5 left-5 z-50 max-w-[340px]">
      <div className="bg-white shadow-2xl rounded-2xl border border-gray-200 p-4 flex items-center gap-4">
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img
          src="/aimachi-icon.png"
          alt="Aimachi"
          className="w-16 h-16 rounded-2xl flex-shrink-0 shadow-sm"
        />
        <div className="flex-1 min-w-0">
          <p className="text-xs text-muted leading-tight">
            さらに便利な
          </p>
          <p className="text-base font-extrabold text-ink leading-tight mt-0.5">
            iOS アプリ版
          </p>
          <a
            href={APP_STORE_URL}
            target="_blank"
            rel="noopener noreferrer"
            className="inline-block mt-2 px-4 py-1.5 bg-primary text-white text-sm font-bold rounded-full hover:opacity-90"
          >
            App Store で開く
          </a>
        </div>
        <button
          type="button"
          onClick={dismiss}
          aria-label="閉じる"
          className="self-start text-muted hover:text-ink text-lg leading-none w-6 h-6 flex items-center justify-center flex-shrink-0"
        >
          ✕
        </button>
      </div>
    </div>
  );
}
