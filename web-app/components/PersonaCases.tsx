'use client';

/**
 * マーケ視点で「Aimachi が刺さる人 × シチュエーション」を提示するセクション。
 * SEO 用にもキーワード（幹事 / 飲み会 / デート / 同僚 / ママ友 / ランチ）を含める。
 *
 * ペルソナ設計の根拠:
 * - 20-30代女性中心の都心通勤層: 月数回の外食、Instagram で店探し → Aimachi が刺さる中心層
 * - 部署バラバラの会社員: 「公平さ」訴求が刺さる
 * - 毎週デートのカップル: 「二人の中間」が刺さる
 * - 子連れママ・パパ: 「移動少なく」「個室」が刺さる
 */

const CASES = [
  {
    badge: '幹事の救世主',
    name: '幹事になりがち女子・りな (29歳)',
    body:
      '会社の同期 5 人で月 1 飲み。住んでる駅もバラバラ。\n「結局いつもの新宿じゃつまんないし、誰か遠くなるし…」と毎月悩んでた。Aimachi で 5 人の駅を入れるだけで、ちょうどいい駅と評価高いお店が出てきて、もう幹事の悩みなし。',
    keywords: ['幹事 集合場所', '5人 飲み会 駅'],
  },
  {
    badge: '同僚と公平に',
    name: '管理職・たかし (38歳)',
    body:
      '部署メンバー 7 人、住所もバラバラ。会社近くに集めると遠い人が毎回不満。\nAimachi で全員の最寄り駅から「移動時間が公平な駅」を提案してくれるので、誰も損しない集合場所が選べる。「公平な幹事」と評判に。',
    keywords: ['会社 飲み会 場所', '部署 飲み会 公平'],
  },
  {
    badge: 'デートにも',
    name: '社会人カップル・ゆうとあかり (27歳)',
    body:
      'お互い住んでる駅が違って、毎週デートのお店探しが面倒。\nAimachi なら 2 駅入れるだけで、二人にとってちょうどいい場所のオシャレなお店がすぐ見つかる。「予約可」「個室」絞り込みも便利。',
    keywords: ['デート 待ち合わせ駅', '二人 中間地点'],
  },
  {
    badge: 'ママ友ランチ',
    name: '子持ちママ・さおり (34歳)',
    body:
      '保育園つながりのママ 4 人ランチ。みんな子連れ移動なので長距離はキツい。\nAimachi で 4 駅入れて「個室あり」を ON、ちょうど真ん中の駅で個室のあるカフェを発見。子連れでも安心して集まれる場所が見つかる。',
    keywords: ['ママ友 ランチ 駅', '子連れ ランチ 個室'],
  },
];

export default function PersonaCases() {
  return (
    <section className="bg-white px-5 py-16 border-t border-gray-100">
      <div className="max-w-4xl mx-auto">
        <p className="text-center text-xs font-bold text-primary tracking-wider mb-2">
          こんなときに使われています
        </p>
        <h2 className="text-xl sm:text-2xl font-extrabold text-center text-ink mb-10">
          毎月の集まりに、ちょうどいい一手
        </h2>

        <div className="grid grid-cols-1 md:grid-cols-2 gap-5">
          {CASES.map((c, i) => (
            <article
              key={i}
              className="p-5 bg-gradient-to-br from-primary-light/40 to-white border border-gray-100 rounded-2xl shadow-sm"
            >
              <span className="inline-block px-3 py-1 bg-primary text-white text-xs font-bold rounded-full mb-3">
                {c.badge}
              </span>
              <h3 className="font-extrabold text-ink text-base mb-3">
                {c.name}
              </h3>
              <p className="text-sm text-muted leading-relaxed whitespace-pre-line">
                {c.body}
              </p>
              {/* SEO 用: ペルソナごとに関連検索キーワードを footer に */}
              <div className="mt-3 pt-3 border-t border-gray-100 flex flex-wrap gap-1.5">
                {c.keywords.map((k) => (
                  <span
                    key={k}
                    className="inline-block px-2 py-0.5 bg-white text-xs text-muted border border-gray-200 rounded"
                  >
                    {k}
                  </span>
                ))}
              </div>
            </article>
          ))}
        </div>
      </div>
    </section>
  );
}
