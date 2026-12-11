local S = require("support")

local APP = { client_id = "app", session_id = "here", block_id = "pane" }
local web

local function worktree(name)
  S.sh('git -C "$1" worktree add -q -b "worktree-$2" "$1/.claude/worktrees/$2"', web, name)
end
-- The repository alice/web with the worktree fix open and shut not, its
-- session open if asked for, and the plugin set up.
local function start(world, opts)
  web = S.repo("alice/web")
  worktree("fix")
  worktree("shut")
  if world.open then
    world.sessions = { { label = "alice/web", session_id = "web", windows = {
      { window_id = "w1", panes = { { block_id = "b1", label = "shell" } } },
      { window_id = "w2", panes = { { block_id = "b2", label = "fix" }, { block_id = "b3" } } },
    } } }
  end
  S.rex(world)
  opts = opts or {}
  opts.repos = { "printf", "%s\\n", web }
  S.setup(opts)
  return world
end
local function pick(world, ...)
  world.answers = { web, ... }
  return world.actions.worktree_tabs_open_repo.run(APP, {})
end
local function labels(world)
  local found = {}
  for i, w in ipairs(world.sessions[1] and world.sessions[1].windows or {}) do found[i] = w.label or w.window_id end
  return found
end
local function branch(name) return S.sh('git -C "$1" symbolic-ref --short HEAD', web .. "/.claude/worktrees/" .. name) end

