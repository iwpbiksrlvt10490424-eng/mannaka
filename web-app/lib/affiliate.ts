// アフィリエイトリンク生成。
//
// A8.net 等の承認が降りたら NEXT_PUBLIC_A8_HOTPEPPER_TEMPLATE を設定するだけで
// 既存の Hotpepper URL を自動でアフィリエイト経由に切り替える。
//
// 一休・Retty は提携済の素材 ID をローテーションで使い分け。

/** 一休.com の素材 ID（A8.net 提携済）。クリエイティブ A/B テスト用に複数登録 */
const IKYU_A8MAT_IDS = [
  '4B3TF1+PLNSI+1OK+O4P5D',
  '4B3TF1+PLNSI+1OK+OG23L',
  '4B3TF1+PLNSI+1OK+O2ZF5',
  '4B3TF1+PLNSI+1OK+OHRTT',
];

/** Retty の素材 ID（A8.net 提携済） */
const RETTY_A8MAT_IDS = [
  '4B3TF1+7QNN6+4EI4+BXB8X',
  '4B3TF1+7QNN6+4EI4+BWVTE',
  '4B3TF1+7QNN6+4EI4+BZVU9',
];

/** Hotpepper URL をアフィリエイトリンクでラップする */
export function wrapHotpepperUrl(rawUrl: string | null): string | null {
  if (!rawUrl) return null;
  const template = process.env.NEXT_PUBLIC_A8_HOTPEPPER_TEMPLATE;
  if (!template) return rawUrl;
  return template.replace('{URL}', encodeURIComponent(rawUrl));
}

/**
 * 一休.com の店舗名検索ページに A8.net 経由で遷移。
 * 1 予約あたり予約金額の 11% が報酬。
 * variant で素材 ID をローテーションさせる（クリエイティブ A/B）。
 */
export function buildIkyuReserveUrl(
  restaurantName: string,
  variant = 0,
): string | null {
  // env 未設定なら無効化（運用フラグ）
  if (!process.env.NEXT_PUBLIC_A8_IKYU_ID) return null;
  const a8mat = IKYU_A8MAT_IDS[variant % IKYU_A8MAT_IDS.length];
  const target = `https://restaurant.ikyu.com/search/?keyword=${encodeURIComponent(
    restaurantName,
  )}`;
  return `https://px.a8.net/svt/ejp?a8mat=${encodeURIComponent(
    a8mat,
  )}&a8ejpredirect=${encodeURIComponent(target)}`;
}

/**
 * Retty へのアフィリエイトリンク。1 予約 ¥200。
 * 検索 URL の正確な形式が不明なため、ユーザーは Retty 上で再検索する。
 */
export function buildRettyReserveUrl(
  restaurantName: string,
  variant = 0,
): string | null {
  if (!process.env.NEXT_PUBLIC_A8_RETTY_ID) return null;
  void restaurantName;
  const a8mat = RETTY_A8MAT_IDS[variant % RETTY_A8MAT_IDS.length];
  return `https://px.a8.net/svt/ejp?a8mat=${encodeURIComponent(a8mat)}`;
}
