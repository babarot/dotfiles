---
source_sha256: df8a7a1001fc9f85faba4970e0d5c2652ba627cf69bee808bd5ecc83eccd0dbc
---

# AI エージェント

Claude Code、Codex などのコーディングエージェントをこのマシンにどう組み込んでいるかを説明する。入手元、設定と Skill を読む場所、switch がエージェント向けに書き出すものを扱う。Rex のセッション、worktree のタブ、レビュー、land という日々の流れは [workflow.md](./workflow.md) に、以下で使う `my.*` オプションは [modules.md](./modules.md) に書いてある。

## 一覧

| エージェント | インストール方法 | 設定 | Skill |
|---|---|---|---|
| Claude Code | 公式インストーラー、`~/.local/bin/claude` | `~/.claude/`（ファイルを `home/.claude/` からリンク） | `~/.claude/skills`、プラグインのマーケットプレイス |
| Codex | 公式インストーラー、`~/.local/bin/codex` | `~/.codex/`。`home/.codex/` からリンクするのは `AGENTS.md` だけ | `~/.agents/skills` |
| `~/.agents/skills` を読むその他のエージェント | ツールごと | ここでは管理しない | `~/.agents/skills` |

## Claude Code

Claude Code は自身で更新するため、nixpkgs からは入れない。[claude-code.nix](../../nix/home-manager/tools/claude-code.nix) は、新しい Mac のように `~/.local/bin/claude` がないときに限り、activation 中に公式インストーラーを実行する。

ユーザー設定は [home/.claude/](../../home/.claude) に置き、ファイルを 1 つずつ `~/.claude` にリンクしている（一覧は [claude-code.nix](../../nix/home-manager/tools/claude-code.nix) にある）。Claude Code は `settings.json` に自分で書き込む（`/config`、プラグイン、権限）ので、リンク先は Nix ストアではなくこのリポジトリである。その編集は git の差分として現れ、これは想定どおりである。

Claude Code は、非公開の Skill を `settings.json` にプラグインのマーケットプレイスとして追加した babarot/agent-skills から、公開の Skill を `~/.claude/skills` にリンクした `home/skills/` から読み込む。また、Herdr のペインで動くと自力では IDE を見つけられないため、起動時に Neovim（claudecode.nvim）に接続する。

### claude-recall

[claude-recall.nix](../../nix/home-manager/tools/claude-recall.nix) は claude-recall（`recall`）をインストールする。過去のエージェントのセッションを保管し、TUI、CLI、MCP から探し出せるツールである。パッケージには Claude Code のプラグインが含まれていて、`~/.claude/skills` にリンクするとその場で読み込まれる。そのためプラグインは常にバイナリと一致し、`settings.json` のマーケットプレイスやフックは要らない。Codex には `recall` の Skill だけを `~/.agents/skills` に入れる。

## Codex

[codex.nix](../../nix/home-manager/tools/codex.nix) は Claude Code と同じく公式インストーラーで Codex をインストールするので、固定した nixpkgs ではなく最新のリリースに追従する。activation がインストーラーを実行するのは `~/.local/bin/codex` がないときだけである。Codex は自身では更新しないため、launchd agent がログイン時と毎日 `codex update` を実行し、ログを `~/.local/state/codex-update.log` に残す。

同じファイルで Codex をシェル関数に包んでいる。Codex はコマンドを Seatbelt サンドボックス内で実行し、そこからは Keychain を読めないため、`gh` はトークンを取得できない。このラッパーは、Codex の起動時に `gh auth token` の結果を `GH_TOKEN` として渡す。ラッパーは `my.human` で定義しているので、人のシェルにしか存在しない。

Codex のグローバル指示である `~/.codex/AGENTS.md` は [home/.codex/AGENTS.md](../../home/.codex/AGENTS.md) へのリンクである。`~/.codex/config.toml` は、Herdr の連携が追加する部分を除いて、このリポジトリでは管理しない。Codex がこのファイルを書き換えるうえ、信頼済みプロジェクトの一覧に仕事のリポジトリ名が含まれるためである。

ChatGPT アカウントの Codex の設定が有効になっていると、Codex はコミットに `Co-authored-by: Codex` トレーラーを付ける。この設定はローカルのファイルではなくアカウント側にあり、Codex が受け取る指示は、帰属表示を無効にする他の指示を無視するよう求めているため、`AGENTS.md` では無効にできない。

## GitHub Copilot CLI

両方の Mac に入れている。[copilot.nix](../../nix/home-manager/tools/copilot.nix) は公式インストーラーでインストールし、`~/.copilot/copilot-instructions.md` と `~/.copilot/settings.json` を [home/.copilot/](../../home/.copilot) にリンクする。Copilot は `settings.json` に自分で書き込む（`/config`、`/settings`）ので、Claude Code と同じく、その編集は git の差分として現れる。そこに指定した `includeCoAuthoredBy: false` により、`Co-authored-by` トレーラーは付かなくなる。ログイン情報と信頼済みフォルダは `~/.copilot/config.json` に残り、このファイルは管理しない。

## Skill

エージェントの Skill の供給元は 4 つある。

