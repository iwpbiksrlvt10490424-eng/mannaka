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
 * 一休.com レストランの店舗名検索ページに A8.net 経由で遷移。
 * 1 予約あたり予約金額の 11% が報酬。
 */
export function buildIkyuReserveUrl(restaurantName: string): string | null {
  const a8mat = process.env.NEXT_PUBLIC_A8_IKYU_ID;
  if (!a8mat) return null;
  const target = `https://restaurant.ikyu.com/search/?keyword=${encodeURIComponent(
    restaurantName,
  )}`;
  return `https://px.a8.net/svt/ejp?a8mat=${encodeURIComponent(
    a8mat,
  )}&a8ejpredirect=${encodeURIComponent(target)}`;
}

/**
 * Retty トップへのアフィリエイトリンク。1 予約 ¥200。
 * 検索 URL の正確な形式が不明なため、ユーザーは Retty 上で再検索する。
 */
export function buildRettyReserveUrl(restaurantName: string): string | null {
  const a8mat = process.env.NEXT_PUBLIC_A8_RETTY_ID;
  if (!a8mat) return null;
  void restaurantName;
  return `https://px.a8.net/svt/ejp?a8mat=${encodeURIComponent(a8mat)}`;
}
