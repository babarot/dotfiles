# GitHub keys

How each Mac authenticates to GitHub and signs commits, and why. How a Mac's key is made and wired in is in the comment of its host file: [secure-enclave-key.nix](../../nix/hosts/PC-M-2025-026/secure-enclave-key.nix) on the work Mac and [github-key.nix](../../nix/hosts/pro23/github-key.nix) on the private Mac.

## The rules

| Rule | Why |
|---|---|
| Each Mac has a key of its own, made on that Mac | A key that leaves one Mac or is shared between them can be lost or revoked only for all of them at once. A shared 1Password vault also offered every Mac's key, and GitHub used the first of them that was registered, even one not authorized for the org's SSO |
| One key both authenticates and signs | One key per Mac to register, authorize for SSO and remove. Registering it twice on GitHub (as an authentication key and as a signing key) costs nothing |
| Using the key asks nothing of a person | Agents commit and push while nobody is at the screen, or while the Mac is driven from another machine over Rex. A Touch ID or approval dialog there stops the work until someone comes back |
| The key is used for GitHub only | Declared in `~/.ssh/config.d/github` with `IdentitiesOnly`, so a forwarded agent or another key is never offered first. Other hosts, such as the NAS, keep keys of their own |
| ssh and ssh-keygen are macOS's own | The Secure Enclave key is reached through `/usr/lib/ssh-keychain.dylib`, which is built for macOS's OpenSSH. Signing calls `/usr/bin/ssh-keygen` by path, so git does not depend on what PATH holds |

## Where the private key lives

| Mac | Where | What guards it |
|---|---|---|
| PC-M-2025-026 | The Secure Enclave, made with `sc_auth` and not exportable. `~/.ssh/id_ecdsa_sk` is a handle to it | The key cannot be copied off the Mac. Any process running as the user can still sign |
| pro23 | `~/.ssh/github` on disk, without a passphrase | FileVault and the file's 0600 mode. A process running as the user can copy it |

The Secure Enclave is the better of the two: it gives the same unattended use as a file on disk, and a stolen copy of `~/.ssh` is useless. pro23's key was made before the Secure Enclave was tried.

## What the key does not guard

With no prompt, the key does not tell an agent's commit or push from the user's. What an agent may push is decided by its instructions instead: a push leaves the Mac, so it is a one-way door that waits for the user ([CLAUDE.md](../../home/.claude/CLAUDE.md)). Local malware could sign as the user, but malware running as the user is a larger problem than a signature.

## On GitHub

Each key is registered under the name `<host> (<where the key lives>)`, such as `pro23 (disk)`, so a key left over from an old setup is easy to spot and remove. On the work Mac, the authentication key is also authorized for the org's SAML SSO, or org repositories refuse it.

`git log --show-signature` verifies a Mac's own commits through `~/.config/git/allowed_signers`, which holds that Mac's public key only.
