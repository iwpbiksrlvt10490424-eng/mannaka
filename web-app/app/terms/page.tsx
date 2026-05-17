import Link from 'next/link';
import type { Metadata } from 'next';

export const metadata: Metadata = {
  title: '利用規約',
  description:
    'Aimachi（Web 版・iOS アプリ）の利用規約。サービス利用にあたっての禁止事項、免責事項、著作権について。',
};

export default function TermsPage() {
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
          利用規約
        </h1>
        <p className="text-xs text-muted mb-8">制定日: 2026 年 5 月 17 日</p>

        <Section title="第 1 条（適用）">
          <p>
            本規約は、Aimachi（Web 版および iOS アプリ、以下「本サービス」）の利用条件を定めるものです。ユーザーは本サービスを利用することにより、本規約に同意したものとみなされます。
          </p>
        </Section>

        <Section title="第 2 条（サービス内容）">
          <p>
            本サービスは、複数の参加者の最寄り駅から中間地点を計算し、その周辺の食事のお店を提案する機能を提供します。表示される店舗情報、評価、口コミ等は外部 API から取得したもので、その正確性・最新性を保証するものではありません。
          </p>
        </Section>

        <Section title="第 3 条（禁止事項）">
          <p>ユーザーは以下の行為をしてはなりません。</p>
          <ul className="list-disc pl-5 mt-2 space-y-1">
            <li>法令または公序良俗に違反する行為</li>
            <li>本サービスの運営を妨害する行為</li>
            <li>本サービスのリバースエンジニアリング、自動化されたアクセス（スクレイピング等）</li>
            <li>本サービスを通じて取得した情報の商業的な無断利用</li>
            <li>他のユーザーまたは第三者の権利を侵害する行為</li>
          </ul>
        </Section>

        <Section title="第 4 条（免責事項）">
          <p>
            本サービスは情報提供のみを目的とし、利用結果について一切の責任を負いません。具体的には：
          </p>
          <ul className="list-disc pl-5 mt-2 space-y-1">
            <li>提供される店舗情報の正確性・最新性</li>
            <li>外部 API のエラー・サービス停止</li>
            <li>本サービスを利用したことによる損害（直接・間接を問わず）</li>
          </ul>
        </Section>

        <Section title="第 5 条（広告・アフィリエイト）">
          <p>
            本サービスは Google AdSense による広告および A8.net 等のアフィリエイトプログラムを利用しています。広告は本サービスとは無関係に表示される場合があります。
          </p>
        </Section>

        <Section title="第 6 条（著作権）">
          <p>
            本サービスのデザイン・コード・コンテンツの著作権は運営者または正当な権利者に帰属します。無断複製・転載を禁じます。店舗情報・口コミ等は各 API 提供者の著作物です。
          </p>
        </Section>

        <Section title="第 7 条（サービスの変更・終了）">
          <p>
            運営者は事前の通知なく本サービスの内容を変更または終了することができます。これにより生じた損害について一切の責任を負いません。
          </p>
        </Section>

        <Section title="第 8 条（規約の変更）">
          <p>
            運営者は必要に応じて本規約を変更できます。変更後の規約は本ページに掲載した時点から効力を生じます。
          </p>
        </Section>

        <Section title="第 9 条（準拠法・管轄）">
          <p>
            本規約は日本法に準拠します。本サービスに関する紛争は、運営者の所在地を管轄する裁判所を専属的合意管轄とします。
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
