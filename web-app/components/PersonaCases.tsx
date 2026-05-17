'use client';

/**
 * Aimachi が刺さるシチュエーション集。
 *
 * 設計方針（チーム合議の結果）:
 * - すべて 3 人以上のケースに絞る。2 人は中間地点の価値が出にくいため除外
 * - 「住居バラバラ × 定期的に集まる」 = Aimachi の核となる利用シーン
 * - 各ケースで「Aimachi のどの機能がどう刺さるか」を本文に明示
 * - SEO は本文に自然に埋め込み（タグ chip は出さない、UI ノイズ削減）
 * - ネイティブアプリ機能の範囲のみ訴求（Web で出せない機能は触れない）
 */

const CASES = [
  {
    badge: '幹事の救世主',
    title: '社会人女子 3〜4 人の月 1 飲み会、毎月幹事疲れの方へ',
    body:
      '同期 3〜4 人で月 1 飲み。住んでる駅もバラバラで「結局いつもの新宿？」「誰か遠くなるよね…」とグループ LINE のやり取りで時間が溶ける。Aimachi なら参加者の駅を入れるだけで、全員の移動時間が公平な駅と、評価が高い居酒屋・カフェがすぐ出てくる。幹事の負担をゼロに近づけられます。',
  },
  {
    badge: '会社の飲み会で公平に',
    title: '部署 5〜7 人の飲み会で「誰も遠くない」場所を選びたい',
    body:
      '部署メンバーの住所は世田谷から千葉までバラバラ。会社近くに集めると遠い人が毎回不満そう。Aimachi で全員の最寄り駅を入れれば、移動時間が公平になる集合場所を提案。乗換しやすい主要駅から選ぶモードも用意してあるので、複数路線が交わる駅で集まれば誰も損しません。',
  },
  {
    badge: 'OB / OG 会',
    title: '卒業後にバラけた 5〜8 人を、再会の最適な駅に集める',
    body:
      '大学のサークル仲間 5〜8 人、卒業後に住居は埼玉・千葉・神奈川・東京 23 区とバラバラ。久しぶりの再会だからこそ、誰かに移動を押し付けたくない。Aimachi で全員の駅を入れると、ちょうど真ん中の駅 + 周辺の居酒屋・和食が出ます。「会いやすい場所」を提案できるのが幹事の格上げポイント。',
  },
  {
    badge: 'ママ友ランチ',
    title: '3〜4 人のママ友、子連れで集まりやすい場所を',
    body:
      '保育園・学校つながりのママ 3〜4 人、それぞれ別の駅在住。子連れ移動を考えると長距離はキツい。Aimachi で 3〜4 駅入れて「個室あり」を ON にすれば、ちょうど真ん中で個室のあるカフェ・和食が見つかる。誰の負担にも偏らないランチ場所が選べます。',
  },
  {
    badge: '趣味仲間オフ会',
    title: 'X / Discord で知り合った 4〜6 人で初オフ会',
    body:
      'ネットで知り合った趣味仲間の初オフ会。誰の地元に集まるかが微妙にぎくしゃくしがち。Aimachi で全員の最寄り駅から「公平な集合場所」を出せば、誰の主張でもない中立の場所として全員 OK になる。安心して集まれる仕掛けに。',
  },
];

export default function PersonaCases() {
  return (
    <section className="bg-white px-5 py-16 border-t border-gray-100">
      <div className="max-w-5xl mx-auto">
        <p className="text-center text-xs font-bold text-primary tracking-wider mb-2">
          こんなときに使われています
        </p>
        <h2 className="text-xl sm:text-2xl font-extrabold text-center text-ink mb-3">
          毎月の集まりに、ちょうどいい一手
        </h2>
        <p className="text-center text-sm text-muted mb-10">
          幹事・女子会・同僚飲み会・OB 会・ママ友ランチ — 集まる人数が増えるほど、Aimachi の価値が出ます。
        </p>

        <div className="grid grid-cols-1 md:grid-cols-2 gap-5">
          {CASES.map((c, i) => (
            <article
              key={i}
              className="p-5 bg-gradient-to-br from-primary-light/40 to-white border border-gray-100 rounded-2xl shadow-sm hover:shadow-md transition-shadow"
            >
              <span className="inline-block px-3 py-1 bg-primary text-white text-xs font-bold rounded-full mb-3">
                {c.badge}
              </span>
              <h3 className="font-extrabold text-ink text-base mb-2 leading-snug">
                {c.title}
              </h3>
              <p className="text-sm text-muted leading-relaxed">{c.body}</p>
            </article>
          ))}
        </div>
      </div>
    </section>
  );
}
