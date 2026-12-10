-- worktree-tab: one key opens a new Git worktree in a Rex tab, with Claude
-- Code and whatever other panes you lay out, all working in that worktree.
--
-- Claude Code owns the worktree's lifetime (`claude --worktree`): when it
-- exits it removes a clean worktree and asks about one with changes. This
-- plugin only creates the worktree first, so that the other panes can start
-- in it, and closes the tab once the worktree is gone.
local M = {}

local SHELL = "com.superlogical.terminal.shell"

-- Where `claude --worktree NAME` looks for a worktree, and the branch it
-- gives one. It adopts a worktree made here under these names, the removal
-- on exit included.
local DIR = "/.claude/worktrees/"
local BRANCH = "worktree-"

local function fail(message) error("worktree_tab: " .. message, 0) end

-- Set while the action runs: whether the session is on another machine than
-- the one whose init.lua defines the action.
local remote = false

-- Run a command on the session's host. Returns trimmed output, or nil and
-- the error text. Rex servers before 1.0.2 have no rex.exec.session, and
-- rex.exec runs here: for a remote session that could make the worktree in a
-- checkout at the same path on the wrong machine, so it is refused.
local function run(argv)
  local r, err, out
  if rex.exec.session then
    r, err = rex.exec.session(argv, { timeout = 20 })
    out = r and r.output:gsub("\r", "")
  elseif remote then
    fail("a session on another machine needs Rex server 1.0.2 or later here")
  else
    r, err = rex.exec(argv, { timeout = 20 })
    out = r and (r.ok and r.stdout or r.stderr)
  end
  if r == nil then return nil, err or (argv[1] .. " did not run") end
  out = out:gsub("%s+$", "")
  if not r.ok then return nil, out end
  return out
end

local function git(dir, ...) return run{ "git", "-C", dir, ... } end

-- The directory of the program running in the focused pane. Asked from the
-- process, as the terminal's pwd is empty without shell integration.
local function pane_dir()
  local p, err = rex.block.call("com.superlogical.terminal", "process", {})
  if p == nil then fail(err or "can't read the focused pane") end
  local dir = (p.foreground and p.foreground.cwd) or (p.child and p.child.cwd)
  if not dir then fail("can't tell the focused pane's directory") end
  return dir
end

-- The main checkout, also from inside one of its worktrees: Git lists it
-- first.
local function main_checkout(dir)
  local out, err = git(dir, "worktree", "list", "--porcelain")
  if out == nil then fail(err) end
  local first = (out .. "\n\n"):match("^(.-)\n\n")
  if first:find("\nbare") then fail("bare repositories are not supported") end
  return first:match("^worktree ([^\n]+)")
end

local function exists(path) return run{ "test", "-d", path } ~= nil end

-- Names like rapid-harbor-bf26 for when none is given: the words tell them
-- apart at a glance, the hex keeps two from clashing.
local ADJECTIVES = { "amber", "brave", "calm", "crisp", "eager", "gentle",
  "keen", "lucky", "mellow", "nimble", "quiet", "rapid", "silver", "vivid" }
local NOUNS = { "breeze", "canyon", "cedar", "comet", "falcon", "forest",
  "garden", "harbor", "island", "meadow", "orbit", "pebble", "river", "summit" }
local seeded = false
local function generated_name()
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
local function name_problem(name)
  if #name > 64 then return "use at most 64 characters" end
  if not name:find("^[%w_][%w_.-]*$") or name:find("%.%.") or name:find("%.lock$") then
    return "use letters, digits, - _ . only"
  end
end

-- A pane in the worktree. command is a list, or a string for sh; without it
-- the pane is your shell.
function M.pane(wt, command)
  if type(command) == "string" then command = { "sh", "-c", command } end
  return rex.layout.block{
    flavor = SHELL,
    options = { cwd = wt.path, command = command },
  }
end

-- Closes the tab that holds the pane it runs in.
local CLOSE_TAB = [[
for _, w in ipairs(rex.session.view{}.windows) do
  for _, layer in ipairs(w.layers) do
    for _, b in ipairs(layer.blocks) do
      if b.block_id == rex.args.pane then
        return rex.session.close_window{ window_id = w.window_id }
      end
    end
  end
end
]]

-- $1: worktree path, $2: CLOSE_TAB, the rest: the claude command.
-- A failed start (a repository whose trust dialog was never answered, say)
-- leaves a shell, so that its message can be read and acted on.
local CLAUDE = [[
path=$1 close_tab=$2
shift 2
"$@"
status=$?
if [ ! -d "$path" ]; then
  exec rex do -e "$close_tab" pane="$REX_BLOCK"
elif [ "$status" -ne 0 ]; then
  echo "claude exited with status $status; the worktree is kept"
  exec "${SHELL:-sh}"
fi
]]

-- The pane Claude Code runs in. args is a list of more arguments for it.
function M.claude(wt, args)
  local command = { "sh", "-c", CLAUDE, "worktree-tab", wt.path, CLOSE_TAB,
    "claude", "--worktree", wt.name }
  for _, a in ipairs(args or {}) do command[#command + 1] = a end
  return rex.layout.block{
    flavor = SHELL,
    -- From the main checkout, where Claude Code resolves the name
    options = { cwd = wt.root, command = command },
  }
end

local function default_layout(wt)
  return rex.layout.horizontal(0.6, M.claude(wt), M.pane(wt))
end

-- opts.base    what a new branch starts from, in the main checkout ("HEAD")
-- opts.layout  function(wt) returning a rex.layout; wt has name, path,
--              branch, root (the main checkout) and repo (its name)
function M.setup(opts)
  opts = opts or {}
  local base = opts.base or "HEAD"
  local layout = opts.layout or default_layout

  rex.action{
    name = "worktree_tab",
    title = "Worktree: Open in a New Tab…",
    description = "Create a Git worktree, or reopen one, and start Claude Code in it",
    keywords = "git claude",
    args = { name = "string?", repo = "string?" },
    run = function(ctx, args)
      remote = ctx.server ~= nil
      local root = main_checkout(args.repo or pane_dir())
      local repo = root:match("([^/]+)$")

      local name, problem = args.name, nil
      if name then
        problem = name_problem(name)
        if problem then fail(problem) end
      else
        local typed = ""
        repeat
          local why
          typed, why = rex.ui.input{
            title = problem and ("Name: " .. problem) or ("New worktree in " .. repo),
            placeholder = "name (empty: make one up)",
            value = typed,
            confirm = "Open Worktree",
          }
          if typed == nil then
            if why == "cancelled" then return end
            fail("can't ask for a name: " .. tostring(why))
          end
          name = typed ~= "" and typed or generated_name()
          problem = name_problem(name)
        until not problem
      end

      local wt = { name = name, root = root, repo = repo,
        path = root .. DIR .. name, branch = BRANCH .. name }
      if not exists(wt.path) then
        -- A branch left from before is checked out again, not reset
        local known = git(root, "rev-parse", "--verify", "--quiet", "refs/heads/" .. wt.branch)
        local _, err
        if known then
          _, err = git(root, "worktree", "add", wt.path, wt.branch)
        else
          _, err = git(root, "worktree", "add", "--no-track", "-b", wt.branch, wt.path, base)
        end
        if err then fail(err) end
      end

      local w, err = rex.session.new_window{ window_label = name, layout = layout(wt) }
      if w == nil then fail(err or "can't open a tab") end
      return { path = wt.path, branch = wt.branch, window_id = w.window_id }
    end,
  }
end

return M
