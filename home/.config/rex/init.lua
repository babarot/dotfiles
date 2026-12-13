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

-- iTerm2 (Default and pro23 profiles, Keyboard Map): single-byte hex codes
rex.bind("ctrl+2", "pane.send_key", { key = "ctrl+space" })   -- 0x00
rex.bind("ctrl+3", "pane.send_key", { key = "esc" })          -- 0x1b
rex.bind("ctrl+4", "pane.send_key", { key = "ctrl+\\" })      -- 0x1c
rex.bind("ctrl+5", "pane.send_key", { key = "ctrl+]" })       -- 0x1d
rex.bind("ctrl+6", "pane.send_key", { key = "ctrl+shift+6" }) -- 0x1e
rex.bind("ctrl+7", "pane.send_key", { key = "ctrl+shift+-" }) -- 0x1f
rex.bind("ctrl+8", "pane.send_key", { key = "backspace" })    -- 0x7f
rex.bind("ctrl+-", "pane.send_key", { key = "ctrl+shift+-" }) -- 0x1f

-- A session per repository, and in it a tab per worktree (rex-workspaces).
-- cmd+n picks the repository instead of making an unnamed session, which
-- stays in the palette as New Session. The worktree tab is on the key Herdr
-- has for it (prefix+shift+g) too, laid out as Herdr's worktree spaces are:
-- Claude Code top left, reviewr top right, a shell across the bottom.
-- reviewr is Herdr's companion, so where it is gone its pane is a shell. The
-- plugin comes from Nix (nix/home-manager/tools/rex-workspaces.nix), which
-- writes the loader; without it, there is no plugin.
local dir = assert(package.path:match("^(.-)%?%.lua;")) .. "plugins/"
local loader = io.open(dir .. "rex-workspaces.lua")
if loader then
  loader:close()
  local workspaces = dofile(dir .. "rex-workspaces.lua")
  workspaces.setup{
    repos = "ghq list --full-path",
    -- Herdr's worktrees, where the work before Rex was done
    history = function(repo) return { "~/.herdr/worktrees/" .. repo.name } end,
    layout = function(wt)
      local reviewr = [[command -v herdr-reviewr >/dev/null && exec herdr-reviewr; exec "$SHELL"]]
      return rex.layout.vertical(0.67,
        rex.layout.horizontal(0.5, workspaces.pane(wt, "claude"), workspaces.pane(wt, reviewr)),
        workspaces.pane(wt))
    end,
  }
  rex.bind("ctrl+s>shift+g", "workspaces_open")
  rex.bind("ctrl+cmd+n", "workspaces_open")
  rex.bind("cmd+n", "workspaces_open_repo")
end

-- New Window, a slip away from the keys above. It stays in the palette.
rex.unbind("shift+cmd+n", "client.window.new")
