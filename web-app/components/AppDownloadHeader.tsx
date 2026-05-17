'use client';

import Link from 'next/link';
import AppStoreBadge from './AppStoreBadge';

const APP_STORE_URL =
  'https://apps.apple.com/jp/app/aimachi/id6761008332';

/**
 * 画面最上部のスティッキーヘッダ。
 * Aimachi ブランド + 中央のキャッチコピー + App Store DL バッジを並べる。
 * モバイルでは中央コピーは隠す（横幅都合）。
 */
export default function AppDownloadHeader() {
  return (
    <header className="sticky top-0 z-40 bg-white/95 backdrop-blur border-b border-gray-100">
      <div className="max-w-5xl mx-auto px-4 py-2.5 flex items-center justify-between gap-3">
        <Link href="/" className="flex items-center gap-2">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img
            src="/aimachi-icon.png"
            alt="Aimachi"
            className="w-9 h-9 rounded-lg"
          />
          <div className="flex flex-col leading-tight">
            <span className="font-extrabold text-ink text-base sm:text-lg">
              Aimachi
            </span>
            <span className="text-[10px] text-muted">
              中間地点 × 食事のお店検索
            </span>
          </div>
        </Link>

        {/* 中央のキャッチコピー — md 以上で表示、アプリ DL の意図を伝える */}
        <a
          href={APP_STORE_URL}
          target="_blank"
          rel="noopener noreferrer"
          className="hidden md:flex items-center gap-2 text-sm text-ink font-bold hover:text-primary transition-colors"
        >
          <span aria-hidden>📱</span>
          <span>
            毎日の集まりを、
            <span className="text-primary">アプリ版でもっとラクに</span>
          </span>
        </a>

        <AppStoreBadge href={APP_STORE_URL} size="sm" />
      </div>
    </header>
  );
}
