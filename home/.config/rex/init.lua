-- Rex config migrated from Herdr, Ghostty and iTerm2.

-- Herdr (~/.config/herdr/config.toml), prefix ctrl+s
rex.bind("ctrl+s>ctrl+s", "pane.send_key", { key = "ctrl+s" })
rex.bind("ctrl+s>o", "pane.focus_next")
rex.bind("ctrl+o", "pane.focus_next")
rex.bind("ctrl+s>shift+h", "pane.resize", { direction = "left" })
rex.bind("ctrl+s>shift+j", "pane.resize", { direction = "down" })
rex.bind("ctrl+s>shift+k", "pane.resize", { direction = "up" })
rex.bind("ctrl+s>shift+l", "pane.resize", { direction = "right" })
rex.bind("ctrl+s>ctrl+r", "client.config.reload")
rex.bind("ctrl+s>v", "pane.split", { direction = "right" })
rex.bind("ctrl+s>shift+\\", "pane.split", { direction = "right" })
rex.bind("ctrl+s>x", "pane.close")
rex.bind("ctrl+s>q", "pane.close")
rex.bind("ctrl+s>p", "client.tab.previous")
rex.bind("ctrl+s>ctrl+h", "client.tab.previous")
rex.bind("ctrl+s>n", "client.tab.next")
rex.bind("ctrl+s>ctrl+l", "client.tab.next")

-- Rex ships New Floating Pane without a key. alt+cmd+m, its default, puts
-- the pane away and brings it back.
rex.bind("cmd+j", "pane.new_floating")

-- iTerm2 (Default and pro23 profiles, Keyboard Map): single-byte hex codes
rex.bind("ctrl+2", "pane.send_key", { key = "ctrl+space" })   -- 0x00
rex.bind("ctrl+3", "pane.send_key", { key = "esc" })          -- 0x1b
rex.bind("ctrl+4", "pane.send_key", { key = "ctrl+\\" })      -- 0x1c
rex.bind("ctrl+5", "pane.send_key", { key = "ctrl+]" })       -- 0x1d
rex.bind("ctrl+6", "pane.send_key", { key = "ctrl+shift+6" }) -- 0x1e
rex.bind("ctrl+7", "pane.send_key", { key = "ctrl+shift+-" }) -- 0x1f
rex.bind("ctrl+8", "pane.send_key", { key = "backspace" })    -- 0x7f
rex.bind("ctrl+-", "pane.send_key", { key = "ctrl+shift+-" }) -- 0x1f

-- Plugins come from Nix (nix/home-manager/tools/<name>.nix), which writes a
-- loader into plugins/; without its file there, the plugin is left out.
local dir = assert(package.path:match("^(.-)%?%.lua;")) .. "plugins/"
local function plugin(name)
  local path = dir .. name .. ".lua"
  local loader = io.open(path)
  if not loader then return nil end
  loader:close()
  return dofile(path)
end

-- rexiew: the agent's diff beside it, toggled with shift+cmd+r. In a tab
-- whose layout has a rexiew, the key makes that pane as large as the tab
-- and puts it back; elsewhere it opens one over the tab and closes it. What
-- rexiew shows (the scope it opens on, where the list of files is) is in
-- its own ~/.config/rexiew/config.toml.
local rexiew = plugin("rexiew")
if rexiew then
  rexiew.setup{
    key = "shift+cmd+r",
    placement = "overlay",
  }
end

-- A session per repository, and in it a tab per worktree (rex-workspaces).
-- cmd+n picks the repository instead of making an unnamed session, which
-- stays in the palette as New Session. The worktree tab is on the key Herdr
-- has for it (prefix+shift+g) too, laid out as Herdr's worktree spaces are:
-- Claude Code top left, rexiew top right, a shell across the bottom.
-- Without rexiew, its pane is a shell. The agent's pane is labeled agent,
-- and starts on vars.prompt when it is given, so that a script or another
-- agent can open a tab with a request already in it:
--   rex do workspaces_open --args '{"name":..,"repo":..,"vars":{"prompt":..}}'
-- The pane's program is sh, which runs claude and then becomes a shell in
-- the worktree: Rex closes a pane when its program ends, so with claude as
-- the program, quitting it would take the pane along. The prompt goes to
-- claude as one argument after --; sh passes it on as "$@" and never parses
-- it. rexiew's pane becomes a shell after it in the same way. Its sh has job
-- control on (set -m), which makes rexiew the pane's foreground process:
-- shift+cmd+r finds rexiew by that, and would take sh for another program.
-- New Window gives its shift+cmd+n to the worktree tab; it stays in the
-- palette.
rex.unbind("shift+cmd+n", "client.window.new")
local workspaces = plugin("rex-workspaces")
if workspaces then
  workspaces.setup{
    repos = "ghq list --full-path",
    -- Herdr's worktrees, where the work before Rex was done
    history = function(repo) return { "~/.herdr/worktrees/" .. repo.name } end,
    layout = function(wt)
      local review = rexiew and { "sh", "-c", 'set -m; "$@"; exec "${SHELL:-/bin/sh}" -l', "sh",
        table.unpack(rexiew.command()) } or nil
      local prompt = wt.vars and wt.vars.prompt
      local agent = { "sh", "-c", 'claude "$@"; exec "${SHELL:-/bin/sh}" -l', "sh" }
      if prompt then
        agent[#agent + 1] = "--"
        agent[#agent + 1] = prompt
      end
      return rex.layout.vertical(0.67,
        rex.layout.horizontal(0.5, workspaces.pane(wt, agent, { label = "agent" }), workspaces.pane(wt, review)),
        workspaces.pane(wt))
    end,
  }
  rex.bind("ctrl+s>shift+g", "workspaces_open")
  rex.bind("shift+cmd+n", "workspaces_open")
  rex.bind("cmd+n", "workspaces_open_repo")
end

