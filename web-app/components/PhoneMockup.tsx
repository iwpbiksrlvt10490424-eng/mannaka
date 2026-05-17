'use client';

/**
 * Aimachi の iOS アプリ画面を模した SVG モックアップ。
 * 実スクショ画像を public/ に置くまでの間、トップページの視覚要素として使う。
 * 中間地点カード + 食事のお店カードを表現する。
 */
export default function PhoneMockup({ className = '' }: { className?: string }) {
  return (
    <svg
      viewBox="0 0 280 580"
      className={className}
      role="img"
      aria-label="Aimachi のアプリ画面イメージ"
    >
      {/* phone body */}
      <rect
        x="6"
        y="6"
        width="268"
        height="568"
        rx="36"
        fill="#1F2937"
      />
      <rect
        x="14"
        y="14"
        width="252"
        height="552"
        rx="30"
        fill="#FFFFFF"
      />
      {/* notch */}
      <rect x="110" y="22" width="60" height="14" rx="7" fill="#1F2937" />

      {/* status / app bar area */}
      <rect x="24" y="50" width="60" height="6" rx="3" fill="#D1D5DB" />

      {/* hero: 集合場所カード */}
      <g transform="translate(24,72)">
        <defs>
          <linearGradient id="cardBg" x1="0" y1="0" x2="1" y2="1">
            <stop offset="0" stopColor="#FFE0E6" />
            <stop offset="1" stopColor="#FFFFFF" />
          </linearGradient>
        </defs>
        <rect width="232" height="120" rx="14" fill="url(#cardBg)" />
        <circle cx="22" cy="26" r="14" fill="#FF6B81" />
        <text
          x="22"
          y="31"
          fontSize="14"
          fill="white"
          fontWeight="700"
          textAnchor="middle"
        >
          🚉
        </text>
        <text x="46" y="32" fontSize="18" fill="#1F2937" fontWeight="800">
          目白駅
        </text>

        {/* 参加者チップ */}
        <g transform="translate(0,52)">
          <rect width="92" height="22" rx="11" fill="#FFFFFF" stroke="#E5E7EB" />
          <text x="46" y="15" fontSize="11" fill="#1F2937" fontWeight="700" textAnchor="middle">
            りょうた 23分
          </text>
          <rect x="100" width="92" height="22" rx="11" fill="#FFFFFF" stroke="#E5E7EB" />
          <text x="146" y="15" fontSize="11" fill="#1F2937" fontWeight="700" textAnchor="middle">
            友達B 23分
          </text>
        </g>

        {/* LINE 共有ボタン */}
        <g transform="translate(0,86)">
          <rect width="232" height="26" rx="8" fill="white" stroke="#06C755" strokeWidth="1.5" />
          <text x="116" y="17" fontSize="11" fill="#06C755" fontWeight="700" textAnchor="middle">
            この場所をLINEで共有
          </text>
        </g>
      </g>

      {/* 店舗カード x2 */}
      <g transform="translate(24,210)">
        {[0, 1].map((i) => (
          <g key={i} transform={`translate(0,${i * 112})`}>
            <rect width="232" height="100" rx="12" fill="#FFFFFF" stroke="#E5E7EB" />
            <rect x="10" y="10" width="60" height="60" rx="8" fill="#FFE0E6" />
            <text
              x="40"
              y="46"
              fontSize="20"
              textAnchor="middle"
              fill="#FF6B81"
            >
              🍣
            </text>
            <rect x="80" y="14" width="120" height="10" rx="3" fill="#1F2937" />
            <rect x="80" y="32" width="80" height="6" rx="3" fill="#9CA3AF" />
            <rect x="80" y="48" width="40" height="14" rx="7" fill="#10B981" />
            <text x="100" y="58" fontSize="9" fill="white" fontWeight="700" textAnchor="middle">
              予約可
            </text>
            <rect x="126" y="48" width="40" height="14" rx="7" fill="#FFE0E6" />
            <text x="146" y="58" fontSize="9" fill="#FF6B81" fontWeight="700" textAnchor="middle">
              高評価
            </text>
            <rect x="80" y="74" width="100" height="6" rx="3" fill="#D1D5DB" />
          </g>
        ))}
      </g>

      {/* bottom nav */}
      <rect x="14" y="528" width="252" height="38" rx="0" fill="#FFFFFF" />
      <line x1="14" y1="528" x2="266" y2="528" stroke="#E5E7EB" />
      {['🏠', '🔍', '🕓', '📍', '👤'].map((emoji, i) => (
        <text
          key={i}
          x={36 + i * 52}
          y="552"
          fontSize="16"
          textAnchor="middle"
          fill={i === 1 ? '#FF6B81' : '#9CA3AF'}
        >
          {emoji}
        </text>
      ))}
    </svg>
  );
}
