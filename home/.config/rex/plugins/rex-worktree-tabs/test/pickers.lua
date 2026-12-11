local S = require("support")

local function list(...) return { "printf", "%s\\n", ... } end
local function worktree(root, name)
  S.sh('git -C "$1" worktree add -q -b "worktree-$2" "$1/.claude/worktrees/$2"', root, name)
end
local function says(state, app, message, pid)
  return { app = app, effective_app = app, state = state, msg = message, owner = pid and { pid = pid } }
end
local function pane(label, ...) return { block_id = "pane-" .. label, label = label, records = { ... } } end
local function open_repo(world) return world.actions.worktree_tabs_open_repo.run({ client_id = "app", session_id = "here" }, {}) end

test("repositories: the open ones, then by the last conversation, then as listed", function()
  local web, notes, api, old = S.repo("alice/web"), S.repo("alice/notes"), S.repo("alice/api"), S.repo("alice/old")
  worktree(web, "fix")
  worktree(web, "new")
  worktree(web, "shut")
  S.sh('git -C "$1" switch -q -c draft; git -C "$1" commit -q --allow-empty -m draft', notes)
  S.talked(old, 5 * 86400)
  S.talked(notes, 3 * 86400)
  S.talked(web .. "/.claude/worktrees/fix", 300)
  local world = S.rex{ sessions = { { label = "alice/web", session_id = "web", windows = {
    { window_id = "w1", panes = { pane("shell") } },
    { window_id = "w2", panes = { pane("new", says("working", "claude-code")), pane("shell") } },
    { window_id = "w3", panes = { pane("fix", says("blocked", "claude-code", "Which one?")) } },
  } } } }
  S.setup{ repos = list(api, old, notes, web) }
  open_repo(world)
  S.eq(S.rows(world.asked[1]), {
    "terminal | alice/web | fix (waiting), new (working) | 3 tabs · 5m ago",
    "folder | alice/notes | draft · ↑1 | 3d ago",
    "folder | alice/old |  | 5d ago",
    "folder | alice/api |  | ",
  })
  S.eq(world.asked[1].items[1].id, web)
  S.forget()
end)

test("an open repository with nothing going on", function()
  local web = S.repo("alice/web")
  local world = S.rex{ sessions = { { label = "alice/web", session_id = "web",
    windows = { { window_id = "w1", panes = { pane("shell") } } } } } }
  S.setup{ repos = list(web) }
  open_repo(world)
  S.eq(S.rows(world.asked[1]), { "terminal | alice/web |  | 1 tab" })
end)

-- What the repository's row says with these panes in the main checkout's tab
-- and in the one of the worktree fix.
local function going_on(main, fix)
  local web = S.repo("alice/web")
  worktree(web, "fix")
  local world = S.rex{ sessions = { { label = "alice/web", session_id = "web", windows = {
    { window_id = "w1", panes = main }, { window_id = "w2", panes = fix },
  } } } }
  S.setup{ repos = list(web) }
  open_repo(world)
  return world.asked[1].items[1].subtitle
end

test("agents in the main checkout go by its branch, others than Claude Code by name", function()
  S.eq(going_on({ pane("shell", says("blocked", "codex")) }, { pane("fix") }), "main (codex waiting), fix")
  S.eq(going_on({ pane("shell", says("idle", "claude-code")) }, { pane("fix") }), "main, fix")
  S.eq(going_on({ pane("shell", says("idle", "copilot")) }, { pane("fix") }), "main (copilot), fix")
end)

test("of several agents in a tab, the one that wants a look the most", function()
  S.eq(going_on({ pane("shell") }, { pane("fix", says("working", "claude-code")), pane("side", says("error", "codex")) }),
    "fix (codex error)")
  S.eq(going_on({ pane("a", says("done", "claude-code")), pane("b", says("working", "codex")) }, { pane("fix") }),
    "main (done), fix")
end)

test("a state left by a program that ended, or without a name, doesn't count", function()
  S.eq(going_on({ pane("shell", says("blocked", "codex", nil, 99999999)) }, { pane("fix") }), "fix")
  S.eq(going_on({ pane("shell", says("working"), says("working", "")) }, { pane("fix") }), "fix")
  local alive = S.sh("sleep 60 >/dev/null 2>&1 & echo $!")
  S.eq(going_on({ pane("shell", says("blocked", "codex", nil, tonumber(alive))) }, { pane("fix") }), "main (codex waiting), fix")
  S.sh('kill "$1"', alive)
end)

test("worktrees: the way to the session, the open ones, then by the last conversation", function()
  local web = S.repo("alice/web")
  for _, name in ipairs{ "never", "old", "fix" } do worktree(web, name) end
  S.sh([[
    git -C "$1/.claude/worktrees/fix" commit -q --allow-empty -m fix
    git -C "$1" worktree add -q -b elsewhere "$1-elsewhere"
    git -C "$1" commit -q --allow-empty -m main
  ]], web)
  S.talked(web .. "/.claude/worktrees/old", 40 * 86400)
  local world = S.rex{ answers = { web }, sessions = { { label = "alice/web", session_id = "web", windows = {
    { window_id = "w1", panes = { pane("shell", says("working", "codex", "Running tests")) } },
    { window_id = "w2", panes = { pane("fix", says("blocked", "claude-code", "Which one?")) } },
  } } } }
  S.setup{ repos = list(web) }
  open_repo(world)
  S.eq(world.asked[2].title, "web")
  S.eq(S.rows(world.asked[2]), {
    "terminal | Go to the session | Running tests | codex working",
    "branch | fix | Which one? | ↑1 ↓1 · waiting",
    "branch | old |  | ↓1 · 40d ago",
    "branch | never |  | ↓1",
  })
  S.forget()
end)

test("more places where conversations were held", function()
  local web = S.repo("alice/web")
  S.talked(S.home .. "/elsewhere/web/fix", 7200)
  local world = S.rex()
  S.setup{ repos = list(web), history = function(repo)
    S.eq(repo, { path = web, name = "web" })
    return { "~/elsewhere/" .. repo.name }
  end }
  open_repo(world)
  S.eq(S.rows(world.asked[1]), { "folder | alice/web |  | 2h ago" })
  S.forget()
end)

test("without repos, the focused pane's repository", function()
  local web = S.repo("alice/web")
  worktree(web, "fix")
  local world = S.rex{ focused = web .. "/.claude/worktrees/fix" }
  S.setup()
  world.actions.worktree_tabs_open_repo.run({ client_id = "app", block_id = "pane" }, {})
  S.eq(world.asked[1].items[1].id, web)
  world.focused = S.tmp
  world.actions.worktree_tabs_open_repo.run({ client_id = "app", block_id = "pane" }, {})
  S.eq(world.asked[2].items, {})
end)

test("repos as a string is for the login shell, and its failure is told", function()
  local web = S.repo("alice/web")
  local world = S.rex()
  S.setup{ repos = "echo " .. web .. " | cat" }
  open_repo(world)
  S.eq(world.asked[1].items[1].title, "alice/web")
  S.setup{ repos = "echo no such thing >&2; exit 3" }
  S.fails("can't list the repositories: no such thing", open_repo, world)
end)
