'use client';

import { useEffect, useRef, useState } from 'react';

/**
 * Google AdSense の広告枠コンポーネント。
 *
 * NEXT_PUBLIC_ADSENSE_CLIENT が未設定なら何も描画しない（applied 前の安全側）。
 * 設定後は AdSense の <ins> 要素を出して adsbygoogle.push() で広告を要求する。
 *
 * 空白対策(2026-06): AdSense が広告を返さない（data-ad-status="unfilled"）枠は
 * minHeight 分の空白を残すため、未充填を検知したら枠ごと畳む（店の間に空白を作らない）。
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
  const [status, setStatus] = useState<'loading' | 'filled' | 'unfilled'>(
    'loading',
  );

  // 実 slot ID は数値文字列。env 未設定時の placeholder 文字列なら何も描画しない
  const slotIsReal = /^\d+$/.test(slot);

  useEffect(() => {
    if (!client || !slotIsReal) return;
    const ins = ref.current;
    try {
      // eslint-disable-next-line @typescript-eslint/no-explicit-any
      const w = window as unknown as { adsbygoogle?: object[] };
      (w.adsbygoogle = w.adsbygoogle || []).push({});
    } catch {
      // adsbygoogle が未ロード or 連続 push エラー時は無視
    }
    if (!ins) return;

    // AdSense は処理後に data-ad-status を "filled" / "unfilled" に設定する。
    // それを監視して、広告が来なかった枠は畳む（空白防止）。
    const check = () => {
      const s = ins.getAttribute('data-ad-status');
      if (s === 'filled') setStatus('filled');
      else if (s === 'unfilled') setStatus('unfilled');
    };
    check();
    const observer = new MutationObserver(check);
    observer.observe(ins, {
      attributes: true,
      attributeFilter: ['data-ad-status'],
    });
    // フォールバック: 一定時間 status が確定しなければ未充填扱いで畳む
    const timer = setTimeout(() => {
      if (!ins.getAttribute('data-ad-status')) setStatus('unfilled');
    }, 4000);
    return () => {
      observer.disconnect();
      clearTimeout(timer);
    };
  }, [client, slot, slotIsReal]);

  // AdSense 未設定 / slot 未設定 / 広告が来なかった → 隙間を作らないため描画しない
  if (!client || !slotIsReal || status === 'unfilled') {
    return null;
  }

  return (
    <ins
      ref={ref}
      className={`adsbygoogle ${className ?? ''}`}
      // 読み込み中だけ最小高さを確保し、充填されたら広告サイズに従う
      style={{ display: 'block', minHeight: status === 'filled' ? undefined : minHeight }}
      data-ad-client={client}
      data-ad-slot={slot}
      data-ad-layout={layout}
      data-ad-format={format}
      data-full-width-responsive={responsive ? 'true' : 'false'}
    />
  );
}
