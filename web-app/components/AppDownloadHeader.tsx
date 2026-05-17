'use client';

import Link from 'next/link';

/**
 * 画面最上部のスティッキーヘッダ。
 * Aimachi ブランドとアプリ DL 動線を常時表示する（業界での「Web で試す → DL」の標準パターン）。
 */
export default function AppDownloadHeader() {
  return (
    <header className="sticky top-0 z-40 bg-white/90 backdrop-blur border-b border-gray-100">
      <div className="max-w-5xl mx-auto px-4 py-2.5 flex items-center justify-between gap-3">
        <Link href="/" className="flex items-center gap-2">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img
            src="/aimachi-icon.png"
            alt="Aimachi"
            className="w-8 h-8 rounded-lg"
          />
          <span className="font-extrabold text-ink text-base sm:text-lg">
            Aimachi
          </span>
        </Link>
        <a
          href="https://apps.apple.com/jp/app/aimachi/id6761008332"
          target="_blank"
          rel="noopener noreferrer"
          className="inline-flex items-center gap-2 px-4 py-2 bg-ink text-white rounded-full text-xs sm:text-sm font-bold hover:bg-black transition-colors"
        >
          <svg
            width="14"
            height="14"
            viewBox="0 0 24 24"
            fill="currentColor"
            aria-hidden
          >
            <path d="M17.05 20.28c-.98.95-2.05.8-3.08.35-1.09-.46-2.09-.48-3.24 0-1.44.62-2.2.44-3.06-.35C2.79 15.25 3.51 7.59 9.05 7.31c1.35.07 2.29.74 3.08.8 1.18-.24 2.31-.93 3.57-.84 1.51.12 2.65.72 3.4 1.8-3.12 1.87-2.38 5.98.48 7.13-.57 1.5-1.31 2.99-2.54 4.09l.01-.01zM12.03 7.25c-.15-2.23 1.66-4.07 3.74-4.25.29 2.58-2.34 4.5-3.74 4.25z" />
          </svg>
          App Store
        </a>
      </div>
    </header>
  );
}
