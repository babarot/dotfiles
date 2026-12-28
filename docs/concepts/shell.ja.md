---
source_sha256: 2d26761edf9f890e1d251de4eebdcb655ca971e77c381569a588f4507ca56571
---

# シェルの起動

ここの zsh がどのファイルをどの順に読み、どこで人と AI エージェントに分かれるかを説明する。設定をファイルの間で移す前や、ある変数やエイリアスが片方のシェルにだけあるときに読む。生成するファイルの中身を決めるオプション（`my.env`、`my.ai`、`my.human`）は [modules.md](./modules.md) に、エージェントのシェルを素の状態にする理由は [ai-agents.md](./ai-agents.md#shell) に書いてある。

## 読み込む順序

```mermaid
flowchart TD
  etc["/etc/zshenv<br>nix-darwin: 環境変数、補完"] --> zshenv["~/.zshenv<br>is_human、PATH"]
  zshenv --> env["~/.config/zsh/env.zsh<br>my.env、my.path"]
  env --> who{"is_human?"}
  who -- はい --> hv["EDITOR=nvim、PAGER=less"]
  who -- いいえ --> av["EDITOR=true、PAGER=cat"]
  av --> ai["~/.config/zsh/ai.zsh<br>my.ai"]
  hv --> int{"対話シェル?"}
  ai --> int
  int -- いいえ --> run["コマンドを実行する"]
  int -- はい --> rc["~/.zshrc"]
  rc --> who2{"is_human?"}
  who2 -- いいえ --> plain["sh_word_split、no_nomatch<br>を有効にして終わる"]
  who2 -- はい --> human["~/.config/zsh/human.zsh<br>my.human、~/.zsh"]
```

[.zshenv](../../home/.zshenv) と [.zshrc](../../home/.zshrc) は手書きで、このリポジトリからリンクしている。`~/.config/zsh` の 3 つのファイルは switch のたびにツールのファイルから生成するので、手で編集しない。最初の switch の前にはまだ存在せず、`.zshenv` は自分が読む 2 つを飛ばす。

## 人とエージェントの見分け方

`.zshenv` の先頭にある関数 `is_human` は、次の両方を満たすときだけ真になる。

- stdin と stdout がターミナルである
- エージェントが設定する変数（`CLAUDECODE`、`CODEX_SANDBOX`、`GEMINI_CLI`、`CURSOR_AGENT`、`AI_AGENT`）がどれも空である

`$TERM` や、対話シェルかどうかでは見分けられない。エージェントは起動元のターミナルの `$TERM` を引き継ぎ、Claude Code は `zsh -i` で `.zshrc` を読むためである。一覧にないエージェントも、ターミナルなしでコマンドを実行すれば人とは判定されない。`export AI_AGENT=1` とすると、どのシェルもエージェント用になる。エージェントから何が見えるかを確かめるときにも使える。

ターミナルから `zsh script.zsh` で実行したスクリプトは、`.zshenv` では人と判定される。ただし `.zshrc` は読まないので、エイリアスやプラグインは適用されない。

## PATH を .zshenv に書く理由

コマンドを 1 つ実行するだけのシェル（`zsh -c`）は `.zshenv` を読み、`.zshrc` は読まない。そのため、`.zshrc` だけで PATH に追加したものはそこでは見つからない。`.zshenv` では `no_global_rcs` も設定し、`/etc/zshenv` より後の `/etc` のファイルをすべて飛ばす。macOS に付属する `/etc/zprofile` は `path_helper` を実行し、システムのディレクトリを先頭に戻す。nix-darwin はこのファイルを、それをしないものに置き換えるが、このオプションがあれば PATH の順序はどちらのファイルにも左右されない。

同じ名前のコマンドが 2 つのディレクトリにあるとき、どちらを使うかは `.zshenv` に書いた順序で決まる。

1. mise の shim。プロジェクトが固定したバージョンを優先する
2. `~/bin` と `~/.local/bin`
3. Nix のプロファイル。ユーザー、システム、default の順
4. Homebrew
5. もともと PATH にあったもの。macOS 標準のディレクトリを含む
6. ツールが `my.path` で追加するもの。末尾に置く

## シェルが受け取ったものを確かめる

`whence -v` はその名前が何であるかを表示し、`whence -a` は同じ名前のものをすべて、探す順に並べる。

```bash
whence -v rm                         # エイリアス、関数、またはコマンドのパス
whence -a awk                        # すべての awk。最初のものが実行される
AI_AGENT=1 zsh -ic 'whence -v rm'    # 同じことをエージェントのシェルで確かめる
```

PATH や変数を変えた後は、新しいタブを開く。Claude Code を含め、すでに動いているプログラムは起動時の環境を使い続ける。
