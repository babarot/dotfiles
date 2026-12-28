---
source_sha256: 09693444cae67fd82b80c228e2a5abbad4bc451b8d06ecbffee6cd32b1765c08
---

# やめたもの

このリポジトリで試したり使ったりしてやめたものと、その理由をまとめる。誤って元に戻さないための記録である。やめたものにはコメントを書けるファイルが残らないので、ここに書く。

それ以外のことには、それぞれ書く場所がある。今あるものの理由はそのすぐ横のコメントに、エージェントが守るルールは [AGENTS.md](../../AGENTS.md) に書き、全体の履歴は `git log` にある。各項目には、やめたものの代わりになったものと、コミット（括弧内）を記す。

## パッケージ

- afx、Brewfile、Makefile: flake に置き換えた。Homebrew 自体は nix-homebrew でインストールする（既存のインストールは `autoMigrate` が引き継いだ）。（[a53df59](https://github.com/babarot/dotfiles/commit/a53df59)、[754339f](https://github.com/babarot/dotfiles/commit/754339f)、[1282eb4](https://github.com/babarot/dotfiles/commit/1282eb4)、[52ac4c2](https://github.com/babarot/dotfiles/commit/52ac4c2)）
- 自作ツールに使っていた `go install`、afx、tap: 代わりに GoReleaser で babarot/nur-packages にリリースする。（[5dacc8e](https://github.com/babarot/dotfiles/commit/5dacc8e)、[087b476](https://github.com/babarot/dotfiles/commit/087b476)、[8d39f04](https://github.com/babarot/dotfiles/commit/8d39f04)、[f6ceea1](https://github.com/babarot/dotfiles/commit/f6ceea1)）
- Rosetta で動いていた `/usr/local/go`: arm64 版の Go は Nix から入れる。（[2b4aabd](https://github.com/babarot/dotfiles/commit/2b4aabd)）
- nixpkgs の Spotify、Obsidian、TablePlus: どのパッケージも `codesign --verify --deep --strict` に失敗し、Spotify は黒いウィンドウしか表示しなかったので、cask にした。IINA と Equinox はやめた。（[0810eef](https://github.com/babarot/dotfiles/commit/0810eef)、[39830a6](https://github.com/babarot/dotfiles/commit/39830a6)、[3fdbf2a](https://github.com/babarot/dotfiles/commit/3fdbf2a)、[532863d](https://github.com/babarot/dotfiles/commit/532863d)）
- 宣言していない cask や brew を Homebrew に残したままにする設定（`cleanup = "none"`）: ホストのファイルから消した cask や、`brew install` で試した cask が、ずっと残った。今は宣言していないものを switch でアンインストールする。（[f348e27](https://github.com/babarot/dotfiles/commit/f348e27)）
- Rust と、グローバルの bun と yarn: 使わなくなったか、使っている唯一のプロジェクトに移した。（[863cebe](https://github.com/babarot/dotfiles/commit/863cebe)、[51f7c5c](https://github.com/babarot/dotfiles/commit/51f7c5c)）
- Herdr と gh-news の手作りのパッチファイルと、fork の独自ブランチからビルドして nur-packages にリリースしていた mo: パッチは fork の `patches` ブランチのコミットにし、`git format-patch` で書き出す。手作りの diff は内容が重複し、リリースのたびに作り直す必要があった。rebase ならコミットがそのまま引き継がれる。mo の fork のブランチには、変更に加えて、取り消した実験やリリースのコミットが混ざっていた。（[67a9973](https://github.com/babarot/dotfiles/commit/67a9973)、[bfd854c](https://github.com/babarot/dotfiles/commit/bfd854c)、[d13681f](https://github.com/babarot/dotfiles/commit/d13681f)、[f3b72d8](https://github.com/babarot/dotfiles/commit/f3b72d8)、[861c87e](https://github.com/babarot/dotfiles/commit/861c87e)）

## レイアウト

- `make install`: dotfiles は home-manager がリンクする。リンク先は今もリポジトリである。（[1e957f1](https://github.com/babarot/dotfiles/commit/1e957f1)）
- リポジトリのルートに置いていた dotfiles: `home/` の下に移した。（[a31cf20](https://github.com/babarot/dotfiles/commit/a31cf20)、[1feb641](https://github.com/babarot/dotfiles/commit/1feb641)）
- `nix/home`: `nix/home-manager` に改名した。これとルートの `home/` がどちらも "home" という名前で、別のものを指していたからである。（[f498323](https://github.com/babarot/dotfiles/commit/f498323)）
- 両方の Mac 向けの `kubectl.nix` と、仕事用の Mac のホストのファイルに散らばった Kubernetes の行、そして krew と別に置いた krew の `my.path`: 仕事用の Mac の `kubernetes.set.nix` 1 つにまとめた。セットは当初グループ（`<subject>.group.nix`）、リストはカタログと呼んでいたが、どの名前からもツールのまとまりだと分かるように、種類の名前を変えた。
- 片方の Mac だけのツールのパッケージを、その設定と別にホストのファイルに書く形: 片方の Mac だけのツールのファイルは `nix/hosts/<host>/` に置く。
- `home/bin` に置いた、形が固まったスクリプト: コマンド名が PATH 上で解決されたものをそのまま、チェックもなしに実行していた。今は `runtimeInputs` を指定した `writeShellApplication` にし、`home/bin` はまだ形を整えている途中のスクリプトだけに使う。
- リポジトリ全体のツリーを載せた `docs/reference/structure.md`: `ls` と各ファイル冒頭のコメントで同じことが分かるので、AGENTS.md には一覧では分からないことだけを残す。
- セットアップガイドに載せていた「システム設定」のスクリーンショット: 実際の設定とずれていた。設定は `nix/macos.nix` で宣言する。（[50b7b6d](https://github.com/babarot/dotfiles/commit/50b7b6d)）

## シェル

- `.zprofile`: `.zshenv` の古いコピーで、ログインシェルが後から読み込むため、`~/bin` と Homebrew が Nix より前に来て、エージェントにも `EDITOR=vim` が設定され、`git commit` が固まることがあった。（[a454b98](https://github.com/babarot/dotfiles/commit/a454b98)）
- zsh のプラグインの順序を番号で決める方式: 番号からはプラグインの位置は分かるが理由は分からず、何もチェックしていなかった。今はプラグインが、どれの後、どれの前に読み込むかを名前で指定する。理由のある制約だけを書いたところ、fast-syntax-highlighting が `~/.zsh` より先に読み込まれていて、入力中に何もハイライトされていなかったと分かった。
- zsh-abbr の省略形をユーザーファイルに保存する方式: Nix から削除した省略形が読み込まれ続けた。今は `--session` を付けて宣言する。（[a9b6fda](https://github.com/babarot/dotfiles/commit/a9b6fda)）
- 手で管理していた `~/.zsh/Completion` の補完（2013 年の `_docker`、compose v1 など）: 一覧にしたコマンドについて carapace を使う。（[d5cc8f6](https://github.com/babarot/dotfiles/commit/d5cc8f6)）

## エディタ

- mason と nvim-treesitter: サーバーとパーサーは Nix から入れる。nvim-treesitter はアーカイブされ、mason-lspconfig のハンドラは何の通知もなく無視されていた。（[9dec4a1](https://github.com/babarot/dotfiles/commit/9dec4a1)、[cd84813](https://github.com/babarot/dotfiles/commit/cd84813)）
- go.nvim の、すべてをインストールするビルドステップ（`~/bin` に入るそのツールが、Nix の gopls と golangci-lint を隠した）と、その後に試した、キーが使うものを初回の使用時に go.nvim にインストールさせる方式（新しい Mac には何も入っていなかった）: これらのツールは `neovim.nix` で nvim の PATH に入れる。（[f9ce075](https://github.com/babarot/dotfiles/commit/f9ce075)、[ae181c2](https://github.com/babarot/dotfiles/commit/ae181c2)）
- wilder.nvim、barbecue.nvim、diffview.nvim など、今の Neovim の機能でまかなえるか、誰もメンテナンスしていないプラグイン: この見直しは `nvim-plugin-audit` の Skill で繰り返す。（[6ba4481](https://github.com/babarot/dotfiles/commit/6ba4481)、[88cfd22](https://github.com/babarot/dotfiles/commit/88cfd22)、[3da640f](https://github.com/babarot/dotfiles/commit/3da640f)、[eaca215](https://github.com/babarot/dotfiles/commit/eaca215)、[0fa024e](https://github.com/babarot/dotfiles/commit/0fa024e)）
- バッファごとのディレクトリへの `:lcd`: cwd をプロジェクトのルートのままにして、ピッカーとターミナルからプロジェクト全体が見えるようにする。（[3450737](https://github.com/babarot/dotfiles/commit/3450737)）
- Zed（中で Claude Code と Codex を動かすために両方の Mac で試した）: 編集は引き続き Herdr 内の Neovim でする。（[ce6df8a](https://github.com/babarot/dotfiles/commit/ce6df8a)、[12777d1](https://github.com/babarot/dotfiles/commit/12777d1)）

## ターミナルとエージェント

- tmux: Ghostty の中で動かす Herdr が、`ctrl+s` のプレフィックスと `prefix+o` を引き継いだ。tmux の設定と tpm は後で削除した。cmux は仕事用の Mac から外した。（[54f2dbf](https://github.com/babarot/dotfiles/commit/54f2dbf)、[98aac8c](https://github.com/babarot/dotfiles/commit/98aac8c)、[3c32ab9](https://github.com/babarot/dotfiles/commit/3c32ab9)、[66dbc86](https://github.com/babarot/dotfiles/commit/66dbc86)）
- Rex でエージェントの横の diff のペインに使っていた rexdiff（[rednafi/rexdiff](https://github.com/rednafi/rexdiff)。herdr-reviewr から役割を引き継いでいた）: [rexiew](../../nix/home-manager/tools/rexiew.nix) に置き換えた。同じ用途の自作プログラムで、rexdiff を参考にして書いた。rexdiff は nixpkgs より新しい Go を使ってここでソースからビルドし、ローダーもここで書いていた。rexiew は Rex モジュールをパッケージに含んだ状態で、ビルド済みのものが nur-packages から来る。（[d60f54a](https://github.com/babarot/dotfiles/commit/d60f54a)）
- main-drift フック（ブランチの下で origin/main が進んだことを Claude に知らせる）: 5 秒のタイムアウトを超えることが多く、drift を一度も報告しなかった。（[8d22ee7](https://github.com/babarot/dotfiles/commit/8d22ee7)、[7ef2478](https://github.com/babarot/dotfiles/commit/7ef2478)）
- herdr-activity のサイドバーの行（各セッションの最新のツール呼び出しを表示する）: 役に立つよりもノイズになった。その前には、フックからブランチを報告する方式をやめて、Herdr にパッチを当てる方式にした。（[7027b39](https://github.com/babarot/dotfiles/commit/7027b39)、[44e84f7](https://github.com/babarot/dotfiles/commit/44e84f7)、[bfd854c](https://github.com/babarot/dotfiles/commit/bfd854c)、[b37be02](https://github.com/babarot/dotfiles/commit/b37be02)）
- `settings.json` での Claude Code のモデルの固定: デフォルトのモデルを使う。（[c4c1926](https://github.com/babarot/dotfiles/commit/c4c1926)）
- 両方の Mac の GitHub の鍵を 1Password の SSH エージェントに持たせる方式: 画面の前に誰もいないときにエージェントがするコミットと push が、承認ダイアログと自動ロックですべて止まった。また、共有の保管庫を通じて、もう一方の Mac の鍵も GitHub に提示された。今は個人用の Mac は鍵をディスクに、仕事用の Mac は Secure Enclave に置く（[github-keys.md](../concepts/github-keys.md)）。（[5d665b9](https://github.com/babarot/dotfiles/commit/5d665b9)、[a945a48](https://github.com/babarot/dotfiles/commit/a945a48)、[b36cc0b](https://github.com/babarot/dotfiles/commit/b36cc0b)）

## CI とフック

- CI ですべての Mac をビルドする方式: まっさらなランナーが push のたびに全部ビルドし直していた（12〜17 分）。CI は評価だけをし、ビルドは pre-push フックがローカルのストアを使って実行する。（[a1c790f](https://github.com/babarot/dotfiles/commit/a1c790f)、[d164444](https://github.com/babarot/dotfiles/commit/d164444)）
- agent-skills のスタブを置いていた `ci/` ディレクトリ: CI のジョブがスタブを作る。（[306f592](https://github.com/babarot/dotfiles/commit/306f592)）
