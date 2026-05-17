import Link from 'next/link';
import { notFound } from 'next/navigation';
import { STATIONS, majorStations, findStation } from '@/lib/stations';

interface Params {
  params: { name: string };
}

// SEO 駅別 LP は人気駅のみ静的生成（ISR 不使用 — 1 駅あたりの内容は静的）
export async function generateStaticParams() {
  return majorStations().map((s) => ({ name: encodeURIComponent(s.name) }));
}

export const dynamicParams = true; // 未定義の駅もリクエスト時生成

export async function generateMetadata({ params }: Params) {
  const name = decodeURIComponent(params.name);
  const station = findStation(name);
  if (!station) return { title: '駅が見つかりません' };
  return {
    title: `${station.name}駅から集まりやすい中間地点と食事のお店`,
    description: `${station.name}駅に住む人と他の駅の友達が集まる「ちょうど真ん中の駅」と、その周辺のおすすめ食事のお店を Aimachi が提案します。`,
    alternates: {
      canonical: `/stations/${encodeURIComponent(station.name)}`,
    },
    openGraph: {
      title: `${station.name}駅から集まりやすい中間地点と食事のお店`,
      description: `${station.name}駅と他の駅の中間地点を Aimachi で計算。`,
      url: `/stations/${encodeURIComponent(station.name)}`,
    },
  };
}

export default function StationPage({ params }: Params) {
  const name = decodeURIComponent(params.name);
  const station = findStation(name);
  if (!station) notFound();

  // 「○○ × YYY 駅」の組合せ提案（SEO ロングテール）
  const partners = STATIONS.filter((s) => s.name !== station.name && s.major).slice(
    0,
    12,
  );

  return (
    <main className="min-h-screen">
      <header className="bg-white border-b border-gray-100">
        <div className="max-w-3xl mx-auto px-6 py-4 flex items-center justify-between">
          <Link href="/" className="font-extrabold text-primary text-lg">
            Aimachi
          </Link>
          <Link
            href="/#search"
            className="text-sm font-bold text-primary"
          >
            中間地点を探す →
          </Link>
        </div>
      </header>

      <section className="bg-gradient-to-b from-primary-light to-white py-12 px-6">
        <div className="max-w-3xl mx-auto">
          <p className="text-sm text-muted">{station.name}駅</p>
          <h1 className="text-3xl md:text-4xl font-extrabold text-ink mt-2 leading-tight">
            {station.name}駅から
            <br />
            <span className="text-primary">集まりやすい中間地点</span>と
            <br />
            食事のお店を探す
          </h1>
          <p className="mt-6 text-muted leading-relaxed">
            {station.name}駅にいる人と他の駅の友達が集まるとき、
            「ちょうど真ん中の駅」と、そこから歩いて行ける
            おすすめ食事のお店を Aimachi が提案します。
            幹事の負担を減らせるシンプルな Web アプリです。
          </p>
          <div className="mt-8">
            <Link
              href={`/?from=${encodeURIComponent(station.name)}#search`}
              className="inline-flex items-center justify-center px-8 py-4 bg-primary text-white font-bold rounded-full shadow-lg"
            >
              {station.name}駅から探す →
            </Link>
          </div>
        </div>
      </section>

      {/* 「○○ × XX 駅」 ロングテール SEO リンク */}
      <section className="py-12 px-6 bg-white">
        <div className="max-w-3xl mx-auto">
          <h2 className="text-xl font-bold text-ink mb-4">
            {station.name}駅 と組み合わせて中間地点を見る
          </h2>
          <div className="grid grid-cols-2 md:grid-cols-3 gap-2">
            {partners.map((p) => (
              <Link
                key={p.name}
                href={`/?stations=${encodeURIComponent(
                  station.name,
                )},${encodeURIComponent(p.name)}#search`}
                className="block px-4 py-3 bg-gray-50 hover:bg-primary-light rounded-lg text-sm border border-gray-100"
              >
                <span className="text-ink font-semibold">
                  {station.name} × {p.name}
                </span>
              </Link>
            ))}
          </div>
        </div>
      </section>

      <section className="py-12 px-6 bg-gray-50">
        <div className="max-w-3xl mx-auto">
          <h2 className="text-xl font-bold text-ink mb-4">Aimachi の特徴</h2>
          <ul className="space-y-3 text-sm text-ink">
            <li>
              ✓ 参加者の出発駅から重心（中間地点）を自動計算
            </li>
            <li>✓ 中間地点周辺の食事のお店を Google 評価順に表示</li>
            <li>✓ ジャンル・個室・予約可で絞り込める</li>
            <li>✓ 完全無料・登録不要</li>
          </ul>
        </div>
      </section>

      <footer className="py-8 px-6 bg-white border-t border-gray-100 text-center text-sm text-muted">
        <p>© 2026 Aimachi</p>
      </footer>
    </main>
  );
}
