-- Sessions, one per repository, their tabs, and what goes on in them.
local host = require("rex-worktree-tabs.host")

local M = {}

-- The session for a repository: owner/repo of its origin, the same for every
-- clone, or the directory's name without one.
function M.label(root)
  local url = host.git(root, "remote", "get-url", "origin")
  local label = url and url:gsub("/+$", ""):gsub("%.git$", ""):match("[:/]([^:/]+/[^:/]+)$")
  return label or root:match("([^/]+)$")
end

-- The session of a repository, or nil when it is not open.
function M.find(label)
  local listed, err = rex.call("session.list", {})
  if listed == nil then host.fail(err or "can't list the sessions") end
  for _, s in ipairs(listed.sessions or {}) do
    if s.label == label then return s.session_id end
  end
end

-- The repository's session, made with a shell in the main checkout when
-- there is none.
function M.open(root)
  local label = M.label(root)
  local found = M.find(label)
  if found then return found, label end
  local made, err = rex.call("session.create", {
    label = label,
    initial_windows = { {
      layout = rex.layout.block{ flavor = host.SHELL, options = { cwd = root } },
    } },
  })
  if made == nil then host.fail(err or "can't create the session") end
  return made.session_id, label
end

-- Calls a rex.session function for a session that may not be the action's
-- own. An app is attached to every session; `rex do` only to its own.
function M.attached(method, args)
  local result, err = method(args)
  if result == nil and tostring(err):find("not attached", 1, true) then
    rex.call("session.attach", { session_id = args.session_id })
    result, err = method(args)
  end
  return result, err
end

-- The sessions of the repositories that are open, by path. Asking Git for
-- every repository's label takes too long, so only those that end in the name
-- of a session are asked.
function M.of(paths)
  local found = {}
  local listed = rex.call("session.list", {})
  for _, s in ipairs(listed and listed.sessions or {}) do
    for _, path in ipairs(paths) do
      if s.label and s.label ~= "" and ("/" .. path):sub(-#s.label - 1) == "/" .. s.label
        and M.label(path) == s.label then
        found[path] = s.session_id
      end
    end
  end
  return found
end

-- The tabs that worktrees are open in, by the name on Claude Code's pane.
-- Each has its window_id, and the block_id of that pane. Also returns all the
-- panes of the session, in the same form, and how many tabs it has.
function M.tabs(session_id)
  local tabs, panes = {}, {}
  local view = M.attached(rex.session.view, { session_id = session_id })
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

-- What the program in some panes of M.tabs is doing: of several, the one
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
M.IDLE = STATES.idle.rank

local function state_in(session_id, panes, wanted)
  local found
  for _, pane in ipairs(panes) do
    local status = wanted(pane.window_id) and rex.block.call("com.superlogical.terminal",
      "program_status", { session_id = session_id, block_id = pane.block_id })
    for _, r in ipairs(status and status.records or {}) do
      local state, app = STATES[r.state], r.effective_app or r.app
      if state and app and app ~= "" and (not found or state.rank < found.rank)
        -- What it last said stays in the pane after it ends
        and (not r.owner or host.run{ "kill", "-0", tostring(r.owner.pid) }) then
        found = { word = state.word, rank = state.rank, app = app ~= "claude-code" and app or nil,
          message = r.msg ~= "" and r.msg or nil }
      end
    end
  end
  return found
end

-- The state in a worktree's tab.
function M.tab_state(session_id, tab, panes)
  return state_in(session_id, panes, function(window_id) return window_id == tab.window_id end)
end

-- The state outside the worktrees' tabs, which is in the main checkout.
function M.main_state(session_id, names, tabs, panes)
  local taken = {}
  for _, name in ipairs(names) do
    if tabs[name] then taken[tabs[name].window_id] = true end
  end
  return state_in(session_id, panes, function(window_id) return not taken[window_id] end)
end

-- Opens a tab. Returns its window_id.
function M.new_tab(session_id, label, layout)
  local w, err = M.attached(rex.session.new_window, {
    session_id = session_id, window_label = label, layout = layout,
  })
  if w == nil then host.fail(err or "can't open a tab") end
  return w.window_id
end

-- Show a session, and a tab in it if given, in the app that ran the action.
-- An agent or a script has no app, and leaves what is on screen alone.
function M.show(ctx, session_id, window_id)
  if ctx.client_id and (window_id or session_id ~= ctx.session_id) then
    rex.client.queue("session.select", { session_id = session_id, window_id = window_id })
  end
end

return M
