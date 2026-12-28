---
source_sha256: f9d8c882b83dd9b3a2a24e80f536602cc8907b01499ef95201119c786e3aef67
---

# Herdr と Rex

作業は Rex で行う（[workflow.md](./workflow.md)）。以前に作業していたマルチプレクサの Herdr は、Ghostty の中で使っていたもので、一からセットアップし直さずに再び使えるように、今もセットアップして動く状態にしてある。このページでは、Herdr に何が残っているかと、Herdr の用語が Rex の何に対応するかを説明する。Herdr のキーと周辺の仕組みは [herdr.md](../reference/herdr.md) に書いてある。

## Herdr を残している理由

| Herdr にあるもの | Rex での代わり |
|---|---|
| エージェントに送るレビューコメント: reviewr の Send と [hunk プラグイン](../../nix/home-manager/tools/herdr/hunk-diff.nix) | rexiew が行コメントをエージェントに貼り付ける。`/crit` はどちらでも動く |
| フォルダの状態に応じて worktree 名の後ろに付く印（[worktree-status](../../nix/home-manager/tools/herdr/worktree-status.nix)）。例えば、どの worktree で devstack が動いているか | なし |
| 移行前の worktree（`~/.herdr/worktrees` 配下） | リポジトリのピッカーは、各リポジトリで最後にエージェントと会話した日時を表示し、その順に並べる。その際、これらの中で行われた会話も数に入れる（[init.lua](../../home/.config/rex/init.lua) の `history`） |

worktree は、それを作ったものに属する。Herdr は `~/.herdr/worktrees` 配下に、rex-workspaces は `~/.rex/worktrees` 配下に worktree を持つ。git はどちらも一覧に出すので、素のシェルからはどちらでも作業できるが、1 つの worktree で両方からエージェントを動かさないこと。

ターミナルが変わっても Skill は変わらない。Skill はターミナル操作の名前を指定し（[terminal.md](../../home/.claude/rules/terminal.md)）、各操作の実行方法はターミナルごとのルールが定める。Rex のタブの中で動く Herdr では、ユーザーの画面に届ける必要があるものは Rex のルールが担当する。

## 対応関係

| Herdr | Rex | 用途 |
|---|---|---|
| サーバー、またはマシン | サーバー、またはホスト | 1 台の Mac |
| スペース（workspace） | セッション | リポジトリ |
| worktree のスペース（リポジトリのスペースの下） | タブ | worktree での 1 つの作業 |
| タブ | タブ | 作業の横で使うもの |
| ペイン | ペイン | Claude Code、差分、シェル |

Rex の CLI では、タブを window、ペインを block と呼ぶ。Herdr の session は別のサーバーを指し、Rex のセッションとは異なる。

Rex ではすべてが 1 段下になる。Rex 自体には worktree も、スペースの下のスペースもないので、worktree はそのリポジトリのセッション内のタブになる。

キーも一緒に移した。init.lua は、特によく使うキーの前に Herdr の `ctrl+s` プレフィックスを置いているので、それらは両方で同じである。残りは異なる。[rex.md](../reference/rex.md) と [herdr.md](../reference/herdr.md) に、操作対象ごとの一覧がある。
