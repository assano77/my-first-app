# RunLog（iPhone ランニングアプリ）開発メモ

## ユーザーについて

- プログラミング初心者。説明は **日本語で、専門用語を避けてわかりやすく**。
- Mac（Xcode）+ GitHub Desktop でアプリを iPhone に入れている。無料の Apple ID を使用（7 日ごとに入れ直し）。

## 必ず守ること：コードを変更したら、毎回「iPhone への反映手順」を表示する

アプリのコード（`RunLog/`・`Config/`・`RunLog.xcodeproj/`）を変更して GitHub に push したときは、
**返答の最後に必ず下の手順をそのまま表示する**（ユーザーは手順を覚えられないため。省略しない）。

- `{ブランチ名}` は実際に push したブランチ名に置き換える
- `{コミットメッセージ}` は最後のコミットの 1 行目に置き換える
- `{確認ポイント}` は、今回の変更が反映されたことを iPhone で確かめる方法を具体的に書く

```markdown
## 📲 iPhone への反映手順

1. Mac で **GitHub Desktop** を開く
2. 上部の **Current Branch** が `{ブランチ名}` になっているか確認（違っていたら押して選び直す）
3. 上部の **Fetch origin** を押す → **Pull origin** に変わったら、もう一度押す
4. 左の **History** タブで、一番上が「{コミットメッセージ}」になっているか確認
5. Xcode でメニューの **Product → Clean Build Folder**（`⌘` + `Shift` + `K`）
6. Xcode 上部中央の実行先が **自分の iPhone** になっているか確認して **▶** を押す
7. **確認ポイント**：{確認ポイント}

**うまくいかないとき**
- Pull origin を押すとエラーが出る → 表示された画面で **Stash changes**（一時退避）を選んでから Pull origin → Xcode の Signing & Capabilities で **Team** を選び直す
- Xcode で赤いエラーが出る → ⚠️ のアイコン（`⌘` + `5`）を押して、エラーの文章かスクリーンショットを送ってください
- アプリが開かない → 7 日の期限切れかもしれません。iPhone をつないで ▶ を押せば戻ります（アプリは削除しない）
```

## 開発の注意

- ユーザーが使っているブランチ：`claude/wizardly-hawking-8bpyep`。作業前に `git fetch` して、リモートの変更（ユーザーが push した Team 設定など）を取り込んでから始める。
- 別のブランチで作業することになった場合は、手順 2 のブランチ名をそのブランチに合わせて案内する。
- `RunLog.xcodeproj/project.pbxproj` は、ユーザーの手元で Team（`DEVELOPMENT_TEAM`）が変更されていることがある。不要な変更は避ける。変更した場合は「Stash changes が必要になるかもしれない」ことを伝える。
- プロジェクトは Xcode のフォルダ同期（objectVersion 77）を使っているので、`RunLog/` 以下にファイルを追加しても `project.pbxproj` の編集は不要。
- クラウド環境（Linux）では Swift をビルドできない。変更後は「Mac で未ビルド」であることを正直に伝え、エラーが出たら送ってもらう。
- Bundle Identifier（`com.assano77.runlog`）は変えない（変えると記録が引き継がれない）。
