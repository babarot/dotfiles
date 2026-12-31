---
source_sha256: 71f2df6e328e30a6e586b1cb33e77f311dd250f35e9ffd37cc215bc515a7c6ae
---

# ワークフロー

日々の作業の進め方を説明する。変更ごとに、リポジトリの Rex セッションのタブに専用の git worktree を用意し、その中でエージェント（Claude Code、Codex）が作業し、自分は横のペインで差分を読み、ブランチを main に land する。構成要素は [rex.nix](../../nix/home-manager/tools/rex.nix)、その周辺のプラグイン（[rex-workspaces.nix](../../nix/home-manager/tools/rex-workspaces.nix)、[rexiew.nix](../../nix/home-manager/tools/rexiew.nix)）、[init.lua](../../home/.config/rex/init.lua) である。キーは [rex.md](../reference/rex.md) にある。

Herdr は今もセットアップしてあり動くが、作業は Rex で行う。Herdr を何のために残しているかと、その用語が Rex の何に対応するかは [herdr-and-rex.md](./herdr-and-rex.md) に書いてある。

## リポジトリごとのセッション

各リポジトリには `owner/repo` という名前の Rex セッションが 1 つあり、開いたままにしておく。最初のタブはメインのチェックアウトのシェルで、pull、land、調べものに使う。変更は、その横の worktree のタブで行う。`cmd+n` でリポジトリを選ぶと、そのセッションに移動し、なければ作る。そのため、手で整えなくてもセッションはこの形を保つ。

Rex の Claude Code 用フックは、そのままではエージェントに作業内容に合わせてセッション名を変えさせる。[settings.json](../../home/.claude/settings.json) のフックはこれを無効にしている（`--feature-session-naming=false`）ので、セッションはリポジトリ名のままになり、作業の名前はタブに付く。Skill とフックはここで宣言しているため、Rex の設定の "Integrate with available agents" はオフのままにする。

## worktree ごとのタブ

