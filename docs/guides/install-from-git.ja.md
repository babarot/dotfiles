---
source_sha256: a712e8a6356675796d6e5ed4208e9d006a1351e9e45f6a585f3a99033b04099f
---

# git や gist からのインストール

nixpkgs にないファイル（source する zsh プラグインや、コマンドとして実行するスクリプト）を、公開元から直接インストールする方法を説明する。手順は GitHub、gist、GitLab、そのほかの git ホストで同じで、違うのは input の URL だけである。Go や Rust のプロジェクトをソースからビルドするのは別の作業で、ここでは扱わない。

何をどこで宣言するかは [where-things-go.md](../reference/where-things-go.md) にあり、変更の確認と適用は [AGENTS.md](../../AGENTS.md#checking-and-applying-changes) に従う。例では架空の名前として、リポジトリ `someone/zsh-foo` と gist `0123456789abcdef0123456789abcdef` を使う。

## ソースを flake input として追加する

[flake.nix](../../flake.nix) の、nixpkgs にないほかの zsh プラグインの隣に、`flake = false` を付けた input を追加する。Nix はリポジトリをただのファイルとして取得し、`flake.lock` がコミットを固定するので、upstream に push があっても、更新するまでこちら側は何も変わらない。

| ホスト | `url` |
|---|---|
| GitHub | `github:someone/zsh-foo` |
| gist | `git+https://gist.github.com/0123456789abcdef0123456789abcdef.git` |
| GitLab | `gitlab:someone/zsh-foo` |
| そのほかの git ホスト | `git+https://host/path/repo.git` |

gist は git リポジトリなので `git+https` で取得する。`github:` の形式は使えない。

```nix
zsh-foo = {
  url = "github:someone/zsh-foo";
  flake = false;
};
foo = {
  url = "git+https://gist.github.com/0123456789abcdef0123456789abcdef.git";
  flake = false;
};
```

新しい input をロックする。

```bash
nix flake update zsh-foo
```

これで、どのツールのファイルからも `inputs.zsh-foo` でファイルを参照できる。中のどのファイルを使うかは、次のように使い方によって決まる。

## source するプラグイン

source するファイルを指定するツールのファイル `nix/home-manager/tools/zsh-foo.nix` を書く。

```nix
{ inputs, ... }:
{
  my.human.plugins.zsh-foo = {
    src = inputs.zsh-foo;
    file = "zsh-foo.plugin.zsh";
  };
}
```

このプラグインは `~/.config/zsh/human.zsh` から、人が使うシェルだけで source される。`after` や `before` は、別のプラグインとの前後関係が必要な場合だけ、理由をコメントに書いて追加する（[modules.md](../concepts/modules.md#myhuman)）。実例は [enhancd.nix](../../nix/home-manager/tools/enhancd.nix) にある。

追加する前に、プラグインが定義する名前（関数、エイリアス、キーバインド、変数）が、すでにあるものと衝突しないことを確認する。すべてのプラグインは同じシェルに読み込まれるので、同じ名前の定義が 2 つあると後に読み込まれたほうが有効になる。また、エイリアスは同じ名前の関数より先に展開されるため、その関数は呼ばれなくなる。定義済みのものは `whence -a <name>` と `bindkey | grep <key>` で確認できる。

## コマンドとして実行するスクリプト

PATH 上のディレクトリにダウンロードして `chmod 755` するのではなく、Nix にコマンドをビルドさせる。bash スクリプトは `pkgs.writeShellApplication` を使う。

```nix
{ inputs, pkgs, ... }:
{
  home.packages = [
    (pkgs.writeShellApplication {
      name = "foo";
      # foo が名前で実行するコマンド
      runtimeInputs = [
        pkgs.fzf
        pkgs.jq
      ];
      text = builtins.readFile "${inputs.foo}/foo.sh";
    })
  ];
}
```

`runtimeInputs` は、これらのコマンドを `foo` の中の PATH にだけ追加するので、`fzf.nix` や `jq.nix` を削除しても `foo` は壊れない（[ツール間の依存](../reference/where-things-go.md#dependencies-between-tools)）。スクリプト自身の shebang の行はコメントになり、`writeShellApplication` が別の shebang を書く。

`writeShellApplication` は、ビルド時にスクリプトを shellcheck で検査し、`errexit`、`nounset`、`pipefail` を有効にして実行する。スクリプトを変更したくない場合は、次の方法がある。

- 出た警告は `excludeShellChecks = [ "SC2086" ];` で除外するか、`checkPhase = "";` で検査を無効にする
- 未設定の変数が空になることや、失敗したコマンドで停止しないことに依存しているスクリプトは、`bashOptions = [ ];` でこれらのオプションなしで実行する

ほかの言語（Python、zsh など）のスクリプトは、そのままコピーし、shebang をストアに向け、実行するコマンドを PATH に追加する。

```nix
(pkgs.runCommand "foo"
  {
    nativeBuildInputs = [ pkgs.makeWrapper ];
    # shebang が指すもの。patchShebangs はここから探す
    buildInputs = [ pkgs.python3 ];
  }
  ''
    install -Dm755 ${inputs.foo}/foo.py $out/bin/foo
    patchShebangs --host $out/bin
    wrapProgram $out/bin/foo --prefix PATH : ${pkgs.lib.makeBinPath [ pkgs.jq ]}
  ''
)
```

`runCommand` は shebang を自動では書き換えないので、`patchShebangs` を明示的に呼び出す。これで `#!/usr/bin/env python3` はストアの python になる。

スクリプトは専用の `<name>.nix` に書くか、そのスクリプトが役立つツールのファイルに書く。gist から読み込む実例は [deadlink.nix](../../nix/home-manager/tools/deadlink.nix) にある。

## 自作のスクリプトを gist に置く

自作のスクリプトを gist に置いてよい条件と、書き方、テスト、変更の方法は [gist-cli.md](./gist-cli.md) にある。

## 更新する

```bash
nix flake update zsh-foo
```

input が upstream の最新コミットに進む。`flake.lock` の差分を確認し、通常どおりビルドする。ツールのファイルと input を削除すれば、完全に取り除ける。
