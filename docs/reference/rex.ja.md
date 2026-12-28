---
source_sha256: 94068139eec9fd0da581a6e1a47cf2b98cf0294037f795323d859df503c46be1
---

# Rex

Rex に、標準の状態に加えて設定しているもの（キー、プラグイン、エージェントに伝えている内容）をまとめる。日々の使い方は [workflow.md](../concepts/workflow.md) にある。アプリの周りに作ったものは [rex.nix](../../nix/home-manager/tools/rex.nix) に、アプリの設定は [init.lua](../../home/.config/rex/init.lua) にある。

## キー

Rex には固有のプレフィックスがない。init.lua は、Herdr でよく使っていたキーの前に、Herdr のプレフィックスと同じ `ctrl+s` を付けている。`ctrl+s` を 2 回押すと `ctrl+s` そのものが送られる。そのほかのキーは Rex のデフォルトである。init.lua が設定するキーは `rex keymap` で一覧でき、どの操作も `shift+cmd+p` で名前から探せる。

### リポジトリと worktree

| キー | 動作 | 出どころ |
|---|---|---|
| `cmd+n` | リポジトリを選んでそのセッションに移動する。セッションがなければ作る。開いている場合は続けて、そこに移動する（Return）、新しい worktree を作る（名前を入力する）、既存の worktree を選ぶ、のいずれかを選ぶ | init.lua |
| `ctrl+s shift+g`, `shift+cmd+n` | 名前を入力して、そのリポジトリのセッションのタブに worktree を開く | init.lua |

### セッションとタブ

| キー | 動作 | 出どころ |
|---|---|---|
| `cmd+k` | セッションを選ぶ | Rex |
| `cmd+.` | すべてのエージェントの状況を、ブロックされているものから順に表示する | Rex |
| `cmd+/` | サイドバーの表示と非表示 | Rex |
| `cmd+t` | 新しいタブ | Rex |
| `ctrl+s n`, `ctrl+s ctrl+l` | 次のタブ | init.lua |
| `ctrl+s p`, `ctrl+s ctrl+h` | 前のタブ | init.lua |
| `cmd+1` ... `cmd+9` | その番号のタブに移動する | Rex |
| `alt+cmd+w` | タブを閉じる | Rex |
| `shift+cmd+t` | 最後に閉じたものを開き直す | Rex |

### ペイン

| キー | 動作 | 出どころ |
|---|---|---|
| `ctrl+s o`, `ctrl+o` | 次のペイン | init.lua |
| `alt+cmd+arrow` | その方向のペインに移動する | Rex |
| `ctrl+s v`, `ctrl+s \|` | 左右に分割する | init.lua |
| `shift+cmd+d` | 上下に分割する | Rex |
| `cmd+j` | 新しいフローティングペインを開く。押すたびに新しく作る | init.lua |
| `alt+cmd+m` | フローティングペインを最小化する、または元に戻す | Rex |
| `alt+cmd+enter` | ペインをフローティングにする | Rex |
| `ctrl+s x`, `ctrl+s q` | ペインを閉じる | init.lua |
| `shift+cmd+enter` | ペインをズームする、または解除する | Rex |
| `ctrl+s shift+h/j/k/l` | 1 段階リサイズする | init.lua |
| `shift+cmd+c` | コピーモード | Rex |

分割したペインは、フォーカス中のペインのディレクトリで始まる。Rex にはタブごとのディレクトリはない。

`ctrl+s ctrl+r` で init.lua を再読み込みする。

## rex-workspaces

