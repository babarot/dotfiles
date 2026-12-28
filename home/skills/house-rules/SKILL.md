---
name: house-rules
description: The default rules for building a new product of babarot's own in a new repository, from the approved design to v0.1.0 and after it - how changes reach main (landed without a PR until v0.1.0, PRs from then on), commits, tests and reviews, English in the repository, keeping the plan out of it, what to decide alone and what to ask, and how v0.1.0 is released. Use when a gist-plan plan is for such a product, before its design is approved; when a plan's 01-house-rules.md points here; and before landing or releasing in a repository built this way ("新しいツールを作りたい", "ハウスルールを決めて", "v0.1.0 を出して"). Not for existing repositories, a team's or an employer's repositories, or someone else's.
metadata:
  category: plan
---

# house-rules

How a new product of the user's own is built. gist-plan holds the design and supervise runs the work; this skill holds the rules between them, so that no plan has to spell them out again.

## Which rule wins

These are defaults, and a repository can differ from them. Where two places disagree, the upper one wins:

| Order | Where | What it holds |
|---|---|---|
| 1 | The repository: AGENTS.md or CLAUDE.md, hooks, branch protection | Rules that last as long as the repository |
| 2 | `01-house-rules.md` in the plan | Until v0.1.0: the answers to the questions below, and where this product differs from the defaults, with the reason |
| 3 | This skill | The defaults |

- Write only answers and differences into `01-house-rules.md`, and one line saying that the rest is in this skill. Do not copy the defaults into it: copies drift apart.
- Rules that only one product needs (private data, a licence that came with copied code, an extra check) go into its `01-house-rules.md`, never into this skill. This skill names no repository's own rules.
- The plan may be deleted once the work is done. When v0.1.0 is released, move what still holds from `01-house-rules.md` into the repository's AGENTS.md, in words that do not mention the plan.

## Ask before the design is approved

Ask with AskUserQuestion, with a recommendation, and leave out what the plan or the user has settled already:

1. Who reviews the design and the diffs. This is gist-plan's question about reviewers; do not ask it twice.
2. Whether to stop after each stage and show it, or go on to the next one.
3. The language of the text on the screen. Everything else in the repository is English.
4. Where it is distributed (Homebrew, the Nix packages, binaries only, nowhere).
5. What has to be in v0.1.0.

Permission is not among them. Nothing here or in `01-house-rules.md` allows a push, a merge or a release:

- Pushing to main is allowed by the user's answer when a supervision starts (supervise records it and checks it against the transcript). Without supervise, ask before pushing.
- A release is asked for every time.

## Repository

- Create it and change its settings through babarot/github-config, never on GitHub directly.
- Take the CI, the tasks and the release setup from the user's newest repository of the same kind. For Go, use the go-repo-setup skill.

## How changes reach main

| When | How |
|---|---|
| Until v0.1.0 | No PRs for our own changes. Commits that passed the tests and the review are landed in main and pushed. The release PR of tagpr stays unmerged |
| From v0.1.0 on | Every change is a PR, which the user merges. Its title becomes a line of `CHANGELOG.md`, so write it for the people who use the product, and give it a `kind/` label; `changelog/skip` when it does not concern them |

Never force-push, rewrite what was pushed, or skip hooks (`--no-verify`). Rebasing commits that are not pushed yet, as `git pull-main` and `git land` do, is fine.

### Commit and land

1. One reason per commit. The tests pass at every commit.
2. Run the repository's tests and lint.
3. Have the reviewer read the diff, however small it is. At the end of a stage, also have the whole stage compared with the design.
4. Judge each finding. Fix it, or tell the user why not. After a large fix, have it reviewed again.
5. Run the check below on every commit that will be pushed.
6. Land and push, one piece of work at a time. In a supervision the supervisor does this, as supervise says, and the worker stops after step 5. Otherwise:
   - `git fetch origin`, then look at `git log origin/main..main`. A commit there that is not from this work was left unpushed by someone: stop and ask.
   - `git pull-main`. If that changed the commits, run the tests again; if it had conflicts, have the result reviewed again. Note the commit that is now tested and reviewed, and keep it noted until the push.
   - `git land`, without `--push`: with it, main is pushed right after the rebase, before anyone can look.
   - If main's head is the commit you noted, push it: `git push origin <sha>:refs/heads/main`. With the SHA in a variable, write `"${SHA}:refs/heads/main"`: zsh reads the `:r` of `$SHA:refs` as a modifier, even inside quotes.
   - If it is another one, main moved meanwhile and nothing has tested the result. Look at `git log origin/main..main` again, and stop at a commit that is not from this work. Compare with `git range-diff $(git merge-base <noted> origin/main)..<noted> origin/main..main`: a line without `=` needs a new review. Then run the tests and the check on the new head, and push it by its SHA.
7. Watch CI on main. When it fails, fix that before anything else.
8. Update the progress table of the plan.

## Language

The repository is read by people who see only the repository and GitHub.

- Everything in it and on GitHub is in English: code, comments, test names, docs, commit messages, branch names, PRs, issues, releases. The text on the screen is in the language that was agreed.
- Other languages appear only where the characters themselves matter, such as a test of wide characters or of input conversion. The comments around them stay English.
- The plan leaves no trace, as gist-plan says: not that it exists, nor its file names, its IDs (D12, Q3), its stage numbers, or names that only made sense while working (the mock, option A). Write the reason itself instead.
  - Not `// See D61.` but `// Keep the tab: closing it would take away the text being read.`
- Do not name other repositories or authors as the source of an idea or of code. Licences, the notices they require and the acknowledgements in the README are the exception. Which code was copied from where is recorded in the plan.

### Check before a push

```sh
scripts/check-push.sh origin/main..HEAD [word ...]
```

The script is next to this file. For the first push of a repository the range is `HEAD`. Give as words the names that must not appear, such as repositories that code was taken from. Never pass a secret or a private name as a word: it would show in the command.

It prints the lines that contain Japanese, those that look like a reference to the plan, and the binary files, which it cannot read. It does not judge: read each line, and open each binary file. Go on only when every line left is an allowed exception or an unrelated match. When it exits with an error, nothing was checked, so do not push.

## Decide alone, or ask

What the design says and what can be undone goes ahead without asking.

| Decide and go on | Stop and ask |
|---|---|
| Structure inside a package, names, how commits are split | Looks, keys, names of settings, text on the screen: anything felt in use that neither the mock nor the design has |
| Details the design leaves out, in line with its reasoning | Making the scope larger or smaller |
| Tests, bug fixes, updates of the dependencies it has | A new external dependency |
| The order inside a stage | A target for speed or memory that cannot be met |
| The next stage, unless it was agreed to stop | PRs to github-config, merging them, secrets, a release |

- When parts of the plan disagree, the newest decision in `90-decisions.md` wins; then the mock for looks and text, and the design for the rest.
- Record a decision of your own in `90-decisions.md` when later work depends on it.
- A question stops only the part it is about. Go on with the rest.
- What needs the user's eyes (a real device, input conversion) goes into a list in `00-index.md`. Ask for those together at the end of a stage.
- When a hook or a permission stops something, do not reach the same end another way. Report it.

## Release v0.1.0

Once everything agreed for v0.1.0 is in and the user says to release it, follow [release.md](./release.md) if the repository releases with tagpr. If it does not, agree on the steps with the user first.
