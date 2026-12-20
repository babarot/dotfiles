# Herdr and Rex

The work is done in Rex ([workflow.md](./workflow.md)). Herdr, the multiplexer it was done in before, inside Ghostty, is still set up and kept working, so that it can be picked up again without setting it up from scratch. This page is about what is left in Herdr and how its terms map onto Rex's. Its keys and what is built around it are in [herdr.md](../reference/herdr.md).

## What Herdr is still there for

| Herdr has | Rex instead |
|---|---|
| Review comments sent to the agent: reviewr's Send and the [hunk plugin](../../nix/home-manager/tools/herdr/hunk-diff.nix) | rexdiff pastes line comments into the agent; `/crit` works in both |
| Marks after a worktree's name from conditions in its folder ([worktree-status](../../nix/home-manager/tools/herdr/worktree-status.nix)), such as which worktree has a devstack running | none |
| Worktrees from before the move, under `~/.herdr/worktrees` | The repository picker counts the conversations held in them when it shows, and sorts by, when an agent was last talked to in each repository (`history` in [init.lua](../../home/.config/rex/init.lua)) |

A worktree belongs to the one that made it: Herdr keeps its own under `~/.herdr/worktrees`, rex-workspaces under `~/.rex/worktrees`. Git lists both, so either can be worked on from a plain shell, but do not run an agent on one worktree from both.

Skills do not change with the terminal. They name terminal operations ([terminal.md](../../home/.claude/rules/terminal.md)), and a rule per terminal says how each is done; in a Herdr running inside a Rex tab, Rex's rule takes what has to reach the user's screen.

## What corresponds to what

| Herdr | Rex | Used for |
|---|---|---|
| Server, or a machine | Server, or a host | One Mac |
| Space (workspace) | Session | A repository |
| Worktree space, under its repository's | Tab | One piece of work in its worktree |
| Tab | Tab | Something beside the work |
| Pane | Pane | Claude Code, the diff, a shell |

The Rex CLI calls a tab a window and a pane a block. A Herdr session is a separate server, not a Rex session.

Everything sits one level lower in Rex: it has no worktrees of its own and no spaces under a space, so a worktree is a tab in its repository's session.

The keys moved with it: init.lua puts Herdr's `ctrl+s` prefix in front of the keys used most, so those are the same in both. The rest differ; [rex.md](../reference/rex.md) and [herdr.md](../reference/herdr.md) list each by what it acts on.
