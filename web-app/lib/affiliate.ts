// アフィリエイトリンク生成。
//
// A8.net 等の承認が降りたら NEXT_PUBLIC_A8_HOTPEPPER_TEMPLATE を設定するだけで
// 既存の Hotpepper URL を自動でアフィリエイト経由に切り替える。
//
// テンプレ例（A8.net のリンクツールが吐く形式）:
//   https://px.a8.net/svt/ejp?a8mat=XXXXXX&a8ejpredirect={URL}
//   ↑ {URL} を encodeURIComponent した実 URL に置換する

/** Hotpepper URL をアフィリエイトリンクでラップする */
export function wrapHotpepperUrl(rawUrl: string | null): string | null {
  if (!rawUrl) return null;
  const template = process.env.NEXT_PUBLIC_A8_HOTPEPPER_TEMPLATE;
  if (!template) return rawUrl;
  return template.replace('{URL}', encodeURIComponent(rawUrl));
}

/**
 * 一休.com レストランの検索 URL を A8.net 経由で生成。
 * 店舗名で検索ページに遷移する。承認済みなら NEXT_PUBLIC_A8_IKYU_ID を設定。
 * 1 予約あたり予約金額の 11% が報酬。
 */
export function buildIkyuReserveUrl(restaurantName: string): string | null {
  const a8mat = process.env.NEXT_PUBLIC_A8_IKYU_ID;
  if (!a8mat) return null;
  const target = `https://restaurant.ikyu.com/search/condition/?keyword=${encodeURIComponent(
    restaurantName,
  )}`;
  return `https://px.a8.net/svt/ejp?a8mat=${encodeURIComponent(
    a8mat,
  )}&a8ejpredirect=${encodeURIComponent(target)}`;
}

/**
 * Retty の検索 URL を A8.net 経由で生成。1 予約 ¥200。
 */
export function buildRettyReserveUrl(restaurantName: string): string | null {
  const a8mat = process.env.NEXT_PUBLIC_A8_RETTY_ID;
  if (!a8mat) return null;
  const target = `https://retty.me/restaurants/search/?free_word=${encodeURIComponent(
    restaurantName,
  )}`;
  return `https://px.a8.net/svt/ejp?a8mat=${encodeURIComponent(
    a8mat,
  )}&a8ejpredirect=${encodeURIComponent(target)}`;
}
