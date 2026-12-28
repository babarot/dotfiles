---
source_sha256: 891ddee5541619a6fb7c159e9770f6ae1e48677e5800d98e69f870b1e62c8115
---

# Mac のセットアップ

最初の `darwin-rebuild switch` で、このリポジトリが宣言するものがすべてインストールされる。CLI ツール、アプリ（cask、App Store のアプリ、Nix のアプリ）、Homebrew 自体、`$HOME` 内の dotfiles へのリンク、[nix/macos.nix](../../nix/macos.nix) のシステム設定である。このページでは、switch の前の準備、switch、その後に手作業で行うことを説明する。

すでに手作業でセットアップした Mac の場合は、最初の switch の前に [migrate-mac.md](./migrate-mac.md) を読む。

## 1. 最初の switch の前に

### App Store にサインインする

App Store のアプリは switch が [mas](https://github.com/mas-cli/mas) を使ってインストールするので、App Store にサインインしている必要がある。インストールに失敗したアプリは警告が出るだけで、サインインしてからもう一度 switch すればインストールされる。

### Command Line Tools をインストールする

このリポジトリの clone に必要な git が含まれる。

```bash
xcode-select --install
```

### この Mac の GitHub 用の鍵を作る

この鍵は、このリポジトリの clone、private な `agent-skills` input の取得、後でのコミット署名に使う。鍵は Secure Enclave の中で作るので、この Mac の外に出ることはなく、Touch ID を求められることもない。理由は [github-keys.md](../concepts/github-keys.md) にある。`ssh-keygen` が書き出すのは鍵そのものではなく、鍵へのハンドルである。

```bash
sc_auth create-ctk-identity -l ssh -k p-256-ne -t none
mkdir -p -m 700 ~/.ssh && cd ~/.ssh
ssh-keygen -K -w /usr/lib/ssh-keychain.dylib -N ''
mv id_ecdsa_sk_rk_ssh id_ecdsa_sk
mv id_ecdsa_sk_rk_ssh.pub id_ecdsa_sk.pub
pbcopy < id_ecdsa_sk.pub
```

https://github.com/settings/ssh/new で公開鍵を 2 回登録する。1 回は Authentication Key、もう 1 回は Signing Key で、名前はどちらも `<hostname> (Secure Enclave)` にする。仕事用の Mac では、Configure SSO で authentication key を組織の SSO にも承認する。

switch は、github.com 用の鍵を `~/.ssh/config.d/github` に宣言する。`~/.ssh/config` 自体は手書きのままで、最初の `Host` 行より前にこのファイルを読み込む必要がある。新しい Mac にはまだ `~/.ssh/config` がないので、次のコマンドで作る。すでにある場合は、代わりにこの行を先頭に書く。

```bash
printf 'Include config.d/*\n' >> ~/.ssh/config
```

switch までは、ssh は `SSH_SK_PROVIDER` を通してしか鍵を見つけられない。このページの残りの作業に使うターミナルでこの変数を設定し、動くことを確認する。

```console
$ export SSH_SK_PROVIDER=/usr/lib/ssh-keychain.dylib
$ ssh -T git@github.com
Hi babarot! You've successfully authenticated, but GitHub does not provide shell access.
```

### このリポジトリを clone する

パスはこのとおりにする。`$HOME` へのリンクと `darwin-rebuild` のコマンドがこのパスを指している。

```bash
git clone git@github.com:babarot/dotfiles.git ~/src/github.com/babarot/dotfiles
```

### この Mac をホストとして追加する

switch はホスト名で構成を選び、[flake.nix](../../flake.nix) にないホスト名ではエラーで停止する。Nix をインストールする前に確認する。

```bash
scutil --get LocalHostName
```

名前が [AGENTS.md](../../AGENTS.md) のホストの表にあれば、次に進む。なければ、最も近い Mac を元にして追加する。

| この Mac | 元にするホスト |
|---|---|
| 個人用 | `pro23` |
| 仕事用 | `PC-M-2025-026` |

1. `nix/hosts/<base>.nix` を `nix/hosts/<hostname>.nix` にコピーし、`nix/hosts/<base>/` があれば `nix/hosts/<hostname>/` にコピーする。この Mac に不要なものは削除する。
2. この Mac の公開鍵（`~/.ssh/id_ecdsa_sk.pub`）を `nix/hosts/<hostname>/secure-enclave-key.nix` に書く。元のホストにこのファイルがなければ `nix/hosts/PC-M-2025-026/` からコピーし、元のホストの `github-key.nix` は削除する。
3. [flake.nix](../../flake.nix) の `darwinConfigurations` に `"<hostname>" = mkHost "<hostname>";` を追加する。
4. 新しいファイルを `git add` する。Nix は git が追跡しているファイルしか参照しない。
5. [AGENTS.md](../../AGENTS.md) のホストの表にこの Mac を追加する。
6. 最初の switch が成功したら、コミットして push する。

ホストのファイル以外はすべてのホストに適用されるので、新しい Mac には共通の構成がそのまま入る。CI と pre-push フックはホストを `darwinConfigurations` から取得するので、どちらも変更は不要である。

### Nix をインストールする

[Determinate Nix installer](https://github.com/DeterminateSystems/nix-installer) を使う。

```bash
curl -fsSL https://install.determinate.systems/nix | sh -s -- install
```

## 2. 最初の switch

先に自分のユーザーで構成をビルドする。`agent-skills` は自分の鍵を使って SSH で取得するが、root はその鍵を持たない。Nix ストアに入っていれば、`sudo` での実行はそこから見つける。

```bash
nix build "$HOME/src/github.com/babarot/dotfiles#darwinConfigurations.$(scutil --get LocalHostName).system" --no-link
```

次に適用する。`darwin-rebuild` はまだインストールされていないので、`nix run` で実行する。zsh は `#` を glob として扱うので、flake の参照は引用符で囲む。

```bash
sudo /nix/var/nix/profiles/default/bin/nix run 'nix-darwin/master#darwin-rebuild' -- switch --flake ~/src/github.com/babarot/dotfiles
```

> [!NOTE]
> nix-darwin は、既存の `/etc/zshrc`、`/etc/zshenv`、`/etc/bashrc` を `*.before-nix-darwin` として退避する。home-manager は既存のシンボリックリンクを退避しないので、"would be clobbered" と報告されたものを削除して、もう一度実行する。

終わったら Mac を再起動する。Google 日本語入力など、インストールしたものの一部は再起動しないと動かない。再起動後は新しいターミナルを開く。switch まで使っていたシェルは、macOS 標準の zsh である。

## 3. switch の後に

### 古い Mac から履歴を移す

次のファイルを AirDrop で、または古い Mac でリモートログインが有効なら `scp` で、古い Mac からコピーする。シェルの履歴にはトークンが含まれる可能性があるので、gist などのサービスは経由しない。

| ファイル | 内容 |
|---|---|
| `~/.zsh_history` | zsh の履歴 |
| `~/.enhancd/enhancd.log` | [enhancd](https://github.com/babarot/enhancd) のディレクトリ履歴 |
| `~/.claude/vault.db` | Claude Code のセッションを保存した [claude-recall](https://github.com/babarot/claude-recall) のアーカイブ。Claude Code がトランスクリプトを削除したセッションも含む |

```bash
scp <old-mac>.local:.zsh_history ~/.zsh_history
scp <old-mac>.local:.enhancd/enhancd.log ~/.enhancd/enhancd.log
```

アーカイブは Claude Code の実行中に書き込まれる SQLite データベースなので、ファイルそのものではなくスナップショットをコピーする。古い Mac で次を実行する。

```bash
sqlite3 ~/.claude/vault.db ".backup '$HOME/vault.db'"
```

新しい Mac では、先に Claude Code と `recall ui` を終了し、スナップショットを配置してから、新しい Mac にすでにあるセッションを import する。

```bash
rm -f ~/.claude/vault.db-wal ~/.claude/vault.db-shm
mv ~/vault.db ~/.claude/vault.db
recall import
```

これで古い Mac のセッションを読んだり検索したりでき、`c` で新しい claude に呼び戻すこともできる。ただし `claude -r` では再開できない。Claude Code が再開できるのは `~/.claude/projects` のトランスクリプトからだけで、それはコピーしていないためである。

### 手作業で行う macOS の設定

次の設定は [nix/macos.nix](../../nix/macos.nix) で宣言していない。

| 設定 | 方法 |
|---|---|
| Finder のサイドバー | <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/7309a814-3c5f-4a88-8146-ed4f91dbac95"> |
| ディスプレイ | <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/1ff3f3a1-a052-478b-b9da-8c317a6d6030"> |
| Touch ID の指紋 | <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/c61af4f6-4673-48ef-afb8-2c1876e27439"> |
| 入力ソース | システム設定 > キーボード > 入力ソースで Google 日本語入力を追加し、求められたら許可する。<img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/8f3f919e-700e-4d1a-bb8a-dea3eed53822"> |
| Dock の内容 | アプリを手で追加する。 |

入力ソースを `defaults write` や TIS API で有効にしてはならない。macOS が同意を記録するのはシステム設定で入力ソースを追加したときだけなので、ほかの方法で有効にすると、switch のたびに同意を求められる。

### アプリにサインインして設定する

「仕事用」と書いたアプリは仕事用の Mac にだけあり、ほかは両方の Mac にある。

| アプリ | 作業 |
|---|---|
| 1Password | Setup Code でサインインし、外観を設定する。<img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/b2ef6f71-d7a4-4add-8926-3ea838f45cab"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/5472aeeb-2742-40b0-8049-3d1eee1a81bb"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/17dd37b2-2af5-47d2-a252-daecc82ff598"> |
| Google 日本語入力 | 設定: <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/e208b204-1f0b-4bfc-8020-23a9d6bb1761"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/c8b7ae19-744d-462a-8acd-92cb72472e3d"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/f57a6418-8265-4e33-ade5-c68998ce40e1"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/f3fe14cf-6d5b-4d13-a7dc-933740ba49c3"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/86d09068-5b07-4a25-be97-ea912df2901e"> |
| Obsidian | サインインして vault を開き、暗号化パスワードを入力して同期を実行する。[Vimrc Support](https://github.com/esm7/obsidian-vimrc-support) プラグインを有効にし、vimrc をコピーする: `cp ~/src/github.com/babarot/dotfiles/home/.obsidian.vimrc ~/Documents/<vault>/` <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/bd26762b-ccde-49d6-8b54-ec29f9af39b4"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/d5b95ea7-dee9-4995-8704-96c02e6fb77f"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/bd5b1ed9-500c-421a-8669-88f9f0dcb9ff"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/e6972e20-8701-41a6-bb95-fb04bdbb5cc4"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/38c94f78-668d-4c6c-b226-fece9583f3ab"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/9172929a-46ee-4d12-b2eb-7a0a6f421b95"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/5f22ab4c-d7cf-4705-82ae-3cabd32764fb"> |
| Things 3 | Things Cloud を有効にする。<img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/51c58f87-d332-4185-ba4e-1a7db0c61901"> |
| CleanShot X | 設定: <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/5e9b6abd-8a35-43af-9fba-9e9275acc2a8"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/4ce287ea-c36b-4510-9cd7-f9e76be0613a"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/a09beb6d-c6f5-41ae-8c28-ba8b4d0f3ec9"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/e4b55262-ae18-4957-8072-b0ca2894644d"> |
| PopClip | [Base64](https://www.popclip.app/extensions/x/19SiD) と [Translate Tab](https://www.popclip.app/extensions/x/14UeG) の拡張機能をインストールする。<img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/9fca0072-9fee-439c-9185-52aff8d77653"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/b5f685fc-188e-4de9-a06a-1ccc20ab1393"> |
| Spark | サインインする。 |
| Spotify | サインインする。 |
| Hidden Bar | 設定: <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/16f7a3db-7dbc-45c3-a335-805b59363cc0"> |
| Magnet | 設定: <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/2d5c6c14-a429-4ee5-8b4e-8948a4ca3bab"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/605e0be0-6c2a-4876-aa38-9c21209cb6d4"> |
| MeetingBar（仕事用） | 設定: <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/c85a5528-70ce-4df1-8193-129102ab0f32"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/85daebaa-d77c-43bc-b2d1-b956f2f2ecf2"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/5a349124-dbff-40ff-9b8e-7396c0d37ebf"> |
| Paste | 設定: <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/8e3bb2fe-697d-4e59-a88e-a495ff016355"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/95eead1f-6ff9-415d-a1b1-384791df78ca"> |
| Yoink | 設定: <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/b8a6512f-87b3-421b-9d46-20bdbf3305f2"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/54620cec-6b87-41d6-a684-e58428318a2f"> <img width="200" alt="" src="https://github.com/babarot/dotfiles/assets/4442708/ddeeabdb-5fe6-4b73-b06a-8227c50d04e9"> |

## 4. それ以降

変更は次のコマンドで適用する。

```bash
sudo darwin-rebuild switch --flake ~/src/github.com/babarot/dotfiles
```

switch のたびに、どのファイルも宣言していない Homebrew の cask と brew はアンインストールされる。`brew install` で手作業でインストールしたアプリは消えるので、代わりに宣言する（[where-things-go.md](../reference/where-things-go.md)）。

input の更新（`agent-skills` を更新した後は、先に自分のユーザーでビルドする）は [maintenance.md](./maintenance.md#update-flake-inputs) にある。

## 付録: ハードウェア

- HHKB: <https://happyhackingkb.com/jp/download/>、[マニュアル](https://origin.pfultd.com/downloads/hhkb/manual/P3PC-6641-05.pdf)
- Logicool のマウス: https://www.logicool.co.jp/ja-jp/setup/ergosetup/mouse-setup/bluetooth.html
