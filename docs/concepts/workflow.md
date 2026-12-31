# Workflow

How work gets done day to day: each change gets its own git worktree, in a tab of its repository's Rex session, an agent (Claude Code, Codex) works in it, I read its diff in a pane beside it, and the branch lands in main. The pieces are [rex.nix](../../nix/home-manager/tools/rex.nix), the plugins beside it ([rex-workspaces.nix](../../nix/home-manager/tools/rex-workspaces.nix), [rexiew.nix](../../nix/home-manager/tools/rexiew.nix)) and [init.lua](../../home/.config/rex/init.lua); the keys are in [rex.md](../reference/rex.md).

Herdr is still set up and still works, but the work is done in Rex. What Herdr is kept for, and how its terms map onto Rex's, is in [herdr-and-rex.md](./herdr-and-rex.md).

## A session per repository

Each repository has one Rex session, named `owner/repo`, that stays open. Its first tab is a shell in the main checkout, for pulling, landing and looking around; changes are made in worktree tabs beside it. `cmd+n` picks a repository and goes to its session, making it if there is none, so the sessions keep this shape without arranging them by hand.

Rex's Claude Code hook would have an agent rename its session after the work it did; the hook in [settings.json](../../home/.claude/settings.json) turns that off (`--feature-session-naming=false`), so the session keeps the repository's name and the task's name stays on its tab. "Integrate with available agents" stays off in Rex's settings, since the skill and the hook are declared here.

## A tab per worktree

A piece of work gets a worktree of its own and a tab for it, made by [rex-workspaces](https://github.com/babarot/rex-workspaces) (`shift+cmd+n`, or picked from `cmd+n`). The worktree is made outside the repository, at `~/.rex/worktrees/<owner>/<repo>/<id>`, on a branch named after the made-up ID; the name typed names only the tab. init.lua lays the tab out with Claude Code top left, rexiew top right and a shell across the bottom, all in the worktree. A worktree that needs a second screen gets another pane, or another tab opened in the same directory.

A worktree ends when its tab closes. rex-workspaces's watcher removes the worktree and its branch once the work is all in Git elsewhere (landed or pushed) and nothing is running in it; otherwise it keeps them, with a notification that says why, and the repository picker shows the worktree as kept. Opening it again from the picker and closing it once the reason is gone removes it. Workspaces: Finish Worktree, in the palette, does the same from inside the tab. The exact conditions, and what they do not protect, are in rex-workspaces's README.

## Asking another repository

Work often turns up that belongs to another repository: a fix to a plugin while setting up dotfiles, a skill change while working elsewhere. It is not done from the session that found it, but in a worktree tab of that repository's session, where it lands the way any other work does. Two skills hand it over, by whether an agent is already on it:

- [delegate](../../nix/home-manager/tools/rex-workspaces/delegate/SKILL.md) ("<repo> に依頼して"): asks me how far the other agent may go, opens a worktree tab in that repository's session with the request as its agent's first prompt, and stays its contact. The agent there sends its questions and its result to the session that asked, which answers what it can and brings me the rest, so I talk to one session only. A permission prompt is the exception: only I can answer it, in that tab. The tab is opened by rex-workspaces's own skill, which on its own sends a request and forgets it. It needs the layout in init.lua to label the agent's pane `agent` and pass it `vars.prompt`, which it does.
- [peer-message](../../home/skills/peer-message/SKILL.md) ("向こうのセッションに送って"): sends a request or a reply with SendMessage to an agent already working, such as one in a tab I opened.

The new tab does not take the screen. Rex's agent overview (`cmd+.`) shows each agent working or waiting next to the others.

## Review

All of these show an agent's changes and send line comments back to it.

- [rexiew](../../nix/home-manager/tools/rexiew.nix): the pane the layout opens beside the agent, made as large as the tab and put back with `shift+cmd+r`. It opens on the uncommitted edits and pastes line comments into the agent.
- [crit](../../nix/home-manager/tools/crit.nix): `/crit` makes the agent start crit itself and wait for Finish Review, so every round's comments reach it directly. It also reviews plans and pages, not only code.

Herdr's review tools (reviewr's Send, [hunk-diff](../../nix/home-manager/tools/herdr/hunk-diff.nix), [tuicr](../../nix/home-manager/tools/tuicr.nix) in a Herdr pane) send comments through Herdr, so they do not reach an agent in Rex.

## From another machine

The sessions live on the Mac that hosts them, and the Rex app on the other Mac or the iPhone opens them over Tailscale. A page an agent shows, a URL from `gh` or a local server, opens in the app in use, not on the host: the rule for skills' terminal operations in Rex (`terminal-rex.md`, written by [rex.nix](../../nix/home-manager/tools/rex.nix)) and `BROWSER=rex-open` take care of that. Text an agent copies for the user goes to the device in use too, through `rex-copy`, which that rule has agents call. An iPhone, an iPad or the other Mac takes it only while Rex is in front there with that pane focused, and `rex-copy` cannot tell whether it did.

