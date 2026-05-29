作業を進められません。以下の状況です。

**`team/workspace/current_task.md`**:
```
ERROR: PM agent failed with exit code 1
```

**`team/workspace/tdd_tests.md`**:
TDD テスターも要件不足で作業中断。Red テストが存在しません。

---

CLAUDE.md の必須ルール「**理由が明確になるまで実装しない / なんとなく・とりあえずでの実装禁止**」に従い、推測で実装を始めません。

次のいずれかをご指示ください:

1. **要件を直接指定**（例: 「広告カードに○○を追加」「××画面の△△バグを修正」など、受け入れ条件込み）
2. **product-manager を再実行**して `current_task.md` を生成し直す
3. **未コミット変更に対する回帰テスト**を書く対象として、現在の `git status` の変更ファイル群（`home_screen.dart` / `search_screen.dart` / `native_ad_card.dart` / `admob_config.dart` 等）を指定

どれで進めますか。
