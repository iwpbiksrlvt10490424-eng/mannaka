'use client';

import { useEffect, useRef } from 'react';

/**
 * Google AdSense の広告枠コンポーネント。
 *
 * NEXT_PUBLIC_ADSENSE_CLIENT が未設定なら何も描画しない（applied 前の安全側）。
 * 設定後は AdSense の <ins> 要素を出して adsbygoogle.push() で広告を要求する。
 */
export default function AdSlot({
  slot,
  layout,
  format = 'auto',
  responsive = true,
  className,
  minHeight = 100,
}: {
  /** AdSense の ad slot id（ca-pub-... の下のスロット） */
  slot: string;
  layout?: string;
  format?: 'auto' | 'fluid' | 'rectangle';
  responsive?: boolean;
  className?: string;
  minHeight?: number;
}) {
  const client = process.env.NEXT_PUBLIC_ADSENSE_CLIENT;
  const ref = useRef<HTMLModElement>(null);

  useEffect(() => {
    if (!client) return;
    try {
      // eslint-disable-next-line @typescript-eslint/no-explicit-any
      const w = window as unknown as { adsbygoogle?: object[] };
      (w.adsbygoogle = w.adsbygoogle || []).push({});
    } catch {
      // adsbygoogle が未ロード or 連続 push エラー時は無視
    }
  }, [client, slot]);

  if (!client) {
    // AdSense 未設定時はプレースホルダ（本番環境変数が入れば自動で広告に置き換わる）
    return (
      <div
        className={`${className ?? ''} bg-gray-50 border border-dashed border-gray-200 rounded-lg flex items-center justify-center`}
        style={{ minHeight }}
      >
        <p className="text-xs text-muted">広告枠（AdSense 未連携）</p>
      </div>
    );
  }

  return (
    <ins
      ref={ref}
      className={`adsbygoogle ${className ?? ''}`}
      style={{ display: 'block', minHeight }}
      data-ad-client={client}
      data-ad-slot={slot}
      data-ad-layout={layout}
      data-ad-format={format}
      data-full-width-responsive={responsive ? 'true' : 'false'}
    />
  );
}
