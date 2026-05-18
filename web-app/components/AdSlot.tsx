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

  // 実 slot ID は数値文字列。env 未設定時の placeholder 文字列なら何も描画しない
  const slotIsReal = /^\d+$/.test(slot);

  useEffect(() => {
    if (!client || !slotIsReal) return;
    try {
      // eslint-disable-next-line @typescript-eslint/no-explicit-any
      const w = window as unknown as { adsbygoogle?: object[] };
      (w.adsbygoogle = w.adsbygoogle || []).push({});
    } catch {
      // adsbygoogle が未ロード or 連続 push エラー時は無視
    }
  }, [client, slot, slotIsReal]);

  // AdSense 未設定 or slot ID 未設定 → 隙間を作らないため null
  if (!client || !slotIsReal) {
    return null;
  }
  // minHeight は未使用パスでも参照しておく（lint 警告防止）
  void minHeight;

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
