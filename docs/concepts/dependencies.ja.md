---
source_sha256: f1cf05717e59427ba0a341e9116be5ced32c1e821305128ab2b271c2ab8176f7
---

# 依存関係

このリポジトリは、ツールのファイルを削除すると何が起きるかが、そのファイルだけから分かるように作ってある。それは次の 3 つの性質で成り立つ。

- 凝集: ツールのファイルを削除すると、そのツールのためのものがすべて消える。
- 疎結合: ツールのファイルを削除しても、ほかは何も壊れない。
- 再現性: 新しい Mac でも同じものができる。

この 3 つは [AGENTS.md](../../AGENTS.md#principles) の原則であり、それを守るためのルールは [where-things-go.md](../reference/where-things-go.md) にある。このページでは、それが成り立つ理由、つまり PATH の検索ではできず Nix ならできることと、ルールがこの形をしている理由を説明する。

## 以前の構成

このリポジトリのツールは、以前から互いに依存してきた。fzf は bat-theme、gcloud の構成の切り替え、enhancd の `cd` が使い、fd は fzf、enhancd、Neovim のファイルピッカーが使う。

以前の構成はどれも、こうした依存を PATH 上の名前として持っていた。`.zshrc` は fzf を使う前に `(( $+commands[fzf] ))` で確認し、zplug の `if:` や afx の `if:` も同じことをしていた。`on:` や `depends-on` は、source する順序を決めるだけだった。PATH 上の名前からは、誰がそのコマンドをインストールしたのか、どのバージョンなのかは分からない。削除すると、それを使っていたものは黙って壊れ、次に使うときに初めて気づく。新しい Mac で入れ忘れた場合も同じである。kubectl を削除しても、エイリアス `k` は残った。

## PATH 上の名前とストア内のパス

Nix はすべてのパッケージを `/nix/store/<hash>-<name>-<version>` にビルドする。ハッシュはビルドに使ったすべて（ソース、依存、ビルド手順）から計算するので、どれか 1 つでも変わればパスが変わり、あるパスの中身は決して変わらない。参照する tzdata だけが違う 2 つの fzf 0.74.4 は、2 つの別々のパスになる。

パッケージは、必要なものを名前ではなくストアパスで参照する。nixpkgs の `bat` は、less のストアパスを PATH の先頭に置いてから本物の bat を実行する小さなスクリプトなので、bat はユーザーの PATH に何があってもその less を見つける。Nix はビルドの各出力を走査して含まれるストアパスを探し、参照として記録する。あるパッケージと、そこから参照をたどって到達するすべてが、そのパッケージの closure である。ガベージコレクションはどこからも参照されていないパスだけを削除するので、ストアパスで持つ依存が、それを使うものより先に消えることはない。

コマンドは今も名前で入力する。home-manager はプロファイル `/etc/profiles/per-user/$USER/bin` を作り、インストールした各パッケージのコマンドへのリンクを置く。PATH に入るのはこのディレクトリ 1 つである。switch はプロファイルを作り直す。追加したパッケージのリンクは増え、削除したパッケージのリンクはなくなり、ストアはそのまま残る。

PATH からの経路と `~` からの経路が、それぞれ何に届くかを示す。

```mermaid
flowchart LR
  subgraph path["PATH"]
    profile["/etc/profiles/per-user/$USER/bin"]
  end
  subgraph store["/nix/store"]
    bat["…-bat-…"]
    fzf["…-fzf-0.74.4"]
    less["…-less-…"]
    human["…-home-manager-files"]
  end
  home["~/.config/zsh/human.zsh"] -- リンク --> human
  profile -- "bin/bat" --> bat
  profile -- "bin/fzf" --> fzf
  bat -- 参照 --> less
  human -- 参照 --> fzf
```

`fzf.nix` を削除してなくなるのは `bin/fzf` の矢印だけである。`human.zsh` が fzf を参照し続けるので、fzf はストアに残り、bat-theme はそれを使い続ける。

## 設定もストアパスになる

home-manager は、生成したファイル（`~/.config/zsh/human.zsh`、`~/.config/git/tools.gitconfig`、生成した設定ファイル）をストアに書き、`~` にリンクする。そのため生成したファイルは、パッケージと同じようにほかのストアパスを参照できる。`.nix` ファイル内の `lib.getExe pkgs.fzf` は fzf のストアパスを表す文字列で、これを生成するファイルに埋め込むと、Nix はそのファイルが fzf を参照していると記録する。

[bat.nix](../../nix/home-manager/tools/bat.nix) は `lib.getExe pkgs.fzf` から得た `${fzf}` を使って `bat-theme` を定義していて、生成された `human.zsh` は PATH を見ずに `/nix/store/…-fzf-0.74.4/bin/fzf` を直接呼ぶ。

| | PATH 上の名前 | ストアパス |
|---|---|---|
| コマンドはあるか | `$+commands` で調べないと分からない | 何かが参照している限り必ずある |
| どれが実行されるか | PATH で最初に見つかるもの | パスが指すもの |
| そのツールのファイルを削除すると | 使う側が黙って壊れる | 使う側は動き続ける |
| 新しい Mac では | 覚えていて入れたものだけ | `flake.lock` から同じパスができる |

## より単純な 2 つの方法ではなくストアパスを使う理由

bat-theme に fzf を使わせるより単純な方法は 2 つあるが、どちらも性質を 1 つ壊す。

1. `fzf` を名前で呼び、インストールは `fzf.nix` に任せる。`fzf.nix` を削除すると bat-theme は壊れ、それでもビルドは通る。疎結合が失われる。
2. `bat.nix` の `home.packages` にも fzf を追加する。bat-theme は動き続けるが、`fzf.nix` を削除しても、bat.nix がインストールした `fzf` が PATH に残る。凝集が失われる。

ストアパスなら両方を保てる。fzf を PATH に置くのは引き続き `fzf.nix` の役目で、bat は fzf が PATH にあるかどうかを気にしない。いくつのファイルが `pkgs.fzf` を参照しても、ストアパスは 1 つで fzf も 1 つである。問題になるのは、fzf を PATH に置く責任をどのファイルが持つかである。

`fzf.nix` を削除してビルドすると、結果を確認できる。プロファイルの `bin/fzf` のリンクと、`fzf.nix` にあったもの（そのオプション、`pskill` 関数）はすべて消える。bat-theme、enhancd のフィルタ、`gcloud-change` はストアの fzf を引き続き実行する。生成したファイルが参照しているので、fzf はストアに残る。

## 依存を持つ 3 つの方法

どの方法を使うかは、相手のツールがどこで実行されるかで決まる。

- パスを埋め込む。Nix が生成する設定に使う。`human.zsh` の関数や変数、プラグインの `zstyle`、生成する設定ファイル（[enhancd.nix](../../nix/home-manager/tools/enhancd.nix) はフィルタと `config.ltsv` に fzf、eza、fd、ghq をパスで書く）、git の設定（[ov.nix](../../nix/home-manager/tools/ov.nix)）が該当する。
- コマンドにする。シェルの状態を変えない関数に使う。`pkgs.writeShellApplication` は、先頭の行で `runtimeInputs` のストアパスを PATH に置くスクリプトをビルドする。nixpkgs の bat が less に対してしているのと同じである。そのためスクリプトは `fzf` を名前で書いても、宣言した fzf を使える。ビルド時には shellcheck も実行する。コマンドは独自のプロセスで動くので、`cd` や `export` を実行する関数はコマンドにできない。[gcloud.nix](../../nix/home-manager/tools/gcloud.nix) の `gcloud-change` はコマンドにした例である。
- プログラムをラップする。多数のコマンドを名前で実行するプログラムに使う。Neovim の LSP の設定、conform、snacks.nvim のピッカーは、手書きの Lua から gopls、jq、fd、rg を PATH で探す。[neovim.nix](../../nix/home-manager/tools/neovim.nix) は、nixpkgs の bat と同じ仕組みの `wrapProgram --suffix PATH` で nvim をラップし、これらのコマンドを nvim の PATH にだけ置く。`jq.nix` や ripgrep の行を削除しても nvim は動き続け、LSP サーバーはユーザーの PATH に入らず、プロジェクトが mise で固定したバージョンが優先される。

## 名前のままにするもの

次の用途は、それぞれ理由があって名前のままにしている。

- macOS の userland（awk、sed など）と git は macOS に付属し、このリポジトリが追加や削除をする範囲の外にあるので、ここの操作で失われることはない。
- 任意の利用は、どちらの場合でも動く。rm.nvim は `executable('gomi')` なら gomi を使い、そうでなければ通常の削除をする。
- 手書きの設定ファイルにはストアパスを書けない。編集し続ける設定（キーバインド、色）は生成せずにリポジトリからリンクするので、編集は switch を待たずにすぐ反映される。そこに名前を書いたツールは、その設定を持つファイルが PATH に置く。これで凝集が保てるのは、そのツールが 付属ツールの場合に限る。gh-dash の設定は delta と lazygit を実行するが、この 2 つは gh-dash のためだけに存在するので、`gh.nix` がインストールし、そのファイルを削除すれば 3 つとも消える。付属ツールでないツールは、それ自身のファイルを削除してもインストールされたままになる。そのため、めったに変えないそうした設定は、代わりにストアパスを使って生成する。eza を実行する gomi のプレビューと enter の ls モジュールがその例である（[gomi.nix](../../nix/home-manager/tools/gomi.nix)、[enter.nix](../../nix/home-manager/tools/enter.nix)）。

## PATH に入る余分なコマンド

パッケージを PATH に置くとそのすべてのコマンドが入り、中には誰も求めていない名前のコマンドまで入れるパッケージがある。`pkgs.gawk` は `bin/awk` もインストールし、これが macOS の BSD awk より先に見つかって、エージェントが書く BSD 構文の動作を変えた。`pkgs.gotools` は約 50 個のコマンドをインストールし、その `bundle` が Ruby の `bundle` を隠した。`pkgs.bashInteractive` は `bin/sh` をインストールし、これが `/bin/sh` より先に見つかった。今はそれぞれ、必要なコマンドだけをリンクする小さなパッケージにしている（[gawk.nix](../../nix/home-manager/tools/gawk.nix)、[go.nix](../../nix/home-manager/tools/go.nix)、[bash.nix](../../nix/home-manager/tools/bash.nix)）。こうした衝突は何かがおかしくなるまで気づかれず、意図して BSD 構文を書くエージェントが最初に影響を受ける。見つけ方と直し方は [maintenance.md](../guides/maintenance.md#when-an-install-replaces-another-command) に書いてある。

## 再現性と、Nix で扱えないもの

`flake.lock` が nixpkgs とほかのすべての input を固定するので、両方の Mac は同じストアパスをビルドする。Nix から入れられないものもある。自身で更新するか `/Applications` に置く必要があるアプリ（Homebrew cask）、App Store のアプリ（mas）、Claude Code（公式インストーラー）、go.nvim が `go install` でインストールするツール、プラグインが実行時に作るリンクである。再現性には、すべてが Nix であることは必要ない。必要なのは、すべてが宣言されていること、それぞれが対象のもののファイルに理由とともに書かれていることである。

宣言せずにインストールしたものは検出できる。switch のたびに、どのファイルも宣言していない Homebrew の cask と brew はアンインストールされる。そのため、手で試した cask は、ホストのファイルから削除した cask と同じように、次の switch で消える。`curl | sh` のインストーラーや `npm install -g` が `~/.local/bin` に置くコマンド、`go install` が `~/go/bin` に置くコマンドは、パッケージ化しない限り宣言する方法がないので、この方法ではアンインストールできない。代わりに switch のたびに、どの `my.knownBins` にも載っていないコマンドの名前を表示する（[modules.md](./modules.md#myknownbins)）。

## 読み込み順

Nix が解決しない依存が 1 種類ある。zsh プラグインを source する順序である。zhist は、widget をラップする fast-syntax-highlighting より前に読み込む必要があり、zsh-abbr は `~/.zsh` の `bindkey -v` より後に読み込む必要がある。各プラグインは自分がどのプラグインの後、または前に読み込まれるかを名前で指定し、home-manager はそれをグラフとして並べ替える。順序を書くのは zplug の `on:` や afx の `depends-on` がしていたことと同じである。変わったのは、各 source 行がストアパスになったので、読み込まれるプラグインは Nix がビルドしたものになること、そしてプラグインでなくなった名前は無視されるので、プラグインのファイルを削除しても何も壊れないことである。
