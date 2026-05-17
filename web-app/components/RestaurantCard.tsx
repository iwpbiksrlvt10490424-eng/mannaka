'use client';

import Photo from './Photo';
import type { MergedShop } from '@/lib/types';

export default function RestaurantCard({
  shop,
  onClick,
}: {
  shop: MergedShop;
  onClick?: () => void;
}) {
  return (
    <button
      type="button"
      onClick={onClick}
      className="block w-full text-left bg-white border border-gray-100 rounded-xl p-4 shadow-sm hover:shadow-md transition-shadow"
    >
      <div className="flex items-start gap-3">
        {shop.photoRefs.length > 0 ? (
          <Photo
            reference={shop.photoRefs[0]}
            alt={shop.name}
            className="w-20 h-20 object-cover rounded-lg flex-shrink-0"
            maxWidth={400}
          />
        ) : shop.photoUrl ? (
          // eslint-disable-next-line @next/next/no-img-element
          <img
            src={shop.photoUrl}
            alt={shop.name}
            className="w-20 h-20 object-cover rounded-lg flex-shrink-0"
          />
        ) : (
          <div className="w-20 h-20 bg-gray-100 rounded-lg flex-shrink-0 flex items-center justify-center">
            <span className="text-[10px] text-muted">写真なし</span>
          </div>
        )}
        <div className="flex-1 min-w-0">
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
            {shop.source === 'hotpepper' && shop.hotpepperUrl && (
              <span className="text-xs bg-green-100 text-green-700 px-2 py-0.5 rounded">
                予約可
              </span>
            )}
          </div>
        </div>
      </div>
    </button>
  );
}