リポジトリと worktree のキーを提供するプラグインは [babarot/rex-workspaces](https://github.com/babarot/rex-workspaces) で、[rex-workspaces.nix](../../nix/home-manager/tools/rex-workspaces.nix) が CLI と一緒にインストールする。オプション、worktree が削除される条件、その仕組みで保護されないものは、このプラグインの README にある。init.lua は、worktree のタブの左上に Claude Code、右上に rexiew、下部全体にシェルを配置する。同じようなプラグインの書き方は [rex-plugin.md](../guides/rex-plugin.md) にある。

worktree のタブを閉じると、その作業がすべて Git の別の場所にある場合は worktree が削除され、そうでない場合は理由を表示して残される。パレットの Workspaces: Finish Worktree は、同じことをタブの中から実行し、何かの理由で worktree を残す場合はタブも閉じない。

どのリポジトリにも属さないセッションを作る Rex 標準の New Session は、パレット（`shift+cmd+p`）から使う。New Window も同じである。init.lua がその `shift+cmd+n` を worktree のタブに割り当てている。

シェルやエージェントからも、リポジトリのペインの中か、`repo` を指定すればどこからでも使える。この方法で実行すると、画面の表示は変えずに、新しいタブとそのペインを JSON で出力する。エージェントのペインには `agent` というラベルが付く。`vars` に prompt を渡すと、エージェントがその指示で作業を始める（init.lua のレイアウト）ので、1 ステップで新しいタブに依頼を渡せる。

```bash
rex do workspaces_open name=fix-login
jq -n --arg repo "$HOME/src/github.com/babarot/dotfiles" --rawfile prompt request.md \
  '{name: "fix-login", repo: $repo, vars: {prompt: $prompt}}' |
  rex do workspaces_open --args - --json
```

## rexiew

[rexiew](https://github.com/babarot/rexiew) はエージェントの diff をペインに表示し、行へのコメントをエージェントに貼り付ける。[rexiew.nix](../../nix/home-manager/tools/rexiew.nix) はこれをインストールし、Rex モジュールを init.lua の隣に置く。このモジュールは、すべての worktree のタブの右上に rexiew を置き、`shift+cmd+r` を割り当てる。

- worktree のタブでは、このキーでレイアウト上の rexiew に移動し、タブいっぱいに広げる。もう一度押すと、ペインを元に戻し、キーを押した場所に戻る。
- 最初のタブのシェルのように rexiew のないタブでは、タブの上に rexiew を開き、もう一度押すと閉じる。

rexiew の表示内容は [config.toml](../../home/.config/rexiew/config.toml) で設定する。起動すると、コミットしていない変更（rexiew のデフォルト）を開き、ファイル一覧は下に表示する。rexiew で `,` を押すと選択式の設定を変更でき、その画面で `s` を押すとこのファイルに保存する。switch で新しい rexiew が入ったら `rex config reload` を実行する。それまでモジュールは古い rexiew のストアパスを参照している。

## エージェントに伝わる内容

これらのドキュメントを読まなくても、すべてのエージェントに Rex について伝わる内容を示す。

| 内容 | 読み込まれるタイミング | 提供元 |
|---|---|---|
| rex の Skill: インストールされている Rex が出力する、Rex 自身の CLI ガイド | エージェントが Rex を使うとき | [rex.nix](../../nix/home-manager/tools/rex.nix) |
| rex-news の Skill: 前回尋ねてから、または指定したバージョン以降の、Rex の changelog とドキュメントの新しい内容と、インストール済みの Rex に入っているかどうかを、HTML ページにする | ユーザーが Claude Code に Rex の新機能を尋ねたとき | [rex.nix](../../nix/home-manager/tools/rex.nix) |
| rex-workspaces の Skill: 別のリポジトリのセッションの worktree タブで、新しいエージェントに依頼を渡す（`workspaces_repos`、次に `vars.prompt` を付けて `workspaces_open`） | delegate か supervise がタブを開くとき、またはユーザーが依頼を送りっぱなしにしたいとき | [rex-workspaces.nix](../../nix/home-manager/tools/rex-workspaces.nix)（プラグインのパッケージから） |
| delegate の Skill: rex-workspaces の Skill で新しいエージェントに依頼を 1 つ渡し、質問に答えるかユーザーに取り次ぎ、結果を受け取る | ユーザーが別のリポジトリに何かするよう頼んだとき | [rex-workspaces.nix](../../nix/home-manager/tools/rex-workspaces.nix) |
| supervise の Skill: 1 つのセッションが作業を複数の worktree タブに分け、確認して、マージか land をする。進み方は [README](../../nix/home-manager/tools/rex-workspaces/supervise/README.md) で説明している | ユーザーがセッションに監督を頼んだとき | [rex-workspaces.nix](../../nix/home-manager/tools/rex-workspaces.nix) |
| Rex の SessionStart フック: エージェントがどのペイン、セッション、サーバーで動いているか | Rex のペインでエージェントが起動したとき | [settings.json](../../home/.claude/settings.json) |
| ルール `rex-workspaces.md`: ユーザーの Rex の使い方（リポジトリごとにセッション、worktree ごとにタブ、worktree が削除される条件） | すべてのセッション | [rex-workspaces.nix](../../nix/home-manager/tools/rex-workspaces.nix) |
| ルール `terminal-rex.md`: Rex のペインで、Skill がページ、Markdown、タブをどう表示し、どうコピーするか | すべてのセッションで読み込み、Rex のペインで適用する | [rex.nix](../../nix/home-manager/tools/rex.nix) |

Herdr にあって Rex にないものは [herdr-and-rex.md](../concepts/herdr-and-rex.md) にある。
