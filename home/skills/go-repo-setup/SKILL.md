---
name: go-repo-setup
description: Check how one of babarot's Go repositories compares with the others in its development setup (task runner, tests and CI, tagpr and goreleaser releases, VHS demos, docs, the settings and files babarot/github-config manages with gh-infra), and bring it in line, or set up a new one the same way. The skill keeps no copy of the setup; it says where each part lives and how to find the repositories that share it, and the answer is read from them as they are now. Use when working on that setup in a Go repository of babarot's, e.g. "CI を整えて", "リリースの仕組みを入れて", "tagpr を入れて", "mise のタスクを足して", "lint を入れて", "デモの GIF を録れるようにして", "ドキュメントのサイトを作りたい", "開発環境を整えて", "Go の CLI を新しく作りたい". Not for writing gh-infra manifests in general, which gh-infra's own skills cover.
metadata:
  category: repo
---

# go-repo-setup

babarot's Go repositories share a development setup that is written down in no single place. Part of it is synced from babarot/github-config by gh-infra. The rest each repository owns: it was copied from another one and has grown on its own since, so the copies drift apart. This skill holds none of the files or settings. It says where each part is kept and how to find the repositories that share it, because a copy kept here would go stale and point to old files and old instructions. When what this skill says no longer matches the repositories, the repositories win: say so, and propose a fix to this skill.

## Where each part is kept

1. Synced from github-config. Read it from `origin/main` after `git fetch` (the clone at `~/src/github.com/babarot/github-config` may be on someone's branch), or with `gh api`.
   - Its README says what is synced, and why the rest is not.
   - `<repo>.yaml` holds the repository's `Repository` (labels, actions settings, branch protection) and its `File` (which templates it gets, with `vars`, `patches` or inline `content`).
   - `templates/common/` and `templates/go/` hold the templates. The ADR rule and its regomark policies are synced from a manifest of their own (`git grep -l adr <rev> -- '*.yaml'`).
   - A synced file is changed in github-config, never in the repository: the next sync puts the template back or opens a pull request that conflicts. The exception is a file with `sync_mode: create_only` (such as `go.mod` and the version file): github-config only creates it, and from then on the repository owns it and changes it itself.
   - How to write a manifest (for example `reconcile: authoritative` to delete what a manifest no longer lists) is in gh-infra's own skills (`skills/` in babarot/gh-infra), not here.
2. Owned by each repository: everything else. Find who has it with `scripts/survey.sh`, and compare the copies.

## Find the repositories that share a part

`scripts/survey.sh` (next to this file) reads every Go repository of the owner from GitHub as it is now:

- `scripts/survey.sh`: one line per repository, with the setup files it has, its mise tasks, its workflows, and whether github-config has a manifest for it.
- `scripts/survey.sh compare <path>`: the repositories that have `<path>`, grouped by content, newest variant first, with the date it last changed in each.

Lead with the newest variant, not the most common one: the setup moves forward one repository at a time, and the others follow later. Read the lead's file whole, and its git log for why it is the way it is, before copying anything. Then put in what is the target's own: module path, binary name, version file, the secrets and publishers its `.goreleaser.yaml` uses.

What to look at, and the signs of each part. Several have more than one variant living side by side; `compare` shows which is newest.

| Part | Where to look |
|---|---|
| Task runner | `mise.toml`: the task names most repositories share are what CI and AGENTS.md rely on; tools pinned in `[tools]`. A `Makefile` is the older way. |
| Tests and CI | the test workflow (`test.yaml` or `build.yaml`): which jobs, which events (`paths-ignore`, `schedule`, `workflow_call`); `.golangci.yaml`, `.octocov.yaml`. The check of the workflows themselves (`arbitre.yaml` and its config) is synced |
| Release | `release.yaml`: whether it runs the tests first and what it does before tagpr; `.tagpr` is synced, with its `versionFile` from the manifest's `vars`; `.goreleaser.yaml`; where the version is kept (`VERSION` and `-X main.version`, or `internal/version/version.go`) |
| Demos | `*.tape`, and the script that records them (`mise run demo`); more than one layout exists, and copies of the same layout differ |
| Docs | the site, if any (mise tasks such as `site:*` or `docs:*`, a Pages workflow); docs kept true by tests (`arch_test.go` against `docs/architecture.md`, docs written by golden tests with `-update`); ADRs in `docs/adr`; `AGENTS.md` |

## Workflow

### Check a repository

1. Run `scripts/survey.sh`, and `compare` each file where the target differs from the others.
2. For each part, write down what the lead does, what the target does, and the gap. Put the result in a table for the user.
3. Run the checks the leads' CI runs (for example `mise run test`, `mise run lint`, `mise run vuln`) on the target where they can run, to size the work: unformatted files, lint findings, vulnerable dependencies.
4. Also report what the target's manifest in github-config does differently from the others, and anything where github-config's README and the manifests disagree.

### Bring it in line

1. Work in a worktree of the target. Take each file from the lead and adapt it as above. Fix what the new checks find, and update dependencies when govulncheck asks for it, in commits of their own.
2. Check before committing: the mise tasks, arbitre (the arbitre skill says how to run it), `goreleaser check`, and a build that prints the version.
3. When a part is synced (and not `create_only`), change github-config instead, in a pull request of its own; its CI posts the `gh infra plan`. Run `gh infra plan <repo>.yaml` first and check it shows only what is meant.
4. When the target's pull request adds files github-config is about to sync, make their content identical to what the sync would write, and say in both pull requests that the target's goes first. Merged the other way round, the sync opens a pull request that conflicts with it.
5. Something every repository should get the same is a candidate for a template in github-config rather than one more copy: tell the user when `compare` shows one variant everywhere but in the module path or the repository name.