1 つの作業には専用の worktree とタブを用意する。[rex-workspaces](https://github.com/babarot/rex-workspaces) が作る（`shift+cmd+n`、または `cmd+n` から選ぶ）。worktree はリポジトリの外の `~/.rex/worktrees/<owner>/<repo>/<id>` に、自動生成した ID を名前にしたブランチで作る。入力した名前はタブの名前にだけ使う。init.lua は、左上に Claude Code、右上に rexiew、下部の全幅にシェルを置いてタブを構成し、いずれも worktree の中で開く。画面がもう 1 つ必要な worktree には、ペインを追加するか、同じディレクトリでタブをもう 1 つ開く。

worktree は、そのタブを閉じると終わる。作業がすべて git の別の場所に入り（land または push 済み）、中で何も実行していなければ、rex-workspaces の watcher が worktree とブランチを削除する。そうでなければ残し、理由を通知で知らせ、リポジトリのピッカーにはその worktree が残っていると表示する。理由を解消したうえで、ピッカーから開き直して閉じると削除される。パレットの Workspaces: Finish Worktree は、タブの中から同じことを行う。正確な条件と、その条件では守れないものは、rex-workspaces の README に書いてある。

## 別のリポジトリへの依頼

別のリポジトリに属する作業が出てくることはよくある。dotfiles をセットアップしている途中でのプラグインの修正や、別の場所で作業している途中での Skill の変更などである。そうした作業は見つけたセッションでは行わず、そのリポジトリのセッションの worktree タブで行い、ほかの作業と同じように land する。引き渡しには 2 つの Skill があり、すでにエージェントが取り組んでいるかで使い分ける。

- [delegate](../../nix/home-manager/tools/rex-workspaces/delegate/SKILL.md)（"<repo> に依頼して"）: 相手のエージェントがどこまで進めてよいかを自分に確認し、そのリポジトリのセッションに worktree タブを開いて依頼を相手のエージェントの最初のプロンプトとして渡し、以後も連絡窓口を務める。相手のエージェントは質問と結果を依頼元のセッションに送り、依頼元は答えられるものに答えて残りを自分に持ってくるので、自分は 1 つのセッションとだけ話せばよい。例外は権限の確認で、これはそのタブで自分が答えるしかない。タブは rex-workspaces 自体の Skill が開く。この Skill は単独で使うと、依頼を送ってそれきりにする。エージェントのペインに `agent` というラベルを付けて `vars.prompt` を渡すレイアウトが init.lua に必要で、実際にそうなっている。
- [peer-message](../../home/skills/peer-message/SKILL.md)（"向こうのセッションに送って"）: 自分が開いたタブのエージェントのように、すでに作業しているエージェントに、SendMessage で依頼や返信を送る。

新しいタブを開いても画面は切り替わらない。Rex の agent overview（`cmd+.`）には、各エージェントが作業中か待機中かがほかと並んで表示される。

## レビュー

次のいずれも、エージェントの変更を表示し、行コメントをエージェントに返す。

- [rexiew](../../nix/home-manager/tools/rexiew.nix): レイアウトがエージェントの横に開くペインで、`shift+cmd+r` でタブいっぱいに広げ、元に戻せる。未コミットの編集を表示した状態で開き、行コメントをエージェントに貼り付ける。
- [crit](../../nix/home-manager/tools/crit.nix): `/crit` を使うと、エージェントが自分で crit を起動して Finish Review を待つので、毎回のコメントがエージェントに直接届く。コードだけでなく、計画やページもレビューする。

Herdr のレビューツール（reviewr の Send、[hunk-diff](../../nix/home-manager/tools/herdr/hunk-diff.nix)、Herdr のペインで動かす [tuicr](../../nix/home-manager/tools/tuicr.nix)）は Herdr を通してコメントを送るので、Rex のエージェントには届かない。

## 別のマシンから

セッションはそれをホストする Mac 上で動き、もう一方の Mac や iPhone の Rex アプリが Tailscale 経由で開く。エージェントが見せるページ、`gh` やローカルサーバーの URL は、ホストではなく使用中のアプリで開く。これは、Rex での Skill のターミナル操作のルール（[rex.nix](../../nix/home-manager/tools/rex.nix) が書き出す `terminal-rex.md`）と `BROWSER=rex-open` が担っている。エージェントがユーザーのためにコピーする文章も、同じルールに従って `rex-copy` で使用中の端末に送る。iPhone、iPad、もう一方の Mac のクリップボードに入るのは、その端末で Rex が前面にあり、そのペインにフォーカスがあるときだけで、入ったかどうかは `rex-copy` には分からない。

Rex がキーとアクションを読むのは、セッションをホストする Mac ではなく、アプリを使っている Mac の `init.lua` である。両方の Mac はこのリポジトリを通じて同じファイルを共有するが、変更を反映するには、それぞれで pull して `rex config reload` を実行する必要がある。一方、ペインに入力した `rex` コマンドはセッションのホストで実行されるので、片方にしかない変更の後は、両者の動作が異なることがある。

## land

このリポジトリの変更は、ほとんどを PR を通さずに main に入れる（[どの変更か](#land-or-pr)）。worktree のブランチは、[.gitconfig](../../home/.gitconfig) のエイリアス `git land` で main に land する。git は別の場所でチェックアウトしているブランチを移動できないため、このエイリアスはブランチを main に rebase してから、メインの worktree で main を fast-forward する。`--push`（`-p`）を指定しない限り、変更はローカルにとどまる。

[/land](../../home/skills/land/SKILL.md) Skill は、エージェントにセッションの作業をコミットさせて `git land` を実行させる。push するのは、その依頼で push を頼んだときだけである。リポジトリの pre-commit と pre-push のフックは通常どおり実行し、Skill が `--no-verify` で飛ばすことはない。

逆向きには、`git pull-main` を使う。ほかで main にマージまたは land されたものを、worktree のブランチに取り込む。main を fetch し、メインの worktree で fast-forward してから、ブランチを main に rebase する。push はしない。PR で変更を受け付けるリポジトリでも使える。[/pull-main](../../home/skills/pull-main/SKILL.md) Skill は、エージェントにこれを実行させ、コンフリクトを解消させ、何が入ってきたかを報告させる。

別のセッションで作業を続けるには、[/handoff](../../home/skills/handoff/SKILL.md) が次のエージェント向けのプロンプトを書く。これは呼び出したときだけ実行する。セッションを閉じる前には、[anything-else](../../home/skills/anything-else/SKILL.md) が、compact された部分を含むトランスクリプト全体を読み、返事をしていない提案ややり残した作業を探す。

## land と PR の使い分け

ここでの PR は、承認を得るためのものではない。ほかにレビューする人がいないからである。PR は決定の記録であり、何を変えたか、なぜ変えたか、何を検討したかを、後から探してリンクできる 1 か所に残す。そのため、判断の基準は変更の大きさではなく、その変更が何かを決めるものかどうかである。

| | land | PR |
|---|---|---|
| どんな変更か | 変更を見ればすべて分かり、コミットメッセージで足りる | 後の作業が従う必要がある。または、なぜこうなっているのかを後で誰かが尋ねる |
| 例 | ツールの追加、更新、削除。設定やキーの変更。バグの修正。Skill やドキュメントの改善 | 作業の進め方の導入。リポジトリ、ドキュメント、設定の構成の変更。ルールや検査の追加 |
| これまでの例 | `Add macmon`、`Open a floating pane in Rex with cmd+j` | [#13](https://github.com/babarot/dotfiles/pull/13) で Rex をメインのターミナルにした。[#21](https://github.com/babarot/dotfiles/pull/21) でドキュメントを整理した。[#23](https://github.com/babarot/dotfiles/pull/23) で Skill の frontmatter の検査を追加した |

- 新しいメインのターミナルのように、作業の進め方を変えるツールは、ツールの追加であっても PR にする。
- はっきりしないときは、その理由を半年後に読む価値があるかを考える。コミットメッセージに収まるなら land する。
- 過去の履歴がすべてこのとおりになっているわけではない。作業の進め方を導入した Skill を land したことも、小さな修正を PR にしたこともある。

## もう一方の Mac

両方の Mac がこのリポジトリで作業する。もう一方の Mac 向けの変更は、どちらの Mac からでも作成して push し、対象の Mac のエージェントのセッションが pull して switch する。

## チェック

- `.githooks/pre-commit`（[.gitconfig](../../home/.gitconfig) の `includeIf` で、このリポジトリとその worktree で有効にしている）は、ステージした変更に gitleaks を実行し、`nix fmt` を確認する。パッチファイルをステージした場合は、`.githooks/check-patches` が、push 済みの fork の `patches` ブランチから export したものかを確認する。Skill をステージした場合は、[nix/skills-policy](../../nix/skills-policy) が Skill の frontmatter を regomark で検査する。コミットが止められたら、シークレットを取り除くか、整形されたファイルをステージする。`--no-verify` で回避してはならない。確認して誤検知だったものは `.gitleaksignore` に追加する。
- `.githooks/pre-push` は、push が Nix ファイルを変更する場合に、push するコミットですべての Mac をビルドする。また、fork の `patches` ブランチがパッチファイルより先に進んでいると、push は止めずに警告する。その場合は import-fork-patches Skill で取り込む。ローカルのストアと本物の `agent-skills` を使うので、nixpkgs が更新されていなければ短時間で終わる。失敗したらビルドを直す。`--no-verify` で push してはならない。
- CI（`.github/workflows/nix.yaml`）は、main への push と PR のうち、Nix ファイルか Skill に触れるもので `nix flake check`（整形と、Skill の frontmatter の検査）を実行し、すべての Mac の system derivation を評価する。ビルドはしない。まっさらな runner ではすべてを再ビルドすることになり（約 15 分）、それは pre-push フックがビルド済みのストアを使ってローカルで行っている。CI は非公開の `agent-skills` input を取得できないので、ジョブ内で作る空のスタブに差し替える。そのため、本物の Skill があるときにだけ壊れる変更は CI を通る。
- CI（`.github/workflows/docs-site.yaml`）は、main への push と PR のたびに [docs サイト](../_site/README.md)をビルドし（ページがリポジトリのあちこちのファイルにリンクしているため）、サイト内にリンク切れがあれば失敗する。英語版より古い訳は警告するだけである。main では、続けてそのビルドを GitHub Pages に公開する。

## worktree での mise

mise は信頼をパスごとに記録するので、そのままでは新しい worktree は未信頼の状態で始まり、そこのエージェントは確認のプロンプトで止まる。[mise.nix](../../nix/home-manager/tools/mise.nix) は自分のリポジトリとその worktree を置く場所を信頼するので、それらの `mise.toml` は確認なしで読み込まれる。試すだけのリポジトリは別の場所に置く。
