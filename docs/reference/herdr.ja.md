---
source_sha256: 4a1d74e131e5b90ec003135a5d76fb4996e51b44aa5b010fa0e3e9da549bdcd2
---

# Herdr

Herdr に、標準の状態に加えて設定しているものをまとめる。ペイン、タブ、スペース（Herdr のサイドバーに並ぶもの。Herdr の API とドキュメントでは workspace と呼ぶ）で今有効なキー、同じ操作をシェルから実行するコマンド、Herdr 本体へのパッチ、Herdr の周りに作った付属ツールである。作業の場は Rex に移った（[workflow.md](../concepts/workflow.md)）。Herdr を今も何のために残しているかは [herdr-and-rex.md](../concepts/herdr-and-rex.md) に書いてある。

## キー

プレフィックスは `ctrl+s` で、2 回押すと `ctrl+s` そのものが送られる。config.toml と書いたキーは [config.toml](../../home/.config/herdr/config.toml) で設定していて、理由はその横に書いてある。それ以外は Herdr のデフォルトである。config.toml で設定したキーは、その操作の Herdr のデフォルトを置き換える。デフォルトのキーが config.toml で別の操作に使われると、そのデフォルトは外れるので、以前のキーは何もしないか、別の動作をする（どちらも [置き換えたデフォルト](#defaults-taken-over) に載せている）。`prefix+?` を押すと、有効なキー割り当てをすべて Herdr 自身が表示する。

### スペース

| キー | 動作 | 出どころ |
|---|---|---|
| `prefix+f` | fzf でツリーからスペースを選んで切り替える（[herdr-space-switch](#herdr-space-switch)） | config.toml |
| `prefix+w` | Herdr 標準のスペースナビゲーター（`up`/`down` で移動、`h/j/k/l` でペイン間を移動） | Herdr |
| `prefix+g` | Herdr の goto ピッカー | Herdr |
| `prefix+a` | 最新の通知のペインに移動する | config.toml |
| `prefix+shift+n` | 新しいスペース | Herdr |
| `prefix+shift+g` | 新しい worktree をスペースとして開く | Herdr |
| `prefix+shift+w` | スペースの名前を変える | Herdr |
| `prefix+shift+d` | スペースを閉じる（worktree のチェックアウトは残る。削除は herdr-worktree-ctl でする） | Herdr |
| `prefix+b` | サイドバーの表示と非表示 | Herdr |

### タブ

| キー | 動作 | 出どころ |
|---|---|---|
| `prefix+c` | 新しいタブ | Herdr |
| `prefix+n`, `prefix+ctrl+l` | 次のタブ | config.toml |
| `prefix+p`, `prefix+ctrl+h` | 前のタブ | config.toml |
| `prefix+1` ... `prefix+9` | その番号のタブに移動する | Herdr |
| `prefix+shift+t` | タブの名前を変える | Herdr |
| `prefix+shift+x` | タブを閉じる | Herdr |

### ペイン

| キー | 動作 | 出どころ |
|---|---|---|
| `prefix+h/j/k/l` | 左、下、上、右のペインに移動する | Herdr |
| `prefix+o`, `ctrl+o` | もう一方のペイン（3 つ以上なら次のペイン）に移動する。ズーム中はズームを解除するだけ（パッチ 0008）。`ctrl+o` はプレフィックスが不要なので、ペイン内のアプリには届かない | config.toml |
| `prefix+shift+tab` | 順番で前のペインに移動する | Herdr |
| `prefix+;` | 直前のペインに戻る | config.toml |
| `prefix+v`, `prefix+\|` | 左右に分割する | config.toml |
| `prefix+-` | 上下に分割する | Herdr |
| `prefix+x`, `prefix+q` | ペインを閉じる | config.toml |
| `prefix+z` | ペインをズームする、または解除する | Herdr |
| `prefix+shift+h/j/k/l` | 左、下、上、右に 1 段階リサイズする（連続入力はできないので、プレフィックスを押し直す） | config.toml |
| `prefix+r` | リサイズモード: `esc` か `enter` を押すまで、`h/j/k/l` か矢印キーで繰り返しリサイズする | Herdr |
| `prefix+shift+p` | ペインの名前を変える（先頭の `*` や `!` は使用中のペインの印） | Herdr |
| `prefix+e` | ペインのスクロールバックを `$EDITOR` で開く | Herdr |
| `prefix+[` | コピーモード（[下](#copy-mode)） | Herdr |

### コピーモード

`prefix+[` で、フォーカス中のペインがコピーモードになる。ペインは動き続ける。

| キー | 動作 |
|---|---|
| `v`, `space` / `V` | 選択を始める / 行単位の選択を始める |
| `o` | 選択範囲の反対側の端に移動する（このリポジトリの[パッチ](#patches)） |
| `y`, `enter` | 選択範囲をコピーして抜ける |
| `q`, `esc` | コピーせずに抜ける（`esc` は、選択や検索があれば先にそれを解除する） |
| `h/j/k/l`, `w/b/e`, `W/B/E` | 文字、単語、大きな単語の単位で移動する |
| `0`, `^`, `$` | 行頭、最初の非空白文字、最後の文字 |
| `{`, `}`, `g`, `G` | 前と次の段落、履歴の先頭と末尾 |
| `ctrl+u/d`, `ctrl+b/f` | 半ページ、1 ページ単位で上下する |
| `/`, `?`, `n`, `N` | 前方検索、後方検索、繰り返し |

### そのほか

| キー | 動作 | 出どころ |
|---|---|---|
| `prefix+t` | フォーカス中のペインのディレクトリで、ポップアップに使い捨てのシェルを開く | config.toml |
| `prefix+shift+v` | reviewr のペインの表示と非表示 | config.toml |
| `prefix+shift+r`, `prefix+shift+s` | hunk: 変更をレビューする、レビューをエージェントに送る | config.toml |
| `prefix+shift+c`, `prefix+shift+a` | hunk: 最後のコミット、ステージした変更をレビューする | config.toml |
| `prefix+ctrl+r` | config.toml を再読み込みする | config.toml |
| `prefix+s` | Herdr の設定 | Herdr |
| `prefix+d` | デタッチ | config.toml |
| `prefix+?` | 有効なキー割り当てをすべて表示する | Herdr |

### 置き換えたデフォルト

Herdr のデフォルトのうち、config.toml で別の操作に割り当てたものを示す。Herdr のドキュメントを読むときのための表である。

| キー | Herdr のデフォルト | このリポジトリ |
|---|---|---|
| `prefix+o` | 最新の通知 | 次のペイン。通知は `prefix+a` |
| `prefix+q` | デタッチ | ペインを閉じる。デタッチは `prefix+d` |
| `prefix+shift+r` | 設定の再読み込み | hunk のレビュー。再読み込みは `prefix+ctrl+r` |
| `prefix+shift+h/j/k/l` | ペインを隣と入れ替える | リサイズ。入れ替えのキーはない |
| `prefix+tab` | 次のペイン | 割り当てなし。次のペインは `prefix+o` |

## コマンド

以下のコマンドは、Herdr の中と外のどのシェルからでも、実行中の Herdr とやり取りする。

### herdr-space-switch

gist から [herdr/space-switch.nix](../../nix/home-manager/tools/herdr/space-switch.nix) でビルドする。`prefix+f` はこれをポップアップで実行する。

```bash
herdr-space-switch                     # すべてのスペースから選ぶ
herdr-space-switch dot                 # "dot" を入力した状態で始める。一致が 1 つならすぐ切り替える
herdr-space-switch --git=status        # 各チェックアウトの印を付ける: * + $ % ↑ ↓
herdr-space-switch --git=branch,status # ブランチも付ける。列はこの順になる
herdr-space-switch -g                  # --git=status,branch と同じ
```

ピッカーで `ctrl-/` を押すと、プレビューが下に表示され、次に右に移り、次に隠れる。`ctrl-d`/`ctrl-u` でプレビューをスクロールする。状態の印は API が返すもので、サイドバーの表示と違うことがある。サイドバーは、自分が表示した内容を独自に保持している。

### herdr 本体

```bash
herdr workspace list                   # すべてのスペースを JSON で出力: id、ラベル、番号、状態、worktree
herdr workspace focus <workspace_id>   # スペースに切り替える
herdr tab list --workspace <id>        # そのタブ
herdr pane list --workspace <id>       # そのペイン。エージェント、状態、タイトル付き
herdr pane read <pane_id> --lines 50   # ペインの出力の末尾
herdr server reload-config             # prefix+ctrl+r がすること
```

そのほかは `herdr <command> --help` で分かる（`tab`、`pane`、`agent`、`worktree`）。

## パッチ

Herdr は nixpkgs のビルドに次のパッチを当てたもので、パッチは変更ごとに 1 つあり、名前順に適用する。各パッチの内容と理由は、パッチファイルのメッセージに書いてある。パッチは fork の [babarot/herdr](https://github.com/babarot/herdr) の `patches` ブランチのコミットで、import-fork-patches の Skill でここに書き出す。ここでは編集しない。パッチの作り方と引き継ぎ方は [patch-package.md](../guides/patch-package.md#patch-a-package-from-a-fork-branch) に、ビルドは [herdr.nix](../../nix/home-manager/tools/herdr.nix) にある。パッチを追加、変更、削除したら、ここの行も変える。

| パッチ | 変わること |
|---|---|
| [0001](../../nix/home-manager/tools/herdr/0001-Keep-a-renamed-worktree-space-s-branch-in-the-sideba.patch) | 機能名に改名した worktree のスペースでも、サイドバーにブランチと ahead/behind が表示される（herdrdev/herdr#2952） |
| [0002](../../nix/home-manager/tools/herdr/0002-Add-a-worktree-space-token.patch) | サイドバーの行に使える `worktree` トークンを追加する。値はチェックアウトのディレクトリ名で、ほかのセッションはこの名前で呼ぶ。チェックアウト名がブランチ名と同じなら省く |
| [0003](../../nix/home-manager/tools/herdr/0003-Add-a-name-field-to-the-new-worktree-dialog.patch) | 新しい worktree のダイアログ（`prefix+shift+g`）でスペースの名前を入力できる。生成されるブランチとチェックアウトは変えない |
| [0004](../../nix/home-manager/tools/herdr/0004-Add-Mark-as-unread-to-a-space-s-menu.patch) | スペースのメニューの "Mark as unread" で、すでに確認したエージェントの Done の印が戻る（herdrdev/herdr#4622） |
| [0005](../../nix/home-manager/tools/herdr/0005-Add-o-to-copy-mode-to-jump-to-the-other-end-of-the-s.patch) | コピーモードの `o` で、tmux や Vim と同じように選択範囲の反対側の端に移動する |
| [0006](../../nix/home-manager/tools/herdr/0006-Add-ui.toast.duration_seconds-to-set-how-long-a-toas.patch) | `ui.toast.duration_seconds` で、アプリ内の toast を表示する時間を全種類まとめて設定できる。0 ならクリックするまで残る |
| [0007](../../nix/home-manager/tools/herdr/0007-Stack-in-app-toasts-instead-of-queueing-them.patch) | アプリ内の toast が、表示中のものが閉じるのを待たずに、最大 5 個まで積み重なる |
| [0008](../../nix/home-manager/tools/herdr/0008-Unzoom-instead-of-cycling-panes-while-the-tab-is-zoo.patch) | タブのズーム中にペインを順送りする（`ctrl+o`、`prefix+o`）と、ズームが次のペインに移らず、解除だけされる |
| [0009](../../nix/home-manager/tools/herdr/0009-Add-ui.toast.dismiss_on_read-to-close-a-space-s-toas.patch) | `ui.toast.dismiss_on_read` で、スペースを開いた時点でそのスペースの toast を表示時間に関係なく閉じる。worktree の場合は、その worktree の toast だけを閉じる |
| [0010](../../nix/home-manager/tools/herdr/0010-Name-the-repo-of-a-worktree-space-in-notifications.patch) | linked worktree のスペースからの通知は `repo/space` の形で名前を示すので、別のリポジトリの同名のスペースを区別できる |

## 付属ツール

Herdr のためだけにあるもので、[herdr.nix](../../nix/home-manager/tools/herdr.nix) か、そこから [herdr/](../../nix/home-manager/tools/herdr) 以下を import したファイルでビルドする。そのため、herdr.nix を削除するとこれらも消える。それぞれの役割はファイル冒頭に書いてある。

| 付属ツール | 内容 |
|---|---|
| [herdr-space-switch](../../nix/home-manager/tools/herdr/space-switch.nix) | `prefix+f` のスペースピッカー（[上](#herdr-space-switch)）。スクリプトは gist にある |
| herdr-worktree-ctl（[herdr.nix](../../nix/home-manager/tools/herdr.nix)） | Herdr の worktree を一覧し、選んだものを削除する。スペースを閉じてもチェックアウトが残るためである。スクリプトは gist にある |
| [worktree-layout](../../nix/home-manager/tools/herdr/worktree-layout.nix) | 新しく作るか開いた worktree のスペースに、Claude Code、reviewr、シェルを配置するプラグイン |
| [worktree-status](../../nix/home-manager/tools/herdr/worktree-status.nix) | Mac ごとに決めた条件に応じて、worktree のスペース名の後ろに印を付ける launchd エージェント |
| [reviewr](../../nix/home-manager/tools/herdr/reviewr.nix), [hunk-diff](../../nix/home-manager/tools/herdr/hunk-diff.nix) | レビュー用のプラグイン。キーは [そのほか](#other) に載せている |
| [plugins.nix](../../nix/home-manager/tools/herdr/plugins.nix) | `my.herdrPlugins`。switch のたびにプラグインを Herdr に登録する |
