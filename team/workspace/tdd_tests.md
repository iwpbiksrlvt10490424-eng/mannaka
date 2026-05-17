タスク定義が読めません。`current_task.md` を含むワークスペース上流ファイルが全て `ERROR: <agent> failed with exit code 1` で、受け入れ条件を取得できません。

```
team/workspace/current_task.md         → ERROR: PM agent failed with exit code 1
team/workspace/implementation_notes.md → ERROR: Engineer agent failed with exit code 1
team/workspace/review_feedback.md      → ERROR: Critic agent failed with exit code 1
team/workspace/security_report.md      → ERROR: Security agent failed with exit code 1
team/workspace/tdd_tests.md            → ERROR: TDD Tester agent failed with exit code 1
```

唯一手がかりになりそうなのは:
- 直近の `qa_report.md` が Cycle 44 を APPROVED 済み（650 passed）で「次は commit して Cycle 43 chain クローズ」と書かれている
- 未追跡ファイル `test/tools/backfill_voting_sessions_cycle45_test.dart` が存在 → Cycle 45 が次に来そうな気配

CLAUDE.md の以下のルールに照らし、推測で Red テストを書き始めるのは禁止に当たります:
- 「理由が明確になるまで実装しない」
- 「エラーでうまくいっていない箇所は推測で修正を繰り返さず、必ずユーザーに相談する」

確認させてください:

1. **Cycle 45 のタスク内容**は何ですか？（`backfill_voting_sessions_cycle45_test.dart` 既存ファイルの中身は私が起こすべきものか、それとも既存品で参照すべきものか）
2. PM/Engineer/Critic/Security の各 agent が一斉にコケている原因は把握済みですか？workspace が初期化されていないだけなら、`current_task.md` に受け入れ条件を貼ってもらえれば、その内容で Red テストを書きます。
3. それとも、未追跡の `cycle45_test.dart` 自体が「TDD Tester が前回書きかけて落ちた成果物」で、それを引き継いで完成させるタスクですか？

タスク明文化が来た時点で、CLAUDE.md の TDD Rules に従い `test/[機能名]_test.dart` を新規作成し、`flutter test` で Red を確認してから `tdd_tests.md` に報告します。
