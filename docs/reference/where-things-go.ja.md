---
source_sha256: 28028879761a0db8380cd9b0ac094fd465d1d143c6716cf35b1c386c2a641e9c
---

# 何をどこに置くか

追加、移動、削除をするときのために、種類ごとの宣言場所と、あるツールのファイルが別のツールを使う方法をまとめる。背景にある原則は [AGENTS.md](../../AGENTS.md#principles) に、Nix でその原則が守られる理由は [dependencies.md](../concepts/dependencies.md) にある。

## 1 ファイルに 1 ライフサイクル

ツールのファイル（`nix/home-manager/tools/` か `nix/hosts/<host>/` の `*.nix`）は、1 つのライフサイクル、つまり一緒に追加し一緒に削除するものをまとめて持つ。ファイルを追加すると中身がすべてインストール、設定され、ファイルを削除するとそれがすべて消え、まだ必要なものは何も消えない。どのファイルも、次の 4 種類のいずれかである。

| 種類 | ファイル名 | 中身 | 例 |
|---|---|---|---|
| 単独のツール | `<tool>.nix` | 1 つのツールとその設定 | `eza.nix`、`gomi.nix` |
| 付属ツールを持つツール | `<main tool>.nix` | 主となるツールとその設定、およびそのツールのためだけにある付属ツール | `gh.nix`（gh-dash が使う delta と lazygit）、`neovim.nix`（LSP サーバーとフォーマッタ）、`go.nix`（goimports） |
| セット | `<subject>.set.nix` | ツールの外にある 1 つの対象（自分が扱うシステムやプラットフォーム）のために一緒に使うツール群。主となるツールはない。ファイルを削除するとすべて消える | `nix/hosts/PC-M-2025-026/kubernetes.set.nix` |
| リスト | 固定の名前 | 設定のないツールやアプリを、1 行に 1 つ、アルファベット順に並べる。各行が独立した単位で（行を消すとそのツールだけが消える）、ファイルは並べる場所にすぎない | `packages.nix`、`apps.nix`、`app-store.nix` |

ツールの置き場所は次の順で決める。

1. その対象のセットがあるか。`ls nix/home-manager/tools/*.set.nix nix/hosts/*/*.set.nix` で一覧する。ツールがその対象のためのものなら、セットに追加する。セットの横に専用のファイルを作らない（`kubernetes.set.nix` の横に `stern.nix` を置かない）。
2. 1 つの主となるツールのためだけに存在するか。「主となるツールを削除したら、これを残すか」と問う。残さないなら付属ツールなので、主となるツールのファイルに入れる。
3. それ以外は独立したツールである。設定があれば専用のファイル（単独のツール）にし、なければ `packages.nix`（リスト）の 1 行にする。

セットは、1 つの対象に結び付いたツールだけのためのもので、判定の問いは「<subject> の仕事をやめたら、これらは全部同時に要らなくなるか」である。種類が同じだけのツールは、いくつあってもセットにしない。リンター、フォーマッタ、JSON/YAML ツール、「Go のツール」、git のヘルパー、クラウドの CLI などである。これらは 1 つずつ追加し、1 つずつやめるものなので、まとめたファイルを作ると、そのファイルを削除したときに使っているツールまで消え、各ツールの設定もツール名ではない名前の下に隠れてしまう。1 ツール 1 ファイルにするか、`packages.nix` の行にする。

nixpkgs のパッケージを追加する前に、目的のツールと同じものかを確認する。別のものを指す名前がいくつかある（`yq` は Python 版なので `yq-go` を使う。`mmv` は itchyny のものではないので `mmv-go` を使う。`pup`、`ktop`、`kubesec`、`gist` も違う）。

## 種類別の置き場所

| 対象 | 置き場所 |
|---|---|
| 新しく手書きする dotfile | ~ での名前で `home/` に置き、`nix/home-manager/dotfiles.nix` に列挙する（ツール固有の dotfile は、Claude Code のものを `claude-code.nix` でするように、`nix/home-manager/tools/<tool>.nix` からリンクする） |
| シェルの設定がない CLI ツール | `nix/home-manager/tools/packages.nix`（リスト、アルファベット順） |
| エイリアス、シェル関数、env、zsh フックがある CLI ツール | 専用の `nix/home-manager/tools/<tool>.nix` に置き、設定は `my.human` の下に書く。ツールを中心にした関数（fzf を使うピッカーなど）は、そのツールのファイルに入れる。シェルの状態を変えない関数（`cd`、`export`、zle がない）は、代わりにコマンドにしてもよい。`home.packages` の `pkgs.writeShellApplication` にし、実行するものを `runtimeInputs` に指定する（`gcloud.nix` の `gcloud-change` と `gcloud-login`）。人専用のラッパーや、同名のラッパー（`codex.nix` の `codex`）は関数のままにする。付属ツールは主となるツールのファイルに、セットがある対象のツールはそのセットに入れる（[1 ファイルに 1 ライフサイクル](#one-file-one-lifecycle)） |
| 自作のスクリプト | 形が固まったもの: 属するツールのファイルの `home.packages` に `pkgs.writeShellApplication` で書き（`git.nix` の `git-url`、`vim.nix` の `tovim`）、実行するものを `runtimeInputs` に指定する。どのツールにも属さなければ専用の `<script>.nix` にする。固まったスクリプトは gist に置いてもよく、その input から読み込み、本来入るはずのファイル、つまり専用のファイル（`deadlink.nix`、`repo-cleanup.nix`）か、付属ツールなら主となるツールのファイル（`herdr.nix` の herdr-worktree-ctl）でビルドする。gist に置いてよい条件と方法は [gist-cli.md](../guides/gist-cli.md) にある。`home/bin`（`~/bin`、PATH 上）は、まだ形を整えている途中のスクリプトだけに使い、固まったら Nix に移す |
| あるツールの設定の中で使う別のツール（`bat-theme` の fzf、enhancd のフィルタの eza） | PATH を通さず、ストアパスで指定する（[ツール間の依存](#dependencies-between-tools)） |
| どのツールにも結び付かないエイリアスや関数 | 既存の `home/.zsh/NN_*.zsh` か、数字のプレフィックスを付けた新しいファイル（読み込むのは `[0-9]*.zsh` だけ。手書きで人専用。`my.human` のプラグイン `zsh-local` として読み込む） |
| 片方の Mac だけのツール | 設定があるか、パッケージが 2 つ以上なら（セットを含む）`nix/hosts/<host>/<name>.nix`、そうでなければ `nix/hosts/<host>.nix` の 1 行（[1 ファイルに 1 ライフサイクル](#one-file-one-lifecycle)） |
| 片方の Mac だけのアプリ、cask、brew | `nix/hosts/<host>.nix` |
| zsh のプラグイン | `my.human.plugins.<name>` に `src`、`file`、ほかのプラグイン名を指定する `after`/`before` を書く（手書きの `~/.zsh` は `zsh-local`）。`after`/`before` は順序に理由があるときだけ指定し、理由を横のコメントに書く |
| エージェントにも必要な変数（GOPATH など） | ツールの `nix/home-manager/tools/<tool>.nix` の `my.env`。`~/.config/zsh/env.zsh` に出力され、`.zshenv` が source する |
| ツールを実行する git の設定（ページャー、diff のエイリアス） | ツールのファイルの `my.gitConfig` にストアパスで書く（`ov.nix`、`difftastic.nix`）。`~/.config/git/tools.gitconfig` に出力され、`home/.gitconfig` が include する |
| 1 つのツールが PATH に必要とするディレクトリ（`~/.krew/bin` など） | そのツールの横の `my.path`。`env.zsh` で、ディレクトリがある場合に限り PATH の末尾に追加する |
| エージェントだけに与える設定（`BAT_PAGER=cat` や、`rm` → gomi のように、エージェントが知っているコマンド名で使うエイリアス） | ツールの `nix/home-manager/tools/<tool>.nix` の `my.ai`。`~/.config/zsh/ai.zsh` に出力され、`is_human` でなければ `.zshenv` が source する |
| PATH の順序と、ツールに結び付かない env（EDITOR、ロケール） | `.zshenv` の、`is_human` の分岐より前か外 |
| 自己更新せず、`codesign --verify --deep --strict` に通る GUI アプリ | `nix/home-manager/tools/apps.nix`（リスト） |
| 自己更新する、`/Applications` やシステムコンポーネントが必要、または nixpkgs では codesign に失敗する GUI アプリ | `nix/homebrew.nix`（またはホストのファイル）の cask |
| macOS の「システム設定」（Dock、Finder、トラックパッドなど） | `nix/macos.nix` に、macOS のデフォルトと異なる値だけを書く。キーは先に `defaults read` で確認する |
| Mac App Store のアプリ | `nix/home-manager/tools/app-store.nix`（リスト）か、ホストのファイルの `my.masApps`。ID は `mas list` で調べる |
| babarot 自作のツール | GoReleaser の `nix` publisher（または c-c-statusline のワークフロー）で babarot/nur-packages にリリースし、`inputs.babarot.packages.<system>.<name>` で参照する |
| nixpkgs にないが flake を提供しているサードパーティのツール | リリースタグに固定した flake input（`crit` を参照） |
| nixpkgs にない zsh プラグインやソース | `flake = false` を付けた flake input（[install-from-git.md](../guides/install-from-git.md)） |
| サードパーティの Homebrew tap | `homebrew.brews` / `homebrew.casks` に `owner/tap/name` の完全な形で書く。nix-darwin が各エントリに `trusted: true` を付ける |
| 新しいドキュメント | 読者が求めるものに応じて `docs/guides/`、`docs/concepts/`、`docs/reference/` のいずれか（[docs/README.md](../README.md) を参照）。コードやそのコメントにすでにあることは重複して書かない |
| プロジェクトごとの言語やツールのバージョン | このリポジトリではなく、プロジェクトの `mise.toml` |
| 公式インストーラー、`go install`、プラグインが `~/.local/bin` や `~/go/bin` に置くコマンド | 置くツールの横の `my.knownBins`（claude、codex、copilot、go.nvim の `go install`、reviewr のリンク）。どのエントリにもないコマンドがそこにあると、switch のたびに警告する |
| リリースが頻繁なコーディングエージェントの CLI（Claude Code、Codex、Copilot CLI） | 最新リリースを追えるように、nixpkgs からは入れない。ツールのファイルが、コマンドが `~/.local/bin` にない場合に限り公式インストーラーを実行する（`claude-code.nix`、`codex.nix`、`copilot.nix`）。Claude Code と Copilot CLI は自分で更新する。`codex.nix` は `codex update` を実行する launchd エージェントを追加する |
| Neovim の LSP サーバー、フォーマッタ、プラグインが呼び出すツール（snacks.nvim 向けの fd、rg）、treesitter のパーサー | `nix/home-manager/tools/neovim.nix`（サーバー、フォーマッタ、ツールは `tools` リストに書き、nvim 専用の PATH に入る。言語は `languages` リスト）。mason や `:TSInstall` は使わない |
| パッケージへのローカルパッチ | [パッチを提案する前に](../guides/patch-package.md#before-proposing-a-patch) の手順を踏んでからにする。fork の `babarot/<name>` の `patches` ブランチのコミットにして `nix/home-manager/tools/<name>/` に書き出し、パッケージの横で `my.forkPatches.<name>` として宣言する。パッチファイルは編集しない（[patch-package.md](../guides/patch-package.md#patch-a-package-from-a-fork-branch)） |
| ツールに付属する Agent Skill | パッケージの横の `my.skills.<name> = <dir with SKILL.md>`（`nix/home-manager/skills.nix` が `~/.claude/skills` と `~/.agents/skills` にリンクする） |
| 1 つのツールがあるときだけ意味を持つ Claude Code のルール（Skill のターミナル操作を Rex や Herdr でどうするか） | そのツールのファイルの `home.file.".claude/rules/<name>.md".text`（`rex.nix`、`herdr/terminal-rule.nix`）。ツールを削除するとルールも消える。どのツールにも結び付かない全セッション向けのルールは `home/.claude/rules/<name>.md` に置き、`claude-code.nix` からリンクする（操作そのものを定める `terminal.md`） |
| サードパーティの Agent Skill | 提供するツールがあればそのツールのファイル（`oh-my-mermaid.nix`: CLI は Nix でパッケージ化し、Skill は同じソースから取り、`setup` コマンドは実行しない）。単独の Skill は `nix/home-manager/tools/<name>.nix` を作り、固定したリビジョンで取得して `my.skills` に入れる（`natural-japanese.nix`）。ファイル名は選んだ単位に合わせる。複数の Skill があるリポジトリから 1 つを選んだ場合は専用のファイルと pin を持ち（`show-me.nix`）、リポジトリを丸ごと取り込んで一括で更新する場合はリポジトリ名にする（`agent-skills.nix`）。`npx skills add` やツールのインストーラーは使わない。Skill はエージェントへの指示になるので、追加やリビジョン更新の前に中身を読む |
| 公開しても安全で汎用的な、自作の Agent Skill | `home/skills/<name>/SKILL.md`（`nix/home-manager/skills.nix` が各ディレクトリを `~/.claude/skills` と `~/.agents/skills` にリンクする）。ここは試用の場ではなく本来の置き場所で、公開でき、仕事にも個人の環境にも依存しない Skill（worktree、レビュー、PR、計画などの一般的な開発）を置く。このリポジトリは公開なので英語で書く。編集はメインのチェックアウトに入った時点で反映される（リンク先がそこなので、worktree での編集は land してから反映される）。`metadata.category` を付ける。使える値は [nix/skills-policy](../../nix/skills-policy/policy/category.rego) にあり、frontmatter もそこで検査する。category は、docs サイトでその Skill が載る節にもなる（[_site/README.md](../_site/README.md#sidebar)） |
| 非公開にする必要があるか、特定の文脈でしか意味を持たない、自作の Agent Skill | babarot/agent-skills（非公開、SSH で取得）。仕事の Skill（`work`）、自分の文章の書き方とそのデータに基づく Skill（`writing`）、NAS などの個人の環境に結び付いた Skill を置く。上の行の条件のどちらかを満たさない Skill はここに置く。2 つのリポジトリ間の移し方は [maintenance.md](../guides/maintenance.md#move-a-skill-between-homeskills-and-agent-skills) にある |
| Codex などのエージェント向けの Agent Skill | babarot/agent-skills（非公開、SSH で取得）を、`nix/home-manager/tools/agent-skills.nix` が `~/.agents/skills` にリンクする。プラグインは `my.agentSkills.scopes` で選ぶ（`work` は仕事用の Mac だけ）。Claude Code は代わりにプラグインのマーケットプレイスを使い、両方の Mac で work プラグインを有効にする（`home/.claude/settings.json` は共有である）。これらの Skill が実行するツールも agent-skills で定義し（そこの `nix/`）、同じファイルがインストールするので、何のツールかは非公開のままになる |

## セット

- 名前: 対象名の後、`.nix` の前に `.set` を付ける。`kubernetes.set.nix` とし、`kubernetes.nix` にはしない。この印がないと、一覧したときに同名のツールのファイルに見える（nixpkgs には実際に `kubernetes` パッケージがある）。対象名順に並ぶように、印は後ろに付ける。
- ファイルの冒頭には、何のためのセットか、どの Mac に入るか、その対象の新しいツールはここに追加することを、コメントで書く。
- セットは 1 つのファイルで、ツールごとのファイルを置くディレクトリにはしない。セットで共有する設定（abbreviation、ラッパーのリンク、`my.path`）は、パッケージの横に書く。セットが読み込むスクリプトは、tools/ でツール用のスクリプトを置くのと同じように、横の `<subject>/` ディレクトリに置く。import されるのはディレクトリ直下の `*.nix` だけである。
- ツールは必ず 1 つのファイルだけに置く。別の対象でも使うツールや、単独でも使うツールは、専用のファイルにする。
- 付属ツールを持つツールのファイルには印を付けない。主となるツールの名前で中身が分かる。
- 専用のファイルが欲しくなるほど大きい付属ツール（ソースからビルドするプラグイン、オプションを持つ launchd エージェント）は `tools/<tool>/` に置き、ツールのファイルの `imports` に列挙する（`herdr.nix`）。import するのはそのツールのファイルだけなので、削除すればすべて消える。これらのオプションを設定するホストのファイルは、`options.my ? <option>` で保護する（`nix/hosts/pro23/herdr-devstack.nix`）。

## 片方の Mac か両方か

ファイルの置き場所は、どの Mac に入れるかで決まる。

| どの Mac | 置き場所 | 読み込み元 |
|---|---|---|
| 両方 | `nix/home-manager/tools/<name>.nix` | `nix/home-manager/default.nix`（そのディレクトリのすべての `*.nix`） |
| 片方で、ツールやセットに設定（`my.*`、ラッパーのリンク）があるか、パッケージが 2 つ以上 | `nix/hosts/<host>/<name>.nix`（tools/ のファイルと同じ形の home-manager モジュール） | `flake.nix` の `mkHost`（そのディレクトリ直下のすべての `*.nix` を、その Mac だけに読み込む） |
| 片方で、設定のないパッケージ 1 つ | `nix/hosts/<host>.nix` の `home.packages` の 1 行 | ホストのファイル自体 |

片方の Mac だけの cask、brew、App Store のアプリは `nix/hosts/<host>.nix` に置く。これは nix-darwin モジュールだが、`nix/hosts/<host>/` のファイルは home-manager モジュールなので、これらを持てない。

## ツール間の依存

ファイルの `home.packages` には、そのファイルのツールと付属ツールだけを入れる。それ以外のツールを実行するときはストアパスで指定し、方法は実行する場所によって変わる。

| 実行する場所 | 方法 | 例 |
|---|---|---|
| Nix が出力する設定: `my.human.init`、`my.env`、`my.gitConfig`、生成する設定ファイル | `lib.getExe pkgs.<tool>` を埋め込む | `bat.nix`（bat-theme の fzf）、`enhancd.nix`、`ov.nix` |
| シェルの状態を変えないシェル関数（`cd`、`export`、zle がない） | コマンドにする: `pkgs.writeShellApplication` を使い、ツールを `runtimeInputs` に指定する | `gcloud.nix` の `gcloud-change` |
| ほかのツールを名前で実行するプログラム（エディタ、プラグインのホスト） | ラップする: `symlinkJoin` + `wrapProgram --suffix PATH : ${lib.makeBinPath [ ... ]}`。suffix にするのは、プロジェクトが mise で固定したバージョンが優先されるようにするため | `neovim.nix` |
| 付属ツールではないツールの名前を書いた、手書きの設定ファイル | めったに編集しないなら、ツールのファイルでストアパスを使って設定を生成する。よく編集するなら、プログラムをラップする | `gomi.nix`、`enter.nix` |

- 依存の解決に、ツールを素の名前で呼び出したり（そのツールのファイルを削除すると壊れる）、自分の `home.packages` にツールを追加したり（そのツールのファイルを削除しても消えなくなる）しない。
- 手書きか生成か: いろいろ試し続ける設定（キーバインド、色）は `home/` に手書きで置き、リポジトリからリンクして、switch なしで編集が反映されるようにする。この方法ではストアパスを書けない。めったに変えず、ほかのツールを実行する設定は、そのツールのファイルで生成する。
- 名前で実行してよいのは次のものだけである。macOS の userland と git（このリポジトリの何も削除しない）。手書きの設定で名前を指定し、主となるツールのファイルが PATH に入れる付属ツール（gh-dash の delta と lazygit を入れる `gh.nix`）。`$+commands[...]` や `executable()` で保護した任意の利用（rm.nvim の gomi）。
- PATH には、意図したコマンドだけを入れる。パッケージを追加する前に、その `bin/` を一覧する（`ls "$(nix build --no-link --print-out-paths '.#darwinConfigurations.pro23.pkgs.<pkg>^out')/bin"`）。何かを隠す名前（gawk の `awk`、bashInteractive の `sh`、gotools の `bundle`）が含まれる場合は、`runCommand` で必要なコマンドだけをリンクする（`gawk.nix`、`bash.nix`、`go.nix`）。
- zsh プラグイン間の読み込み順は `after` と `before` で宣言し（上の zsh プラグインの行）、推測しない。プラグインではない名前は無視されるので、あるプラグインのファイルを削除しても何も壊れない。
- あるツールに別のツールを実行させる変更は、次の手順で確認する。worktree で相手のツールのファイルを削除し、ビルドして、生成されたファイル（home-manager の generation の `home-files/.config/zsh/human.zsh` と、生成した設定ファイル）にそのツールの素の名前がないかを読み、ファイルを元に戻す。

## home/.config の未追跡ファイル

`~/.config` はこのリポジトリへのリンクなので、ツールがそこに書き込んだものは、`home/.config` の未追跡ファイルとして現れる。どうするかはファイルの正体で決める。

| ファイル | 見分け方 | 対応 |
|---|---|---|
| home-manager が生成したもの | `/nix/store` へのシンボリックリンク | `home/.config/.gitignore` で無視する。設定はツールのファイルにある |
| 手で編集する設定 | 自分が変更する通常のファイル | 追跡する |
| ツールが初回実行時に書き出すテンプレート | デフォルト値をコメントアウトして並べた通常のファイル | 追跡する。設定を変える場所になる |
| ツールの状態や認証情報 | ツールの実行中に書き換わる、またはトークンを含む | `home/.config/.gitignore` で無視し、何が書き込むかをコメントに書く（wrangler のものなどのトークンは絶対にコミットしない） |
