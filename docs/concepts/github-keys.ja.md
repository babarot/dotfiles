---
source_sha256: 52ffb0d84a6fd8d1b1285ac9473f748452d9f2c6e0b9ada0fced4f158717b969
---

# GitHub の鍵

各 Mac が GitHub への認証とコミットの署名をどう行うか、その理由を説明する。各 Mac の鍵の作り方と組み込み方は、ホストのファイルのコメントに書いてある。仕事用の Mac は [secure-enclave-key.nix](../../nix/hosts/PC-M-2025-026/secure-enclave-key.nix)、個人用の Mac は [github-key.nix](../../nix/hosts/pro23/github-key.nix) である。

## ルール

| ルール | 理由 |
|---|---|
| 各 Mac は、その Mac 上で作った専用の鍵を持つ | Mac の外に出る鍵や Mac 間で共有する鍵は、紛失や失効がすべての Mac に一度に及ぶ。また、共有の 1Password の保管庫はすべての Mac の鍵を提示し、GitHub はその中で最初に登録されているものを使った。組織の SSO を承認していない鍵が使われることもあった |
| 1 本の鍵で認証と署名の両方を行う | 登録、SSO の承認、削除の対象が Mac ごとに 1 本で済む。GitHub に 2 回（認証用の鍵と署名用の鍵として）登録しても手間はかからない |
| 鍵の使用時に人の操作を求めない | エージェントは、画面の前に誰もいない間や、別のマシンから Rex 越しに Mac を操作している間にもコミットや push をする。そこで Touch ID や承認のダイアログが出ると、誰かが戻るまで作業が止まる |
| 鍵は GitHub にだけ使う | `~/.ssh/config.d/github` で `IdentitiesOnly` を付けて宣言するので、転送した agent や別の鍵が先に提示されることはない。NAS などほかのホストには別の鍵を使う |
| ssh と ssh-keygen は macOS 標準のものを使う | Secure Enclave の鍵には `/usr/lib/ssh-keychain.dylib` を通じてアクセスし、これは macOS の OpenSSH 向けにビルドされている。署名では `/usr/bin/ssh-keygen` をパスで呼ぶので、git は PATH の中身に依存しない |

## 秘密鍵の置き場所

| Mac | 置き場所 | 何が鍵を守るか |
|---|---|---|
| PC-M-2025-026 | Secure Enclave。`sc_auth` で作り、書き出せない。`~/.ssh/id_ecdsa_sk` はその鍵へのハンドルである | 鍵を Mac の外にコピーできない。ただし、そのユーザーで動くプロセスはどれも署名できる |
| pro23 | ディスク上の `~/.ssh/github`。パスフレーズはない | FileVault と、ファイルのパーミッション 0600。そのユーザーで動くプロセスは鍵をコピーできる |

2 つのうち Secure Enclave のほうが優れている。ディスク上のファイルと同じく無人で使え、しかも `~/.ssh` のコピーが盗まれても使えない。pro23 の鍵は、Secure Enclave を試す前に作ったものである。

## 鍵で防げないこと

確認を求めないので、この鍵ではエージェントによるコミットや push とユーザーによるものを区別できない。エージェントが何を push してよいかは、代わりに指示で決めている。push は Mac の外に出るため、ユーザーを待つ one-way door である（[CLAUDE.md](../../home/.claude/CLAUDE.md)）。ローカルのマルウェアはユーザーとして署名できるが、ユーザー権限でマルウェアが動いていること自体が、署名より大きな問題である。

## GitHub 側

各鍵は `pro23 (disk)` のように `<host> (<where the key lives>)` という名前で登録する。以前の構成の鍵が残っていても見つけて削除しやすい。仕事用の Mac では、認証用の鍵に組織の SAML SSO の承認も与える。承認がないと組織のリポジトリに拒否される。

`git log --show-signature` は、`~/.config/git/allowed_signers` を使って、その Mac 自身のコミットを検証する。このファイルに入っているのは、その Mac の公開鍵だけである。
