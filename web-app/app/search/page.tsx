import { redirect } from 'next/navigation';

// 旧 `/search` ページはトップに機能統合したためリダイレクト。
// 既存のリンク（sitemap / 旧ブックマーク / 駅別 LP からの遷移）を壊さないため。
export default function SearchRedirect() {
  redirect('/#search');
}
