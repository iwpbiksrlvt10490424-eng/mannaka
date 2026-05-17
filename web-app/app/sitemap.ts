import type { MetadataRoute } from 'next';
import { STATIONS } from '@/lib/stations';

const SITE_URL =
  process.env.NEXT_PUBLIC_SITE_URL ?? 'https://aimachi.app';

export default function sitemap(): MetadataRoute.Sitemap {
  const now = new Date();
  const base: MetadataRoute.Sitemap = [
    {
      url: SITE_URL,
      lastModified: now,
      changeFrequency: 'weekly',
      priority: 1,
    },
    {
      url: `${SITE_URL}/search`,
      lastModified: now,
      changeFrequency: 'weekly',
      priority: 0.9,
    },
  ];
  const stationPages = STATIONS.map((s) => ({
    url: `${SITE_URL}/stations/${encodeURIComponent(s.name)}`,
    lastModified: now,
    changeFrequency: 'monthly' as const,
    priority: s.major ? 0.8 : 0.5,
  }));
  return [...base, ...stationPages];
}
