import type { MetadataRoute } from 'next';

const SITE_URL =
  process.env.NEXT_PUBLIC_SITE_URL ?? 'https://aimachi.app';

export default function sitemap(): MetadataRoute.Sitemap {
  const now = new Date();
  // 現状は単一ページ（トップに全機能統合済）。
  // 駅別 LP は廃止（ネイティブに無い機能を Web だけで出さない方針）。
  return [
    {
      url: SITE_URL,
      lastModified: now,
      changeFrequency: 'weekly',
      priority: 1,
    },
  ];
}
