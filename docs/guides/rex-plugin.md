# Write a Rex plugin

How to decide whether something for Rex should be a plugin, how to split it between Lua and a CLI, what Rex's Lua can and cannot do, and how to install one here. [rex-workspaces](https://github.com/babarot/rex-workspaces) is the worked example throughout. The API itself is in Rex's docs, not here: the [Lua reference](https://www.superlogical.com/rex/docs/reference/lua), [custom actions](https://www.superlogical.com/rex/docs/customize/actions), [custom UI](https://www.superlogical.com/rex/docs/customize/custom-ui), [Lua scripts](https://www.superlogical.com/rex/docs/automate/lua-scripts) and [events](https://www.superlogical.com/rex/docs/reference/events). Every page there is also served as Markdown with `.md` appended, and all of them in one file at [llms-full.txt](https://www.superlogical.com/rex/docs/llms-full.txt). `rex api describe <method>` prints a method's schema from the server you have.

## What a Rex plugin is

Rex has no plugin manager and no plugin API of its own for Lua. A plugin is a Lua module that `init.lua` puts on `package.path` and `require`s; it runs inside the Rex server, on the server's machine, and talks to Rex through the global `rex` table. This is the opposite of a Herdr plugin, which is an outside program Herdr starts from a `herdr-plugin.toml` manifest and which talks back through Herdr's CLI.

Rex has a second kind, block plugins: outside programs, declared in `init.lua` with `rex.plugin`, that the server starts and restarts and that provide new kinds of block (a pane's content other than a terminal). As of Rex 1.0.3 they are mentioned only in passing (`rex config reload`, `rex config check`, `block_creator.list`) and `rex.plugin` is not in the Lua reference, so this page is about Lua plugins only.

## Should it be a plugin

A plugin is worth it for what has to be inside Rex's own screen and controls. Pick by what the thing needs:

| It needs | Make it | Why |
|---|---|---|
| A picker or a prompt in Rex's UI, a key, an entry in the command palette | A Lua plugin with actions | Only an action gets `rex.ui.pick` and `rex.ui.input`, and only an action is reachable from the palette and keys in every Rex app, the iPhone and iPad ones included |
| To make or arrange sessions, tabs, panes or floating layers when a key is pressed | A Lua plugin | `rex.session.*` and `rex.layout.*` from the action, with the focused session and block already in `ctx` |
| To react to what happens (a tab closed, a directory changed, a program exited) | A long-running process that reads `rex events --json`, started by the plugin or on its own | `rex.on` works only in `rex do` scripts; in `init.lua` it is a warning and never fires |
| Real work: Git, files, processes, anything with tests | A CLI the Lua calls | Lua 5.1 in the server is a poor place for it; a CLI can be tested without Rex and used outside it |
| None of the above | A plain CLI, calling `rex` when it must | Nothing is gained by being inside Rex |

rex-workspaces needs all of the first four, so it has both halves: Lua for the pickers, the actions and the layout of a worktree's tab, and a Go CLI for making, tracking and removing worktrees and for the watcher that follows `rex events`.

## What Rex's Lua can and cannot do

The reference lists the functions; these are the limits that shape a plugin and are easy to miss.

- Where each part works:
  - At load, `init.lua` can only declare: `rex.bind`, `rex.action`, `rex.mode`, `rex.host`, `rex.set`, `rex.exec`, `rex.layout.*`, `rex.json.*`.
  - `rex.session.*`, `rex.block*`, `rex.client.*`, `rex.call` and `rex.invoke` work later, inside an action or a key-bound function.
  - `rex.ui.*` works only inside an action's `run` and what it calls directly. In a key-bound function, inside `pcall`, or in an action run through `rex.invoke`, a prompt returns `nil, "failed"`. Bind keys to the action by name, not to a function that calls it.
  - Events (`rex.on`, `rex.wait`) and timers (`rex.after`, `rex.every`) exist only in `rex do` scripts. A plugin that has to react to events starts a process of its own; rex-workspaces's actions start its watcher (`rex-workspaces watch --detach`), one per session.
- An action has 30 seconds. Slow work does not belong in `run`: hand it to a detached process.
- A prompt is shown on every app connected to the session, and the first answer wins.
- The UI is `rex.ui.input` and `rex.ui.pick` and nothing else. There is no notification, toast or confirm dialog in the API. A notification can still reach every app of a session as a program in a terminal asks for one, with OSC 777 (`printf '\033]777;notify;<title>;<body>\007'`) from a block in that session; rex-workspaces's watcher does this (`Notify` in `internal/watch/rex.go`). Rex's docs use `osascript` instead, which shows it only on the server's Mac.
- `io.popen` and `os.execute` raise errors. Run commands with `rex.exec` (on the server's machine) or `rex.exec.session` (on the session's host, through a hidden terminal block, 10 seconds by default). `rex.exec.start` with `detach = true` leaves a process running after the action returns.
- A failed call returns `nil, err` and does not raise. Check it, or wrap the calls in a helper that raises (rex-workspaces's `must`).
- `rex.client.queue` asks the app to do one of its own actions (`pane.zoom`, `client.sidebar.toggle`) after `run` returns, and drops it if `run` fails.
- `init.lua` is not watched; `rex config reload` (`ctrl+s ctrl+r` here) reads it again. `rex config check` loads it and reports problems without applying it, and `rex do ~/.config/rex/init.lua --action <name> key=value` runs one action from the file before reloading.

### Floating layers

Rex calls a floating pane a layer. An action opens one with `rex.session.new_layer`: `bounds` is `{x, y, w, h}` as fractions of the window, `layout` is a `rex.layout` tree, and `focus = true` moves the focus into it.

```lua
rex.action{
  name = "float_lazygit",
  title = "Lazygit (floating)",
  run = function(ctx)
    rex.session.new_layer{
      bounds = { 0.1, 0.1, 0.8, 0.8 },
      focus = true,
      layout = rex.layout.block{
        flavor = "com.superlogical.terminal.shell",
        options = { command = { "lazygit" } },
      },
    }
  end,
}
```

The layer closes when its program exits, or with `close_layer`. `set_layer_state` minimizes it with its program still running and brings it back, so one action can toggle a tool. `float_block` floats a pane that is already there, and `resize_layer`, `raise_layer` and `lower_layer` move it. There is no modal layer that closes when it loses focus.

## Lay out the repository

Give the plugin its own repository once it has a CLI; while it is only a few lines of Lua for this setup, it can stay in [init.lua](../../home/.config/rex/init.lua). rex-workspaces is laid out as:

- `lua/<name>/init.lua` returning a module with `setup(opts)`, which declares the actions. The module, the repository and the CLI share one name, and every action starts with a prefix of it (`workspaces_`), since action names share one namespace.
- `setup` takes the CLI's path as `bin`, defaulting to the name on PATH, so an installer can pass a store path. Anything specific to one person (which repositories exist, `ghq`) comes in through `opts`, never assumed.
- Lua tests that run without Rex: `test/support.lua` stands in for the `rex` table, and `test/run.sh` runs them with the real CLI against a scratch directory, with a fake `rex` on PATH so nothing reaches a running server.
- A flake whose package holds both halves: the CLI in `bin/`, the Lua in `share/<name>/lua/`.

## Install it here

1. Add the flake as an input in [flake.nix](../../flake.nix).
2. Write `nix/home-manager/tools/<name>.nix` that writes a loader into `~/.config/rex/plugins/<name>.lua`. `init.lua` is hand-written and cannot hold store paths, so the loader puts the plugin's `lua/` on `package.path`, fills in `bin` with the store path, and returns the module. [rex-workspaces.nix](../../nix/home-manager/tools/rex-workspaces.nix) is the one to copy.
3. In [init.lua](../../home/.config/rex/init.lua), load the loader only when it is there, then call `setup` and bind its actions. Deleting the `.nix` file then removes the plugin and leaves `init.lua` working, as [dependencies.md](../concepts/dependencies.md) asks.
4. Add the keys to [rex.md](../reference/rex.md), with the plugin's section next to rex-workspaces's.

Check with `rex config check` after the switch, then `rex config reload`.
