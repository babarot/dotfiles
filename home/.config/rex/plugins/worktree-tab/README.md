# worktree-tab

A [Rex](https://www.superlogical.com/rex/docs) plugin. One key creates a Git worktree and opens it in a tab, with Claude Code and the other panes you lay out all working in it.

The worktree lives as long as the Claude Code session. `claude --worktree` removes a clean worktree when it exits and asks about one with changes; once the worktree is gone, the plugin closes the tab.

## Setup

Needs Git and Claude Code. Put this directory somewhere the Rex server can read, and in `init.lua`:

```lua
local dir = os.getenv("HOME") .. "/.config/rex/plugins/worktree-tab"
package.path = dir .. "/lua/?.lua;" .. dir .. "/lua/?/init.lua;" .. package.path

require("worktree_tab").setup{}
rex.bind("ctrl+s>shift+g", "worktree_tab")
```

Run `rex config reload`, focus a pane in a repository and press the key. An empty name makes one up; the name of an existing worktree opens it again.

Ignore `.claude/worktrees/` in Git, where the worktrees are made.

## Options

| Option | Default | |
|---|---|---|
| `base` | `"HEAD"` | What a new branch starts from, resolved in the main checkout |
| `layout` | Claude Code beside a shell | A function from the worktree to a `rex.layout` |

`layout` gets a table with `name`, `path`, `branch`, `root` (the main checkout) and `repo` (its directory name), so a repository can have a layout of its own:

```lua
local worktree_tab = require("worktree_tab")
worktree_tab.setup{
  layout = function(wt)
    local claude, shell = worktree_tab.claude(wt), worktree_tab.pane(wt)
    if wt.repo == "web" then
      return rex.layout.horizontal(0.6, claude, worktree_tab.pane(wt, "npm run dev"))
    end
    return rex.layout.vertical(0.67, claude, shell)
  end,
}
```

- `worktree_tab.claude(wt, args)`: Claude Code, with more arguments if given. Use it once per layout.
- `worktree_tab.pane(wt, command)`: a pane in the worktree. `command` is a list, or a string for `sh`; without it, a shell.

## From scripts and agents

```sh
rex do worktree_tab name=fix-login repo=/path/to/repo
```

## Remote sessions

Rex takes keys and actions from the configuration of the machine whose app you use. The plugin must be set up there; the worktree, Git and the panes are then on the machine that hosts the focused session, which needs only Git and Claude Code. With a Rex server older than 1.0.2 (no `rex.exec.session`) on the machine whose app you use, the session's host must have the plugin set up too: the action is then run there, through a tab that closes by itself.

## Limits

- Start `claude` once in a new repository before using this, to answer its trust dialog. Until then the Claude pane shows the error and a shell.
- Closing the tab instead of exiting Claude Code keeps the worktree. Open it again by name and exit.
- After a Rex server restart, Rex resumes Claude Code itself, which still cleans up on exit, but the tab no longer closes with it.
- Ignored files named in `.worktreeinclude` are not copied, as the worktree is not made by Claude Code.
