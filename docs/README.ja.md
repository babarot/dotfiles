---
source_sha256: 8d7000673f3bd74482ec00924eb610ba195075f00f435d443dd89e818848affd
---

# ドキュメント

ドキュメントは読み手の目的で分けている。[Diátaxis](https://diataxis.fr/) を 3 種類に絞ったものである。

| フォルダ | 読み手がしたいこと | 見分け方 |
|---|---|---|
| [guides/](./guides) | 手順を追って何かをやり遂げる | タイトルが「〜する方法」になる |
| [concepts/](./concepts) | ある部分の仕組みと理由を理解する | 説明が中心で、追う手順がない |
| [reference/](./reference) | 何かを調べる | 通読せず、必要なときに引く |

ページを追加するときのルール:

- 上の見分け方でフォルダを選ぶ。2 つのフォルダが必要なページは、2 つのページである。
- guide は 1 本につき 1 つの作業にする。そうするとファイル名の並びが目次として読める。
- コードやそのコメントにすでに書いてあることは繰り返さず、ファイルにリンクする。写しは同期し続ける必要があり、同期が途切れると嘘になる。
- 階層は 1 段にとどめる。[AGENTS.md](../AGENTS.md) にはどの作業にも必要なルールを置き、特定の種類の作業にしか要らない表や手順はここに置いて、AGENTS.md のその作業を始める箇所からリンクする。
- ページをサイトのサイドバーに足す。サイドバーは主題で分かれている（[_site/README.md](./_site/README.md#sidebar)）。足すまでビルドは失敗する。
- ページには、隣に日本語訳（`x.md` に対する `x.ja.md`）を置く。英語版を変えたら、同じコミットで訳とその `source_sha256` も直す（[_site/README.md](./_site/README.md#translations)）。

## ガイド

- [setup-mac.md](./guides/setup-mac.md): 新しい Mac をセットアップする
- [migrate-mac.md](./guides/migrate-mac.md): 手作業でセットアップした Mac をこの flake に移行する
- [install-from-git.md](./guides/install-from-git.md): git リポジトリや gist から zsh プラグインやスクリプトをインストールする
- [gist-cli.md](./guides/gist-cli.md): 自作のコマンドを gist に置いてよいか判断し、書き、テストし、変更する
- [rex-plugin.md](./guides/rex-plugin.md): Rex 向けのものをプラグインにすべきか判断し、Lua と CLI に分け、ここにインストールする
- [maintenance.md](./guides/maintenance.md): input を更新する、switch の失敗や隠れたコマンドに対処する、Skill をリポジトリ間で移す
- [patch-package.md](./guides/patch-package.md): パッチが必要かを判断する、fork でパッチを作る、新しいリリースに追従する

## 仕組み

- [dependencies.md](./concepts/dependencies.md): ツールのファイルを削除すると、そのツールのものがすべて消え、ほかは何も壊れない理由（凝集、疎結合、再現性）
- [workflow.md](./concepts/workflow.md): リポジトリごとの Rex セッション、worktree ごとのタブ、別のリポジトリへの作業の引き渡し、レビュー、land
- [herdr-and-rex.md](./concepts/herdr-and-rex.md): 作業が Rex に移った今も Herdr を何のために残しているか、両者の何が何に対応するか
- [modules.md](./concepts/modules.md): `my.*` オプションと、それが Mac に反映されるまで
- [shell.md](./concepts/shell.md): zsh が読むファイルとその順序、人と AI エージェントで分かれる箇所
- [ai-agents.md](./concepts/ai-agents.md): Claude Code、Codex とその Skill の組み込み方
- [github-keys.md](./concepts/github-keys.md): 各 Mac が GitHub への認証とコミットの署名に使う鍵、その置き場所、何も確認を求めてこない理由

## リファレンス

- [where-things-go.md](./reference/where-things-go.md): 各種のものを宣言する場所（ツール、セット、アプリ、設定、Skill、パッチ）
- [dropped.md](./reference/dropped.md): 試した、または使っていたがやめたものと、その理由。復活させないための記録
- [herdr.md](./reference/herdr.md): Rex と併せて残している Herdr の設定。ペイン、タブ、スペース、コピーモードのキー、スペースを切り替えるコマンド、Herdr とその付属ツールに当てているパッチ
- [rex.md](./reference/rex.md): Rex の設定。キー、rex-workspaces、rexiew、それらの上に作った Skill
