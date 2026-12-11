-- rex-worktree-tabs: a Rex session per repository, and in it a tab per Git
-- worktree, with Claude Code and whatever other panes you lay out.
--
-- A session is named after its repository (owner/repo) and starts with a
-- shell in the main checkout. Both actions find it by that name or make it,
-- so a worktree lands in its repository's session wherever it is asked for.
--
-- Claude Code owns a worktree's lifetime (`claude --worktree`): when it
-- exits it removes a clean worktree and asks about one with changes. This
-- plugin only creates the worktree first, so that the other panes can start
-- in it, and closes the tab once the worktree is gone.
local facts = require("rex-worktree-tabs.facts")
local scripts = require("rex-worktree-tabs.scripts")

local M = {}

local SHELL = "com.superlogical.terminal.shell"

-- Where `claude --worktree NAME` looks for a worktree, and the branch it
-- gives one. It adopts a worktree made here under these names, the removal
-- on exit included.
local DIR = "/.claude/worktrees/"
local BRANCH = "worktree-"

local function fail(message) error("rex-worktree-tabs: " .. message, 0) end

-- Run a command on the session's host. Returns trimmed output, or nil and
-- the error text. Rex servers before 1.0.2 have no rex.exec.session; the
-- action hands a remote session over (hand_over) before it gets here, so
-- rex.exec, which runs on this machine, is then the same host.
local function run(argv)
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
-- first. Returns nil and the reason when there is none.
local function find_checkout(dir)
  local out, err = git(dir, "worktree", "list", "--porcelain")
  if out == nil then return nil, err end
  local first = (out .. "\n\n"):match("^(.-)\n\n")
  if first:find("\nbare") then return nil, "bare repositories are not supported" end
  return first:match("^worktree ([^\n]+)")
end

local function main_checkout(dir)
  local root, err = find_checkout(dir)
  return root or fail(err)
end

local function exists(path) return run{ "test", "-d", path } ~= nil end

local function repo_name(root) return root:match("([^/]+)/*$") or root end

-- The session for a repository: owner/repo of its origin, the same for every
-- clone, or the directory's name without one.
local function session_label(root)
  local url = git(root, "remote", "get-url", "origin")
  local label = url and url:gsub("/+$", ""):gsub("%.git$", ""):match("[:/]([^:/]+/[^:/]+)$")
  return label or root:match("([^/]+)$")
end

-- The session of a repository, or nil when it is not open.
local function find_session(label)
  local listed, err = rex.call("session.list", {})
  if listed == nil then fail(err or "can't list the sessions") end
  for _, s in ipairs(listed.sessions or {}) do
    if s.label == label then return s.session_id end
  end
end

-- The repository's session, made with a shell in the main checkout when
-- there is none.
local function repo_session(root)
  local label = session_label(root)
  local found = find_session(label)
  if found then return found, label end
  local made, err = rex.call("session.create", {
    label = label,
    initial_windows = { {
      layout = rex.layout.block{ flavor = SHELL, options = { cwd = root } },
    } },
  })
  if made == nil then fail(err or "can't create the session") end
  return made.session_id, label
end

-- Calls a rex.session function for a session that may not be the action's
-- own. An app is attached to every session; `rex do` only to its own.
local function in_session(method, args)
  local result, err = method(args)
  if result == nil and tostring(err):find("not attached", 1, true) then
    rex.call("session.attach", { session_id = args.session_id })
    result, err = method(args)
  end
  return result, err
end

