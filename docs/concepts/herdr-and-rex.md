# Herdr and Rex

Two terminal multiplexers are set up here, and both open a worktree with Claude Code in it. Herdr runs inside Ghostty; Rex is a terminal of its own whose sessions can be opened from another Mac or an iPhone. This page is about which one a piece of work goes in. Their keys are in [herdr.md](../reference/herdr.md) and [rex.md](../reference/rex.md).

## Which one to use

| The work | Use | Why |
|---|---|---|
| A feature that stays open over several sessions or PRs | Herdr | The worktree outlives Claude Code, and the space has its own name, branch and marks in the sidebar |
| One task that ends when it lands | Rex | Exiting Claude Code or closing the tab removes the worktree, so nothing is left to tidy |
| Reviewing with comments sent back to the agent | Herdr | reviewr's Send and the hunk plugin talk to Herdr; in Rex, reviewr can only copy its comments |
| Working from the other Mac or the iPhone | Rex | Its apps open the same sessions over Tailscale, and a page an agent shows opens in the app in use. For Herdr, herdr-remote covers only watching, approving and answering agents from a phone |

A worktree belongs to the one that made it. Herdr keeps its own under `~/.herdr/worktrees`, and Rex leaves them to Claude Code in `.claude/worktrees` of the repository. Git lists both, so either can be worked on from a plain shell, but do not run Claude Code on one worktree from both.

## What corresponds to what

| Herdr | Rex | Used for |
|---|---|---|
| Server, or a machine | Server, or a host | One Mac |
| Space (workspace) | Session | A repository |
| Worktree space, under its repository's | Tab | One piece of work in its worktree |
| Tab | Tab | Something beside the work |
| Pane | Pane | Claude Code, the diff, a shell |

The Rex CLI calls a tab a window and a pane a block. A Herdr session is a separate server, not a Rex session.

Everything sits one level lower in Rex: it has no worktrees of its own and no spaces under a space, so a worktree is a tab in its repository's session. A worktree that needs a second screen gets another pane, or another tab opened in the same directory.

Keep a session per repository, named `owner/repo`, and let it stay. Its first tab is a shell in the main checkout, for pulling, landing and looking around; changes are made in the worktree tabs beside it. `cmd+n` goes to a repository's session or makes it, and a worktree opens in its repository's session from wherever the key is pressed, so the shape holds without arranging it by hand.

Sessions named after a task pile up, and the task's name is already on the tab. Rex's Claude Code hook would have agents rename the session after their work; the one in [settings.json](../../home/.claude/settings.json) turns that off (`--feature-session-naming=false`), so the name stays. "Integrate with available agents" stays off in Rex's settings, as the skill and the hook are declared here.

## How a worktree ends

In Herdr, the worktree and the space are closed by hand. Closing a space leaves the checkout, and `herdr-worktree-ctl` removes the ones no longer needed.

In Rex, Claude Code owns the worktree (`claude --worktree`). When it exits, a worktree with no changes and no new commits is removed, and for any other it asks. Closing the tab does the same without asking: the worktree goes when its work is all in Git elsewhere (landed or pushed), and otherwise stays, with a notification that says why. Opening it again by name and exiting is how to remove one that stayed.

## Rex from another machine

Rex reads keys and actions from the `init.lua` of the Mac whose app is in use, not of the Mac that hosts the session. Both Macs share the file through this repository, but each has to pull it and run `rex config reload` for a change to take effect. A `rex` command typed in a pane runs on the session's host instead, so the two can behave differently after a change that only one of them has.
