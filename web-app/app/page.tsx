import Link from 'next/link';
import AppDownloadHeader from '@/components/AppDownloadHeader';
import AppInstallFloater from '@/components/AppInstallFloater';
import AppStoreBadge from '@/components/AppStoreBadge';
import MidpointSearch from '@/components/MidpointSearch';
import PersonaCases from '@/components/PersonaCases';
import Faq from '@/components/Faq';

const APP_STORE_URL =
  'https://apps.apple.com/jp/app/aimachi/id6761008332';

export const metadata = {
  title: 'あいまち — 中間地点で待ち合わせ・集合場所とお店探し',
  description:
    '出発駅をそれぞれ入力するだけで、参加者全員の移動時間が公平になる「中間地点の駅」と、その周辺のおすすめ食事のお店をすぐに提案します。',
};

export default function HomePage() {
  return (
    <>
      <AppDownloadHeader />

      <main className="bg-gray-50 min-h-screen">
        {/* 検索（ファーストビューが即入力欄）。
            v1.0.9+5: 旧ヒーロー（「みんなの真ん中の駅で〜」見出し + 説明文）と
            バリュープロップ 3 枚（特に「⭐ Google 評価で選べる」は ★削除に伴い
            事実と乖離するため）を撤去。冒頭から検索 UI に集中させる。 */}
        <section id="search" className="px-5 pt-6 pb-6">
          <div className="max-w-3xl mx-auto">
            {/* SEO: ページ唯一の H1。ブランド(あいまち)＋カテゴリ(中間地点/待ち合わせ/集合場所)を含める */}
            <h1 className="text-2xl sm:text-3xl font-extrabold text-ink mb-2 leading-snug">
              中間地点で待ち合わせ。
              <br className="sm:hidden" />
              あいまちが集合場所とお店を提案
            </h1>
            <p className="text-sm text-muted mb-5 leading-relaxed">
              参加者の出発駅を入れるだけ。全員の移動時間が公平な「中間地点の駅」と、その周辺の待ち合わせ・集合場所＆食事のお店が見つかります。
            </p>
            <MidpointSearch />
          </div>
        </section>

        {/* マーケ視点: 刺さるシチュエーション × ペルソナ */}
        <PersonaCases />

        {/* SEO: FAQ（中間地点・待ち合わせの長尾クエリ＋FAQリッチリザルト） */}
        <Faq />

        {/* App Store DL CTA（フッター上の最終誘導）*/}
        <section className="bg-ink text-white px-5 py-16">
          <div className="max-w-3xl mx-auto text-center">
            <p className="inline-block px-3 py-1 bg-white/10 text-white/90 rounded-full text-xs font-bold tracking-wider mb-4">
              iOS アプリで日常使い
            </p>
            <h2 className="text-2xl sm:text-3xl font-extrabold mb-4 leading-snug">
              毎月の集合場所探しを、
              <br className="hidden md:inline" />
              あいまち に任せませんか
            </h2>
            <p className="text-white/80 text-sm mb-8 leading-relaxed">
              グループ保存・履歴・LINE 共有・通知など、
              <br className="hidden md:inline" />
              iOS アプリ版でさらに便利に使えます。
            </p>
            <div className="flex justify-center">
              <AppStoreBadge href={APP_STORE_URL} size="lg" variant="light" />
            </div>
          </div>
        </section>

        <footer className="bg-white px-5 py-8 border-t border-gray-100 text-center text-sm text-muted">
          <nav className="flex flex-wrap justify-center gap-x-6 gap-y-2 mb-4">
            <Link href="/about" className="hover:text-primary">
              あいまち について
            </Link>
            <Link href="/privacy" className="hover:text-primary">
              プライバシーポリシー
            </Link>
            <Link href="/terms" className="hover:text-primary">
              利用規約
            </Link>
            <Link href="/contact" className="hover:text-primary">
              お問い合わせ
            </Link>
          </nav>
          <p>© 2026 あいまち</p>
        </footer>
      </main>

      {/* 左下に常時表示するアプリ DL CTA（バツで消せる） */}
      <AppInstallFloater />
    </>
  );
}
