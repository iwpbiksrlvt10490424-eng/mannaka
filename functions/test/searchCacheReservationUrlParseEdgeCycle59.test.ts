// Cycle 59 — 予約 URL ガードのパース分岐エッジを characterization テストで凍結する。
//
// 背景（Cycle 58 Review 指摘2/指摘3）:
//   searchCache.ts の isReservationUrlAllowed は WHATWG `new URL` を使うが、
//   Dart 版（lib/utils/reservation_url.dart）は `Uri.tryParse` を使う。
//   両者の許可条件（scheme==https AND host が hotpepper.jp / .hotpepper.jp）は
//   同じ文言だが、**パーサが違うため一部のエッジ入力で許可/不許可の判定が割れる**。
//   旧コメントの「Dart 版と完全同一」は誤りであり、Cycle 59 で本テストが
//   サーバ側（new URL）の実挙動を凍結し、コメント修正の裏付けとする。
//
// このテストの性質:
//   - これは characterization テスト（既存の実挙動の固定）であり、ロジックは変更しない。
//     したがって導入時点で **GREEN（合格）** である。Red→Green の新規実装は無い。
//   - 目的は「将来 new URL → 別パーサ等へ無断で差し替えたら検知できる安全網」を張ること。
//
// 実挙動の裏取り（Node v20 `new URL` / Dart `Uri.tryParse` で実証済み）:
//   入力                                  | server(new URL) | Dart(Uri) | 一致
//   ------------------------------------- | --------------- | --------- | ----
//   HTTPS://www.hotpepper.jp/  (大文字)    | ALLOW           | ALLOW     | 一致
//   ' https://www.hotpepper.jp/' (先頭空白) | ALLOW           | DENY      | ★割れる
//   'https://www.hotpepper.jp\t/' (タブ)    | ALLOW           | DENY      | ★割れる
//   'https://www.hotpepper.jp\n/' (改行)    | ALLOW           | DENY      | ★割れる
//   'https:\\www.hotpepper.jp/' (BS→/)      | ALLOW           | ALLOW     | 一致
//   'https://hotpepper.jp\tevil.com/'       | DENY            | DENY      | 一致
//   'https://hotpepper.jp\t@evil.com/'      | DENY            | DENY      | 一致
//   'https://hotpepper.jp\\@evil.com/'      | ALLOW(host=hotpepper.jp) | ALLOW | 一致
//
//   ★ 割れるケースはいずれも server 側がより寛容だが、解決後の host は
//     正規の hotpepper.jp のままで、フィッシング昇格には繋がらない（向きが安全側）。
//     evil host へスプライスを狙うタブ/改行混入はサーバ側でも DENY される。
//
// テスト戦略:
//   Cycle 58 と同じく公開エントリ getCached() を firebase-admin モック越しに叩き、
//   再配信される shops[].hotpepperUrl の値だけで振る舞いを観測する。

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

/** 1 店だけ積んで、その店に再配信された hotpepperUrl を返す。 */
async function servedReserveUrl(rawUrl: string): Promise<string | null | undefined> {
  mockState.ios = {
    cached_at: recentTimestamp,
    restaurants: [{ id: 'x', name: 'n', lat: 35.6, lng: 139.7, hotpepperUrl: rawUrl }],
  };
  const res = (await getCached(35.6, 139.7, undefined)) as
    | { shops: Array<{ id: string; hotpepperUrl: string | null }> }
    | null;
  return res?.shops?.find((s) => s.id === 'x')?.hotpepperUrl;
}

describe('searchCache 予約 URL パース分岐エッジ（new URL の実挙動を凍結）', () => {
  // --- Dart と一致するエッジ ---

  test('scheme が大文字 HTTPS:// のとき正規化されて再配信される（Dart と一致）', async () => {
    const url = 'HTTPS://www.hotpepper.jp/str/';
    expect(await servedReserveUrl(url)).toBe(url);
  });

  test('scheme 直後がバックスラッシュ https:\\\\ のとき / 扱いで再配信される（Dart と一致）', async () => {
    const url = 'https:\\\\www.hotpepper.jp/str/';
    expect(await servedReserveUrl(url)).toBe(url);
  });

  test('host 末尾のバックスラッシュ userinfo 偽装は path 扱いで host=hotpepper.jp として再配信される（Dart と一致）', async () => {
    const url = 'https://hotpepper.jp\\@evil.com/str/';
    expect(await servedReserveUrl(url)).toBe(url);
  });

  // --- Dart と割れるエッジ（server がより寛容。解決 host は hotpepper.jp で安全側） ---

  test('先頭に空白がある URL は new URL がトリムして再配信する（Dart はパース失敗で不許可＝挙動が割れる）', async () => {
    const url = ' https://www.hotpepper.jp/str/';
    // server 側: 先頭空白をトリム → ALLOW。Dart 側: scheme=null → DENY。
    expect(await servedReserveUrl(url)).toBe(url);
  });

  test('host にタブが混入した URL は new URL が除去して再配信する（Dart は %09 を含む host で不許可＝挙動が割れる）', async () => {
    const url = 'https://www.hotpepper.jp\t/str/';
    expect(await servedReserveUrl(url)).toBe(url);
  });

  test('host に改行が混入した URL は new URL が除去して再配信する（Dart は %0A を含む host で不許可＝挙動が割れる）', async () => {
    const url = 'https://www.hotpepper.jp\n/str/';
    expect(await servedReserveUrl(url)).toBe(url);
  });

  // --- 向きの安全性を凍結: タブ/改行で evil host へスプライスする偽装はサーバ側でも DENY ---

  test('タブで hotpepper.jp と evil.com を連結した偽装は host=hotpepperjpevil.com となり null 化される', async () => {
    expect(await servedReserveUrl('https://hotpepper.jp\tevil.com/phish')).toBeNull();
  });

  test('改行で hotpepper.jp と evil.com を連結した偽装は null 化される', async () => {
    expect(await servedReserveUrl('https://hotpepper.jp\nevil.com/phish')).toBeNull();
  });

  test('タブ + userinfo 偽装 hotpepper.jp\\t@evil.com は host=evil.com に分離され null 化される', async () => {
    expect(await servedReserveUrl('https://hotpepper.jp\t@evil.com/phish')).toBeNull();
  });
});
