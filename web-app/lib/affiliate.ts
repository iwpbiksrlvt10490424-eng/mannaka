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
 * 一休.com レストランへのアフィリエイトリンクを生成。
 * a8ejpredirect で店舗名検索ページに飛ばす設計は、一休の URL 体系
 * （`/search/condition/?keyword=...` が 404）と合わなかったため
 * A8.net のデフォルトランディング（一休トップ）に飛ばす形にした。
 * ユーザーは一休トップで再検索する流れ。1 予約あたり予約金額の 11%。
 */
export function buildIkyuReserveUrl(restaurantName: string): string | null {
  const a8mat = process.env.NEXT_PUBLIC_A8_IKYU_ID;
  if (!a8mat) return null;
  // restaurantName は将来 URL に埋め込む際に使うため受け取っておく
  void restaurantName;
  return `https://px.a8.net/svt/ejp?a8mat=${encodeURIComponent(a8mat)}`;
}

/**
 * Retty へのアフィリエイトリンク。1 予約 ¥200。
 */
export function buildRettyReserveUrl(restaurantName: string): string | null {
  const a8mat = process.env.NEXT_PUBLIC_A8_RETTY_ID;
  if (!a8mat) return null;
  void restaurantName;
  return `https://px.a8.net/svt/ejp?a8mat=${encodeURIComponent(a8mat)}`;
}
