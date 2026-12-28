---
name: land
description: git worktree でのこのセッションの作業をコミットし、PR を通さずに main に入れる（rebase してから、メインの worktree で main を fast-forward する）。push は頼まれたときだけ行う。worktree のブランチがそのまま main に入るリポジトリ（dotfiles など）で、ユーザーが land して、ブランチを main に入れて、「land して push して」と言ったときに使う。PR で変更を受け付けるリポジトリや、逆向きに main をブランチへ取り込むとき（pull-main）には使わない。
source_sha256: 3e568d9aa3623267149c50705cbfa944553fced81e4a051d4b771224633eeea6
---

# land

ユーザーは、変更が PR を通さずに main に入るリポジトリの git worktree で作業している。このセッションで変えたものをコミットし、`git land` でブランチを main に入れる。`git land` は babarot の `~/.gitconfig` にあるエイリアスで、ブランチを main に rebase してから、メインの worktree で main を fast-forward する。`git land --push` は main の push まで行う。

## いつ実行するか

- 作業を land する、main に入れる、ブランチを終える、とユーザーが頼んだときに実行する。作業をしたことは、land を頼まれたことにはならない。
- push（`--push`）は、この依頼でユーザーが push を頼んだときだけ行う。ローカルに land することは push を意味しない。会話の前のほうでした push も引き継がない。
- リポジトリが PR で変更を受け付ける場合（PR テンプレート、ブランチ保護、AGENTS.md にそう書いてある）や、ユーザーが PR を頼んだ場合は、land せずにそう伝える。

## 1. コミットする

- `git status` と `git diff` を見る。コミットするのはこのセッションで変えたものだけにする。ほかの変更があれば手を付けずに残し、そのことを伝える。
- コミットはリポジトリの決まり（AGENTS.md、CLAUDE.md、最近の `git log`）に従う。決まりが無ければ、命令形の要約行と、なぜかを短く書いた本文にする。
- 関係の無い変更はコミットを分ける。
- コミットの前に確かめることがリポジトリに書いてあれば（ビルド、テスト、フォーマッタ）、先に行う。
- コミットするものが無く、ブランチに main に無いコミットも無ければ、止めてそう伝える。

## 2. land する

worktree から `git land` を実行する。push を頼まれたときは `git land --push` にする。

- rebase がコンフリクトで止まったら、直し方が明らかで、このセッションの変更の中で済むときだけ直す。そうでなければ `git rebase --abort` して報告する。
- メインの worktree が main にいない、fast-forward できない、といった理由で失敗したら、そのメッセージを報告する。何も強制しない。
- push が拒否されたり、pre-push フックが失敗したりしたら報告する。`--no-verify` や `--force` で push しない。

## 3. 報告する

1〜2 行で、作ったコミットと、main がいま指しているコミットを伝える。push したかどうか、していなければ main がリモートより何コミット進んでいるかを書く。push の後に CI を見るよう頼まれていたら、実行が終わるまで追い、その結果を報告する。
