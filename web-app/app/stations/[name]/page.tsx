import { redirect } from 'next/navigation';

// 駅別 LP は廃止: ネイティブアプリに対応する機能が無いため、Web 側だけで
// 出すと挙動差が生まれて混乱する（実機 FB を反映）。SEO 用に独立 LP を
// 作りたい場合は将来別途検討する。
export default function StationRedirect() {
  redirect('/');
}
