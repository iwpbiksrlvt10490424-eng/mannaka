// Cycle 58 — 予約 URL host 許可リスト検証をサーバ側 searchCache の iOS キャッシュ
// 再配信経路（readIosAndConvert）に適用する。
//
// 背景（C-1 / CRITICAL のサーバ側経路）:
//   searchCache.ts:readIosAndConvert() は iOS が書いた `restaurant_cache_v2` の
//   `hotpepperUrl` を無検証で Web 応答（MergedShop.hotpepperUrl）へ再配信していた。
//   汚染キャッシュに仕込まれたフィッシング URL がそのまま Web の予約リンクに着地する。
//
// 受け入れ契約（このテストが固定する仕様）:
//   - 許可条件は Cycle 57 承認済み Dart 版 isReservationUrlAllowed と完全同一:
//       scheme == 'https' AND (host == 'hotpepper.jp' OR host.endsWith('.hotpepper.jp'))
//   - 不許可 URL を持つ店は「店ごと落とさず、hotpepperUrl だけ null 化」して再配信する。
//   - 検証は再配信の入口（searchCache）1 箇所で行い、全描画箇所を塞ぐ。
//
// テスト戦略:
//   公開エントリ getCached() を firebase-admin モック越しに叩き、再配信される
//   shops[].hotpepperUrl の値だけを検証する（内部構造に依存しない振る舞いテスト）。

// jest.mock のファクトリはホイストされるため、参照する可変状態は `mock` 接頭辞必須。
const mockState: { ios: unknown } = { ios: null };

jest.mock('firebase-admin', () => {
  const makeDocRef = (data: unknown) => ({
    get: async () => ({ exists: data != null, data: () => data }),
  });
  const firestoreFn: any = () => ({
    collection: (name: string) => ({
      // self コレクションは常に未ヒットにして iOS 経路へフォールバックさせる
      doc: (_id: string) =>
        name === 'restaurant_cache_v2'
          ? makeDocRef(mockState.ios)
          : makeDocRef(null),
    }),
  });
  firestoreFn.FieldValue = { serverTimestamp: () => 'ts' };
  return { firestore: firestoreFn };
});

import { getCached } from '../src/lib/searchCache';

// TTL を確実に通す「最近」の Timestamp ライク
const recentTimestamp = { toDate: () => new Date(Date.now() - 1000) };

interface ServedShop {
  id: string;
  hotpepperUrl: string | null;
}

/** restaurants をそのまま iOS キャッシュに積んで getCached の再配信結果を返す。 */
async function serveShops(
  restaurants: Array<Record<string, unknown>>,
): Promise<ServedShop[]> {
  mockState.ios = { cached_at: recentTimestamp, restaurants };
  const res = (await getCached(35.6, 139.7, undefined)) as
    | { shops: ServedShop[] }
    | null;
  return res?.shops ?? [];
}

/** 1 店だけ積んで、その店に再配信された hotpepperUrl を返す（undefined = 店が落ちた）。 */
async function servedReserveUrl(
  rawUrl: string | null,
): Promise<string | null | undefined> {
  const shops = await serveShops([
    { id: 'x', name: 'n', lat: 35.6, lng: 139.7, hotpepperUrl: rawUrl },
  ]);
  return shops.find((s) => s.id === 'x')?.hotpepperUrl;
}

describe('searchCache 予約 URL 許可リスト検証（iOS キャッシュ再配信）', () => {
  test('正規の https www.hotpepper.jp URL はそのまま再配信される', async () => {
    const url = 'https://www.hotpepper.jp/strJ001/';
    expect(await servedReserveUrl(url)).toBe(url);
  });

  test('host が hotpepper.jp 自体のときは再配信される', async () => {
    const url = 'https://hotpepper.jp/str/J001/';
    expect(await servedReserveUrl(url)).toBe(url);
  });

  test('host の大文字小文字が混在していても許可され再配信される', async () => {
    const url = 'https://WWW.HotPepper.JP/str/J001/';
    expect(await servedReserveUrl(url)).toBe(url);
  });

  test('http へのダウングレード URL は null 化される', async () => {
    expect(await servedReserveUrl('http://www.hotpepper.jp/str/J001/')).toBeNull();
  });

  test('userinfo 偽装 hotpepper.jp@evil.com は null 化される', async () => {
    expect(await servedReserveUrl('https://hotpepper.jp@evil.com/phish')).toBeNull();
  });

  test('サブドメイン偽装 hotpepper.jp.evil.com は null 化される', async () => {
    expect(await servedReserveUrl('https://hotpepper.jp.evil.com/phish')).toBeNull();
  });

  test('別ドメインの https URL は null 化される', async () => {
    expect(await servedReserveUrl('https://evil.com/hotpepper.jp')).toBeNull();
  });

  test('パース不能な文字列は null 化される', async () => {
    expect(await servedReserveUrl('not a url at all')).toBeNull();
  });

  test('元から hotpepperUrl が null の店は null のまま', async () => {
    expect(await servedReserveUrl(null)).toBeNull();
  });

  test('不許可 URL でも店自体は結果から落とさず hotpepperUrl だけ null 化する', async () => {
    const shops = await serveShops([
      { id: 'bad', name: '汚染店', lat: 35.6, lng: 139.7, hotpepperUrl: 'https://evil.com/phish' },
    ]);
    const bad = shops.find((s) => s.id === 'bad');
    expect(bad).toBeDefined();
    expect(bad?.hotpepperUrl).toBeNull();
  });

  test('正規店と汚染店が混在しても正規だけ URL を保持し汚染は null 化する', async () => {
    const legit = 'https://www.hotpepper.jp/str/J999/';
    const shops = await serveShops([
      { id: 'ok', name: '正規店', lat: 35.6, lng: 139.7, hotpepperUrl: legit },
      { id: 'ng', name: '汚染店', lat: 35.61, lng: 139.71, hotpepperUrl: 'https://hotpepper.jp@evil.com/phish' },
    ]);
    expect(shops.find((s) => s.id === 'ok')?.hotpepperUrl).toBe(legit);
    expect(shops.find((s) => s.id === 'ng')?.hotpepperUrl).toBeNull();
    expect(shops).toHaveLength(2);
  });
});