Rex reads keys and actions from the `init.lua` of the Mac whose app is in use, not of the Mac that hosts the session. Both Macs share the file through this repository, but each has to pull it and run `rex config reload` for a change to take effect. A `rex` command typed in a pane runs on the session's host instead, so the two can behave differently after a change that only one of them has.

## Landing

Most changes here go to main without a PR ([which ones](#land-or-pr)). A worktree branch lands in main with `git land`, an alias in [.gitconfig](../../home/.gitconfig): it rebases the branch onto main and fast-forwards main in the main worktree, since git will not move a branch checked out elsewhere. It stays local unless given `--push` (`-p`).

The [/land](../../home/skills/land/SKILL.md) skill has the agent commit its session's work and run `git land`, pushing only when a push is asked for in that request. The repo's pre-commit and pre-push hooks run as usual; the skill never skips them with `--no-verify`.

The other way round, `git pull-main` brings what others merged or landed in main into the worktree branch: it fetches main, fast-forwards it in the main worktree and rebases the branch onto it, without pushing. It works in repositories that take PRs too. The [/pull-main](../../home/skills/pull-main/SKILL.md) skill has the agent run it, resolve conflicts and say what came in.

To continue the work in another session, [/handoff](../../home/skills/handoff/SKILL.md) writes a prompt for the next agent. It runs only when invoked. Before closing a session, [anything-else](../../home/skills/anything-else/SKILL.md) reads the whole transcript, compacted parts included, for proposals left unanswered and work left behind.

## Land or PR

A PR here is not for approval, since nobody else reviews it. It is the record of a decision: what changed, why, and what was considered, in one place that can be found and linked to later. So the question is whether the change decides something, not how large it is.

| | Land | PR |
|---|---|---|
| What it is | The change says it all; a commit message is enough | Later work has to follow it, or someone will ask why it is like this |
| Examples | Add, update or remove a tool; change a setting or a key; fix a bug; refine a skill or a doc | Bring in a way of working; change the structure of the repository, the docs or the configuration; add a rule or a check |
| From the history | `Add macmon`, `Open a floating pane in Rex with cmd+j` | [#13](https://github.com/babarot/dotfiles/pull/13) made Rex the main terminal, [#21](https://github.com/babarot/dotfiles/pull/21) reorganized the docs, [#23](https://github.com/babarot/dotfiles/pull/23) added a check of the skills' frontmatter |

- A tool that changes how the work is done, such as a new main terminal, is a PR, though it is also a tool being added.
- When it is not clear, ask whether the reason is worth reading in half a year. If a commit message holds it, land.
- The history does not follow this throughout: some skills that brought in a way of working were landed, and a few small fixes were PRs.

## The other Mac

Both Macs work on this repo. A change for the other Mac is made and pushed from either one; the agent session on that Mac pulls and switches.

## Checks

- `.githooks/pre-commit` (turned on for this repo and its worktrees by an `includeIf` in [.gitconfig](../../home/.gitconfig)) runs gitleaks on the staged changes and checks `nix fmt`; when patch files are staged, `.githooks/check-patches` checks they are exported from the fork's pushed `patches` branch; when a skill is staged, [nix/skills-policy](../../nix/skills-policy) checks the frontmatter of the skills with regomark. When it stops a commit, remove the secret or stage the reformatted files; never bypass it with `--no-verify`. A reviewed false positive goes in `.gitleaksignore`.
- `.githooks/pre-push` builds every Mac at the pushed commit when the push changes Nix files, and warns (without stopping the push) when a fork's `patches` branch has moved ahead of the patch files; import it with the import-fork-patches skill. It uses the local store and the real `agent-skills`, so it is quick unless nixpkgs moved. When it fails, fix the build; do not push with `--no-verify`.
- CI (`.github/workflows/nix.yaml`) runs `nix flake check` (formatting, and the frontmatter of the skills) and evaluates every Mac's system derivation on pushes to main and PRs that touch Nix files or skills. It does not build them: a fresh runner rebuilds everything (~15 min), which the pre-push hook does locally from a warm store. It cannot fetch the private `agent-skills` input, so it overrides it with an empty stub made in the job; a change that only breaks with the real skills passes CI.
- CI (`.github/workflows/docs-site.yaml`) builds the [docs site](../_site/README.md) on every push to main and every PR, since its pages link to files all over the repository, and fails on a link inside the site that leads nowhere. A translation that is behind its English is only a warning. On main it then publishes the build to GitHub Pages.

## mise in worktrees

mise records trust per path, so a fresh worktree would start untrusted and an agent there would stop on the prompt. [mise.nix](../../nix/home-manager/tools/mise.nix) trusts where my repos and their worktrees live, so they load their `mise.toml` unasked. Repos to try out go elsewhere.
