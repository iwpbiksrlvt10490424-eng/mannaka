'use client';

import { useEffect, useState } from 'react';
import { buildIkyuReserveUrl, buildRettyReserveUrl } from '@/lib/affiliate';

const STORAGE_KEY = 'aimachi-side-rail-dismissed';

/**
 * 右側に固定表示する縦長アフィリエイトバナー。
 * 画面幅 lg 以上（>=1024px）でのみ表示。モバイルでは出さない。
 * 30 秒ごとに 一休 / Retty をローテーション。
 * 「✕」で閉じられ localStorage で永続化。
 */
export default function SideRailAd() {
  const [visible, setVisible] = useState(false);
  const [idx, setIdx] = useState(0);

  useEffect(() => {
    if (typeof window === 'undefined') return;
    const dismissed = window.localStorage.getItem(STORAGE_KEY);
    if (!dismissed) setVisible(true);
  }, []);

  useEffect(() => {
    if (!visible) return;
    const timer = setInterval(() => setIdx((i) => (i + 1) % 2), 30_000);
    return () => clearInterval(timer);
  }, [visible]);

  const dismiss = () => {
    setVisible(false);
    try {
      window.localStorage.setItem(STORAGE_KEY, '1');
    } catch {
      /* localStorage 不可でも黙って閉じる */
    }
  };

  if (!visible) return null;

  const ikyu = buildIkyuReserveUrl('');
  const retty = buildRettyReserveUrl('');
  // 環境変数未設定で両方 null の場合は表示しない
  if (!ikyu && !retty) return null;

  const showIkyu = idx === 0 ? !!ikyu : !ikyu;

  return (
    <aside className="hidden lg:block fixed right-5 top-24 z-40 w-[200px]">
      <div className="bg-white shadow-2xl rounded-2xl border border-gray-200 overflow-hidden relative">
        <button
          type="button"
          onClick={dismiss}
          aria-label="閉じる"
          className="absolute top-2 right-2 z-10 text-white/90 hover:text-white text-base leading-none w-6 h-6 flex items-center justify-center rounded-full bg-black/30 hover:bg-black/50"
        >
          ✕
        </button>
        {showIkyu && ikyu ? (
          <a
            href={ikyu}
            target="_blank"
            rel="noopener noreferrer sponsored"
            className="block bg-gradient-to-b from-rose-600 to-rose-500 text-white p-5 h-[320px] flex flex-col justify-between"
          >
            <div>
              <p className="text-[10px] opacity-80 font-bold tracking-wider">
                PR / 一休.com レストラン
              </p>
              <p className="text-xl font-extrabold mt-2 leading-tight">
                厳選レストランを
                <br />
                お得に予約
              </p>
              <p className="text-xs mt-3 opacity-90 leading-relaxed">
                最大 53% OFF
                <br />
                24 時間オンライン予約
                <br />
                記念日・接待にも
              </p>
            </div>
            <p className="text-sm font-bold underline mt-3">
              詳しく見る →
            </p>
          </a>
        ) : retty ? (
          <a
            href={retty}
            target="_blank"
            rel="noopener noreferrer sponsored"
            className="block bg-gradient-to-b from-yellow-500 to-amber-500 text-white p-5 h-[320px] flex flex-col justify-between"
          >
            <div>
              <p className="text-[10px] opacity-80 font-bold tracking-wider">
                PR / Retty
              </p>
              <p className="text-xl font-extrabold mt-2 leading-tight">
                実名口コミで
                <br />
                お店選び
              </p>
              <p className="text-xs mt-3 opacity-90 leading-relaxed">
                予約で PayPay
                <br />
                ポイント獲得
                <br />
                約 100 万店掲載
              </p>
            </div>
            <p className="text-sm font-bold underline mt-3">
              Retty で探す →
            </p>
          </a>
        ) : null}
      </div>
    </aside>
  );
}
