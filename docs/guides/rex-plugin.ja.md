---
source_sha256: 49567e77192db80dbe5f5a1f0bb9278c0e215aef8791292dd7eb5ac68c5a7dd3
---

# Rex プラグインの書き方

Rex 向けの何かをプラグインにすべきかの判断、Lua と CLI の分け方、Rex の Lua でできることとできないこと、ここでのインストール方法を説明する。全体を通して [rex-workspaces](https://github.com/babarot/rex-workspaces) を実例にする。API そのものはここではなく Rex のドキュメントにある: [Lua reference](https://www.superlogical.com/rex/docs/reference/lua)、[custom actions](https://www.superlogical.com/rex/docs/customize/actions)、[custom UI](https://www.superlogical.com/rex/docs/customize/custom-ui)、[Lua scripts](https://www.superlogical.com/rex/docs/automate/lua-scripts)、[events](https://www.superlogical.com/rex/docs/reference/events)。どのページも、末尾に `.md` を付ければ Markdown で取得でき、全ページをまとめた [llms-full.txt](https://www.superlogical.com/rex/docs/llms-full.txt) もある。`rex api describe <method>` は、手元のサーバーが持つメソッドのスキーマを表示する。

## Rex プラグインとは

Rex には、プラグインマネージャーも、Lua 向けの独自のプラグイン API もない。プラグインは Lua モジュールで、`init.lua` が `package.path` に追加して `require` する。モジュールは Rex サーバーの中、つまりサーバーのマシン上で動き、グローバルの `rex` テーブルを通じて Rex とやり取りする。これは Herdr のプラグインとは逆である。Herdr のプラグインは、`herdr-plugin.toml` マニフェストに従って Herdr が起動する外部プログラムで、Herdr の CLI を通じて Herdr とやり取りする。

Rex にはもう 1 種類、block plugin がある。`init.lua` で `rex.plugin` を使って宣言する外部プログラムで、サーバーが起動と再起動を行い、新しい種類のブロック（ターミナル以外のペインの内容）を提供する。Rex 1.0.3 の時点では簡単な言及しかなく（`rex config reload`、`rex config check`、`block_creator.list`）、`rex.plugin` は Lua reference にも載っていないので、このページは Lua プラグインだけを扱う。

## プラグインにすべきか

プラグインにする価値があるのは、Rex の画面と操作の内側になければならないものである。必要な内容に応じて選ぶ。

| 必要なこと | 作るもの | 理由 |
|---|---|---|
| Rex の UI の選択画面や入力欄、キー、コマンドパレットの項目 | action を持つ Lua プラグイン | `rex.ui.pick` と `rex.ui.input` を使えるのは action だけで、iPhone や iPad を含むすべての Rex アプリで、パレットとキーから呼び出せるのも action だけである |
| キーを押したときに、セッション、タブ、ペイン、フローティングのレイヤーを作る、または並べる | Lua プラグイン | action から `rex.session.*` と `rex.layout.*` を使える。フォーカス中のセッションとブロックは `ctx` に入っている |
| 出来事（タブが閉じた、ディレクトリが変わった、プログラムが終了した）への反応 | `rex events --json` を読む常駐プロセス。プラグインから起動するか、単独で起動する | `rex.on` が動くのは `rex do` のスクリプトだけで、`init.lua` では警告になり、一度も発火しない |
| 実質的な処理: Git、ファイル、プロセス、テストが必要なもの | Lua から呼び出す CLI | サーバー内の Lua 5.1 はこうした処理に向かない。CLI は Rex なしでテストでき、Rex の外でも使える |
| 上記のいずれでもない | 必要なときに `rex` を呼び出す普通の CLI | Rex の内側に置いても得るものがない |

rex-workspaces は上の 4 つすべてを必要とするので、両方を備えている。Lua は選択画面、action、worktree のタブのレイアウトを担当し、Go の CLI は worktree の作成、追跡、削除と、`rex events` を追う watcher を担当する。

## Rex の Lua でできることとできないこと

関数は reference に列挙されている。ここに挙げるのは、プラグインの形を左右し、見落としやすい制約である。

- 各機能が使える場所:
  - 読み込み時に `init.lua` ができるのは宣言だけである: `rex.bind`、`rex.action`、`rex.mode`、`rex.host`、`rex.set`、`rex.exec`、`rex.layout.*`、`rex.json.*`。
  - `rex.session.*`、`rex.block*`、`rex.client.*`、`rex.call`、`rex.invoke` は、後で action やキーにバインドした関数の中で使える。
  - `rex.ui.*` が使えるのは、action の `run` と、そこから直接呼び出す処理の中だけである。キーにバインドした関数の中、`pcall` の中、`rex.invoke` で実行した action の中では、プロンプトは `nil, "failed"` を返す。キーには action を呼ぶ関数ではなく、action を名前でバインドする。
  - イベント（`rex.on`、`rex.wait`）とタイマー（`rex.after`、`rex.every`）は `rex do` のスクリプトにしかない。イベントに反応する必要があるプラグインは、独自のプロセスを起動する。rex-workspaces の action は、セッションごとに 1 つの watcher（`rex-workspaces watch --detach`）を起動する。
- action の制限時間は 30 秒である。時間のかかる処理は `run` に書かず、デタッチしたプロセスに任せる。
- プロンプトはセッションに接続しているすべてのアプリに表示され、最初の回答が採用される。
- UI は `rex.ui.input` と `rex.ui.pick` だけである。API には通知、トースト、確認ダイアログがない。それでも、ターミナル内のプログラムが通知を要求するときと同じように、そのセッションのブロックから OSC 777（`printf '\033]777;notify;<title>;<body>\007'`）を出力すれば、セッションのすべてのアプリに通知が届く。rex-workspaces の watcher はこれを使う（`internal/watch/rex.go` の `Notify`）。Rex のドキュメントは代わりに `osascript` を使うが、この方法ではサーバーの Mac にしか表示されない。
- `io.popen` と `os.execute` はエラーを送出する。コマンドは `rex.exec`（サーバーのマシン上）か `rex.exec.session`（セッションのホスト上。非表示のターミナルブロックを経由し、制限時間は既定で 10 秒）で実行する。`rex.exec.start` に `detach = true` を指定すると、action が return した後もプロセスは動き続ける。
- 呼び出しが失敗しても例外は送出されず、`nil, err` が返る。戻り値を確認するか、例外を送出するヘルパーで呼び出しを包む（rex-workspaces の `must`）。
- `rex.client.queue` は、`run` が return した後に、アプリ自身の action（`pane.zoom`、`client.sidebar.toggle`）を実行するようアプリに依頼する。`run` が失敗した場合は破棄する。
- `init.lua` は監視されない。`rex config reload`（ここでは `ctrl+s ctrl+r`）で読み直す。`rex config check` は適用せずに読み込んで問題を報告する。`rex do ~/.config/rex/init.lua --action <name> key=value` は、reload する前にファイル内の action を 1 つ実行する。

### フローティングのレイヤー

Rex はフローティングペインをレイヤーと呼ぶ。action から `rex.session.new_layer` で開く。`bounds` はウィンドウに対する割合で表した `{x, y, w, h}`、`layout` は `rex.layout` のツリーで、`focus = true` を指定するとフォーカスがレイヤーに移る。

```lua
rex.action{
  name = "float_lazygit",
  title = "Lazygit (floating)",
  run = function(ctx)
    rex.session.new_layer{
      bounds = { 0.1, 0.1, 0.8, 0.8 },
      focus = true,
      layout = rex.layout.block{
        flavor = "com.superlogical.terminal.shell",
        options = { command = { "lazygit" } },
      },
    }
  end,
}
```

レイヤーは、プログラムが終了するか `close_layer` を呼ぶと閉じる。`set_layer_state` は、プログラムを動かしたままレイヤーを最小化し、また元に戻すので、1 つの action でツールの表示を切り替えられる。`float_block` は既存のペインをフローティングにし、`resize_layer`、`raise_layer`、`lower_layer` はレイヤーを移動する。フォーカスを失うと閉じるモーダルなレイヤーはない。

## リポジトリを構成する

CLI を持つようになったら、プラグインを専用のリポジトリにする。この構成のための数行の Lua にすぎない間は、[init.lua](../../home/.config/rex/init.lua) に置いておけばよい。rex-workspaces の構成は次のとおりである。

- `lua/<name>/init.lua` は、action を宣言する `setup(opts)` を持つモジュールを返す。モジュール、リポジトリ、CLI は同じ名前にする。action の名前は 1 つの名前空間を共有するので、すべての action はその名前の一部をプレフィックスにする（`workspaces_`）。
- `setup` は CLI のパスを `bin` として受け取り、既定値は PATH 上の名前にするので、インストールする側はストアパスを渡せる。特定の人に固有のもの（どのリポジトリがあるか、`ghq`）は `opts` で渡し、前提にしない。
- Rex なしで動く Lua のテスト: `test/support.lua` が `rex` テーブルの代役になり、`test/run.sh` が本物の CLI を使って一時ディレクトリに対してテストを実行する。PATH には偽の `rex` を置き、稼働中のサーバーに何も届かないようにする。
- パッケージに両方を含む flake: CLI は `bin/`、Lua は `share/<name>/lua/` に置く。

## ここにインストールする

1. [flake.nix](../../flake.nix) に flake を input として追加する。
2. `~/.config/rex/plugins/<name>.lua` にローダーを書き出す `nix/home-manager/tools/<name>.nix` を作る。`init.lua` は手書きでストアパスを書けないので、ローダーがプラグインの `lua/` を `package.path` に追加し、`bin` にストアパスを設定して、モジュールを返す。コピー元は [rex-workspaces.nix](../../nix/home-manager/tools/rex-workspaces.nix) である。
3. [init.lua](../../home/.config/rex/init.lua) で、ローダーがある場合にだけ読み込み、`setup` を呼び出して action をバインドする。これで `.nix` ファイルを削除すればプラグインが取り除かれ、`init.lua` は動き続ける。これは [dependencies.md](../concepts/dependencies.md) が求める性質である。
4. [rex.md](../reference/rex.md) の rex-workspaces の節の隣に、そのプラグインの節を作ってキーを追加する。

switch の後に `rex config check` で確認し、`rex config reload` を実行する。
