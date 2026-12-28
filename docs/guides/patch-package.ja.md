---
source_sha256: b9153698e7855e01179d690d9939f663f18bc2d4af382101a8c0c77f823e3fd0
---

# パッケージへのパッチ

パッケージにローカルのパッチが必要かどうかの判断と、パッチを fork で作り、このリポジトリに取り込み、新しいリリースに持ち越す手順を説明する。変更の確認と適用は [AGENTS.md](../../AGENTS.md#checking-and-applying-changes) の手順に従い、ここでは繰り返さない。

## パッチを提案する前に

パッチは upstream のリリースのたびに持ち越す必要があり、バイナリキャッシュも使えなくなる。提案する前に次の順で確認し、目的を達成できるものが見つかった時点でそこで止める。

1. 最新バージョン: upstream の最新リリースや nixpkgs のバージョンで、すでに実現できないか。
2. ドキュメント: 設定、オプション、環境変数、プラグインで実現できないか。
3. 前例: upstream の issue、pull request、discussion に、同じ要望、回避策、対応の予定がないか。
4. ほかの組み合わせ: プログラムを wrap する、設定を生成する、別のツールと組み合わせる、動作を受け入れて宣言する（reviewr のリンクに対する `my.knownBins`）といった方法で実現できないか。
5. ここまで確認して初めて、ユーザーにパッチを提案する。1〜4 で分かったことと、それぞれが不十分な理由を述べ、代案として upstream への issue か pull request を示す。ユーザーが同意するまで、パッチに着手しない。

同意が得られたら、次のようにパッチを fork で作り、ここに取り込む。

## fork のブランチからパッケージにパッチを当てる

一部のパッケージにはローカルのパッチがあり、ディレクトリから名前順に適用される。該当するパッケージは、その隣で `my.forkPatches`（[fork-patches.nix](../../nix/home-manager/fork-patches.nix)）にエントリを宣言し、fork、upstream のソース、パッチのディレクトリを指定する。一覧は `git grep my.forkPatches` で確認できる。

パッチのファイルは手で編集しない。各ファイルは fork の `patches` ブランチの 1 コミットを `git format-patch` で書き出したものなので、新しいリリースへの rebase は git が行い、どのファイルにもコミットメッセージが残る。これは [.githooks/check-patches](../../.githooks/check-patches) が保証する。このスクリプトは、GitHub 上のブランチから、パッケージのビルド元のタグを基準に各パッケージのパッチを書き出し直し、コミット済みのファイルと異なれば失敗する。パッチのファイルを stage すると pre-commit が実行し、ファイルが変わると CI の [patches.yaml](../../.github/workflows/patches.yaml) が実行する。比較対象は push されたブランチなので、書き出す前にブランチを push する。pre-push も、push する main に対してこれを実行する。fork のブランチがパッチのファイルより先に進んでいれば、push は止めずに警告し、fork での変更が漏れないようにする。

各 fork は `~/src/github.com/babarot/<name>` に clone してあり、`origin` が fork、`upstream` が本家である。以下の例はそこで実行する。`<name>` はパッケージ、`<tag>` はブランチの基点となるリリースで、パッケージのビルド元のリリースである。

```bash
nix eval --raw "$HOME/src/github.com/babarot/dotfiles#darwinConfigurations.pro23.config.home-manager.users.babarot.my.forkPatches.<name>.check.tag"
```

開発は fork で、配布は dotfiles で行う。変更は `patches` ブランチで作り、テストして push し、dotfiles はパッチを書き出してビルドするだけである。この手順に従う Skill が 2 つある。fork で使う [fork-patches](../../home/skills/fork-patches/SKILL.md) と、このリポジトリで使う [import-fork-patches](../../.claude/skills/import-fork-patches/SKILL.md) である。dotfiles が `patches` ブランチ自体をソースにする（flake input や `fetchFromGitHub` で参照する）方法もあり、そうすれば変更の反映は `nix flake update` だけで済む。それでもパッチをここに置くのは、各パッケージに何を追加したかをこのリポジトリで読めるようにし、パッチを当てるすべてのパッケージを同じ方法で扱うためである。書き出しは 1 コマンドである（後述のコマンド）。

パッチを変更または追加する手順は次のとおりである。

```bash
git switch patches
# 編集してコミットする。1 機能につき 1 コミット
git commit                        # 新しい機能
git commit --fixup=<its commit>   # 既存の機能の修正。次の rebase でまとめる
git rebase --autosquash <tag>
```

パッケージの .nix ファイルで、パッケージか `my.forkPatches` のエントリの横のコメントに書かれた方法で確認し、ブランチを push する。rebase しているので、push はブランチを書き換える。

```bash
git push --force-with-lease origin patches
```

次に dotfiles でパッチを書き出す。このコマンドは、push されたブランチの内容を `git format-patch` でパッケージのパッチファイルに上書きして stage する。Nix ファイルはディレクトリにあるものをそのまま読むので、変更は不要である。

```bash
.githooks/check-patches --write --only <name>
```

書き出しには `--no-numbered`、`--zero-commit`、`--no-signature` を使う。これにより、パッチの数、コミットハッシュ、git のバージョンだけが変わった場合は、ファイルが変化しない。また histogram diff アルゴリズムを使い、ユーザーの git 設定を読まないので、どの Mac と CI でも hunk の分かれ方が同じになる。

新しいリリースへの追従は次の手順で行う（nixpkgs のパッケージでは、nixpkgs の更新でバージョンが進み、ビルドログに適用できなかったパッチ名が出たときに行う）。

1. `git fetch upstream --tags` の後、`git rebase --onto <new> <tag>` を実行する。これで `<tag>` より後のコミットだけが移る。プロジェクトによってはリリースごとのタグをリリースブランチに打つ（Herdr がそうである）ため、古いタグが新しいタグの祖先ではなく、単純な `git rebase <new>` ではそのブランチのほかのコミットまで適用しようとする。コミットがコンフリクトしたら解消し、upstream がその変更を取り込んでいたらコミットを落とす。
2. `<new>` を使って、上記のとおり確認、push、書き出しを行う。
3. ツールのファイルでリリースタグからビルドするパッケージは、`version` を新しいリリースにし、ファイル内のすべてのハッシュを `lib.fakeHash` にしてからビルドする。失敗するたびに正しいハッシュが表示されるので、それを書き戻す。nixpkgs のパッケージは nixpkgs に追従するので、ほかに作業はない。

別のパッケージにパッチを当てるには、次のようにする。fork `babarot/<name>` を作り、リリースタグを基点にした `patches` ブランチにパッチを置く。それを `nix/home-manager/tools/<name>/` に書き出し、パッケージの隣で宣言する。`src` はパッチの適用先となる upstream のソース（そのタグから `fetchFromGitHub` で取得したもの）である。

```nix
# patches ブランチの確認方法: ...
my.forkPatches.<name> = {
  inherit (<package>) src;
  dir = ./<name>;
};
```

パッケージ側では `config.my.forkPatches.<name>.patches` を適用する。fork の名前が異なる場合は `fork` を指定する。check-patches は新しいエントリを自動で認識する。
