# Rex

What is set up here for Rex beyond what it does out of the box: its keys, its plugins, and what agents are told about it. How they are used day to day is [workflow.md](../concepts/workflow.md). What is built around the app is in [rex.nix](../../nix/home-manager/tools/rex.nix), and its settings in [init.lua](../../home/.config/rex/init.lua).

## Keys

Rex has no prefix of its own. init.lua puts `ctrl+s`, Herdr's prefix, in front of the keys most used there, and pressing it twice sends a literal `ctrl+s`. The other keys are Rex's defaults. `rex keymap` lists what init.lua sets, and `shift+cmd+p` finds any action by name.

### Repositories and worktrees

| Key | Does | From |
|---|---|---|
| `cmd+n` | Pick a repository and go to its session, made if there is none. If it is open, then pick: go there (Return), a new worktree (type its name) or one it has | init.lua |
| `ctrl+s shift+g`, `shift+cmd+n` | Ask for a name and open a worktree in a tab of its repository's session | init.lua |

### Sessions and tabs

| Key | Does | From |
|---|---|---|
| `cmd+k` | Pick a session | Rex |
| `cmd+.` | Show what every agent is doing, the blocked ones first | Rex |
| `cmd+/` | Show or hide the sidebar | Rex |
| `cmd+t` | New tab | Rex |
| `ctrl+s n`, `ctrl+s ctrl+l` | Next tab | init.lua |
| `ctrl+s p`, `ctrl+s ctrl+h` | Previous tab | init.lua |
| `cmd+1` ... `cmd+9` | Go to that tab | Rex |
| `alt+cmd+w` | Close the tab | Rex |
| `shift+cmd+t` | Reopen what was closed last | Rex |

### Panes

| Key | Does | From |
|---|---|---|
| `ctrl+s o`, `ctrl+o` | Next pane | init.lua |
| `alt+cmd+arrow` | Go to the pane in that direction | Rex |
| `ctrl+s v`, `ctrl+s \|` | Split side by side | init.lua |
| `shift+cmd+d` | Split stacked | Rex |
| `cmd+j` | New floating pane, a new one each time | init.lua |
| `alt+cmd+m` | Minimize the floating pane, or bring it back | Rex |
| `alt+cmd+enter` | Float the pane | Rex |
| `ctrl+s x`, `ctrl+s q` | Close the pane | init.lua |
| `shift+cmd+enter` | Zoom the pane, or unzoom | Rex |
| `ctrl+s shift+h/j/k/l` | Resize one step | init.lua |
| `shift+cmd+c` | Copy mode | Rex |

A split starts in the directory of the focused pane. Rex has no directory per tab.

`ctrl+s ctrl+r` reloads init.lua.

## rex-workspaces

The plugin behind the repository and worktree keys is [babarot/rex-workspaces](https://github.com/babarot/rex-workspaces), installed with its CLI by [rex-workspaces.nix](../../nix/home-manager/tools/rex-workspaces.nix); its README has the options, when a worktree is removed, and what that doesn't protect. init.lua gives a worktree's tab Claude Code top left, rexiew top right and a shell across the bottom. How to write another plugin like it is in [rex-plugin.md](../guides/rex-plugin.md).

Closing a worktree's tab removes the worktree once its work is all in Git elsewhere, and keeps it otherwise, saying why. Workspaces: Finish Worktree, in the palette, does the same from the tab and leaves the tab when something keeps it.

Rex's own New Session, for one that belongs to no repository, is in the palette (`shift+cmd+p`). So is New Window: init.lua gives its `shift+cmd+n` to the worktree tab.

It also works from a shell or an agent, in a pane of the repository, or from anywhere with `repo`. Run that way, it leaves what is on screen alone, and prints the new tab as JSON, its panes included; the agent's pane is labeled `agent`. A prompt in `vars` starts the agent on it (init.lua's layout), so a request can be handed to a new tab in one step:

```bash
rex do workspaces_open name=fix-login
jq -n --arg repo "$HOME/src/github.com/babarot/dotfiles" --rawfile prompt request.md \
  '{name: "fix-login", repo: $repo, vars: {prompt: $prompt}}' |
  rex do workspaces_open --args - --json
```

## rexiew

[rexiew](https://github.com/babarot/rexiew) shows the agent's diff in a pane and pastes line comments into the agent. [rexiew.nix](../../nix/home-manager/tools/rexiew.nix) installs it and puts its Rex module next to init.lua, which puts it top right in every worktree's tab and binds `shift+cmd+r`:

- In a worktree's tab, the key goes to the rexiew of the layout and makes it as large as the tab; pressed again, it puts the panes back and returns to where it was pressed.
- In a tab without one, such as the first tab's shell, it opens rexiew over the tab, and closes it again.

What rexiew shows is set in [config.toml](../../home/.config/rexiew/config.toml): it opens on the uncommitted edits (its default) with the list of files at the bottom. `,` in rexiew changes the settings that are a choice, and `s` there saves them to that file. Run `rex config reload` after a switch that brings a new rexiew: the module has the store path of the old one until then.

## What agents are told

What every agent is told about Rex, without reading these docs:

| What | Loaded | From |
|---|---|---|
| The rex skill: Rex's own guide to its CLI, printed by the installed Rex | when an agent uses Rex | [rex.nix](../../nix/home-manager/tools/rex.nix) |
| The rex-news skill: what is new in Rex's changelog and docs since it was last asked or since a version, and whether the installed Rex has it, as an HTML page | when the user asks Claude Code what is new in Rex | [rex.nix](../../nix/home-manager/tools/rex.nix) |
| The rex-workspaces skill: hand a request to a new agent in a worktree tab of another repository's session (`workspaces_repos`, then `workspaces_open` with `vars.prompt`) | when delegate or supervise opens a tab, or the user wants a request sent and forgotten | [rex-workspaces.nix](../../nix/home-manager/tools/rex-workspaces.nix), from the plugin's package |
| The delegate skill: hand one request to a new agent through the rex-workspaces skill, answer its questions or bring them to the user, and take its result back | when the user asks another repository to do something | [rex-workspaces.nix](../../nix/home-manager/tools/rex-workspaces.nix) |
| The supervise skill: one session splits work over several worktree tabs, checks it and merges or lands it; its [README](../../nix/home-manager/tools/rex-workspaces/supervise/README.md) explains a run | when the user asks a session to supervise | [rex-workspaces.nix](../../nix/home-manager/tools/rex-workspaces.nix) |
| Rex's SessionStart hook: which pane, session and server the agent runs in | at the start of an agent in a Rex pane | [settings.json](../../home/.claude/settings.json) |
| The rule `rex-workspaces.md`: how the user works in Rex (a session per repository, a tab per worktree, when a worktree goes) | in every session | [rex-workspaces.nix](../../nix/home-manager/tools/rex-workspaces.nix) |
| The rule `terminal-rex.md`: how skills show pages, Markdown and tabs, and copy, in a Rex pane | in every session; applies in a Rex pane | [rex.nix](../../nix/home-manager/tools/rex.nix) |

What Herdr has and Rex does not is in [herdr-and-rex.md](../concepts/herdr-and-rex.md).
