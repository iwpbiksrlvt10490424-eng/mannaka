import Link from 'next/link';
import { majorStations } from '@/lib/stations';

export const metadata = {
  title: 'Aimachi — みんなの中間地点で食事のお店を探す',
  description:
    '出発駅をそれぞれ入力するだけで、参加者全員の移動時間が公平になる「中間地点の駅」と、その周辺のおすすめ食事のお店をすぐに提案します。',
};

export default function HomePage() {
  const majors = majorStations();
  return (
    <main className="min-h-screen">
      {/* ヒーロー */}
      <section className="bg-gradient-to-b from-primary-light to-white pt-16 pb-12 px-6">
        <div className="max-w-3xl mx-auto text-center">
          <h1 className="text-3xl md:text-5xl font-extrabold tracking-tight text-ink leading-tight">
            みんなの<span className="text-primary">真ん中の駅</span>で、
            <br />
            食事のお店を探そう
          </h1>
          <p className="mt-6 text-base md:text-lg text-muted leading-relaxed">
            参加者の出発駅を入力するだけ。
            <br className="hidden md:inline" />
            全員の移動時間が公平になる集合駅と、
            <br className="hidden md:inline" />
            その周辺のおすすめ食事のお店を提案します。
          </p>
          <div className="mt-10 flex flex-col items-center gap-3">
            <Link
              href="/search"
              className="inline-flex items-center justify-center px-8 py-4 bg-primary text-white font-bold rounded-full shadow-lg hover:shadow-xl hover:scale-[1.02] transition-transform"
            >
              中間地点を探す →
            </Link>
            <p className="text-xs text-muted">完全無料・登録不要</p>
          </div>
        </div>
      </section>

      {/* バリュープロップ */}
      <section className="py-16 px-6 bg-white">
        <div className="max-w-4xl mx-auto">
          <h2 className="text-2xl md:text-3xl font-bold text-center text-ink mb-12">
            こんなときに使えます
          </h2>
          <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
            <ValueCard
              title="幹事の負担を減らす"
              body="毎回「集合場所どうする？」「どこのお店？」の決め事をアプリが代行。駅と人数だけ入れれば候補が出ます。"
            />
            <ValueCard
              title="移動時間が公平"
              body="参加者全員の出発駅から計算した重心 = 中間地点。「誰かだけ遠い」を回避できます。"
            />
            <ValueCard
              title="Google 評価で選べる"
              body="周辺の食事のお店を Google の星評価順に提示。口コミも一緒にチェックできます。"
            />
          </div>
        </div>
      </section>

      {/* 駅別 LP リンク（内部リンクで SEO 強化） */}
      <section className="py-16 px-6 bg-primary-light/30">
        <div className="max-w-4xl mx-auto">
          <h2 className="text-2xl md:text-3xl font-bold text-center text-ink mb-3">
            駅から集まりやすい場所を探す
          </h2>
          <p className="text-center text-muted mb-10">
            人気の駅から「集まりやすい中間地点」をすぐ確認できます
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

      {/* CTA */}
      <section className="py-16 px-6 bg-ink text-white">
        <div className="max-w-3xl mx-auto text-center">
          <h2 className="text-2xl md:text-3xl font-bold mb-4">
            もっと便利に使うなら iOS アプリ
          </h2>
          <p className="text-white/80 mb-8 leading-relaxed">
            グループ保存・履歴・LINE 共有など、
            <br className="hidden md:inline" />
            ネイティブアプリではさらに便利な機能が使えます。
          </p>
          <a
            href="https://apps.apple.com/jp/app/aimachi/"
            className="inline-flex items-center justify-center px-6 py-3 bg-white text-ink font-bold rounded-full hover:bg-gray-100 transition-colors"
          >
            App Store で開く
          </a>
        </div>
      </section>

      <footer className="py-8 px-6 bg-white border-t border-gray-100 text-center text-sm text-muted">
        <p>© 2026 Aimachi</p>
        <p className="mt-2">
          <Link href="/privacy" className="underline hover:text-ink">
            プライバシーポリシー
          </Link>
          {' · '}
          <Link href="/terms" className="underline hover:text-ink">
            利用規約
          </Link>
        </p>
      </footer>
    </main>
  );
}

function ValueCard({ title, body }: { title: string; body: string }) {
  return (
    <div className="p-6 bg-white border border-gray-100 rounded-xl shadow-sm">
      <h3 className="font-bold text-lg text-ink mb-2">{title}</h3>
      <p className="text-sm text-muted leading-relaxed">{body}</p>
    </div>
  );
}
