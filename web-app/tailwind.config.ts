import type { Config } from 'tailwindcss';

const config: Config = {
  content: [
    './app/**/*.{ts,tsx}',
    './components/**/*.{ts,tsx}',
  ],
  theme: {
    extend: {
      colors: {
        // ネイティブアプリと揃える
        primary: '#FF6B81',
        'primary-light': '#FFE0E6',
        coral: '#FF6B81',
        ink: '#1F2937',
        muted: '#6B7280',
      },
      fontFamily: {
        sans: [
          '-apple-system', 'BlinkMacSystemFont', '"Hiragino Sans"',
          '"Hiragino Kaku Gothic ProN"', '"Noto Sans JP"', 'Meiryo', 'sans-serif',
        ],
      },
    },
  },
  plugins: [],
};

export default config;
