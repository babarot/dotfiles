---
source_sha256: 4356683ebdbc7d41491ddb14e99ae7e4c8f45bbd260f50892661727db87a1bf3
---

# メンテナンス

この flake を最新に保つための短い手順集である。input の更新、固定した input の引き上げ、switch の失敗や隠れたコマンドへの対処、Skill の出し入れを扱う。パッケージへのパッチは [patch-package.md](./patch-package.md) にある。ファイル内のコメントに書かれている規則は、ここでは繰り返さない。変更の確認と適用は [AGENTS.md](../../AGENTS.md#checking-and-applying-changes) の手順に従い、これもここでは繰り返さない。

## flake input を更新する

```bash
nix flake update           # すべての input
nix flake update babarot   # 自作ツール（babarot/nur-packages）だけ
```

`agent-skills` は、自分の鍵を使って SSH で取得する private リポジトリで、root はその鍵を持たない。更新した後は、`sudo darwin-rebuild` が探す前にソースがストアに入るように、自分のユーザーでビルドする。

```bash
nix flake update agent-skills
nix build ".#darwinConfigurations.$(scutil --get LocalHostName).system" --no-link
```

## nixpkgs を上げた後の push

[.githooks/pre-push](../../.githooks/pre-push) は、Nix ファイルを変更する push の前に、すべての Mac をビルドする。ローカルのストアにほぼすべてが揃っているので、通常はすぐに終わる。nixpkgs が進んだ後は、パッチを当てた Herdr や、ここでソースからビルドするパッケージなど、cache.nixos.org にないものを再ビルドするので、push に時間がかかる。ビルドできない Mac があれば、直してから push し直す。フックは飛ばさない。

## タグに固定した flake input を上げる

crit のように、nixpkgs にないが flake を提供するツールは、[flake.nix](../../flake.nix) でリリースタグに固定した input にしている。input の `url` のタグを変更し、ロックし直す。

```bash
nix flake update crit
```

crit の Claude Code 向け Skill は、同じ固定したソースから取得する（[crit.nix](../../nix/home-manager/tools/crit.nix)）ので、バイナリに追従する。

## switch が失敗したとき

- "would be clobbered": home-manager は既存の通常ファイルを `*.before-hm` として退避するが、シンボリックリンクは退避しない。報告された古いシンボリックリンクを削除して、もう一度 switch する。
- activation script でコマンドが見つからない: activation script は最小限の PATH で実行される（awk や grep はない）。bash の組み込みコマンドかストアパスを使う。

## インストールで別のコマンドが置き換わったとき

パッケージを入れるとそのコマンドがすべて PATH に入り、その中の 1 つが、macOS や別のツールの同じ名前のコマンドを隠すことがある（[dependencies.md](../concepts/dependencies.md#extra-commands-on-path)）。

1. どれが実行されるかを調べる。最初の行のものが使われ、リンク先からどのパッケージのものか分かる。

   ```bash
   whence -ap awk
   readlink -f "$(whence -p awk)"
   ```

2. パッケージに入っているコマンドを一覧し、どれが必要かを決める。

   ```bash
   ls "$(nix build --no-link --print-out-paths '.#darwinConfigurations.pro23.pkgs.gawk^out')/bin"
   ```

3. ツールのファイルで、`home.packages` のパッケージを、必要なコマンドだけをリンクする小さなパッケージに置き換える。どの名前を PATH に入れないためかをコメントに書く。

   ```nix
   home.packages = [
     (pkgs.runCommand "gawk" { } ''
       mkdir -p $out/bin
       ln -s ${pkgs.gawk}/bin/gawk $out/bin/gawk
     '')
   ];
   ```

4. ビルドして switch し、新しいタブを開いて、手順 1 をもう一度実行する。

リンクが参照しているので、パッケージ自体はストアに残る。`pkgs.gawk` をストアパスで使っているほかのものには影響しない。

## home/skills と agent-skills の間で Skill を移す

Skill をどちらのリポジトリに置くかは [where-things-go.md](../reference/where-things-go.md) にある。どちらも `~/.agents/skills` にリンクされ、agent-skills の core プラグインはプレフィックスなしでリンクされる。そのため、同じ名前の Skill が両方にあると、`.agents/skills/<name>` の定義が衝突してビルドが失敗する。どのコミットの時点でも、片方のリポジトリにだけ置く。

agent-skills からこのリポジトリに移す場合:

1. Skill を読み、仕事に由来する内容を取り除き、英語に翻訳する。コピーするのは現在のファイルだけで、履歴はコピーしない。
2. agent-skills から削除し、agent-skills 側で merge する。agent-skills のリリースはまだ merge しない。merge すると、この Mac に Skill が入る前に Claude Code から Skill がなくなる。
3. このリポジトリで `home/skills/<name>` を追加し、同じコミットで `nix flake update agent-skills` を実行してから、[flake input を更新する](#update-flake-inputs)のとおり自分のユーザーでビルドする。
4. 両方の Mac で land して switch してから、agent-skills のリリースを merge する。

このリポジトリから agent-skills に移す場合は逆の順になる。agent-skills に追加してリリースしてから、このリポジトリで `home/skills/<name>` の削除と input の更新を 1 つのコミットにする。
