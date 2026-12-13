# RunLog（iPhone ランニングアプリ）開発メモ

## ユーザーについて

- プログラミング初心者。説明は **日本語で、専門用語を避けてわかりやすく**。
- Mac（Xcode）+ GitHub Desktop でアプリを iPhone に入れている。無料の Apple ID を使用（7 日ごとに入れ直し）。

## 必ず守ること：コードを変更したら、毎回「iPhone への反映手順」を表示する

アプリのコード（`RunLog/`・`Config/`・`RunLog.xcodeproj/`）を変更して GitHub に push したときは、
**返答の最後に必ず下の手順をそのまま表示する**（ユーザーは手順を覚えられないため。省略しない）。

- `{確認ポイント}` は、今回の変更が反映されたことを iPhone で確かめる方法を具体的に書く

```markdown
## 📲 iPhone への反映手順

1. **GitHub Desktop** で **Fetch origin** → **Pull origin**
2. iPhone を Mac につなぐ（または同じ Wi-Fi にする）・**ロックを解除** しておく
3. `my-first-app` フォルダ（または Dock）の **「アプリを更新.command」をダブルクリック**
4. 黒い画面に **「✔ 完了！」** と出たら、iPhone で確認（Xcode は開かなくて OK）
5. **確認ポイント**：{確認ポイント}

**うまくいかないとき**
- 赤い ✖ が出た → 黒い画面のスクリーンショットを送ってください
- スクリプトが使えない → GitHub Desktop で **Fetch origin → Pull origin**、Xcode で **▶**
```


## 開発の注意

- ユーザーが使っているブランチ：`claude/wizardly-hawking-8bpyep`。作業前に `git fetch` して、リモートの変更（ユーザーが push した Team 設定など）を取り込んでから始める。
- 別のブランチで作業することになった場合は、ユーザーに GitHub Desktop の Current Branch をそのブランチに切り替えてもらう（スクリプトは今いるブランチを取り込む）。
- `アプリを更新.command`（**ユーザーの Mac で動作確認済み**）：git pull を試みる（ターミナルの git には GitHub の認証がないので失敗することが多い → GitHub Desktop で Pull 済みの版を使う）→ xcodebuild（-target RunLog、DEVELOPMENT_TEAM を指定）→ `xcrun devicectl` で iPhone にインストール・起動。組み立て用ファイルは iCloud 同期を避けて `~/Library/Caches/RunLog-build` に置く。ユーザーの Team ID は `65A323HDYK`。
- `RunLog.xcodeproj/project.pbxproj` は、ユーザーの手元で Team（`DEVELOPMENT_TEAM`）が変更されていることがある。不要な変更は避ける。変更した場合は「Stash changes が必要になるかもしれない」ことを伝える。
- プロジェクトは Xcode のフォルダ同期（objectVersion 77）を使っているので、`RunLog/` 以下にファイルを追加しても `project.pbxproj` の編集は不要。
- クラウド環境（Linux）では Swift をビルドできない。変更後は「Mac で未ビルド」であることを正直に伝え、エラーが出たら送ってもらう。
- Bundle Identifier（`com.assano77.runlog`）は変えない（変えると記録が引き継がれない）。
