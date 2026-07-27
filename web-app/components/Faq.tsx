/**
 * よくある質問（FAQ）。
 * 目的: 「あいまち」(ブランド) と「中間地点 / 待ち合わせ / 集合場所」(カテゴリ) の
 *       両方の検索語に自然に該当させ、FAQPage 構造化データでリッチリザルトも狙う。
 * 単一ソース(faqs)を可視表示と JSON-LD の両方に使う。
 */
const faqs: { q: string; a: string }[] = [
  {
    q: 'あいまちとは何ですか？',
    a: 'あいまちは、複数人の出発駅から全員の移動時間が公平になる「中間地点の駅」を見つけ、その周辺の待ち合わせ・集合場所と食事のお店を提案する無料サービスです。Web版とiOSアプリ（旧称 Aimachi）があります。',
  },
  {
    q: '中間地点はどうやって決まりますか？',
    a: '参加者全員の最寄り駅の座標から重心を計算し、その近くの駅を中間地点の候補として提案します。誰か一人だけが遠くなる、という不公平を減らせます。',
  },
  {
    q: '待ち合わせ場所・集合場所はどう探せますか？',
    a: '参加者の駅を入力するだけで、集まりやすい中間地点の駅と、その周辺の居酒屋・カフェ・和食などのお店が一覧で出ます。飲み会・デート・同窓会などの集合場所決めにそのまま使えます。',
  },
  {
    q: '料金はかかりますか？',
    a: 'いいえ、あいまちは無料で使えます。中間地点の検索もお店探しも無料です。',
  },
  {
    q: '何人まで・どのエリアに対応していますか？',
    a: '最大10人までの中間地点を計算できます。首都圏（東京・神奈川・埼玉・千葉）の主要駅に対応しています。',
  },
];

export default function Faq() {
  const jsonLd = {
    '@context': 'https://schema.org',
    '@type': 'FAQPage',
    mainEntity: faqs.map((f) => ({
      '@type': 'Question',
      name: f.q,
      acceptedAnswer: { '@type': 'Answer', text: f.a },
    })),
  };

  return (
    <section className="px-5 py-12 bg-white border-t border-gray-100">
      <div className="max-w-3xl mx-auto">
        <h2 className="text-xl font-extrabold text-ink mb-6">
          よくある質問（中間地点・待ち合わせ場所の探し方）
        </h2>
        <dl className="space-y-5">
          {faqs.map((f) => (
            <div key={f.q}>
              <dt className="font-bold text-ink mb-1">Q. {f.q}</dt>
              <dd className="text-sm text-muted leading-relaxed">A. {f.a}</dd>
            </div>
          ))}
        </dl>
      </div>
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd) }}
      />
    </section>
  );
}
