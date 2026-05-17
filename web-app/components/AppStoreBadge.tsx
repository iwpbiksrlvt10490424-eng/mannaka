'use client';

/**
 * Apple 公式ガイドライン準拠の「Download on the App Store」バッジ風コンポーネント。
 * Notion / Figma / Linear など主要 SaaS で採用されている標準パターン。
 * size: sm（ヘッダ用）/ md（CTA 用）の 2 サイズ。
 */

interface Props {
  href: string;
  size?: 'sm' | 'md' | 'lg';
  variant?: 'dark' | 'light';
  className?: string;
}

export default function AppStoreBadge({
  href,
  size = 'md',
  variant = 'dark',
  className = '',
}: Props) {
  const dimensions = {
    sm: { height: 36, iconSize: 18, topText: 9, bottomText: 13 },
    md: { height: 48, iconSize: 26, topText: 10, bottomText: 17 },
    lg: { height: 56, iconSize: 30, topText: 11, bottomText: 20 },
  }[size];

  const bg = variant === 'dark' ? 'bg-black hover:bg-gray-800' : 'bg-white hover:bg-gray-100 border border-gray-200';
  const fg = variant === 'dark' ? 'text-white' : 'text-ink';

  return (
    <a
      href={href}
      target="_blank"
      rel="noopener noreferrer"
      className={`inline-flex items-center gap-2.5 px-4 rounded-xl transition-colors ${bg} ${fg} ${className}`}
      style={{ height: dimensions.height }}
      aria-label="App Store で Aimachi をダウンロード"
    >
      <svg
        width={dimensions.iconSize}
        height={dimensions.iconSize}
        viewBox="0 0 24 24"
        fill="currentColor"
        aria-hidden
      >
        <path d="M17.05 20.28c-.98.95-2.05.8-3.08.35-1.09-.46-2.09-.48-3.24 0-1.44.62-2.2.44-3.06-.35C2.79 15.25 3.51 7.59 9.05 7.31c1.35.07 2.29.74 3.08.8 1.18-.24 2.31-.93 3.57-.84 1.51.12 2.65.72 3.4 1.8-3.12 1.87-2.38 5.98.48 7.13-.57 1.5-1.31 2.99-2.54 4.09l.01-.01zM12.03 7.25c-.15-2.23 1.66-4.07 3.74-4.25.29 2.58-2.34 4.5-3.74 4.25z" />
      </svg>
      <span className="flex flex-col items-start leading-none">
        <span style={{ fontSize: dimensions.topText }} className="opacity-80">
          Download on the
        </span>
        <span
          style={{ fontSize: dimensions.bottomText }}
          className="font-bold mt-0.5"
        >
          App Store
        </span>
      </span>
    </a>
  );
}