test("a repository that is not open gets a session, with a shell in the main checkout", function()
  local world = start{}
  local result = pick(world)
  S.eq(#world.asked, 1)
  S.eq(world.sessions[1].label, "alice/web")
  S.eq(world.sessions[1].windows[1].panes[1].options, { cwd = web })
  S.eq(world.queued, { { world.sessions[1].session_id } })
  S.eq(result, { session_id = world.sessions[1].session_id, label = "alice/web" })
end)

test("an open one: Return goes to its session", function()
  for _, answer in ipairs{ "/", { text = "" } } do
    local world = start{ open = true }
    pick(world, answer)
    S.eq(world.queued, { { "web" } })
    S.eq(labels(world), { "w1", "w2" })
  end
end)

test("an open worktree: its tab is shown", function()
  local world = start{ open = true }
  pick(world, "fix")
  S.eq(world.queued, { { "web", "w2" } })
  S.eq(labels(world), { "w1", "w2" })
end)

test("the session already on screen is not asked for again", function()
  local world = start{ open = true }
  world.answers = { web, "/" }
  world.actions.worktree_tabs_open_repo.run({ client_id = "app", session_id = "web" }, {})
  S.eq(world.queued, {})
end)

test("a worktree without a tab: it gets one", function()
  local world = start{ open = true }
  local result = pick(world, "shut")
  S.eq(labels(world), { "w1", "w2", "shut" })
  S.eq(world.queued, { { "web" } })
  S.eq(result, { path = web .. "/.claude/worktrees/shut", branch = "worktree-shut", session = "alice/web",
    window_id = world.sessions[1].windows[3].window_id })
end)

test("a typed name: a worktree is made, with Claude Code beside a shell", function()
  local world = start{ open = true }
  pick(world, { text = "new-one" })
  S.eq(branch("new-one"), "worktree-new-one")
  S.eq(labels(world), { "w1", "w2", "new-one" })
  local claude, shell = unpack(world.sessions[1].windows[3].panes)
  S.eq({ claude.label, claude.options.cwd }, { "new-one", web })
  S.eq(shell.options, { cwd = web .. "/.claude/worktrees/new-one" })
end)

test("a typed name that can't be used is asked for again", function()
  local world = start{ open = true }
  pick(world, { text = "new one" }, "../up", "good")
  S.eq({ world.asked[3].value, world.asked[3].confirm }, { "new one", "Try again: use letters, digits, - _ . only" })
  S.eq(world.asked[4].value, "../up")
  S.eq(branch("good"), "worktree-good")
end)

test("Esc at any prompt changes nothing", function()
  local world = start{ open = true }
  world.answers = {}
  S.eq(world.actions.worktree_tabs_open_repo.run(APP, {}), nil)
  S.eq(pick(world), nil)
  S.eq(pick(world, { text = "new one" }), nil)
  S.eq(world.actions.worktree_tabs_open.run(APP, { repo = web }), nil)
  S.eq({ labels(world), world.queued }, { { "w1", "w2" }, {} })
end)

test("a typed path, also from the home directory", function()
  local world = start{}
  S.sh('ln -s "$1" "$HOME/web"', web)
  world.answers = { { text = "~/web" } }
  world.actions.worktree_tabs_open_repo.run(APP, {})
  S.eq(world.sessions[1].label, "alice/web")
  world.answers = { { text = S.tmp } }
  S.fails("not a git repository", world.actions.worktree_tabs_open_repo.run, APP, {})
end)

test("a repository without origin goes by its directory", function()
  local world = start{}
  S.sh('git -C "$1" remote remove origin', web)
  pick(world)
  S.eq(world.sessions[1].label, "web")
end)

test("the worktree action asks for a name, or makes one up", function()
  local world = start{ focused = nil }
  world.focused = web .. "/.claude/worktrees/fix"
  world.answers = { "" }
  local result = world.actions.worktree_tabs_open.run(APP, {})
  S.eq({ world.asked[1].title, world.asked[1].confirm }, { "Worktree", "Open in web" })
  S.eq(result.branch:match("^worktree%-%a+%-%a+%-%x%x%x%x$"), result.branch)
  S.eq(result.path, web .. "/.claude/worktrees/" .. result.branch:gsub("^worktree%-", ""))
end)

test("from a script: no prompt, and what is on screen stays", function()
  local world = start{}
  world.actions.worktree_tabs_open.run({ session_id = "here" }, { name = "agent", repo = web })
  world.actions.worktree_tabs_open_repo.run({ session_id = "here" }, { repo = web })
  S.eq({ world.asked, world.queued, labels(world)[2] }, { {}, {}, "agent" })
  for _, name in ipairs{ "a b", "-x", "a..b", "a.lock", ("x"):rep(65), "" } do
    S.fails("use ", world.actions.worktree_tabs_open.run, APP, { name = name, repo = web })
  end
end)

test("a branch left from before is checked out again, not reset", function()
  local world = start{}
  S.sh('git -C "$1" branch worktree-back "$(git -C "$1" commit-tree -m kept HEAD^{tree})"', web)
  world.actions.worktree_tabs_open.run(APP, { name = "back", repo = web })
  S.eq(S.sh('git -C "$1" log -1 --format=%s', web .. "/.claude/worktrees/back"), "kept")
end)

test("what a new branch starts from", function()
  local world = start({}, { base = "origin/main" })
  S.sh('git -C "$1" commit -q --allow-empty -m "not pushed"', web)
  world.actions.worktree_tabs_open.run(APP, { name = "clean", repo = web })
  S.eq(S.sh('git -C "$1" log -1 --format=%s', web .. "/.claude/worktrees/clean"), "first")
  S.eq(S.exec{ "git", "-C", web, "rev-parse", "worktree-clean@{upstream}" }.ok, false)
end)

test("a layout of one's own", function()
  local plugin, seen
  local world = start({}, { layout = function(wt)
    seen = wt
    return rex.layout.vertical(0.5, plugin.pane(wt, "make watch"), plugin.claude(wt, { "--model", "opus" }))
  end })
  plugin = require("rex-worktree-tabs")
  world.actions.worktree_tabs_open.run(APP, { name = "fix", repo = web })
  S.eq(seen, { name = "fix", root = web, repo = "web", path = web .. "/.claude/worktrees/fix", branch = "worktree-fix" })
  local watch, claude = unpack(world.sessions[1].windows[2].panes)
  S.eq(watch.options, { cwd = seen.path, command = { "sh", "-c", "make watch" } })
  local command = claude.options.command
  S.eq({ unpack(command, #command - 4) }, { "claude", "--worktree", "fix", "--model", "opus" })
end)

test("a bare repository is refused", function()
  local world = start{}
  S.fails("bare repositories are not supported", world.actions.worktree_tabs_open.run, APP,
    { name = "fix", repo = S.tmp .. "/origin/alice/web" })
end)

test("a session elsewhere, on an old server: the action is run there, out of sight", function()
  local away = { client_id = "app", session_id = "here", block_id = "pane", server = "studio" }
  local world = start{ focused = "/there/web" }
  world.answers = { "new" }
  world.actions.worktree_tabs_open_repo.run(away, {})
  world.actions.worktree_tabs_open.run(away, {})
  local got = {}
  for i, b in ipairs(world.hidden) do
    local c = b.options.command
    got[i] = { b.options.cwd, c[1], unpack(c, 5) }
  end
  S.eq(got, {
    { "/there/web", "sh", "pane", "open repo", "worktree_tabs_open_repo" },
    { "/there/web", "sh", "pane", "new", "worktree_tabs_open", "name=new", "repo=/there/web" },
  })
  S.eq(#world.asked, 1)
end)

test("a session elsewhere, on a newer server: commands are run on its host", function()
  local world = start{ open = true }
  local count = 0
  rex.exec = setmetatable({ session = function(argv)
    count = count + 1
    local r = S.exec(argv)
    return { ok = r.ok, output = ((r.stdout .. r.stderr):gsub("\n", "\r\n")) }
  end }, { __call = function() error("run on this machine") end })
  world.answers = { web, "shut" }
  world.actions.worktree_tabs_open_repo.run({ client_id = "app", session_id = "here", server = "studio" }, {})
  S.eq({ labels(world), world.hidden, count > 0 }, { { "w1", "w2", "shut" }, {}, true })
end)

test("a layout must have Claude Code's pane once", function()
  local plugin
  local world = start({}, { layout = function(wt)
    if wt.name == "twice" then return rex.layout.horizontal(0.5, plugin.claude(wt), plugin.claude(wt)) end
    return plugin.pane(wt)
  end })
  plugin = require("rex-worktree-tabs")
  for _, name in ipairs{ "none", "twice" } do
    S.fails("the layout must have worktree_tabs.claude(wt) once", world.actions.worktree_tabs_open.run, APP,
      { name = name, repo = web })
  end
  S.eq({ world.sessions, S.exec{ "test", "-e", web .. "/.claude/worktrees/none" }.ok }, { {}, false })
end)
