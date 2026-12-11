-- Running things on the machine that hosts the session, which may not be the
-- one this runs on.
local scripts = require("rex-worktree-tabs.scripts")

local M = {}

-- The flavor of a block that runs a shell or a command.
M.SHELL = "com.superlogical.terminal.shell"

-- Ends the action with an error, shown without a position.
function M.fail(message) error("rex-worktree-tabs: " .. message, 0) end

-- Run a command on the session's host. Returns trimmed output, or nil and
-- the error text. Rex servers before 1.0.2 have no rex.exec.session; the
-- action hands a remote session over (M.hand_over) before it gets here, so
-- rex.exec, which runs on this machine, is then the same host.
function M.run(argv)
  local r, err, out
  if rex.exec.session then
    r, err = rex.exec.session(argv, { timeout = 20 })
    out = r and r.output:gsub("\r", "")
  else
    r, err = rex.exec(argv, { timeout = 20 })
    out = r and (r.ok and r.stdout or r.stderr)
  end
  if r == nil then return nil, err or (argv[1] .. " did not run") end
  out = out:gsub("%s+$", "")
  if not r.ok then return nil, out end
  return out
end

function M.git(dir, ...) return M.run{ "git", "-C", dir, ... } end

-- The directory of the program running in the focused pane. Asked from the
-- process, as the terminal's pwd is empty without shell integration.
function M.pane_dir()
  local p, err = rex.block.call("com.superlogical.terminal", "process", {})
  if p == nil then M.fail(err or "can't read the focused pane") end
  local dir = (p.foreground and p.foreground.cwd) or (p.child and p.child.cwd)
  if not dir then M.fail("can't tell the focused pane's directory") end
  return dir
end

function M.exists(path) return M.run{ "test", "-d", path } ~= nil end

-- A typed path, with ~ as the home directory of the session's host.
function M.expand(path)
  if path ~= "~" and path:sub(1, 2) ~= "~/" then return path end
  return (M.run{ "sh", "-c", [[printf %s "$HOME"]] } or "~") .. path:sub(2)
end

-- Whether the session is on another machine and nothing can be run there
-- from here (rex.exec.session is missing).
function M.needs_hand_over(ctx) return ctx.server ~= nil and not rex.exec.session end

-- Runs an action there instead, as hand-over.sh says.
function M.hand_over(ctx, label, dir, ...)
  local block, err = rex.session.new_block{
    flavor = M.SHELL,
    label = label,
    options = { cwd = dir, command = { "sh", "-c", scripts["hand-over.sh"], "rex-worktree-tabs",
      ctx.block_id or "", label, ... } },
  }
  if block == nil then M.fail(err or "can't run on the session's host") end
  return { block_id = block.block_id }
end

return M
