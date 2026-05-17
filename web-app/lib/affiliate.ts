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
