import Link from 'next/link';
import type { Metadata } from 'next';

export const metadata: Metadata = {
  title: 'お問い合わせ',
  description:
    'Aimachi へのお問い合わせ窓口。ご質問・不具合報告・ご要望・広告掲載・取材依頼等は support@aimachi.jp までご連絡ください。',
};

export default function ContactPage() {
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
          お問い合わせ
        </h1>

        <p className="text-sm text-ink leading-relaxed">
          Aimachi に関するご質問・不具合報告・機能要望・広告掲載・取材依頼などは、下記までメールでお問い合わせください。
        </p>

        <div className="mt-6 p-5 bg-gray-50 rounded-xl border border-gray-100">
          <p className="text-xs text-muted font-semibold mb-1">メールアドレス</p>
          <a
            href="mailto:support@aimachi.jp"
            className="text-lg font-bold text-primary"
          >
            support@aimachi.jp
          </a>
        </div>

        <div className="mt-8">
          <h2 className="text-base font-bold text-ink mb-3">
            よくあるご質問
          </h2>

          <FAQ
            q="検索結果のお店が表示されません"
            a="ご利用地域や時間帯によっては、Google Places / Hotpepper の取得結果が空になることがあります。ジャンルや「個室あり」のチェックを外して再検索してみてください。"
          />
          <FAQ
            q="移動時間ではなく距離で計算されているように見えます"
            a="Web 版は簡易的に駅間距離（Haversine 距離）で中間地点を算出しています。実際の鉄道移動時間ベースの厳密な計算は iOS アプリ版でご利用いただけます。"
          />
          <FAQ
            q="検索履歴・グループ保存は使えますか？"
            a="これらの機能は iOS アプリ版のみ提供しています。App Store からダウンロードしてご利用ください。"
          />
          <FAQ
            q="広告が表示されるのはなぜですか？"
            a="本サービスの運営費用（Google Places API 等の利用料）をまかなうため、Google AdSense および A8.net のアフィリエイト広告を掲載しています。"
          />
        </div>

        <div className="mt-10 p-4 bg-primary-light rounded-xl">
          <p className="text-sm text-ink">
            iOS アプリ版をご希望の方は{' '}
            <a
              href="https://apps.apple.com/jp/app/aimachi/id6761008332"
              target="_blank"
              rel="noopener noreferrer"
              className="text-primary font-bold underline"
            >
              App Store からダウンロード
            </a>
            してください。
          </p>
        </div>
      </div>
    </main>
  );
}

function FAQ({ q, a }: { q: string; a: string }) {
  return (
    <div className="mt-4 pb-4 border-b border-gray-100">
      <p className="text-sm font-bold text-ink mb-1">Q. {q}</p>
      <p className="text-sm text-muted leading-relaxed">A. {a}</p>
    </div>
  );
}
