'use client';

import { buildIkyuReserveUrl, buildRettyReserveUrl } from '@/lib/affiliate';

/**
 * お店一覧の合間に挿入するバナー広告枠。
 * AdSense の在庫が無くても、自社アフィリエイトと App Store で
 * 必ず何か表示する＝隙間を作らない。
 */
const APP_STORE_URL =
  'https://apps.apple.com/jp/app/aimachi/id6761008332';

type Variant = 'ikyu' | 'retty' | 'app';

export default function InListBanner({ index }: { index: number }) {
  // ローテーション：0 = 一休、1 = Retty、2 = App、3 = 一休 …
  const variants: Variant[] = ['ikyu', 'retty', 'app'];
  const variant = variants[index % variants.length];

  if (variant === 'ikyu') {
    const url = buildIkyuReserveUrl('', index);
    if (!url) return null;
    return (
      <a
        href={url}
        target="_blank"
        rel="noopener noreferrer sponsored"
        className="block bg-rose-50 border border-rose-200 text-ink rounded-xl p-4 shadow-sm hover:shadow-md transition-shadow"
      >
        <p className="text-[10px] text-rose-600 font-bold tracking-wider">
          PR / 一休.com レストラン
        </p>
        <p className="text-base font-extrabold mt-1 leading-snug text-ink">
          厳選レストランをお得に予約
        </p>
        <p className="text-xs mt-1 text-muted leading-relaxed">
          最大 53% OFF・24 時間オンライン予約・記念日や接待にも
        </p>
        <p className="text-xs font-bold mt-2 text-rose-700">
          詳しく見る →
        </p>
      </a>
    );
  }

  if (variant === 'retty') {
    const url = buildRettyReserveUrl('', index);
    if (!url) return null;
    return (
      <a
        href={url}
        target="_blank"
        rel="noopener noreferrer sponsored"
        className="block bg-amber-50 border border-amber-200 text-ink rounded-xl p-4 shadow-sm hover:shadow-md transition-shadow"
      >
        <p className="text-[10px] text-amber-700 font-bold tracking-wider">
          PR / Retty レストラン予約
        </p>
        <p className="text-base font-extrabold mt-1 leading-snug text-ink">
          実名ユーザーの本音の口コミでお店選び
        </p>
        <p className="text-xs mt-1 text-muted leading-relaxed">
          予約で PayPay ポイント獲得・約 100 万店掲載
        </p>
        <p className="text-xs font-bold mt-2 text-amber-700">
          Retty でさがす →
        </p>
      </a>
    );
  }

  // app
  return (
    <a
      href={APP_STORE_URL}
      target="_blank"
      rel="noopener noreferrer"
      className="block bg-gray-50 border border-gray-200 text-ink rounded-xl p-4 shadow-sm hover:shadow-md transition-shadow"
    >
      <p className="text-[10px] text-muted font-bold tracking-wider">
        Aimachi iOS アプリ
      </p>
      <p className="text-base font-extrabold mt-1 leading-snug text-ink">
        集合場所探しを、もっとラクに
      </p>
      <p className="text-xs mt-1 text-muted leading-relaxed">
        グループ保存・履歴・LINE 共有も使える iOS アプリ版
      </p>
      <p className="text-xs font-bold mt-2 text-primary">
        App Store で入手 →
      </p>
    </a>
  );
}
