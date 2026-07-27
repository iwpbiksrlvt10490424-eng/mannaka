タスク選定完了。今日のタスクを `current_task.md` に保存し、バックログを更新しました（Cycle 92 → ✅、Cycle 93 → 🚧）。

## Summary
本日 Cycle 3 のタスク＝**Cycle 93: home-redesign ブランチ一式（QA APPROVED 済み・未コミット）のコミット保全**を選定しました。

## Why this approach
- **残骸欠陥はもう存在しない**: Cycle 91（policy）/ Cycle 92（test）が本日いずれも QA APPROVED。実地 grep で `favorites`/`saved_group` の生きた参照は `lib/`・`web-app/` に **0 件**、`test/` 残骸も是正済み。残るヒットは正規のガードテストのみ。
- **赤ビルド・クラッシュ・UXバグなし**: 今セッション実測で `flutter analyze` 0 / `flutter test` 852 pass。
- **CLAUDE.md「微小ガード量産禁止／理由なく実装するな」を厳守** → 進捗演出のためのガード新設はしない。
- 忖度なし `git status` 全走査で判明した唯一の grounded な高リスク＝**大規模 home-redesign 成果物（lib/ 25・`firestore.rules`・android/ios・web-app 15・test 46 ファイル）が丸ごと未コミット**。従来バックログの「微小ガードだけ」は過小記述で、実体はリリース級。過去に Cycle 64 がセッション上限で消失した実害があり、消失リスクは実在します。

## 選定タスクの実行範囲（重要）
PM/エージェントが実行できるのは (a) 明示ファイル列挙でのコミット候補確定（`git add -A` 禁止・自動生成 registrant〈linux/macos/windows〉と `team/` を除外）、(b) ステージ後の全グリーン再確認、(c) go/no-go 提示まで。**実 `git commit` は CLAUDE.md によりユーザー承認が必須**です。

## 要ご判断（PM から）
この大量の緑・QA 済み未コミットツリーを保全コミットしてよいか、粒度は **①1コミット一括** か **②機能単位分割**（削除/リブランド・firestore.rules 硬化・web-app・test ガード群）か、ご指示ください。承認が得られない場合は「保全準備完了・コミット未実行・承認待ち」で正直に停止します（推測でのコミットはしません）。

なお `firestore.rules` の本番 **deploy** は別判断で、Security が繰り返し指摘した「既存集計ドキュメントに旧余剰フィールドが残ると hasOnly write が拒否されカウンタ静止」の点をデプロイ前に確認する必要があります。
