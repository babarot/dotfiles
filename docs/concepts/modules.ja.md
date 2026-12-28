---
source_sha256: 61599d94456aee63126f7494cdd3813611f96782f0f5daeaf4df8181da1e40e6
---

# モジュールと my.* オプション

[nix/home-manager/](../../nix/home-manager/) の home-manager モジュールは、`my.*` の下に独自のオプションをいくつか定義している。[where-things-go.md](../reference/where-things-go.md#one-file-one-lifecycle) で説明しているように、`tools/` のツールのファイルがパッケージの隣でシェルの変数、エイリアス、プラグイン、Skill、アプリを設定できるのは、このオプションのおかげである。このページでは、各オプションと、それが Mac に反映されるまでを説明する。

## ツールの import

[default.nix](../../nix/home-manager/default.nix) は、以下のモジュールと `tools/` のすべての `*.nix` ファイルを import する。import するのは `tools/` 直下の `.nix` で終わるファイルだけなので、ツール独自のスクリプトやパッチはそのファイルの隣に置ける。付属ツール用に別のファイルが必要なツールは、`tools/<tool>/` のファイルを自身の `imports` に並べる（herdr.nix）。ツールの追加はファイルの追加で済み、どこかに列挙する必要はない。

片方の Mac だけで使うツールのファイルは `nix/hosts/<host>/` に置く。[flake.nix](../../flake.nix) の `mkHost` は、そのディレクトリ直下のすべての `*.nix` を、default.nix と並べてその Mac の home-manager ユーザーに import する。そのため、`tools/` のファイルと同じように動き、同じ `my.*` オプションを設定できる。ディレクトリがない Mac では、追加の import はない。1 つのファイルに何を置けるか（単独のツール、付属ツールを持つツール、`*.set.nix`、リスト）は [where-things-go.md](../reference/where-things-go.md#one-file-one-lifecycle) に書いてある。

## dotfile のリンク

[dotfiles.nix](../../nix/home-manager/dotfiles.nix) は、`home/` の手書きのファイルを同じ名前で `~` にリンクする。リンクは `mkOutOfStoreSymlink` で作り、Nix ストアではなくリポジトリのチェックアウトを指すので、編集は switch なしで反映される。新しいファイルは、一覧に追加して一度 switch する必要がある。

`~/.config` は `home/.config` 全体へのリンクなので、自分で設定を書き込むツールは、引き続きリポジトリの中に書き込む。home-manager 自体がその中にファイルを書くため、これは `home.file` の項目にはできない。home-manager がリンク先を確認する前に activation script がリンクを作るので、home-manager が生成するファイルはリンクを通ってリポジトリに置かれ、`home/.config/.gitignore` がそれを無視する。`~/.config` が存在し、そのリンクでない場合、switch は停止して退避するよう求める。

## my.env

[env.nix](../../nix/home-manager/env.nix)。AI エージェントを含むすべての zsh が受け取る通常の変数である。値は文字列そのものである。`export` の行として `~/.config/zsh/env.zsh` に書き出し、[.zshenv](../../home/.zshenv) が `is_human` の分岐より前に source する。

エージェントにも必要で、特定の 1 つのツールに属する変数はここに置く。ツールに紐づかないその他の変数（ロケール、`EDITOR`）は `.zshenv` にある。

`PATH` 自体は `.zshenv` に手で書く。その順序は全体で決まるもので、特定のツールのものではないためである。ある 1 つのツールが PATH に必要とするディレクトリ（`~/.krew/bin` にある krew のプラグイン）は、代わりにそのツールの隣の `my.path` に書く。env.zsh は、そのディレクトリが存在すれば末尾に追加するので、手で書いた順序は変わらない。

## my.gitConfig

[git.nix](../../nix/home-manager/git.nix)。ツールに属する git の設定を、セクションごとに書く。`git log` と `git show` のページャーとしての ov や、difftastic を実行するエイリアス `dft` などである。ツールのファイルがコマンドのストアパスを使ってパッケージの隣に書き、`~/.config/git/tools.gitconfig` に書き出す。手書きの [.gitconfig](../../home/.gitconfig) はこのファイルを最後に include するので、これらのツールの名前を書かずに済む。ツールのファイルを削除するとその git の設定も消え、git はデフォルトに戻る。

## my.human

[human.nix](../../nix/home-manager/human.nix)。人だけが使うシェルの UX で、環境変数、エイリアス、zsh プラグイン、自由に書く zsh が該当する。`~/.config/zsh/human.zsh` に書き出し、[.zshrc](../../home/.zshrc) が `is_human` のガードより後で source するので、エージェントはいっさい読み込まない。オプションとその書き出し順は human.nix にある。

プラグインは `after` と `before`（ほかのプラグイン名の一覧）が定める順で source し、home-manager の `lib.hm.dag.topoSort` で DAG として並べ替える。プラグインでない名前は無視するので、プラグインのファイルを削除しても、その前後で読み込むファイルを編集する必要はない。循環があるとビルドは失敗する。制約がないプラグイン同士は、名前順に従う topoSort の順序のままになるので、プラグインは理由のある制約だけを宣言し、理由をそばに書く。手書きの `~/.zsh/[0-9]*.zsh`（キーバインド、エイリアスと関数、setopt、zstyle。数字の接頭辞がないファイルは読み込まない）は、human.nix の `zsh-local` という項目で、ほかのプラグインはこれを基準に位置を決める。zsh-abbr は `bindkey -v` が選ぶキーマップで space をバインドするのでその後に置き、fast-syntax-highlighting は読み込み時点で存在する widget だけをラップするので、その後と widget を定義するすべてのものの後に置く。

abbreviation は `abbr --session` で宣言するので、zsh-abbr のユーザーファイルには保存されず、Nix から削除したものが残り続けることはない。

## my.ai

[ai.nix](../../nix/home-manager/ai.nix)。`my.human` に対応する、AI エージェントだけが使う環境変数とエイリアスである。`~/.config/zsh/ai.zsh` に書き出し、[.zshenv](../../home/.zshenv) が `is_human` が false のときに source するので、人は読み込まない。

したがって各設定の置き場所は、誰が受け取るかによって次の 3 つのどれかになる。

| 受け取る側 | オプション | 読み込む場所 |
|---|---|---|
| 人のみ | `my.human` | `.zshrc`、`is_human` のガードの後 |
| エージェントのみ | `my.ai` | `.zshenv`、`is_human` が false のとき |
| 両方 | `my.env` | `.zshenv`、`is_human` の分岐の前 |

両方が必要とするが形が違う設定は、片方が上書きする共有のオプションにはせず、ツールのファイルの中で `my.human` と `my.ai` に 1 回ずつ、並べて書く。`BAT_PAGER` は人には `less -RF`、エージェントには `cat` である。`rm` はどちらでも `gomi` だが、エージェントにも適用することが判断として読み取れるように、意図して 2 回書いている。

`my.ai` のエイリアスは、エージェントが書くすべてのフラグについて、入力を求めず、出力も変えずに、エージェントが知っているコマンドと同じように動かなければならない。そうすればエージェントはそのコマンドとして使い、違いに気づかない。このオプションを作るきっかけは `rm` → gomi である。gomi は rm のフラグを受け付けて rm と同じように終了し、誤った `rm -rf` はゴミ箱に送られるので、`gomi -b` で元に戻せる。エージェントから見える動作を変えるものは `my.human` に置く。

エイリアスが適用されるのは、zsh が直接実行するコマンドだけである。`xargs rm`、`find -exec rm`、ほかのシェルのスクリプトは引き続き `/bin/rm` を使う。PATH に `rm` を置くと、すべてのスクリプトの削除もゴミ箱に送られるので、これは許容している。

## my.skills

[skills.nix](../../nix/home-manager/skills.nix)。エージェントの Skill のディレクトリ（それぞれ `SKILL.md` を持つ）を、Skill 名ごとに指定する。各ディレクトリは `~/.claude/skills/<name>` と `~/.agents/skills/<name>` の両方にリンクするので、ツールをインストールすればすぐに Claude Code と Codex が使い方を把握する。ツールのファイルはパッケージの隣でこれを設定し、パッケージに付属する Skill を指す。

同じモジュールは、[home/skills/](../../home/skills/) にある公開しても問題のない自作の Skill のディレクトリもすべて追加する。このリンクはストアではなくメインのチェックアウトを指すので、編集がそこに入れば switch なしで反映される（worktree での編集は land した時点で反映される）。新しい Skill には switch が必要である。何をここに置き、何を babarot/agent-skills に置くかは [ai-agents.md](./ai-agents.md#skills) に書いてある。

## my.agentSkills.scopes

[tools/agent-skills.nix](../../nix/home-manager/tools/agent-skills.nix)。非公開の babarot/agent-skills input のうち、どのプラグインを Codex などのエージェント向けに `~/.agents/skills` にリンクするかを指定する。仕事の Skill は、仕事用の Mac のホストのファイルでだけ選ぶ。Skill のディレクトリは 1 つずつリンクするので、`~/.agents/skills` には `my.skills` を含むほかの場所の Skill も置ける。Claude Code はこれらの Skill を、代わりにプラグインのマーケットプレイスから取得する。

## my.herdrPlugins

[tools/herdr/plugins.nix](../../nix/home-manager/tools/herdr/plugins.nix)。herdr.nix が import するので、このオプションは Herdr がある間だけ存在する。Nix でビルドした Herdr プラグインを、プラグイン ID ごとに指定する。

switch のたびに、activation script が各ストアパスに対して `herdr plugin link` を実行する。link はプラグインのディレクトリに書き込まないので、読み取り専用のストアパスで動作し、同じ ID を再び link すると `~/.config/herdr/plugins.json` の古いストアパスが置き換わる。続いて、登録済みのプラグインのうち、ルートが `/nix/store` にあり、ID が `my.herdrPlugins` にもうないものすべてに `herdr plugin unlink` を実行する。手でインストールや link をしたプラグインはそのまま残す。link や unlink に失敗した場合は警告し、switch は止めない。

## my.forkPatches

[fork-patches.nix](../../nix/home-manager/fork-patches.nix)。ローカルのパッチを当ててビルドするパッケージを、パッケージ名ごとに指定する。内容は upstream のソース、パッチファイルのディレクトリ、そのパッチの export 元の fork である。ツールのファイルがパッケージの隣で項目を宣言し、その項目の `patches` を適用する。[.githooks/check-patches](../../.githooks/check-patches) は同じ項目を読み、ファイルを fork の `patches` ブランチと照合する。パッチの作り方と取り込み方は [patch-package.md](../guides/patch-package.md#patch-a-package-from-a-fork-branch) に書いてある。

## my.herdrWorktreeStatus

[tools/herdr/worktree-status.nix](../../nix/home-manager/tools/herdr/worktree-status.nix)。herdr.nix が import するので、このオプションは Herdr がある間だけ存在する。Herdr のサイドバーで worktree のスペースに付ける印を、トークン名ごとに指定する。内容はシェルの条件、その条件を実行するリポジトリ、付ける印である。Mac ごとに `nix/hosts/<host>/` で設定し、Herdr がなくてもその Mac がビルドできるようにガードする。印の用途は [herdr-and-rex.md](./herdr-and-rex.md#what-herdr-is-still-there-for) に書いてある。

## my.masApps

[mas.nix](../../nix/home-manager/mas.nix)。Mac App Store のアプリで、共通のものは [tools/app-store.nix](../../nix/home-manager/tools/app-store.nix) に、そうでないものはホストごとに指定する。switch のたびに、足りないものを `mas` でインストールする。行うのはインストールだけで、バージョンと更新は App Store に任せ、一覧から外したアプリは削除しない。インストールに失敗した場合（多くは App Store に誰もサインインしていないため）、switch は警告して先に進む。

## my.knownBins

[stray-bins.nix](../../nix/home-manager/stray-bins.nix)。Nix の外の何かが、PATH 上のディレクトリに意図して置くコマンドを、`~` 配下のディレクトリごとに指定する。`.local/bin` の `claude`（公式インストーラー、[tools/claude-code.nix](../../nix/home-manager/tools/claude-code.nix) で指定）と、`go/bin` の go.nvim が `go install` する可能性のあるもの（[tools/neovim.nix](../../nix/home-manager/tools/neovim.nix) で指定）である。ディレクトリを指定すると、一覧が空でもそのディレクトリを検査する。

switch のたびに、それらのディレクトリにあるほかのすべてのコマンドについて警告する。`curl | sh` のインストーラーや `npm install -g` は `~/.local/bin` に、`go install` は `~/go/bin` に書き込むが、このリポジトリのどこにもそれは現れない。そうしたコマンドはパッケージ化しないと宣言できないので、Homebrew の cleanup と違って何も削除しない。Nix に移すか、削除するか、そこにあるのが意図どおりなら、それを置くもののファイルの一覧に追加する。
