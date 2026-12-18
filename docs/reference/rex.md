# Rex

What is set up here for Rex beyond what it does out of the box, with its keys next to Herdr's. When to use it instead of Herdr is in [herdr-and-rex.md](../concepts/herdr-and-rex.md). What is built around the app is in [rex.nix](../../nix/home-manager/tools/rex.nix), and its settings in [init.lua](../../home/.config/rex/init.lua).

## Keys

Rex has no prefix of its own. init.lua puts Herdr's `ctrl+s` in front of the keys most used there, and pressing it twice sends a literal `ctrl+s`. The other keys are Rex's defaults. `rex keymap` lists what init.lua sets, and `shift+cmd+p` finds any action by name.

### Repositories and worktrees

| Key | Does | From | In Herdr |
|---|---|---|---|
| `cmd+n` | Pick a repository and go to its session, made if there is none. If it is open, then pick: go there (Return), a new worktree (type its name) or one it has | init.lua | `prefix+shift+n` |
| `ctrl+s shift+g`, `ctrl+cmd+n` | Ask for a name and open a worktree in a tab of its repository's session | init.lua | `prefix+shift+g` |

### Sessions and tabs

| Key | Does | From | In Herdr |
|---|---|---|---|
| `cmd+k` | Pick a session | Rex | `prefix+f` |
| `cmd+.` | Show what every agent is doing, the blocked ones first | Rex | the sidebar |
| `cmd+/` | Show or hide the sidebar | Rex | `prefix+b` |
| `cmd+t` | New tab | Rex | `prefix+c` |
| `ctrl+s n`, `ctrl+s ctrl+l` | Next tab | init.lua | the same |
| `ctrl+s p`, `ctrl+s ctrl+h` | Previous tab | init.lua | the same |
| `cmd+1` ... `cmd+9` | Go to that tab | Rex | `prefix+1` ... `prefix+9` |
| `alt+cmd+w` | Close the tab | Rex | `prefix+shift+x` |
| `shift+cmd+t` | Reopen what was closed last | Rex | none |

### Panes

| Key | Does | From | In Herdr |
|---|---|---|---|
| `ctrl+s o`, `ctrl+o` | Next pane | init.lua | the same |
| `alt+cmd+arrow` | Go to the pane in that direction | Rex | `prefix+h/j/k/l` |
| `ctrl+s v`, `ctrl+s \|` | Split side by side | init.lua | the same |
| `shift+cmd+d` | Split stacked | Rex | `prefix+-` |
| `ctrl+s x`, `ctrl+s q` | Close the pane | init.lua | the same |
| `shift+cmd+enter` | Zoom the pane, or unzoom | Rex | `prefix+z` |
| `ctrl+s shift+h/j/k/l` | Resize one step | init.lua | the same |
| `shift+cmd+c` | Copy mode | Rex | `prefix+[` |

A split starts in the directory of the focused pane. Rex has no directory per tab.

`ctrl+s ctrl+r` reloads init.lua.

## rex-workspaces

The plugin behind the repository and worktree keys is [babarot/rex-workspaces](https://github.com/babarot/rex-workspaces), installed with its CLI by [rex-workspaces.nix](../../nix/home-manager/tools/rex-workspaces.nix); its README has the options, when a worktree is removed, and what that doesn't protect. init.lua gives it the layout of Herdr's worktree spaces: Claude Code top left, reviewr top right, a shell below. How to write another plugin like it is in [rex-plugin.md](../guides/rex-plugin.md).

Closing a worktree's tab removes the worktree once its work is all in Git elsewhere, and keeps it otherwise, saying why. Workspaces: Finish Worktree, in the palette, does the same from the tab and leaves the tab when something keeps it.

Rex's own New Session, for one that belongs to no repository, is in the palette (`shift+cmd+p`). So is New Window: init.lua takes its `shift+cmd+n` away, as it is too easy to hit for `cmd+n` or `ctrl+cmd+n`.

It also works from a shell or an agent, in a pane of the repository:

```bash
rex do workspaces_open name=fix-login
```

## Not in Rex

What Herdr has here and Rex does not:

- Review comments sent to the agent: reviewr's Send and the [hunk plugin](../../nix/home-manager/tools/herdr/hunk-diff.nix). `/crit` works in both.
- Marks after a worktree's name from conditions in its folder ([worktree-status](../../nix/home-manager/tools/herdr/worktree-status.nix)).
