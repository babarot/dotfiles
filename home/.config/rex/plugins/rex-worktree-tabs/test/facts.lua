local S = require("support")
local facts = require("rex-worktree-tabs.facts")

local function run(argv)
  local r = S.exec(argv)
  if r.stderr ~= "" then error(r.stderr) end
  return r.ok and r.stdout or nil
end

local function claude(dir, time)
  S.write(S.home .. "/.claude/projects/" .. dir:gsub("[^A-Za-z0-9]", "-") .. "/a.jsonl",
    '{"type":"mode"}\n'
    .. ('{"cwd":"%s","type":"user","message":"\\"timestamp\\":\\"2099-01-01T00:00:00Z\\"","timestamp":"%s"}\n'):format(dir, time)
    -- Written without anyone talking
    .. '{"type":"system","timestamp":"2090-01-01T00:00:00Z"}\n')
end
local function codex(name, dir, source, time)
  S.write(S.home .. "/.codex/sessions/2026/01/01/rollout-" .. name .. ".jsonl",
    ('{"timestamp":"2026-01-01T00:00:00Z","type":"session_meta","payload":{"cwd":"%s","source":%s}}\n'):format(dir, source)
    .. ('{"timestamp":"%s","type":"event_msg","payload":{"type":"task_complete"}}\n'):format(time))
end
local function copilot(name, dir, time)
  local at = S.home .. "/.copilot/session-state/" .. name
  S.write(at .. "/workspace.yaml", "id: " .. name .. "\ncwd: " .. dir .. "\nupdated_at: 2090-01-01T00:00:00Z\n")
  if time then
    S.write(at .. "/events.jsonl", ('{"type":"user.message","data":{},"timestamp":"%s"}\n'):format(time)
      .. '{"type":"session.shutdown","data":{},"timestamp":"2090-01-01T00:00:00Z"}\n')
  end
end

