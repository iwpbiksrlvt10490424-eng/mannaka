Critic レビュー完了。`team/workspace/review_feedback.md` に出力しました。

## 判定: PASS（ブロッカーなし・要フォローアップ4件）

対象は home-redesign 一式（未コミット）。①ブランド刷新「まちあい→あいまち」、②お気に入り駅/保存グループ機能の全撤去、③firestore.rules の集計系 write 硬化、の3系統でした。

**独立に再実測（ノートを鵜呑みにしない）**
- `flutter analyze` → **0 issues**
- `flutter test` → **852 pass / 2 skip / 0 fail**

**検証済み（良い点）**
- **ブランド残骸ゼロ**: `まちあい` は lib/・web-app/ ともに grep 実測 0 件。iOS/Android ラベル・web メタデータも `あいまち` で整合。
- **機能撤去の波及一括修正**: `お気に入り`/`グループ保存`/`favoritesProvider`/`SavedGroup` 等を全体 grep → 生存参照ゼロ。プライバシーポリシー第5条・FAQ・オンボーディングの残骸まで除去済み。呼び出し 3 箇所すべて `favorites` 引数削除に追従。
- **firestore.rules 硬化**: `hasOnly` 許可キーが writer(`analytics_service`)の set ペイロードと**完全一致**（1件ずつ照合）。writer 形状は分析有効化コミット以来**不変**なので既存 doc の lockout は実質発生しない。write は `// 縮退OK` 付きで握り潰しではない。
- dispose / mounted / withOpacity 規約すべて遵守。

**指摘（非ブロッカー）**
- **WARNING**: セキュリティテスト cycle87 は**静的解析のみ**。`merge:true`×`increment` の実行時挙動と、既存 doc への hasOnly 判定はエミュレータ未検証 → **rules deploy は commit と分離**し deploy 時に実挙動を確認すべき。
- **INFO×3**: `groupNames` が部分的に命名不一致（ただし参加者名で生存・据え置き推奨）／App Store URL slug 変更（機能影響なし）／**implementation_notes.md が実態と乖離**（「コードを書かなかった」と記載だが 74 ファイルの実変更あり）→ commit 前に是正。

コード品質・回帰の観点で commit 可。ただし commit 粒度と rules deploy はユーザー承認事項です。
