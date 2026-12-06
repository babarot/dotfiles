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

-- Trial: hamedhsn/rex-worktrees (unlicensed, local only; not in dotfiles).
-- Loaded only when present, so a Mac without it still starts.
local ok, worktrees = pcall(require, "worktrees")
if ok then worktrees.setup{} end