| 供給元 | 宣言する場所 | リンク先 |
|---|---|---|
| [babarot/agent-skills](https://github.com/babarot/agent-skills)（非公開、SSH 経由の flake input） | [agent-skills.nix](../../nix/home-manager/tools/agent-skills.nix) | `~/.agents/skills`。Claude Code は代わりにマーケットプレイスを使う |
| ツールに付属する Skill（crit、herdr、hunk、tuicr など） | ツールのファイルの `my.skills` | `~/.claude/skills` と `~/.agents/skills` |
| 公開しても問題のない自作の Skill | [home/skills/](../../home/skills) | `~/.claude/skills` と `~/.agents/skills`。リンク先はリポジトリ |
| claude-recall のプラグイン | [claude-recall.nix](../../nix/home-manager/tools/claude-recall.nix) | `~/.claude/skills`（プラグイン）、`~/.agents/skills`（Skill のみ） |

自作の Skill は、公開できるかどうかで置き場所を分けている。`home/skills/` には、公開でき、かつ仕事にも個人の非公開の環境にも依存しないものを置く。それ以外（仕事、自分の文体、非公開のインフラ）は babarot/agent-skills に置く。どちらのリポジトリに置くかは [where-things-go.md](../reference/where-things-go.md) に、移し方は [maintenance.md](../guides/maintenance.md#move-a-skill-between-homeskills-and-agent-skills) に書いてある。

babarot/agent-skills はプラグインに分かれていて、どれをリンクするかは Mac ごとに選ぶ（[modules.md](./modules.md#myagentskillsscopes)）。更新するには、先に自分のユーザーでビルドする必要がある。[maintenance.md](../guides/maintenance.md#update-flake-inputs) を参照。

ツールの Skill は、固定したパッケージかソースから取るため、Skill は常にそれが説明するバイナリと一致する。ホストごとに調整することもできる。例えば [pro23.nix](../../nix/hosts/pro23.nix) では、agent-browser が Chrome 拡張機能の役割を奪わないように調整している。

依頼されたときだけ実行する Skill には、その指定を 2 か所に書く。Claude Code 向けに `SKILL.md` の `disable-model-invocation`、Codex 向けに `agents/openai.yaml` の `allow_implicit_invocation` である。

`nvim-plugin-audit` のようなこのリポジトリ専用の Skill は [.claude/skills/](../../.claude/skills) に置き、`~` にはリンクしない。

## Rex と Herdr

エージェントは Rex で動かす。どの Claude Code のセッションも、どこで動いていても、全セッションで読み込むルールから Rex について同じ理解を得る。そのルールはユーザーが Rex でどう作業するかを伝えるもので、[rex-workspaces.nix](../../nix/home-manager/tools/rex-workspaces.nix) が用意する。[settings.json](../../home/.claude/settings.json) にある Rex の SessionStart フックは、Rex のペインで動くエージェントに自分の居場所を伝え、[rex.nix](../../nix/home-manager/tools/rex.nix) の rex Skill は Rex の操作方法を伝える。このフックは、エージェントがセッション名を変えないようにもしている（[workflow.md](./workflow.md#a-session-per-repository)）。Skill がユーザーの画面に何かを出すときは `~/.claude/rules/terminal.md` のターミナル操作を使い、Rex では `terminal-rex.md` の指示どおりに実行する。全体は [rex.md](../reference/rex.md#what-agents-are-told) にまとめてある。

Herdr は今もセットアップしてあり（[herdr-and-rex.md](./herdr-and-rex.md)）、その連携も残している。[herdr.nix](../../nix/home-manager/tools/herdr.nix) は switch のたびに Herdr の Claude Code と Codex の連携を再インストールするので、Herdr はサーバーの再起動後にエージェントの会話を再開できる。この連携は各エージェントの設定（このリポジトリの `home/.claude/settings.json` を含む）にフックを追加するが、そのフックは Herdr の外では何もしない。

## シェル

エージェントは自分と同じ zsh でコマンドを実行するので、シェルは標準では素の状態にしている。`.zshenv` がシェルを使っているのが人かどうかを判定し、`.zshrc` はエージェントの場合そこで処理を打ち切る。Claude Code は起動元のターミナルの PATH を復元するため、エージェントに必要な PATH の項目はすべて `.zshenv` で設定する。PATH を変えた後は、新しいタブから Claude Code を起動し直す。ログインシェルが読むのは `.zshenv` と `.zshrc` だけで、`.zprofile` は意図して置いていない。エイリアスのうち 1 つは、意図してエージェントにも適用している。`rm` は `my.ai`（[modules.md](./modules.md#myai)）によってエージェントでも gomi になり、誤って削除しても復元できる。`my.ai` のエイリアスは、エージェントが書くすべてのフラグについて、エージェントが知っているコマンドと同じように動かなければならない。エージェントは bash も書くが、zsh ではそれがエラーを出さずに壊れる。そのため `.zshrc` は、打ち切る前にエージェント向けに `sh_word_split` と `no_nomatch` を有効にする。これで、引用符のない `$var` は単語に分割され、`nixpkgs#foo` のようなマッチしない glob はそのまま渡される。Claude Code は `zsh -i` のスナップショットを通じて、これらのオプションをすべてのコマンドに引き継ぐ。zsh スクリプトは `.zshrc` を読まず、zsh 本来の規則で動く。エージェントは BSD の構文（`sed -i ''`、`stat -f`）を書くので、macOS の BSD userland を PATH に残し、GNU のツールは別の名前（`timeout`、`gsed`）でだけ使えるようにしている。シェルがどのファイルをどの順に読むかは [shell.md](./shell.md) に書いてある。

## AGENTS.md

リポジトリのルートにある [AGENTS.md](../../AGENTS.md) は、このリポジトリで作業するすべてのエージェントの入口である。原則、両方の Mac 向けに変更を確認して適用する方法、作業の種類ごとに先に読むドキュメントを書いている。このリポジトリには `CLAUDE.md` がないので、Claude Code は AGENTS.md を読む。全プロジェクト共通の個人的な指示は `home/.claude/CLAUDE.md` にあり、`~/.claude/CLAUDE.md` にリンクしている。片方の Mac だけに必要な指示は `home/.claude/rules/<host>.md` にあり、その Mac のホストのファイルが `~/.claude/rules/` にリンクする。
