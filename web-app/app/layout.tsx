import type { Metadata, Viewport } from 'next';
import Script from 'next/script';
import './globals.css';

const SITE_URL =
  process.env.NEXT_PUBLIC_SITE_URL ?? 'https://aimachi.app';
const ADSENSE_CLIENT = process.env.NEXT_PUBLIC_ADSENSE_CLIENT;
const GA_ID = process.env.NEXT_PUBLIC_GA_ID;

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: {
    default: 'あいまち — 中間地点で待ち合わせ・集合場所とお店探し',
    template: '%s | あいまち',
  },
  description:
    '出発駅を入力するだけで、みんなが集まりやすい「中間地点の駅」とその周辺のおすすめ食事のお店を提案します。幹事も参加者も、移動時間が公平な集合場所をすぐ決められます。',
  keywords: [
    '中間地点',
    '待ち合わせ',
    '待ち合わせ場所',
    '集合場所',
    'みんなの真ん中',
    '幹事',
    '飲み会',
    'ランチ',
    'デート',
    '食事のお店',
    '駅 中間',
    '集まりやすい駅',
  ],
  authors: [{ name: 'あいまち' }],
  applicationName: 'あいまち',
  openGraph: {
    type: 'website',
    locale: 'ja_JP',
    url: SITE_URL,
    siteName: 'あいまち',
    title: 'あいまち — 中間地点で待ち合わせ・集合場所とお店探し',
    description:
      '出発駅を入力するだけで、みんなが集まりやすい中間地点の駅と周辺の食事のお店を提案。',
  },
  twitter: {
    card: 'summary_large_image',
    title: 'あいまち — 中間地点で待ち合わせ・集合場所とお店探し',
    description:
      '出発駅を入力するだけで、みんなが集まりやすい中間地点の駅と周辺の食事のお店を提案。',
  },
  alternates: {
    canonical: SITE_URL,
  },
  verification: {
    google: '6N6hH6IncpTDwvpyyyVZF0eY4NABhhF4rkXgmsIrKII',
    other: {
      'msvalidate.01': '715BDBD792D9A23C8A43063B493380C7',
    },
  },
  // iOS Safari の Smart App Banner（App Store 公開済みなので有効）
  appleWebApp: {
    title: 'あいまち',
    capable: true,
  },
};

export const viewport: Viewport = {
  themeColor: '#FF6B81',
  width: 'device-width',
  initialScale: 1,
};

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  // 構造化データ（JSON-LD）— Google が WebApplication と認識し検索結果に
  // リッチリザルトを出すための情報
  const jsonLd = {
    '@context': 'https://schema.org',
    '@graph': [
      {
        '@type': 'WebApplication',
        name: 'あいまち',
        url: SITE_URL,
        description:
          '出発駅を入力するだけで中間地点の駅と周辺の食事のお店を提案する Web アプリ',
        applicationCategory: 'FoodApplication',
        operatingSystem: 'Web, iOS',
        offers: {
          '@type': 'Offer',
          price: '0',
          priceCurrency: 'JPY',
        },
        inLanguage: 'ja',
      },
      {
        '@type': 'MobileApplication',
        name: 'あいまち',
        operatingSystem: 'iOS',
        applicationCategory: 'FoodApplication',
        offers: {
          '@type': 'Offer',
          price: '0',
          priceCurrency: 'JPY',
        },
      },
      // ブランド実体（あいまち＝旧Aimachi）を Google に認識させ、ブランド検索に効かせる
      {
        '@type': 'Organization',
        name: 'あいまち',
        alternateName: 'Aimachi',
        url: SITE_URL,
      },
      {
        '@type': 'WebSite',
        name: 'あいまち',
        alternateName: ['Aimachi', 'あいまち 中間地点'],
        url: SITE_URL,
        inLanguage: 'ja',
      },
    ],
  };

  return (
    <html lang="ja">
      <head>
        {/* iOS Safari Smart App Banner — App Store ID は本番リリース時に追加 */}
        {/* <meta name="apple-itunes-app" content="app-id=XXXXXXXXX" /> */}
        {ADSENSE_CLIENT && (
          <meta name="google-adsense-account" content={ADSENSE_CLIENT} />
        )}
        <script
          type="application/ld+json"
          // eslint-disable-next-line react/no-danger
          dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd) }}
        />
      </head>
      <body className="font-sans">
        {children}
        {ADSENSE_CLIENT && (
          <Script
            async
            strategy="afterInteractive"
            src={`https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js?client=${ADSENSE_CLIENT}`}
            crossOrigin="anonymous"
          />
        )}
        {GA_ID && (
          <>
            <Script
              async
              strategy="afterInteractive"
              src={`https://www.googletagmanager.com/gtag/js?id=${GA_ID}`}
            />
            <Script id="ga-init" strategy="afterInteractive">
              {`
                window.dataLayer = window.dataLayer || [];
                function gtag(){dataLayer.push(arguments);}
                gtag('js', new Date());
                gtag('config', '${GA_ID}', { anonymize_ip: true });
              `}
            </Script>
          </>
        )}
      </body>
    </html>
  );
}