-- As the repository picker asks: each repository, its worktrees, and where
-- else its conversations were held, by name.
local function last(...)
  local places, found = {}, {}
  for _, dir in ipairs{ ... } do
    local elsewhere = "~/elsewhere/" .. dir:match("[^/]+$")
    places[#places + 1] = { dir, "at", dir }
    places[#places + 1] = { dir, "under", dir .. "/.claude/worktrees" }
    places[#places + 1] = { dir, "at", elsewhere }
    places[#places + 1] = { dir, "under", elsewhere }
  end
  local times, agents = facts.conversations(run, places)
  for dir, time in pairs(times) do
    found[dir] = os.date("!%Y-%m-%d %H:%M:%S", time) .. (agents[dir] and " " .. agents[dir] or "")
  end
  S.forget()
  return found
end

test("the last message counts, not what is written after it", function()
  claude("/r/a/web", "2026-01-05T01:02:03.456Z")
  S.eq(last("/r/a/web", "/r/a/none"), { ["/r/a/web"] = "2026-01-05 01:02:03" })
end)

test("conversations in worktrees and subdirectories count", function()
  claude("/r/a/web", "2026-01-01T00:00:00Z")
  claude("/r/a/web/.claude/worktrees/fix", "2026-01-02T00:00:00Z")
  S.eq(last("/r/a/web"), { ["/r/a/web"] = "2026-01-02 00:00:00" })
  claude("/r/a/web/sub/dir", "2026-01-03T00:00:00Z")
  S.eq(last("/r/a/web"), { ["/r/a/web"] = "2026-01-03 00:00:00" })
end)

test("a repository whose name starts with another's is not it", function()
  claude("/r/a/web", "2026-01-01T00:00:00Z")
  claude("/r/a/web-api", "2026-01-02T00:00:00Z")
  claude("/r/a/web-gone", "2026-01-03T00:00:00Z")
  S.eq(last("/r/a/web", "/r/a/web-api"),
    { ["/r/a/web"] = "2026-01-01 00:00:00", ["/r/a/web-api"] = "2026-01-02 00:00:00" })
end)

test("a place given for two repositories counts for neither", function()
  claude(S.home .. "/elsewhere/web/fix", "2026-01-01T00:00:00Z")
  S.eq(last("/r/a/web"), { ["/r/a/web"] = "2026-01-01 00:00:00" })
  claude(S.home .. "/elsewhere/web/fix", "2026-01-01T00:00:00Z")
  S.eq(last("/r/a/web", "/r/b/web"), {})
end)

test("Codex and Copilot CLI count, by name", function()
  claude("/r/a/web", "2026-01-01T00:00:00Z")
  codex("1", "/r/a/web", '"cli"', "2026-01-02T00:00:00Z")
  copilot("1", "/r/a/api/sub", "2026-01-03T00:00:00Z")
  codex("2", "/r/a/日本", '"vscode"', "2026-01-04T00:00:00Z")
  S.eq(last("/r/a/web", "/r/a/api", "/r/a/日本"), {
    ["/r/a/web"] = "2026-01-02 00:00:00 codex",
    ["/r/a/api"] = "2026-01-03 00:00:00 copilot",
    ["/r/a/日本"] = "2026-01-04 00:00:00 codex",
  })
end)

test("runs nobody talked in don't count", function()
  codex("1", "/r/a/web", '"exec"', "2026-01-01T00:00:00Z")
  codex("2", "/r/a/web", '{"subagent":"review"}', "2026-01-01T00:00:00Z")
  copilot("1", "/r/a/web")
  S.eq(last("/r/a/web"), {})
end)

test("without Perl there are no times", function()
  S.eq({ facts.conversations(function() end, { { "a", "at", "/a" } }) }, { {}, {} })
end)

test("how far a branch is from the default one, remote and local", function()
  local web = S.repo("alice/web")
  S.sh([[
    cd "$1"
    git commit -q --allow-empty -m 'not pushed'
    git worktree add -q -b fix ../web-fix
    git -C ../web-fix commit -q --allow-empty -m fix
    git commit -q --allow-empty -m 'not pushed either'
    git worktree add -q --detach ../web-old HEAD~2
    git init -q -b master '../no remote'
    git -C '../no remote' commit -q --allow-empty -m first
    git -C '../no remote' worktree add -q -b topic ../topic
    git -C ../topic commit -q --allow-empty -m topic
    git init -q ../empty
  ]], web)
  local at, got = web:match("^(.*)/"), {}
  local found = facts.branches(run, { web, at .. "/web-fix", at .. "/web-old", at .. "/no remote",
    at .. "/topic", at .. "/empty", at .. "/missing" })
  for path, b in pairs(found) do
    got[path:sub(#at + 2)] = ("%s%s %s(%d)"):format(b.branch, b.default and "*" or "", b.apart, b.ahead)
  end
  S.eq(got, {
    web = "main* ↑2(2)",
    ["web-fix"] = "fix ↑1 ↓1(1)",
    ["web-old"] = "detached ↓2(0)",
    ["no remote"] = "master* (0)",
    topic = "topic ↑1(1)",
    empty = "detached (0)",
  })
  S.sh('rm -rf "$TMP/src"')
end)

test("a default branch level with its remote, and behind it", function()
  local web = S.repo("alice/web")
  S.eq(facts.branches(run, { web })[web], { branch = "main", default = true, ahead = 0, apart = "" })
  S.sh([[
    cd "$1"
    git commit -q --allow-empty -m second
    git push -q origin main
    git reset -q --hard HEAD~1
  ]], web)
  S.eq(facts.branches(run, { web })[web], { branch = "main", default = true, ahead = 0, apart = "↓1" })
  S.eq(facts.branches(run, {}), {})
end)

test("how long ago, in one unit", function()
  local got = {}
  for i, s in ipairs{ -5, 5, 3599, 3600, 86399, 86400, 60 * 86400 - 1, 60 * 86400, 730 * 86400 } do
    got[i] = facts.ago(1e9, 1e9 + s)
  end
  S.eq(got, { "1m ago", "1m ago", "59m ago", "1h ago", "23h ago", "1d ago", "59d ago", "2mo ago", "2y ago" })
end)
