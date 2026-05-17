/** @type {import('next').NextConfig} */
const nextConfig = {
  reactStrictMode: true,
  poweredByHeader: false,
  // SEO: aimachi.app と aimachi.app/www の正規化を Vercel/Firebase Hosting で行う
  // 画像は Cloud Functions プロキシ経由で取得するので Next.js Image 最適化対象に
  images: {
    remotePatterns: [
      {
        protocol: 'https',
        hostname: 'asia-northeast1-mannnaka.cloudfunctions.net',
        pathname: '/photo/**',
      },
      {
        protocol: 'https',
        hostname: 'imgfp.hotp.jp',
        pathname: '/**',
      },
    ],
  },
  // セキュリティヘッダ（SECURITY.md セクション D, F）
  async headers() {
    return [
      {
        source: '/(.*)',
        headers: [
          { key: 'X-Frame-Options', value: 'DENY' },
          { key: 'X-Content-Type-Options', value: 'nosniff' },
          { key: 'Referrer-Policy', value: 'strict-origin-when-cross-origin' },
          {
            key: 'Strict-Transport-Security',
            value: 'max-age=31536000; includeSubDomains; preload',
          },
          {
            key: 'Permissions-Policy',
            value: 'camera=(), microphone=(), geolocation=(self)',
          },
        ],
      },
    ];
  },
};

export default nextConfig;
