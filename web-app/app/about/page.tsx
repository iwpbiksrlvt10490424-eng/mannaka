import Link from 'next/link';
import type { Metadata } from 'next';

export const metadata: Metadata = {
  title: 'Aimachi について',
  description:
    'Aimachi は、複数人で集まる時に「全員にとって移動時間が公平な中間地点」と「その周辺のおすすめ食事のお店」を提案する Web サービスおよび iOS アプリです。',
};

export default function AboutPage() {
  return (
    <main className="bg-white min-h-screen px-5 py-10">
      <div className="max-w-2xl mx-auto">
        <Link
          href="/"
          className="inline-block text-sm text-primary mb-6 hover:underline"
        >
          ← トップに戻る
        </Link>

        <h1 className="text-2xl font-extrabold text-ink border-b-2 border-primary pb-2 mb-8">
          Aimachi について
        </h1>

        <Section title="サービスの目的">
          <p>
            複数人で集まる時、「どこで集合する？」「どこのお店にする？」を決めるのは意外と大変です。誰かの最寄り駅に集めれば他のメンバーが不公平に感じ、グループ LINE で時間を溶かすことも多々あります。
          </p>
          <p className="mt-3">
            Aimachi は、参加者全員の最寄り駅を入力するだけで、<strong>全員の移動時間が公平になる「中間地点の駅」</strong>と、その周辺の<strong>食事のお店</strong>を自動で提案します。
          </p>
        </Section>

        <Section title="想定する利用シーン">
          <ul className="list-disc pl-5 mt-2 space-y-2">
            <li>
              <strong>幹事業務の効率化</strong> —
              月 1 飲み会・歓送迎会・忘年会の集合場所決め
            </li>
            <li>
              <strong>女子会・同窓会</strong> —
              住所がバラバラなメンバーの再会の場
            </li>
            <li>
              <strong>部署の懇親会</strong> —
              世田谷から千葉まで、誰にも遠くない場所
            </li>
            <li>
              <strong>ママ友ランチ</strong> —
              子連れでも負担が偏らないお店探し
            </li>
            <li>
              <strong>趣味仲間のオフ会</strong> —
              ネットで知り合った相手と中立な場所で
            </li>
          </ul>
        </Section>

        <Section title="技術と仕組み">
          <p>
            Aimachi の中間地点ロジックは、参加者の駅座標から重心を計算し、その近傍の駅から候補を選びます。お店検索は{' '}
            <strong>Google Places API</strong> と <strong>Hotpepper グルメ API</strong>{' '}
            を組み合わせ、駅近さ・予約のしやすさ・移動時間の公平性を総合的に評価して並べ替えます。
          </p>
          <p className="mt-3">
            iOS アプリ版では、より厳密な鉄道移動時間（Dijkstra 法ベースの所要時間マトリクス）を使ったスコアリングを行っており、グループ保存・履歴管理・LINE 共有等の追加機能も使えます。
          </p>
        </Section>

        <Section title="運営について">
          <p>
            Aimachi は個人開発者によって運営されています。本サービスの運営費用（Google Places API 利用料、Cloud Functions 等）は、Google AdSense および A8.net のアフィリエイトプログラムでまかなっています。
          </p>
        </Section>

        <Section title="関連リンク">
          <ul className="list-disc pl-5 mt-2 space-y-1">
            <li>
              <Link href="/" className="text-primary underline">
                Aimachi トップページ
              </Link>
            </li>
            <li>
              <a
                href="https://apps.apple.com/jp/app/aimachi/id6761008332"
                target="_blank"
                rel="noopener noreferrer"
                className="text-primary underline"
              >
                App Store（iOS アプリ）
              </a>
            </li>
            <li>
              <Link href="/privacy" className="text-primary underline">
                プライバシーポリシー
              </Link>
            </li>
            <li>
              <Link href="/terms" className="text-primary underline">
                利用規約
              </Link>
            </li>
            <li>
              <Link href="/contact" className="text-primary underline">
                お問い合わせ
              </Link>
            </li>
          </ul>
        </Section>
      </div>
    </main>
  );
}

function Section({
  title,
  children,
}: {
  title: string;
  children: React.ReactNode;
}) {
  return (
    <section className="mt-8">
      <h2 className="text-base font-bold text-primary mb-2">{title}</h2>
      <div className="text-sm text-ink leading-relaxed">{children}</div>
    </section>
  );
}
