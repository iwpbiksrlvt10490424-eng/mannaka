import Link from 'next/link';
import AppDownloadHeader from '@/components/AppDownloadHeader';
import AppInstallFloater from '@/components/AppInstallFloater';
import AppStoreBadge from '@/components/AppStoreBadge';
import MidpointSearch from '@/components/MidpointSearch';
import PersonaCases from '@/components/PersonaCases';
import SideRailAd from '@/components/SideRailAd';

const APP_STORE_URL =
  'https://apps.apple.com/jp/app/aimachi/id6761008332';

export const metadata = {
  title: 'Aimachi — みんなの中間地点で食事のお店を探す',
  description:
    '出発駅をそれぞれ入力するだけで、参加者全員の移動時間が公平になる「中間地点の駅」と、その周辺のおすすめ食事のお店をすぐに提案します。',
};

export default function HomePage() {
  return (
    <>
      <AppDownloadHeader />

      <main className="bg-gray-50 min-h-screen">
        {/* ヒーロー: 価値訴求のみ（モックアップ画像は撤去、内容で勝負） */}
        <section className="bg-gradient-to-b from-primary-light/60 to-gray-50 px-5 pt-10 pb-6">
          <div className="max-w-3xl mx-auto text-center">
            <p className="inline-block px-3 py-1 bg-white border border-primary/20 text-primary rounded-full text-xs font-bold mb-4">
              中間地点 + 食事のお店検索
            </p>
            <h1 className="text-3xl sm:text-4xl md:text-5xl font-extrabold text-ink leading-tight tracking-tight">
              みんなの<span className="text-primary">真ん中の駅</span>で、
              <br />
              食事のお店を探そう
            </h1>
            <p className="mt-5 text-sm sm:text-base text-muted leading-relaxed">
              参加者の出発駅を入れるだけ。
              <br />
              全員の移動時間が公平になる
              <strong className="text-ink">中間地点</strong>
              と、その周辺のおすすめ
              <strong className="text-ink">食事のお店</strong>
              をその場で提案します。
              <br className="hidden sm:inline" />
              「真ん中の駅」だけでなく
              <strong className="text-ink">主要駅から選ぶ</strong>
              モードも用意。
            </p>
          </div>
        </section>

        {/* 検索（インライン、画面遷移なし） */}
        <section id="search" className="px-5 py-6">
          <div className="max-w-3xl mx-auto">
            <MidpointSearch />
          </div>
        </section>

        {/* バリュープロップ */}
        <section className="bg-white px-5 py-14 border-t border-gray-100">
          <div className="max-w-4xl mx-auto">
            <h2 className="text-xl sm:text-2xl font-extrabold text-center text-ink mb-10">
              こんなときに使えます
            </h2>
            <div className="grid grid-cols-1 md:grid-cols-3 gap-5">
              <ValueCard
                icon="🤝"
                title="幹事の負担を減らす"
                body="「集合場所どこ？」「お店どこ？」をアプリが代行。駅と人数だけ入れれば候補が出ます。"
              />
              <ValueCard
                icon="⚖️"
                title="移動時間が公平"
                body="参加者全員の駅から中間地点を計算。「誰かだけ遠い」がなくなり、全員が同じくらいの移動時間で集まれます。"
              />
              <ValueCard
                icon="⭐"
                title="Google 評価で選べる"
                body="周辺の食事のお店を Google 評価順で提示。「真ん中の駅」だけでなく主要駅から選ぶモードも切り替え可能です。"
              />
            </div>
          </div>
        </section>

        {/* マーケ視点: 刺さるシチュエーション × ペルソナ */}
        <PersonaCases />

        {/* App Store DL CTA（フッター上の最終誘導）*/}
        <section className="bg-ink text-white px-5 py-16">
          <div className="max-w-3xl mx-auto text-center">
            <p className="inline-block px-3 py-1 bg-white/10 text-white/90 rounded-full text-xs font-bold tracking-wider mb-4">
              iOS アプリで日常使い
            </p>
            <h2 className="text-2xl sm:text-3xl font-extrabold mb-4 leading-snug">
              毎月の集合場所探しを、
              <br className="hidden md:inline" />
              Aimachi に任せませんか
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
              Aimachi について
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
          <p>© 2026 Aimachi</p>
        </footer>
      </main>

      {/* 左下に常時表示するアプリ DL CTA（バツで消せる） */}
      <AppInstallFloater />

      {/* 右側固定の縦長アフィリエイトバナー（デスクトップのみ） */}
      <SideRailAd />
    </>
  );
}

function ValueCard({
  icon,
  title,
  body,
}: {
  icon: string;
  title: string;
  body: string;
}) {
  return (
    <div className="p-5 bg-white border border-gray-100 rounded-xl shadow-sm">
      <div className="text-3xl mb-3" aria-hidden>
        {icon}
      </div>
      <h3 className="font-bold text-base text-ink mb-2">{title}</h3>
      <p className="text-sm text-muted leading-relaxed">{body}</p>
    </div>
  );
}
