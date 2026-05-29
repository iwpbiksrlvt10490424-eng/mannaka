'use client';

import Photo from './Photo';
import AdSlot from './AdSlot';
import {
  buildIkyuReserveUrl,
  buildRettyReserveUrl,
  wrapHotpepperUrl,
} from '@/lib/affiliate';
import type { MergedShop } from '@/lib/types';

const AD_SLOT_DETAIL =
  process.env.NEXT_PUBLIC_ADSENSE_SLOT_DETAIL ?? 'detail_modal';

export default function RestaurantDetailModal({
  shop,
  onClose,
}: {
  shop: MergedShop;
  onClose: () => void;
}) {
  const mapsUrl = `https://maps.apple.com/?ll=${shop.lat},${shop.lng}&q=${encodeURIComponent(
    shop.name,
  )}`;
  const reserveUrl = wrapHotpepperUrl(shop.hotpepperUrl);
  const ikyuUrl = buildIkyuReserveUrl(shop.name);
  const rettyUrl = buildRettyReserveUrl(shop.name);
  // 「Google マップで全ての口コミを見る」は placeId なしでも店名検索で代用可能
  const googleMapsSearchUrl = `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(shop.name)}`;

  return (
    <div
      className="fixed inset-0 z-50 flex items-end sm:items-center justify-center bg-black/50"
      onClick={onClose}
    >
      <div
        className="bg-white w-full sm:max-w-2xl max-h-[90vh] sm:rounded-2xl rounded-t-2xl overflow-y-auto"
        onClick={(e) => e.stopPropagation()}
      >
        {/* ヘッダ */}
        <div className="sticky top-0 bg-white border-b border-gray-100 px-4 py-3 flex items-center justify-between z-10">
          <h2 className="font-extrabold text-ink truncate pr-3">{shop.name}</h2>
          <button
            type="button"
            onClick={onClose}
            aria-label="閉じる"
            className="text-muted hover:text-ink text-2xl leading-none px-2"
          >
            ✕
          </button>
        </div>

        {/* 写真ギャラリー */}
        <div className="px-4 pt-4">
          {shop.photoRefs.length > 0 ? (
            <div className="grid grid-cols-2 gap-2">
              {shop.photoRefs.slice(0, 4).map((ref, i) => (
                <Photo
                  key={ref}
                  reference={ref}
                  alt={`${shop.name} ${i + 1}`}
                  className={`w-full ${
                    i === 0 ? 'col-span-2 h-48' : 'h-24'
                  } object-cover rounded-lg`}
                />
              ))}
            </div>
          ) : shop.photoUrl ? (
            // eslint-disable-next-line @next/next/no-img-element
            <img
              src={shop.photoUrl}
              alt={shop.name}
              className="w-full h-48 object-cover rounded-lg"
            />
          ) : (
            <div className="w-full h-32 bg-gray-100 rounded-lg flex items-center justify-center">
              <span className="text-xs text-muted">写真なし</span>
            </div>
          )}
        </div>

        {/* 評価 / 予算 / バッジ */}
        <div className="px-4 pt-4">
          <div className="flex flex-wrap items-center gap-3 text-sm">
            {shop.rating !== null && (
              <span className="font-bold text-ink">
                ★ {shop.rating.toFixed(1)}
                {shop.reviewCount !== null && (
                  <span className="text-xs text-muted ml-1">
                    ({shop.reviewCount}件)
                  </span>
                )}
              </span>
            )}
            {shop.budget && <span className="text-muted">{shop.budget}</span>}
            {shop.hasPrivateRoom && (
              <span className="text-xs bg-purple-100 text-purple-700 px-2 py-0.5 rounded">
                個室
              </span>
            )}
          </div>
        </div>

        {/* 住所 */}
        <div className="px-4 pt-3">
          <p className="text-sm text-muted">{shop.address}</p>
        </div>

        {/* アクションボタン */}
        <div className="px-4 pt-4 space-y-2">
          <a
            href={mapsUrl}
            target="_blank"
            rel="noopener noreferrer"
            className="block text-center py-2.5 bg-primary text-white rounded-lg font-bold text-sm"
          >
            地図で開く
          </a>
          {ikyuUrl && (
            <a
              href={ikyuUrl}
              target="_blank"
              rel="noopener noreferrer sponsored"
              className="block text-center py-2.5 bg-rose-600 text-white rounded-lg font-bold text-sm"
            >
              一休.com で予約する
            </a>
          )}
          {reserveUrl && (
            <a
              href={reserveUrl}
              target="_blank"
              rel="noopener noreferrer sponsored"
              className="block text-center py-2.5 bg-orange-500 text-white rounded-lg font-bold text-sm"
            >
              Hotpepper で予約
            </a>
          )}
          {rettyUrl && (
            <a
              href={rettyUrl}
              target="_blank"
              rel="noopener noreferrer sponsored"
              className="block text-center py-2.5 bg-yellow-500 text-white rounded-lg font-bold text-sm"
            >
              Retty で予約する
            </a>
          )}
          {!ikyuUrl && !reserveUrl && !rettyUrl && (
            <a
              href={`https://www.google.com/search?q=${encodeURIComponent(shop.name + ' 予約')}`}
              target="_blank"
              rel="noopener noreferrer"
              className="block text-center py-2.5 bg-gray-100 text-ink rounded-lg font-bold text-sm"
            >
              Google で検索
            </a>
          )}
          {/* 口コミ取得 API はコスト削減のため停止。代わりに Google マップへ誘導 */}
          <a
            href={googleMapsSearchUrl}
            target="_blank"
            rel="noopener noreferrer"
            className="block text-center py-2.5 bg-white border border-primary text-primary font-bold rounded-lg text-sm hover:bg-primary-light"
          >
            Google マップで口コミを見る →
          </a>
        </div>

        {/* 詳細モーダル内の広告枠 */}
        <div className="px-4 pt-4 pb-5">
          <AdSlot slot={AD_SLOT_DETAIL} className="my-2" minHeight={100} />
        </div>
      </div>
    </div>
  );
}
