-- rex-worktree-tabs: a Rex session per repository, and in it a tab per Git
-- worktree, with Claude Code and whatever other panes you lay out.
--
-- A session is named after its repository (owner/repo) and starts with a
-- shell in the main checkout. Both actions find it by that name or make it,
-- so a worktree lands in its repository's session wherever it is asked for.
--
-- Claude Code only: Claude Code owns a worktree's lifetime (`claude
-- --worktree`): when it exits it removes a clean worktree and asks about one
-- with changes. This plugin only creates the worktree first, so that the other
-- panes can start in it, and closes the tab once the worktree is gone. Its
-- pane is the plugin's, and must be in every layout; the rest of the layout is
-- yours. To let other agents run in its place, start from the places marked
-- "Claude Code only".
--
-- host.lua runs commands where the session is, worktree.lua and sessions.lua
-- look after those two, picker.lua asks, with what facts.lua finds out, and
-- scripts/ holds what runs outside Rex.
local host = require("rex-worktree-tabs.host")
local picker = require("rex-worktree-tabs.picker")
local sessions = require("rex-worktree-tabs.sessions")
local worktree = require("rex-worktree-tabs.worktree")

local M = {}

-- The panes for a layout.
M.claude = worktree.claude
M.pane = worktree.pane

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
    -- Checked before anything is made, so that a wrong one leaves nothing
    local wt = worktree.of(root, name)
    local built = layout(wt)
    if worktree.claude_panes(wt) ~= 1 then
      host.fail("the layout must have worktree_tabs.claude(wt) once: it is what removes the worktree")
    end

    local there = worktree.make(wt, base)
    local session_id, label = sessions.open(root)
    local tab = there and sessions.tabs(session_id)[name]
    local window_id = tab and tab.window_id
    if window_id then
      sessions.show(ctx, session_id, window_id)
    else
      window_id = sessions.new_tab(session_id, name, built)
      sessions.show(ctx, session_id)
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
      if host.needs_hand_over(ctx) then
        -- The focused pane's directory, for when its repository is the choice
        local ok, dir = pcall(host.pane_dir)
        return host.hand_over(ctx, "open repo", ok and dir or nil,
          "worktree_tabs_open_repo", args.repo and "repo=" .. args.repo)
      end

      local dir = args.repo or picker.ask_repo(ctx, opts)
      if dir == nil then return end

      local root = worktree.main_checkout(dir)
      local open = not args.repo and sessions.find(sessions.label(root))
      if open then
        local name = picker.ask_worktree(root, worktree.repo_name(root), open)
        if name == nil then return end
        if name ~= "" then return open_worktree(ctx, root, name) end
      end

      local session_id, label = sessions.open(root)
      sessions.show(ctx, session_id)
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
      local dir = args.repo or host.pane_dir()
      local away = host.needs_hand_over(ctx)
      local root = away and dir or worktree.main_checkout(dir)

      local name = args.name
      if name then
        local problem = worktree.name_problem(name)
        if problem then host.fail(problem) end
      else
        name = picker.ask_name(worktree.repo_name(root))
        if name == nil then return end
      end

      if away then
        return host.hand_over(ctx, name, dir, "worktree_tabs_open", "name=" .. name, "repo=" .. dir)
      end

      return open_worktree(ctx, root, name)
    end,
  }
end

return M
