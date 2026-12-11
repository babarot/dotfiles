# rex-worktree-tabs

Git worktree tabs that clean up when the work is done.

A [Rex](https://www.superlogical.com/rex/docs) plugin that keeps a session per repository and a tab per piece of work in it:

```text
alice/web              session, named after the repository
├── zsh                shell in the main checkout
├── fix-login          worktree: Claude Code and the panes you lay out
└── new-header         worktree
```

- `worktree_tabs_open_repo` picks a repository and goes to its session, making it if there is none. When the session is already open, it asks what to do there: Return goes to the session, typing a name starts a worktree, and choosing one of the repository's worktrees goes to its tab or opens one.
- `worktree_tabs_open` asks for a name, creates a Git worktree and opens it in a tab of its repository's session, whichever session you are in.

Both lists of `worktree_tabs_open_repo` show where the work is:

```text
Repository
  alice/web                          3 tabs · 5m ago    tabs open, and the last conversation with an agent
  new-header (waiting), fix-login (working)             worktrees open in it
  alice/notes                                 3d ago
  draft · ↑2                                            not on the default branch, or not pushed

web
  Go to the session
  new-header                         ↑3 ↓1 · waiting    from the default branch, and what Claude Code is doing
  Which layout should I use?                            in its own words
```

An agent running in the main checkout is listed under its branch, such as `main (waiting)`. Other agents than Claude Code go by name, such as `main (codex waiting)`: any program that reports to Rex through its [Program Status Protocol](https://www.superlogical.com/rex/docs/build/program-status.md) is shown, which Codex and Copilot CLI do. The time is that of the last conversation with Claude Code, Codex or Copilot CLI, the latter two by name (`codex 8d ago`). Runs of `codex exec` don't count, as another agent often starts them.

Open repositories come first, then the ones you last talked with an agent about. `↑` and `↓` count commits against the default branch as last fetched.

The worktree lives as long as the Claude Code session. `claude --worktree` removes a clean worktree when it exits and asks about one with changes; once the worktree is gone, the plugin closes the tab.

Closing the tab with Claude Code still running ends the work too. Nobody can be asked then, so the plugin removes the worktree and its branch only when all of these hold, and otherwise leaves both and sends a notification with the reason:

- Nothing is uncommitted, and every commit is also on another branch or a remote.
- No other process is working in the worktree, and nobody has locked it.
- The tab was closed, not the Rex server stopped (no notification then, as the tab comes back).

The notification is a terminal one (OSC 777), sent from a tab that opens in the background for a few seconds; Rex shows it when Settings > Notifications > Terminal notifications is on.

All this happens once Rex can no longer bring the tab back (Undo Close). Files Git ignores go with the worktree, as they do when Claude Code exits.

## Setup

It is made for [Claude Code](https://code.claude.com), which runs in every worktree tab and decides when the worktree goes; other agents can run beside it, and are shown in the lists. Needs Git and Claude Code. The time of the last conversation needs Perl, and is left out without it. Put this directory somewhere the Rex server can read, and in `init.lua`:

```lua
local dir = os.getenv("HOME") .. "/.config/rex/plugins/rex-worktree-tabs"
package.path = dir .. "/lua/?.lua;" .. dir .. "/lua/?/init.lua;" .. package.path

require("rex-worktree-tabs").setup{}
rex.bind("cmd+n", "worktree_tabs_open_repo")
rex.bind("ctrl+cmd+n", "worktree_tabs_open")
```

Run `rex config reload`. `cmd+n` is Rex's New Session, which stays in the command palette. `worktree_tabs_open` takes the repository from the directory of the focused pane. An empty name makes one up; the name of an existing worktree goes to its tab, or opens one if it has none.

Ignore `.claude/worktrees/` in Git, where the worktrees are made.

## Options

| Option | Default | |
|---|---|---|
| `repos` | none | Command that prints the repositories `worktree_tabs_open_repo` offers, one path per line: a string for your login shell, or a list. Without it, the focused pane's repository is offered |
| `history` | none | `function(repo)` returning a list of more directories that conversations about a repository were held in or under, such as where another tool keeps its worktrees. `repo` has `path` and `name` |
| `base` | `"HEAD"` | What a new branch starts from, resolved in the main checkout |
| `layout` | Claude Code beside a shell | A function from the worktree to a `rex.layout` |

A path can be typed in `worktree_tabs_open_repo` whatever `repos` is. Examples for it:

```lua
-- ghq
repos = "ghq list --full-path"
-- everything under one directory
repos = "find ~/code -maxdepth 3 -name .git -prune | sed 's,/.git$,,'"
```

`layout` gets a table with `name`, `path`, `branch`, `root` (the main checkout) and `repo` (its directory name), so a repository can have a layout of its own:

```lua
local worktree_tabs = require("rex-worktree-tabs")
worktree_tabs.setup{
  layout = function(wt)
    local claude, shell = worktree_tabs.claude(wt), worktree_tabs.pane(wt)
    if wt.repo == "web" then
      return rex.layout.horizontal(0.6, claude, worktree_tabs.pane(wt, "npm run dev"))
    end
    return rex.layout.vertical(0.67, claude, shell)
  end,
}
```

- `worktree_tabs.claude(wt, args)`: Claude Code, with more arguments if given. Every layout has it once, as it is what removes the worktree; a layout without it is refused.
- `worktree_tabs.pane(wt, command)`: a pane in the worktree. `command` is a list, or a string for `sh`; without it, a shell.

## From scripts and agents

```sh
rex do worktree_tabs_open name=fix-login repo=/path/to/repo
rex do worktree_tabs_open_repo repo=/path/to/repo
```

Run this way they leave what the app shows alone.

## Remote sessions

Rex takes keys and actions from the configuration of the machine whose app you use. The plugin must be set up there; the worktree, Git and the panes are then on the machine that hosts the focused session, which needs only Git and Claude Code. With a Rex server older than 1.0.2 (no `rex.exec.session`) on the machine whose app you use, the session's host must have the plugin set up too: the action is then run there, out of sight, and a tab opens only to show an error.

## Tests

```sh
test/run.sh          # all, in about half a minute
test/run.sh facts    # one file
```

They need Lua 5.1, Git, Perl and `lsof`, but no Rex, and touch nothing outside a temporary directory. The shell scripts are checked too where `shellcheck` is there. With Nix: `nix shell nixpkgs#lua5_1 -c test/run.sh`.

## Limits

- A session is found by its name: `owner/repo` from the `origin` remote, or the directory's name without one. Rename it and the next use makes another, so agents should not rename sessions (`rex skill setup --session-naming=false`).
- In a repository Claude Code was never trusted in, `claude --worktree` refuses to start. The Claude pane then starts `claude` in the main checkout, where it asks. Once the folder is trusted that one is ended, and Claude Code starts in the worktree.
- Closing only Claude Code's pane keeps the worktree, and so does closing the tab where `lsof` is missing. Open it again by name and exit.
- After a Rex server restart, Rex resumes Claude Code itself, which still cleans up on exit, but the tab no longer closes with it, and closing the tab keeps the worktree.
- Ignored files named in `.worktreeinclude` are not copied, as the worktree is not made by Claude Code.