-- The tabs that worktrees are open in, by the name on Claude Code's pane.
-- Each has its window_id, and the block_id of that pane. Also returns all the
-- panes of the session, in the same form, and how many tabs it has.
local function open_tabs(session_id)
  local tabs, panes = {}, {}
  local view = in_session(rex.session.view, { session_id = session_id })
  for _, w in ipairs(view and view.windows or {}) do
    for _, layer in ipairs(w.layers) do
      for _, b in ipairs(layer.blocks) do
        local pane = { window_id = w.window_id, block_id = b.block_id }
        panes[#panes + 1] = pane
        if b.label and not tabs[b.label] then tabs[b.label] = pane end
      end
    end
  end
  return tabs, panes, #(view and view.windows or {})
end

-- What the program in some panes of open_tabs is doing: of several, the one
-- that wants a look the most (rank 1). nil when none says. Claude Code, Codex
-- and Copilot CLI report it, as can any program that speaks Rex's Program
-- Status Protocol; there is no telling a coding agent from the others, so all
-- that give a name count, as they do in Rex's own tabs. One without a name is
-- a bare progress bar. Has rank, app (nil for Claude Code, which goes without
-- saying here), word, and message, the program's own words, if any.
local STATES = {
  blocked = { word = "waiting", rank = 1 },
  error = { word = "error", rank = 2 },
  done = { word = "done", rank = 3 },
  working = { word = "working", rank = 4 },
  idle = { word = "idle", rank = 5 },
}
local function state_in(session_id, panes, wanted)
  local found
  for _, pane in ipairs(panes) do
    local status = wanted(pane.window_id) and rex.block.call("com.superlogical.terminal",
      "program_status", { session_id = session_id, block_id = pane.block_id })
    for _, r in ipairs(status and status.records or {}) do
      local state, app = STATES[r.state], r.effective_app or r.app
      if state and app and app ~= "" and (not found or state.rank < found.rank)
        -- What it last said stays in the pane after it ends
        and (not r.owner or run{ "kill", "-0", tostring(r.owner.pid) }) then
        found = { word = state.word, rank = state.rank, app = app ~= "claude-code" and app or nil,
          message = r.msg ~= "" and r.msg or nil }
      end
    end
  end
  return found
end

-- Show a session, and a tab in it if given, in the app that ran the action.
-- An agent or a script has no app, and leaves what is on screen alone.
local function show(ctx, session_id, window_id)
  if ctx.client_id and (window_id or session_id ~= ctx.session_id) then
    rex.client.queue("session.select", { session_id = session_id, window_id = window_id })
  end
end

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

-- The pane Claude Code runs in. args is a list of more arguments for it.
function M.claude(wt, args)
  local command = { "sh", "-c", scripts["claude.sh"], "rex-worktree-tabs", wt.root, wt.path, wt.branch,
    scripts["close-tab.lua"], scripts["clean-up.sh"], "claude", "--worktree", wt.name }
  for _, a in ipairs(args or {}) do command[#command + 1] = a end
  return rex.layout.block{
    flavor = SHELL,
    -- Rex's activity list names a pane by this, not by its tab, when the tab
    -- has several
    label = wt.name,
    -- From the main checkout, where Claude Code resolves the name
    options = { cwd = wt.root, command = command },
  }
end

-- Whether the session is on another machine and nothing can be run there
-- from here (rex.exec.session is missing).
local function needs_hand_over(ctx) return ctx.server ~= nil and not rex.exec.session end

local function hand_over(ctx, label, dir, ...)
  local block, err = rex.session.new_block{
    flavor = SHELL,
    label = label,
    options = { cwd = dir, command = { "sh", "-c", scripts["hand-over.sh"], "rex-worktree-tabs",
      ctx.block_id or "", label, ... } },
  }
  if block == nil then fail(err or "can't run on the session's host") end
  return { block_id = block.block_id }
end

-- The repositories to choose from: what the repos option prints, or without
-- it the one the focused pane is in.
local function choices(ctx, repos)
  if repos == nil then
    local here = ctx.block_id and find_checkout(pane_dir())
    return here and { here } or {}
  end
  if type(repos) == "string" then
    -- A login shell, as the Rex server may have been started without your PATH
    repos = { "sh", "-c", [[exec "${SHELL:-sh}" -lc "$1"]], "rex-worktree-tabs", repos }
  end
  local out, err = run(repos)
  if out == nil then fail("can't list the repositories: " .. err) end
  local paths = {}
  for path in out:gmatch("[^\n]+") do paths[#paths + 1] = path end
  return paths
end

-- A typed path, with ~ as the home directory of the session's host.
local function expand(path)
  if path ~= "~" and path:sub(1, 2) ~= "~/" then return path end
  return (run{ "sh", "-c", [[printf %s "$HOME"]] } or "~") .. path:sub(2)
end

-- Asks for a worktree's name until it is a good one. typed is what the field
-- starts with. Returns nil when cancelled.
local function ask_name(repo, typed)
  local problem = typed and name_problem(typed)
  while true do
    local why
    -- The title shares the line with what is typed, so it is kept short, and
    -- what varies in length goes to the row below
    typed, why = rex.ui.input{
      title = "Worktree",
      placeholder = "name (empty: make one up)",
      value = typed,
      confirm = problem and ("Try again: " .. problem) or ("Open in " .. repo),
    }
    if typed == nil then
      if why == "cancelled" then return end
      fail("can't ask for a name: " .. tostring(why))
    end
    local name = typed ~= "" and typed or generated_name()
    problem = name_problem(name)
    if not problem then return name end
  end
end

-- The names of the worktrees kept where Claude Code looks for them.
local function worktree_names(root)
  local names = {}
  local prefix = "worktree " .. root .. DIR
  for line in (git(root, "worktree", "list", "--porcelain") or ""):gmatch("[^\n]+") do
    local name = line:sub(1, #prefix) == prefix and line:sub(#prefix + 1)
    if name and not name_problem(name) then names[#names + 1] = name end
  end
  return names
end

-- The parts that are there, joined; nil when none is. They are arguments and
-- not a list, as a nil would end a list early.
local function join(separator, ...)
  local kept = {}
  for i = 1, select("#", ...) do
    local p = select(i, ...)
    if p and p ~= "" then kept[#kept + 1] = p end
  end
  return #kept > 0 and table.concat(kept, separator) or nil
end

-- Sorts rows: the open ones first, then by the last conversation, and the
-- rest in the order they came in.
local function sort_rows(rows)
  for i, r in ipairs(rows) do r.order = i end
  table.sort(rows, function(a, b)
    if a.open ~= b.open then return a.open end
    if a.time ~= b.time then return (a.time or 0) > (b.time or 0) end
    return a.order < b.order
  end)
end

-- The sessions of the repositories that are open, by path. Asking Git for
-- every repository's label takes too long, so only those that end in the name
-- of a session are asked.
local function open_sessions(paths)
  local found = {}
  local listed = rex.call("session.list", {})
  for _, s in ipairs(listed and listed.sessions or {}) do
    for _, path in ipairs(paths) do
      if s.label and s.label ~= "" and ("/" .. path):sub(-#s.label - 1) == "/" .. s.label
        and session_label(path) == s.label then
        found[path] = s.session_id
      end
    end
  end
  return found
end

-- The state in a worktree's tab.
local function tab_state(session_id, tab, panes)
  return state_in(session_id, panes, function(window_id) return window_id == tab.window_id end)
end

-- The state outside the worktrees' tabs, which is in the main checkout.
local function main_state(session_id, names, tabs, panes)
  local taken = {}
  for _, name in ipairs(names) do
    if tabs[name] then taken[tabs[name].window_id] = true end
  end
  return state_in(session_id, panes, function(window_id) return not taken[window_id] end)
end

-- The work going on in a session: the names of the worktrees open in it, and
-- the main checkout's branch if an agent runs there, the ones that want a look
-- first, with what the agent is doing unless idle. Also returns how many tabs
-- the session has.
local function work_in(path, branch, session_id)
  local tabs, panes, count = open_tabs(session_id)
  local names, work = worktree_names(path), {}
  local function add(name, state)
    local rank = state and state.rank or STATES.idle.rank
    local doing = state and join(" ", state.app, rank < STATES.idle.rank and state.word)
    work[#work + 1] = { text = name .. (doing and " (" .. doing .. ")" or ""), rank = rank, order = #work }
  end
  local main = main_state(session_id, names, tabs, panes)
  if main then add(branch, main) end
  for _, name in ipairs(names) do
    if tabs[name] then add(name, tab_state(session_id, tabs[name], panes)) end
  end
  table.sort(work, function(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    return a.order < b.order
  end)
  for i, w in ipairs(work) do work[i] = w.text end
  return #work > 0 and table.concat(work, ", ") or nil, count
end

-- The picker's items for the repositories. At the end of a row is how many tabs
-- it has open, and when you last talked with an agent there; below the name,
-- the work going on, or else the branch when it is not the default one or has
-- unpushed commits.
local function repo_items(paths, history)
  local places = {}
  for _, path in ipairs(paths) do
    places[#places + 1] = { path, "at", path }
    places[#places + 1] = { path, "under", path .. DIR:gsub("/$", "") }
    for _, dir in ipairs(history and history{ path = path, name = repo_name(path) } or {}) do
      places[#places + 1] = { path, "at", dir }
      places[#places + 1] = { path, "under", dir }
    end
  end
  local times, agents = facts.conversations(run, places)
  local sessions = open_sessions(paths)

  local rows, looked_at = {}, {}
  for _, path in ipairs(paths) do
    rows[#rows + 1] = { path = path, open = sessions[path] ~= nil, time = times[path] }
    -- Git takes too long for every repository, so only for those in use
    if sessions[path] or times[path] then looked_at[#looked_at + 1] = path end
  end
  sort_rows(rows)

  local branches, now, items = facts.branches(run, looked_at), os.time(), {}
  for i, r in ipairs(rows) do
    local b = branches[r.path]
    local work, count
    if r.open then work, count = work_in(r.path, b and b.branch or "main checkout", sessions[r.path]) end
    items[i] = {
      id = r.path,
      title = r.path:match("([^/]+/[^/]+)$") or r.path,
      subtitle = work
        or (b and (not b.default or b.ahead > 0) and join(" · ", b.branch, b.apart) or nil),
      icon = r.open and "terminal" or "folder",
      detail = join(" · ", count and count .. (count == 1 and " tab" or " tabs"),
        r.time and join(" ", agents[r.path], facts.ago(r.time, now))),
    }
  end
  return items
end

-- The picker's items for a repository's worktrees: how far each is from the
-- default branch, and what the agent in it is doing, or when you last talked
-- with one there.
-- Also returns what it is doing in the main checkout.
local function worktree_items(root, session_id)
  local places, paths, rows = {}, {}, {}
  local tabs, panes = open_tabs(session_id)
  local names = worktree_names(root)
  for i, name in ipairs(names) do
    paths[i] = root .. DIR .. name
    places[i] = { name, "at", paths[i] }
    rows[i] = { name = name, path = paths[i], open = tabs[name] ~= nil }
  end
  local times, agents = facts.conversations(run, places)
  for _, r in ipairs(rows) do r.time = times[r.name] end
  sort_rows(rows)

  local branches, now, items = facts.branches(run, paths), os.time(), {}
  for i, r in ipairs(rows) do
    local state = r.open and tab_state(session_id, tabs[r.name], panes) or nil
    local last = r.open and (state and join(" ", state.app, state.word) or "open") or (r.time and join(" ", agents[r.name], facts.ago(r.time, now)))
    items[i] = {
      id = r.name,
      title = r.name,
      subtitle = state and state.message,
      icon = "branch",
      detail = join(" · ", branches[r.path] and branches[r.path].apart, last),
    }
  end
  return items, main_state(session_id, names, tabs, panes)
end

-- What to do in a repository whose session is open: go there (first, so that
-- Return alone does it), open a worktree it has, or make one by typing its
-- name. Returns the worktree's name, "" to go there, or nil when cancelled.
local function ask_worktree(root, repo, session_id)
  local here = "/" -- an id can't be empty, and no worktree has this name
  local items, main = worktree_items(root, session_id)
  table.insert(items, 1, { id = here, title = "Go to the session", icon = "terminal",
    subtitle = main and main.message, detail = main and join(" ", main.app, main.word) })
  local answer, why = rex.ui.pick{
    title = repo,
    placeholder = "New worktree's name",
    allow_other = true,
    items = items,
  }
  if answer == nil then
    if why == "cancelled" then return end
    fail("can't ask for a worktree: " .. tostring(why))
  end
  if answer == here then return "" end
  if type(answer) ~= "table" then return answer end
  if answer.text ~= "" and name_problem(answer.text) then return ask_name(repo, answer.text) end
  return answer.text
end

local function default_layout(wt)
  return rex.layout.horizontal(0.6, M.claude(wt), M.pane(wt))
end

-- opts.repos   command that prints the repositories to choose from, a path
--              per line: a string for your login shell, or a list. Without
--              it, only the focused pane's repository is offered; a path can
--              be typed either way
-- opts.history function(repo) returning more directories that conversations
--              about a repository were held in or under; repo has path and
--              name
-- opts.base    what a new branch starts from, in the main checkout ("HEAD")
-- opts.layout  function(wt) returning a rex.layout; wt has name, path,
--              branch, root (the main checkout) and repo (its name)
function M.setup(opts)
  opts = opts or {}
  local base = opts.base or "HEAD"
  local layout = opts.layout or default_layout

  -- Goes to the worktree's tab, or opens one, making the worktree if needed.
  local function open_worktree(ctx, root, name)
    local wt = { name = name, root = root, repo = repo_name(root),
      path = root .. DIR .. name, branch = BRANCH .. name }
    local there = exists(wt.path)
    if not there then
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

    local session_id, label = repo_session(root)
    local tab = there and open_tabs(session_id)[name]
    local window_id = tab and tab.window_id
    if window_id then
      show(ctx, session_id, window_id)
    else
      local w, err = in_session(rex.session.new_window, {
        session_id = session_id, window_label = name, layout = layout(wt),
      })
      if w == nil then fail(err or "can't open a tab") end
      window_id = w.window_id
      show(ctx, session_id)
    end
    return { path = wt.path, branch = wt.branch, session = label, window_id = window_id }
  end

  rex.action{
    name = "worktree_tabs_open_repo",
    title = "Worktree Tabs: Open Repository…",
    description = "Go to a repository's session or start a worktree in it, or make the session",
    keywords = "git project",
    args = { repo = "string?" },
    run = function(ctx, args)
      if needs_hand_over(ctx) then
        -- The focused pane's directory, for when its repository is the choice
        local ok, dir = pcall(pane_dir)
        return hand_over(ctx, "open repo", ok and dir or nil, "worktree_tabs_open_repo", args.repo and "repo=" .. args.repo)
      end

      local dir = args.repo
      if not dir then
        local why
        dir, why = rex.ui.pick{
          title = "Repository",
          placeholder = "Filter, or type a path",
          allow_other = true,
          items = repo_items(choices(ctx, opts.repos), opts.history),
        }
        if dir == nil then
          if why == "cancelled" then return end
          fail("can't ask for a repository: " .. tostring(why))
        end
        if type(dir) == "table" then
          if dir.text == "" then return end
          dir = expand(dir.text)
        end
      end

      local root = main_checkout(dir)
      local open = not args.repo and find_session(session_label(root))
      if open then
        local name = ask_worktree(root, repo_name(root), open)
        if name == nil then return end
        if name ~= "" then return open_worktree(ctx, root, name) end
      end

      local session_id, label = repo_session(root)
      show(ctx, session_id)
      return { session_id = session_id, label = label }
    end,
  }

  rex.action{
    name = "worktree_tabs_open",
    title = "Worktree Tabs: Open Worktree…",
    description = "Create a Git worktree, or reopen one, and start Claude Code in it",
    keywords = "git claude",
    args = { name = "string?", repo = "string?" },
    run = function(ctx, args)
      local dir = args.repo or pane_dir()
      local away = needs_hand_over(ctx)
      local root = away and dir or main_checkout(dir)

      local name = args.name
      if name then
        local problem = name_problem(name)
        if problem then fail(problem) end
      else
        name = ask_name(repo_name(root))
        if name == nil then return end
      end

      if away then
        return hand_over(ctx, name, dir, "worktree_tabs_open", "name=" .. name, "repo=" .. dir)
      end

      return open_worktree(ctx, root, name)
    end,
  }
end

return M
