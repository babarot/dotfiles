---
name: jactionlint
description: Check GitHub Actions workflows, composite actions and dependabot.yml with jactionlint, and fix the findings when asked. jactionlint is a fork of actionlint that adds the zizmor audits (script injection, token permissions, cache poisoning, credentials left in the checkout) and policy rules (SHA pins, permissions, timeouts), so it replaces running actionlint and ghalint. Use after changing a workflow and before pushing, e.g. "jactionlint して", "actions を lint して".
allowed-tools: Bash(mise x *), Bash(nix run *), Bash(gh api *), Bash(git *), Glob, Read, Edit
---

# jactionlint

Check the workflows of the current repository with [jactionlint](https://github.com/jdx/jactionlint) and report the findings. Fix them only when asked.

jactionlint covers every check of actionlint, and its default profile covers the ghalint policies that mattered here: timeout-minutes, job permissions, persist-credentials, the permissions of a GitHub App token and `secrets: inherit`. There is no need to run actionlint or ghalint as well.

## 1. Choose the config and the version

babarot/github-config syncs `.github/jactionlint.yaml` and `.github/workflows/jactionlint.yaml` to babarot's repositories. Use the same config and version, so that a local run gives what CI gives.

- Config: when the repository has `.github/jactionlint.yaml`, jactionlint reads it by itself. Otherwise use the shared config of github-config, from the local clone or through `gh api`:

  ```bash
  conf=~/src/github.com/babarot/github-config/templates/common/.github/jactionlint.yaml
  if [ ! -f .github/jactionlint.yaml ] && [ ! -f "$conf" ]; then
    conf=$(mktemp) && gh api repos/babarot/github-config/contents/templates/common/.github/jactionlint.yaml -H 'Accept: application/vnd.github.raw' >"$conf"
  fi
  ```

  Pass `--config-file "$conf"` only when the repository has no config. If github-config cannot be read, run without a config; the default profile then includes `concurrency-limits`, so report those findings but do not fix them.

- Version: take it from `github:jdx/jactionlint@X.Y.Z` in `.github/workflows/jactionlint.yaml`, or from the template in github-config when the repository has no such workflow.

## 2. Run it

Do not install jactionlint. Borrow it with mise:

```bash
mise x github:jdx/jactionlint@X.Y.Z -- jactionlint [--config-file "$conf"]
```

When mise is not available, use `nix run nixpkgs#jactionlint --`. nixpkgs can lag behind CI, so say which version ran.

Without arguments it checks the workflows, the composite actions, `.github/dependabot.yml` and the Actions lock file. Pass paths to check only those.

## 3. Report

Group the findings by rule ID (the `[...]` at the end of each finding), with the count, the files and the lines. `jactionlint --explain <rule>` describes a rule. If there are no findings, say so.

## 4. Fix

Fix only when asked; otherwise stop at the report.

- Preview the mechanical fixes with `--diff`, then apply them with `--fix`. Only a few rules have one, such as adding a concurrency group.
- `unpinned-uses`: `jactionlint update --freeze --min-age=7 --diff` previews moving each action to its latest release at least 7 days old, pinned to the commit SHA with a version comment (`@<sha> # v1.2.3`); `--apply` writes it. The cooldown keeps a just-published, possibly compromised release out. Add `--pin-only` to pin the version already referenced without upgrading it. This replaces pinact.
- Permissions: set `permissions: {}` at the workflow level and grant what each job needs on the job.
- `pipeline-without-pipefail`: put `set -o pipefail` at the top of the script.
- `cache-poisoning`: drop the cache from jobs that release or publish (`cache: false` on `actions/setup-go`).
- `template-injection`, `github-env`: pass outside values through `env:`, and do not write them to `$GITHUB_ENV`.
- Rules that read the version comment of a pinned action, such as `deprecated-action-input` and `outdated-action-runner`, judge by the major version: the message says `checked as "...@v3"`. Before fixing one, read the `action.yml` of the pinned commit with `gh api 'repos/<owner>/<action>/contents/action.yml?ref=<sha>'` and check that the input or runtime is really there. jactionlint reported `app-id` of `actions/create-github-app-token` v3.0.0 as deprecated, but `client-id` came in v3.1.0, and switching to it broke the workflow (babarot/oksskolten#146).
- A finding that should stay gets `# jactionlint ignore=<rule>` on the line above it, with a comment that says why. No ignore without a reason.
- Run jactionlint again after fixing, until no findings are left.
- Leave committing to the user.
