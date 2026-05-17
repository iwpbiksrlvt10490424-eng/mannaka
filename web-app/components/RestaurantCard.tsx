'use client';

import type { MergedShop } from '@/lib/types';

export default function RestaurantCard({ shop }: { shop: MergedShop }) {
  return (
    <a
      href={shop.hotpepperUrl ?? '#'}
      target={shop.hotpepperUrl ? '_blank' : undefined}
      rel="noopener noreferrer"
      className="block bg-white border border-gray-100 rounded-xl p-4 shadow-sm hover:shadow-md transition-shadow"
    >
      <div className="flex items-start gap-3">
        {shop.photoUrl && (
          // eslint-disable-next-line @next/next/no-img-element
          <img
            src={shop.photoUrl}
            alt={shop.name}
            className="w-20 h-20 object-cover rounded-lg flex-shrink-0"
          />
        )}
        <div className="flex-1 min-w-0">
          <h3 className="font-bold text-ink truncate">{shop.name}</h3>
          <p className="text-xs text-muted mt-1">{shop.address}</p>
          <div className="flex items-center gap-3 mt-2">
            {shop.rating !== null && (
              <span className="inline-flex items-center text-sm font-semibold text-ink">
                ★ {shop.rating.toFixed(1)}
                {shop.reviewCount && (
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
    </a>
  );
}
