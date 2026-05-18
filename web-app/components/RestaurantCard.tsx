'use client';

import {
  buildIkyuReserveUrl,
  buildRettyReserveUrl,
  wrapHotpepperUrl,
} from '@/lib/affiliate';
import type { MergedShop } from '@/lib/types';

/**
 * 一覧ではテキスト情報のみ表示し、写真は出さない。
 * 写真は Google Places API のコストが嵩むため、詳細を開いた時にのみロードする。
 */
export default function RestaurantCard({
  shop,
  onClick,
}: {
  shop: MergedShop;
  onClick?: () => void;
}) {
  const reserveUrl = wrapHotpepperUrl(shop.hotpepperUrl);
  const ikyuUrl = buildIkyuReserveUrl(shop.name);
  const rettyUrl = buildRettyReserveUrl(shop.name);

  return (
    <div className="bg-white border border-gray-100 rounded-xl shadow-sm hover:shadow-md transition-shadow overflow-hidden">
      <button
        type="button"
        onClick={onClick}
        className="block w-full text-left p-4"
      >
        <div className="min-w-0">
          <h3 className="font-bold text-ink truncate">{shop.name}</h3>
          <p className="text-xs text-muted mt-1 line-clamp-2">{shop.address}</p>
          <div className="flex items-center flex-wrap gap-x-3 gap-y-1 mt-2">
            {shop.rating !== null && (
              <span className="inline-flex items-center text-sm font-semibold text-ink">
                ★ {shop.rating.toFixed(1)}
                {shop.reviewCount !== null && (
                  <span className="ml-1 text-xs text-muted">
                    ({shop.reviewCount})
                  </span>
                )}
              </span>
            )}
            {shop.budget && (
              <span className="text-xs text-muted">{shop.budget}</span>
            )}
            {shop.hasPrivateRoom && (
              <span className="text-xs bg-purple-100 text-purple-700 px-2 py-0.5 rounded">
                個室
              </span>
            )}
            <span className="ml-auto text-xs text-primary font-bold">
              詳細を見る →
            </span>
          </div>
        </div>
      </button>
      <div className="flex flex-col">
        {ikyuUrl && (
          <a
            href={ikyuUrl}
            target="_blank"
            rel="noopener noreferrer sponsored"
            className="block w-full text-center py-2.5 bg-rose-600 text-white font-bold text-sm hover:bg-rose-700"
          >
            一休.com で予約する
          </a>
        )}
        {rettyUrl && (
          <a
            href={rettyUrl}
            target="_blank"
            rel="noopener noreferrer sponsored"
            className="block w-full text-center py-2.5 bg-yellow-500 text-white font-bold text-sm hover:bg-yellow-600"
          >
            Retty で予約する
          </a>
        )}
        {reserveUrl && (
          <a
            href={reserveUrl}
            target="_blank"
            rel="noopener noreferrer sponsored"
            className="block w-full text-center py-2.5 bg-orange-500 text-white font-bold text-sm hover:bg-orange-600"
          >
            Hotpepper で予約
          </a>
        )}
      </div>
    </div>
  );
}
