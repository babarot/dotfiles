-- What the prompts show, and asking them.
local facts = require("rex-worktree-tabs.facts")
local host = require("rex-worktree-tabs.host")
local sessions = require("rex-worktree-tabs.sessions")
local worktree = require("rex-worktree-tabs.worktree")

local M = {}

-- The repositories to choose from: what the repos option prints, or without
-- it the one the focused pane is in.
local function choices(ctx, repos)
  if repos == nil then
    local here = ctx.block_id and worktree.find_checkout(host.pane_dir())
    return here and { here } or {}
  end
  if type(repos) == "string" then
    -- A login shell, as the Rex server may have been started without your PATH
    repos = { "sh", "-c", [[exec "${SHELL:-sh}" -lc "$1"]], "rex-worktree-tabs", repos }
  end
  local out, err = host.run(repos)
  if out == nil then host.fail("can't list the repositories: " .. err) end
  local paths = {}
  for path in out:gmatch("[^\n]+") do paths[#paths + 1] = path end
  return paths
end

-- Asks for a worktree's name until it is a good one. typed is what the field
-- starts with. Returns nil when cancelled.
function M.ask_name(repo, typed)
  local problem = typed and worktree.name_problem(typed)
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
      host.fail("can't ask for a name: " .. tostring(why))
    end
    local name = typed ~= "" and typed or worktree.generated_name()
    problem = worktree.name_problem(name)
    if not problem then return name end
  end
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

-- The work going on in a session: the names of the worktrees open in it, and
-- the main checkout's branch if an agent runs there, the ones that want a look
-- first, with what the agent is doing unless idle. Also returns how many tabs
-- the session has.
local function work_in(path, branch, session_id)
  local tabs, panes, count = sessions.tabs(session_id)
  local names, work = worktree.names(path), {}
  local function add(name, state)
    local rank = state and state.rank or sessions.IDLE
    local doing = state and join(" ", state.app, rank < sessions.IDLE and state.word)
    work[#work + 1] = { text = name .. (doing and " (" .. doing .. ")" or ""), rank = rank, order = #work }
  end
  local main = sessions.main_state(session_id, names, tabs, panes)
  if main then add(branch, main) end
  for _, name in ipairs(names) do
    if tabs[name] then add(name, sessions.tab_state(session_id, tabs[name], panes)) end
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
    places[#places + 1] = { path, "under", path .. worktree.DIR:gsub("/$", "") }
    for _, dir in ipairs(history and history{ path = path, name = worktree.repo_name(path) } or {}) do
      places[#places + 1] = { path, "at", dir }
      places[#places + 1] = { path, "under", dir }
    end
  end
  local times, agents = facts.conversations(host.run, places)
  local open = sessions.of(paths)

  local rows, looked_at = {}, {}
  for _, path in ipairs(paths) do
    rows[#rows + 1] = { path = path, open = open[path] ~= nil, time = times[path] }
    -- Git takes too long for every repository, so only for those in use
    if open[path] or times[path] then looked_at[#looked_at + 1] = path end
  end
  sort_rows(rows)

  local branches, now, items = facts.branches(host.run, looked_at), os.time(), {}
  for i, r in ipairs(rows) do
    local b = branches[r.path]
    local work, count
    if r.open then work, count = work_in(r.path, b and b.branch or "main checkout", open[r.path]) end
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
-- with one there. Also returns what it is doing in the main checkout.
local function worktree_items(root, session_id)
  local places, paths, rows = {}, {}, {}
  local tabs, panes = sessions.tabs(session_id)
  local names = worktree.names(root)
  for i, name in ipairs(names) do
    paths[i] = root .. worktree.DIR .. name
    places[i] = { name, "at", paths[i] }
    rows[i] = { name = name, path = paths[i], open = tabs[name] ~= nil }
  end
  local times, agents = facts.conversations(host.run, places)
  for _, r in ipairs(rows) do r.time = times[r.name] end
  sort_rows(rows)

  local branches, now, items = facts.branches(host.run, paths), os.time(), {}
  for i, r in ipairs(rows) do
    local state = r.open and sessions.tab_state(session_id, tabs[r.name], panes) or nil
    local last
    if r.open then
      last = state and join(" ", state.app, state.word) or "open"
    elseif r.time then
      last = join(" ", agents[r.name], facts.ago(r.time, now))
    end
    items[i] = {
      id = r.name,
      title = r.name,
      subtitle = state and state.message,
      icon = "branch",
      detail = join(" · ", branches[r.path] and branches[r.path].apart, last),
    }
  end
  return items, sessions.main_state(session_id, names, tabs, panes)
end

-- What to do in a repository whose session is open: go there (first, so that
-- Return alone does it), open a worktree it has, or make one by typing its
-- name. Returns the worktree's name, "" to go there, or nil when cancelled.
function M.ask_worktree(root, repo, session_id)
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
    host.fail("can't ask for a worktree: " .. tostring(why))
  end
  if answer == here then return "" end
  if type(answer) ~= "table" then return answer end
  if answer.text ~= "" and worktree.name_problem(answer.text) then return M.ask_name(repo, answer.text) end
  return answer.text
end

-- Which repository, of those opts name or any by its path. Returns the path,
-- or nil when cancelled.
function M.ask_repo(ctx, opts)
  local answer, why = rex.ui.pick{
    title = "Repository",
    placeholder = "Filter, or type a path",
    allow_other = true,
    items = repo_items(choices(ctx, opts.repos), opts.history),
  }
  if answer == nil then
    if why == "cancelled" then return end
    host.fail("can't ask for a repository: " .. tostring(why))
  end
  if type(answer) ~= "table" then return answer end
  if answer.text == "" then return end
  return host.expand(answer.text)
end

return M
