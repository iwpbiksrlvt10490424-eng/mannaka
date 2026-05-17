import Link from 'next/link';
import { majorStations } from '@/lib/stations';
import AppDownloadHeader from '@/components/AppDownloadHeader';
import PhoneMockup from '@/components/PhoneMockup';
import MidpointSearch from '@/components/MidpointSearch';

export const metadata = {
  title: 'Aimachi — みんなの中間地点で食事のお店を探す',
  description:
    '出発駅をそれぞれ入力するだけで、参加者全員の移動時間が公平になる「中間地点の駅」と、その周辺のおすすめ食事のお店をすぐに提案します。',
};

export default function HomePage() {
  const majors = majorStations();

  return (
    <>
      <AppDownloadHeader />

      <main className="bg-gray-50 min-h-screen">
        {/* ヒーロー: 価値訴求 + アプリプレビュー */}
        <section className="bg-gradient-to-b from-primary-light/60 to-gray-50 px-5 pt-10 pb-8">
          <div className="max-w-5xl mx-auto grid md:grid-cols-2 gap-8 items-center">
            <div>
              <p className="inline-block px-3 py-1 bg-white border border-primary/20 text-primary rounded-full text-xs font-bold mb-4">
                中間地点 + 食事のお店検索
              </p>
              <h1 className="text-3xl sm:text-4xl md:text-5xl font-extrabold text-ink leading-tight tracking-tight">
                みんなの<span className="text-primary">真ん中の駅</span>で、
                <br />
                食事のお店を探そう
              </h1>
              <p className="mt-5 text-sm sm:text-base text-muted leading-relaxed">
                参加者の出発駅を入れるだけ。全員の移動時間が公平になる
                <strong className="text-ink">中間地点</strong>
                と、その周辺のおすすめ
                <strong className="text-ink">食事のお店</strong>
                をその場で提案します。
              </p>
              <div className="mt-6 flex flex-wrap gap-3 items-center">
                <a
                  href="https://apps.apple.com/jp/app/aimachi/"
                  className="inline-flex items-center gap-2 px-5 py-3 bg-ink text-white rounded-full font-bold text-sm hover:bg-black"
                >
                  iOS アプリ版でもっと便利に
                </a>
                <span className="text-xs text-muted">完全無料・登録不要</span>
              </div>
            </div>
            <div className="flex justify-center md:justify-end">
              <PhoneMockup className="w-[220px] sm:w-[260px] drop-shadow-2xl" />
            </div>
          </div>
        </section>

        {/* 検索（インライン、画面遷移なし） */}
        <section id="search" className="px-5 py-8">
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
                body="参加者全員の駅から計算する重心 = 中間地点。「誰かだけ遠い」を回避できます。"
              />
              <ValueCard
                icon="⭐"
                title="Google 評価で選べる"
                body="周辺の食事のお店を Google 評価順で提示。口コミも一緒にチェックできます。"
              />
            </div>
          </div>
        </section>

        {/* 駅別 LP リンク（内部リンクで SEO 強化） */}
        <section className="bg-primary-light/20 px-5 py-14">
          <div className="max-w-4xl mx-auto">
            <h2 className="text-xl sm:text-2xl font-extrabold text-center text-ink mb-2">
              駅から集まりやすい場所を探す
            </h2>
            <p className="text-center text-sm text-muted mb-8">
              人気の駅から「集まりやすい中間地点」をすぐ確認
            </p>
            <div className="flex flex-wrap justify-center gap-2">
              {majors.map((s) => (
                <Link
                  key={s.name}
                  href={`/stations/${encodeURIComponent(s.name)}`}
                  className="inline-block px-4 py-2 bg-white text-ink border border-gray-200 rounded-full text-sm font-medium hover:border-primary hover:text-primary transition-colors"
                >
                  {s.name}駅
                </Link>
              ))}
            </div>
          </div>
        </section>

        {/* App Store DL CTA（フッター上の最終誘導）*/}
        <section className="bg-ink text-white px-5 py-14">
          <div className="max-w-3xl mx-auto text-center">
            <h2 className="text-xl sm:text-2xl font-extrabold mb-3">
              もっと便利に使うなら iOS アプリ
            </h2>
            <p className="text-white/80 text-sm mb-6 leading-relaxed">
              グループ保存・履歴・LINE 共有・通知など、
              <br className="hidden md:inline" />
              ネイティブアプリでさらに便利な機能が使えます。
            </p>
            <a
              href="https://apps.apple.com/jp/app/aimachi/"
              className="inline-flex items-center gap-2 px-6 py-3 bg-white text-ink font-bold rounded-full hover:bg-gray-100"
            >
              App Store で開く
            </a>
          </div>
        </section>

        <footer className="bg-white px-5 py-8 border-t border-gray-100 text-center text-sm text-muted">
          <p>© 2026 Aimachi</p>
          <p className="mt-2 space-x-3">
            <Link href="/privacy" className="underline hover:text-ink">
              プライバシーポリシー
            </Link>
            <Link href="/terms" className="underline hover:text-ink">
              利用規約
            </Link>
          </p>
        </footer>
      </main>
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
