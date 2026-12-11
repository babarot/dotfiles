-- Worktrees, where Claude Code keeps its own, and the panes that run in them.
local host = require("rex-worktree-tabs.host")
local scripts = require("rex-worktree-tabs.scripts")

local M = {}

-- Claude Code only: where `claude --worktree NAME` looks for a worktree, and the branch it
-- gives one. It adopts a worktree made here under these names, the removal
-- on exit included.
M.DIR = "/.claude/worktrees/"
local BRANCH = "worktree-"

-- The main checkout, also from inside one of its worktrees: Git lists it
-- first. Returns nil and the reason when there is none.
function M.find_checkout(dir)
  local out, err = host.git(dir, "worktree", "list", "--porcelain")
  if out == nil then return nil, err end
  local first = (out .. "\n\n"):match("^(.-)\n\n")
  if first:find("\nbare") then return nil, "bare repositories are not supported" end
  return first:match("^worktree ([^\n]+)")
end

function M.main_checkout(dir)
  local root, err = M.find_checkout(dir)
  return root or host.fail(err)
end

function M.repo_name(root) return root:match("([^/]+)/*$") or root end

-- Names like rapid-harbor-bf26 for when none is given: the words tell them
-- apart at a glance, the hex keeps two from clashing.
local ADJECTIVES = { "amber", "brave", "calm", "crisp", "eager", "gentle",
  "keen", "lucky", "mellow", "nimble", "quiet", "rapid", "silver", "vivid" }
local NOUNS = { "breeze", "canyon", "cedar", "comet", "falcon", "forest",
  "garden", "harbor", "island", "meadow", "orbit", "pebble", "river", "summit" }
local seeded = false
function M.generated_name()
  if not seeded then
    -- The address of a new table differs between calls in the same second
    math.randomseed(os.time() + (tonumber(tostring({}):match("0x(%x+)") or "0", 16) % 1e6))
    seeded = true
  end
  return ("%s-%s-%04x"):format(ADJECTIVES[math.random(#ADJECTIVES)],
    NOUNS[math.random(#NOUNS)], math.random(0, 0xffff))
end

-- What is wrong with a name, or nil. Stricter than Git, as it is also a
-- directory name and an argument to Claude Code.
function M.name_problem(name)
  if #name > 64 then return "use at most 64 characters" end
  if not name:find("^[%w_][%w_.-]*$") or name:find("%.%.") or name:find("%.lock$") then
    return "use letters, digits, - _ . only"
  end
end

-- The names of the worktrees kept where Claude Code looks for them.
function M.names(root)
  local names = {}
  local prefix = "worktree " .. root .. M.DIR
  for line in (host.git(root, "worktree", "list", "--porcelain") or ""):gmatch("[^\n]+") do
    local name = line:sub(1, #prefix) == prefix and line:sub(#prefix + 1)
    if name and not M.name_problem(name) then names[#names + 1] = name end
  end
  return names
end

-- The worktree of that name, as a layout is given it. Claude Code only: where
-- Claude Code adopts it.
function M.of(root, name)
  return { name = name, root = root, repo = M.repo_name(root),
    path = root .. M.DIR .. name, branch = BRANCH .. name }
end

-- Makes the worktree from base unless it is there. Returns whether it was.
function M.make(wt, base)
  local root = wt.root
  if host.exists(wt.path) then return true end
  -- A branch left from before is checked out again, not reset
  local known = host.git(root, "rev-parse", "--verify", "--quiet", "refs/heads/" .. wt.branch)
  local _, err
  if known then
    _, err = host.git(root, "worktree", "add", wt.path, wt.branch)
  else
    _, err = host.git(root, "worktree", "add", "--no-track", "-b", wt.branch, wt.path, base)
  end
  if err then host.fail(err) end
  return false
end

-- A pane in the worktree. command is a list, or a string for sh; without it
-- the pane is your shell.
function M.pane(wt, command)
  if type(command) == "string" then command = { "sh", "-c", command } end
  return rex.layout.block{
    flavor = host.SHELL,
    options = { cwd = wt.path, command = command },
  }
end

-- How many Claude Code panes a layout was given, by its wt
local claude_panes = setmetatable({}, { __mode = "k" })
function M.claude_panes(wt) return claude_panes[wt] or 0 end

-- Claude Code only: the pane Claude Code runs in, which looks after the worktree:
-- see scripts/claude.sh. args is a list of more arguments for it.
function M.claude(wt, args)
  claude_panes[wt] = M.claude_panes(wt) + 1
  local command = { "sh", "-c", scripts["claude.sh"], "rex-worktree-tabs", wt.root, wt.path, wt.branch,
    scripts["close-tab.lua"], scripts["clean-up.sh"], "claude", "--worktree", wt.name }
  for _, a in ipairs(args or {}) do command[#command + 1] = a end
  return rex.layout.block{
    flavor = host.SHELL,
    -- Rex's activity list names a pane by this, not by its tab, when the tab
    -- has several
    label = wt.name,
    -- From the main checkout, where Claude Code resolves the name
    options = { cwd = wt.root, command = command },
  }
end

return M
