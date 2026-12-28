---
source_sha256: 7fbdcfb39be6f0a861613c475cc4afb0f92ae3eb4f3ffc18d5657010b3aa7916
---

# 手作業で設定した Mac の移行

手作業で（または以前の afx/Brewfile の構成で）セットアップした Mac では、[setup-mac.md](./setup-mac.md#2-the-first-switch) の最初の switch の妨げになるものがいくつかある。switch の前にこれらを片付けてから、そのページの手順を通常どおり進める。

- 公式スクリプトでインストールした Homebrew: 最初の switch で nix-homebrew が引き継ぐ（`autoMigrate`）。`/opt/homebrew` の Homebrew リポジトリは置き換えられ、インストール済みの formula、cask、tap は残る。
- Homebrew を使わずにインストールしたベンダー製アプリ: `brew bundle` は上書きを拒否する。先に `brew install --cask --adopt <cask>` で Homebrew の管理下に置く。インストール済みのバージョンが異なる場合は `brew install --cask --force <cask>` を使う（設定は `~/Library` に残る）。"Operation not permitted" で失敗する場合は、システム設定 > プライバシーとセキュリティで、ターミナルに「アプリの管理」の権限を与える。
- afx が残したシンボリックリンク（例: `~/.tmux/plugins/tpm`）と、`gh extension install` でインストールした拡張機能: home-manager はこれらを退避しないので、switch の前に削除する。
- `/Applications` から Nix に移るアプリ: 古いアプリは終了してからゴミ箱に移す。ゴミ箱の中で動き続けているコピーは、プロファイルをロックしたままにする（Spotify は黒いウィンドウしか表示しなかった）。
- 古い Homebrew の formula: `HOMEBREW_NO_AUTOREMOVE=1` を付けてアンインストールし、依存パッケージを削除する前に `brew autoremove --dry-run` を確認する。信頼していない tap の formula は `brew leaves` に表示されず、その tap への `brew untap` は失敗する。代わりに `$(brew --repository)/Library/Taps/<owner>/homebrew-<repo>` を削除する。
- Homebrew でインストールした mise: mise が Nix から入った後に `mise reshim --force` を実行し、shim が削除済みのバイナリを指さないようにする。
- switch の後は、新しいターミナルのタブから Claude Code（とほかのエージェント）を再起動する。起動元のタブの PATH を引き継いだままになっている。
