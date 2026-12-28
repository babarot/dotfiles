---
source_sha256: 0991f49babcb4a49df2ed7a86b697d86ad62b6e08ad23e22b1bac7f7427898dc
---

# gist に書く自作コマンド

自作のコマンドを gist に置いてよいかを判断する基準と、すでにある [deadlink](https://gist.github.com/babarot/5a253e61a992d99a5a5834d092dd25cd)、[repo-cleanup](https://gist.github.com/babarot/c2c3436e248b21ee3c542dc3b8ead46a)、[herdr-worktree-ctl](https://gist.github.com/babarot/d7b198c8e7f26189e46f80e46053ff29) と同じように動くコマンドを書き、テストし、インストールし、変更する手順を説明する。git ホストからファイルを取得する一般的な方法は [install-from-git.md](./install-from-git.md) にあり、このページは自分で書くコマンドを扱う。

## gist にすべきか

gist は、自作スクリプトを置く方法の一つである。次の条件をすべて満たすときに使ってよい。

| 条件 | 理由 | 満たさない場合 |
|---|---|---|
| 落ち着いている: 何をするかとインターフェイスが、数分おきには変わらなくなった | gist は編集するたびに、push、`nix flake update`、switch をしないと反映されない | `~/bin` で形を詰め続ける（[後述の手順](#1-shape-it-in-bin)） |
| 単独で実行するコマンドである | gist に置くのはプログラムである。シェルの状態を変える関数（`cd`、`export`、zle）、source するプラグイン、設定ファイルは当てはまらない | そのツールのファイルに書く関数、プラグイン（[install-from-git.md](./install-from-git.md#a-plugin-that-is-sourced)）、`home/` の設定 |
| 単体で完結する: 必要なのは自身のファイルとテストだけで、このリポジトリからは何も読まない | gist にはディレクトリがなく、独立した input として取得される。このリポジトリは参照できない | リポジトリの中で、それを使うファイルの隣に置く（`herdr/worktree-status.sh`） |
| 公開しても問題ない | ここで使う gist は public である。secret gist でも URL を知っていれば誰でも読め、public にした gist は secret に戻せない | gist には入れない。仕事の名称や認証情報を含むものは、この public リポジトリにも入れない |
| 独自の履歴を持つだけの規模がある（通常はテストがある） | あるツールに属する数行の bash は、そのツールのファイルに直接書いたほうが分かりやすい | 本文を直接書いた `pkgs.writeShellApplication`（`git.nix` の `git-url`） |

リポジトリに置く場合と比べた gist の利点は次のとおりである。スクリプトの履歴が、このリポジトリの履歴とは別になる。Nix のないマシンでも `curl` で取得できる。1 つの gist が 1 つの flake input、`flake.lock` の 1 行になるため、1 つを更新してもほかは動かない。小さなスクリプトを多数集めたリポジトリにすると全体が 1 つの input になり、更新すればすべてが一緒に動く。

代償もある。編集は、push し、`nix flake update <name>` で取り込み、switch するまで反映されない。また gist を削除すると、まだ取得していない Mac ではビルドが失敗する。`flake.lock` はコミットを固定するため、更新するまでこちら側は何も変わらない。

### Nix の定義を置く場所

gist にはスクリプトを置き、このリポジトリの `.nix` ファイルでビルドする。どのファイルに書くかは、ほかのツールと同じく [1 ファイルに 1 ライフサイクル](../reference/where-things-go.md#one-file-one-lifecycle) に従う。

- どのツールにも属さない: 専用の `nix/home-manager/tools/<name>.nix`（[deadlink.nix](../../nix/home-manager/tools/deadlink.nix)、[repo-cleanup.nix](../../nix/home-manager/tools/repo-cleanup.nix)）。
- 1 つのツールのためだけにある（付属ツール。「そのツールを削除しても残すか」の答えが「いいえ」）: そのツールのファイルでビルドする。ツールのファイルを削除すれば一緒に消える（[herdr.nix](../../nix/home-manager/tools/herdr.nix) は herdr-worktree-ctl をビルドする）。
- セットがある主題のためのもの: セットに入れる。
- 片方の Mac だけのもの: `nix/hosts/<host>/<name>.nix`。

## Bash か Deno か

| | Bash | Deno |
|---|---|---|
| 用途 | UI もテストもない短いスクリプト | JSON、表、fzf の選択画面、テストのいずれかがあるもの |
| gist に置くもの | `#!/usr/bin/env bash` で始まる `<name>` | `<name>.ts` と `<name>_test.ts` |
| Nix でのビルド方法 | `pkgs.writeShellApplication` と `builtins.readFile`。ビルド時に shellcheck が実行される | `pkgs.runCommand`: `deno test` の後、`makeWrapper` で `deno run` を包む |
| 例 | deadlink | repo-cleanup、herdr-worktree-ctl |

このページの以降の内容は Deno についてのもので、新しいコマンドは通常 Deno で書く。ファイル名には `.ts` を付ける。filetype の規則がなくても、エディタと `deno` が種類を判別できる。

## 1. ~/bin で形を作る

スクリプトを `~/bin/<name>.ts` に書き、何をするコマンドにするかを決める間はそこから実行する。`~/bin` はこのリポジトリの `home/bin` で、リンクされて PATH に入っている。git は中身をすべて無視するため、誤ってコミットされることはない。deno は `packages.nix` により PATH にある。

```bash
deno run --allow-all ~/bin/<name>.ts list
deno check ~/bin/<name>.ts && deno lint ~/bin/<name>.ts && deno fmt --line-width=120 ~/bin/<name>.ts
```

テストは形が落ち着いてから書く。それまでに書くと、変更のたびに書き直すことになる。

## 2. 規約に沿って書く

書き始める前に [herdr-worktree-ctl.ts](https://gist.github.com/babarot/d7b198c8e7f26189e46f80e46053ff29) を一度読む。ほかのコマンドも同じ作りで、ヘルパーをコピーするところから始めることを想定している。コピーするのは `run`（外部コマンド）、`table` と `width`（桁を揃えた出力）、`pick`、`previewCommand` と `preview`（fzf の選択画面）、`confirm`、`parse` と `main` で、gh を呼び出す場合は [repo-cleanup.ts](https://gist.github.com/babarot/c2c3436e248b21ee3c542dc3b8ead46a) の `ghCommand` も使う。`assert`、`assertEquals`、偽のコマンドは、そのテストファイルから持ってくる。共通する点は次のとおりである。

- ヘッダーコメント: 何をするコマンドかと、読み手が信頼するのに必要な情報（決して触らないもの、実行前に確認すること）を書く。続いて `USAGE` を export する定数として置く。
- import はしない。`jsr:@std` も使わない。実行時に何も取得しないので、`flake.lock` の固定から漏れるものがなく、テストは Nix の sandbox 内でオフラインで動く。小さなヘルパー（`assertEquals`、表の出力）はファイル内に書く。
- 外部コマンドはすべて、`Deno.Command` を使った 1 つのヘルパー `run(cmd, args, input?)` を通す。このヘルパーは終了コードが 0 以外なら例外を投げる（fzf の 1 と 130、つまり何も選ばなかった場合とキャンセルは失敗ではない）。コマンドは名前で実行し、どれが使われるかは wrapper の PATH で決まる（[手順 5](#5-build-it-in-nix)）。
- UI の処理はスクリプトに書かず、そのためのツールに任せる。spinner は `gum spin --show-stdout --show-error -- gh ...` とし、stderr がターミナルのときだけ実行する（gum はパイプにも制御コードを書き込む）。選択画面は fzf を使う。
- fzf の選択画面では、各行の先頭に非表示のキーを置き（`<id>\t<row>`、`--delimiter=\t --with-nth=2`）、fzf の出力から読み戻す。プレビューは、非表示のサブコマンド `__preview <id>` でスクリプト自身を呼び出す。`Deno.execPath()` と `import.meta.filename` を使うので同じ deno と同じファイルが動き、権限はプレビューに必要なものだけにする（herdr-worktree-ctl.ts の `previewCommand`）。
- 変更や削除をする操作は、先に確認する。何が起きるかを警告は赤で表示し、単語（`delete`）の入力を求めて stdin から読む。stdin がターミナルでないと `prompt()` は null を返すためである。`-n`/`--dry-run` は、コマンドを表示するだけで何も確認しない。
- 色を付けるのは、stdout がターミナルで `NO_COLOR` が未設定のときだけにする（`Deno.stdout.isTerminal() && !Deno.noColor`）。fzf のプレビューは stdout がパイプでも色を表示するので、プレビューでは常に色を出力する。
- `parse(args)` は未知の引数に対して例外を投げる。`main(args)` は終了コードを返す: 0、失敗は 1（一括処理では 1 件失敗しても続行し、最後に 1 で終了する）、使い方の誤りは 2。ファイルの末尾は `if (import.meta.main) Deno.exit(await main(Deno.args));` とし、テストから import できるようにする。
- 純粋な関数（解析、整形、判定）は export し、テストから直接呼び出せるようにする。
- 状態を削除または書き換える処理は、実行の直前にその状態を読み直し、選択画面や確認を表示している間に変わったものは飛ばす（herdr-worktree-ctl は Herdr のスペースと `git status` を読み直す）。

## 3. テストを書く

テストは動作を固定する。後の編集で動作が壊れれば、ビルドが失敗する。`<name>_test.ts` は gist の中でスクリプトと並べて置き、相対パスで import する。

- 純粋な関数は直接呼び出す。
- コマンドは実際の形のまま子プロセスとして実行する（`Deno.execPath()` `run --allow-all <script>`）。外部コマンドは、PATH の先頭に置いた一時ディレクトリに偽物を作って差し替える。偽物はフィクスチャ（環境変数か JSON ファイル）から応答し、引数をファイルに記録してテストが読み返せるようにする。fzf の偽物は、環境変数に指定したキーの行を選ぶ。repo-cleanup の偽の gh は、GraphQL のクエリに 1 ページ 2 リポジトリずつ応答するので、ページングもテストできる。
- 本物が軽く、結果が決定的な場合は、偽物を使わず本物を使う。herdr-worktree-ctl のテストは、一時的な `HOME` に実際の git リポジトリと worktree を作る。その際 `GIT_CONFIG_GLOBAL=/dev/null` とし、author と committer は環境変数で設定する。
- テストしないもの: ターミナルでしか見えないもの（spinner、fzf 自体の UI）。これらは手で確認する。

テストは次のように実行する。

```bash
deno test --allow-all ~/bin/<name>_test.ts
```

次に、テストが失敗できることを確かめる。重要な点をいくつかわざと壊し（確認を飛ばす、dry run 中に実行する、フィルタを外す、違う行を選ぶ）、それぞれでテストが失敗するのを確認してから元に戻す。repo-cleanup は、この種の壊し方を 6 通り試して確認した。一度も失敗しないテストは、何も固定していない。

## 4. gist を作る

```bash
cd ~/bin
gh gist create --public -d "<name>: <one line on what it does>" <name>.ts <name>_test.ts
```

説明文はほかの gist と同じ形式にする。コマンド名、コロン、何をするかの順である。次に [flake.nix](../../flake.nix) の gist の input にアルファベット順で追加し、ロックする。

```nix
<name> = {
  url = "git+https://gist.github.com/babarot/<id>.git";
  flake = false;
};
```

```bash
nix flake update <name>
```

## 5. Nix でビルドする

[repo-cleanup.nix](../../nix/home-manager/tools/repo-cleanup.nix) に型がすべて揃っているので、これをコピーして名前を変える。各部分の役割は次のとおりである。

```nix
(pkgs.runCommand "<name>"
  {
    nativeBuildInputs = [
      pkgs.deno
      pkgs.makeWrapper
      # テストが実際に実行するもの（例: pkgs.git）
    ];
  }
  ''
    # sandbox には書き込める HOME がなく、deno は HOME の下にキャッシュする
    export HOME=$TMPDIR DENO_DIR=$TMPDIR/deno
    deno test --allow-all --no-lock ${inputs.<name>}/<name>_test.ts

    makeWrapper ${lib.getExe pkgs.deno} $out/bin/<name> \
      --add-flags "run --no-lock --allow-run=gh,fzf ${inputs.<name>}/<name>.ts" \
      --prefix PATH : ${lib.makeBinPath [ pkgs.gh pkgs.fzf ]}
  '')
```

- テストはビルド中に実行されるので、テストを壊す編集は、どちらの Mac でもビルドできない。
- ストアにあるファイルを `deno run` で実行し、`deno compile` は使わない。Nix はバイナリを strip するため、コンパイルした Deno のバイナリは壊れる。
- `--no-lock`: ロックする import がないので、Deno に `deno.lock` を探させず、書かせもしない。
- `--allow-run` にはコマンドを名前で列挙し、それ以外は入れない。`--allow-read`、`--allow-write`、`--allow-env` は、スクリプトに必要な場合だけ追加する。
- `--prefix PATH` は実行するコマンドを PATH の先頭に置くので、PATH 上の別のものより、ここで固定したバージョンが優先される。`--allow-run` の各コマンドは、ここで指定するか、macOS 標準のもの（git、lsof、trash）である。別のツールのファイルにあるツールは、ここでパッケージとして渡し、PATH にあると仮定しない（[ツール間の依存](../reference/where-things-go.md#dependencies-between-tools)）。付属ツールは、主となるツールを自分のファイルから受け取る（herdr.nix の `herdr`）。
- `.nix` のヘッダーコメントには、コマンドが何をするか、スクリプトが gist にあること、どの input か、`nix flake update <name>` で編集を取り込むことを書く。

続いて両方の Mac をビルドし、ビルドしたコマンドを実行してから land する。

```bash
nix build .#darwinConfigurations.pro23.system --no-link
nix build .#darwinConfigurations.PC-M-2025-026.system --no-link
"$(nix build .#darwinConfigurations.pro23.config.home-manager.users.babarot.home.path --no-link --print-out-paths)/bin/<name>" --help
```

Nix 版が入ったら `~/bin/<name>.ts`（と `_test.ts`）を削除する。`~/bin` は PATH の先頭にあるため、古いコピーが残っていると、ビルドしたコマンドが隠れる。

## 既存のコマンドを変更する

gist の clone を編集して試し、動くようになってから push する。

```bash
gh gist clone <id> /tmp/<name>
cd /tmp/<name>
# 編集してから
deno test --allow-all <name>_test.ts
deno run --allow-all <name>.ts ...
```

何も push せずに、ビルド時のテストと wrapper も含めて Nix でビルドした状態を試すには、input の参照先を clone にしてビルドする。`--override-input` は `flake.lock` を変更しない。また `path:` は、コミットの有無にかかわらずファイルをそのまま使う。

```bash
cd ~/src/github.com/babarot/dotfiles   # またはその worktree
out=$(nix build .#darwinConfigurations.pro23.config.home-manager.users.babarot.home.path \
  --override-input <name> path:/tmp/<name> --no-link --print-out-paths)
"$out/bin/<name>" ...
```

動いたら取り込む。

```bash
cd /tmp/<name> && git commit -am "<what changed>" && git push
cd <dotfiles worktree> && nix flake update <name>
```

両方の Mac をビルドし、`flake.lock` の変更を land して switch する。`.nix` の変更（PATH に追加するコマンド、新しい権限）も必要な場合は、lock の更新と同じコミットに入れる。

## コマンドを削除する

その `.nix` ファイル（またはビルドしているツールのファイル内の該当行）と、`flake.nix` の input を削除し、`nix flake lock` を実行して `flake.lock` から取り除く。gist を削除する場合は、その後にする。古いコミットのままの Mac は、pull するまで gist を取得する。
