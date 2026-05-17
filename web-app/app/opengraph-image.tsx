import { ImageResponse } from 'next/og';

export const runtime = 'edge';
export const alt = 'Aimachi — みんなの中間地点で食事のお店を探す';
export const size = { width: 1200, height: 630 };
export const contentType = 'image/png';

export default function OGImage() {
  return new ImageResponse(
    (
      <div
        style={{
          width: '100%',
          height: '100%',
          background: 'linear-gradient(135deg, #FFE5EB 0%, #FFFFFF 100%)',
          display: 'flex',
          flexDirection: 'column',
          alignItems: 'center',
          justifyContent: 'center',
          fontFamily: 'sans-serif',
          padding: 80,
        }}
      >
        <div
          style={{
            fontSize: 96,
            fontWeight: 900,
            color: '#1F1F1F',
            textAlign: 'center',
            lineHeight: 1.1,
          }}
        >
          みんなの<span style={{ color: '#FF6B81' }}>真ん中の駅</span>で、
        </div>
        <div
          style={{
            fontSize: 96,
            fontWeight: 900,
            color: '#1F1F1F',
            textAlign: 'center',
            lineHeight: 1.1,
            marginTop: 12,
          }}
        >
          食事のお店を探そう
        </div>
        <div
          style={{
            fontSize: 36,
            color: '#666',
            marginTop: 50,
            textAlign: 'center',
          }}
        >
          中間地点 × 食事のお店検索
        </div>
        <div
          style={{
            fontSize: 48,
            fontWeight: 800,
            color: '#FF6B81',
            marginTop: 30,
            letterSpacing: '0.1em',
          }}
        >
          Aimachi
        </div>
      </div>
    ),
    size,
  );
}
