import Link from 'next/link';
import type { Metadata } from 'next';

export const metadata: Metadata = {
  title: 'プライバシーポリシー',
  description:
    'Aimachi のプライバシーポリシー。ユーザーが本サービス・iOS アプリを利用する際に取得する情報、利用目的、第三者提供、保管方法について明記しています。',
};

export default function PrivacyPage() {
  return (
    <main className="bg-white min-h-screen px-5 py-10">
      <div className="max-w-2xl mx-auto">
        <Link
          href="/"
          className="inline-block text-sm text-primary mb-6 hover:underline"
        >
          ← トップに戻る
        </Link>

        <h1 className="text-2xl font-extrabold text-ink border-b-2 border-primary pb-2 mb-2">
          プライバシーポリシー
        </h1>
        <p className="text-xs text-muted mb-8">
          制定日: 2026 年 4 月 3 日 / 改定日: 2026 年 5 月 17 日
        </p>

        <Section title="1. 取得する情報">
          <p>
            Aimachi（Web 版および iOS アプリ、以下「本サービス」）は、サービス提供に必要な以下の情報を取得することがあります。
          </p>
          <ul className="list-disc pl-5 mt-2 space-y-1">
            <li>
              <strong>位置情報</strong>:
              中間地点の計算のために、ユーザーの許可がある場合に取得します。
            </li>
            <li>
              <strong>入力情報</strong>:
              参加者の出発駅・お店検索の条件など、ユーザーが入力した情報。
            </li>
            <li>
              <strong>利用解析データ</strong>: Google Analytics
              によるページ閲覧履歴・滞在時間など（個人を特定しない形式）。
            </li>
          </ul>
        </Section>

        <Section title="2. 情報の利用目的">
          <ul className="list-disc pl-5 mt-2 space-y-1">
            <li>グループの集合場所と周辺の食事のお店の提案</li>
            <li>サービスの機能改善</li>
            <li>利用状況の統計分析</li>
            <li>広告配信の最適化</li>
          </ul>
        </Section>

        <Section title="3. 第三者への提供および外部サービス">
          <p>
            本サービスは以下の外部 API・サービスを利用します。送信される情報は、各サービスのプライバシーポリシーに従って取り扱われます。
          </p>
          <ul className="list-disc pl-5 mt-2 space-y-1">
            <li>
              <strong>Google Places API</strong>（店舗情報・口コミ取得）
            </li>
            <li>
              <strong>ホットペッパーグルメ API</strong>（リクルート、店舗情報・予約導線）
            </li>
            <li>
              <strong>Firebase（Google）</strong>（App
              Check による不正リクエスト検知）
            </li>
            <li>
              <strong>Google AdSense</strong>（広告配信）
            </li>
            <li>
              <strong>Google Analytics 4</strong>（利用状況解析）
            </li>
            <li>
              <strong>A8.net</strong>（アフィリエイト計測）
            </li>
          </ul>
          <p className="mt-3">
            上記以外の第三者に対し、ユーザーの個人情報を提供することはありません。
          </p>
        </Section>

        <Section title="4. Cookie および類似技術">
          <p>
            本サービスは Cookie・ローカルストレージを使用して、ユーザー体験の改善、広告のパーソナライズ、利用統計の取得を行います。ブラウザの設定で Cookie の利用を制限することができますが、一部機能が利用できなくなる場合があります。
          </p>
          <p className="mt-2">
            Google AdSense の Cookie に関する詳細は{' '}
            <a
              href="https://policies.google.com/technologies/ads"
              target="_blank"
              rel="noopener noreferrer"
              className="text-primary underline"
            >
              Google 広告ポリシー
            </a>
            をご参照ください。
          </p>
        </Section>

        <Section title="5. データの保存">
          <p>
            ユーザーが本サービスに入力した検索条件・履歴は、原則ブラウザ・端末内（localStorage、SharedPreferences）にのみ保存されます。サーバー側への永続保存は行いません。
          </p>
        </Section>

        <Section title="6. お問い合わせ">
          <p>
            本ポリシーに関するお問い合わせは下記までご連絡ください。
          </p>
          <p className="mt-2">
            メール:{' '}
            <a
              href="mailto:support@aimachi.jp"
              className="text-primary underline"
            >
              support@aimachi.jp
            </a>
          </p>
        </Section>

        <Section title="7. 改定">
          <p>
            本ポリシーは必要に応じて改定することがあります。改定後のポリシーは、本ページに掲載した時点で効力を生じるものとします。
          </p>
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
