-- A stand-in for Rex, and helpers to set up repositories. Commands the plugin
-- runs are really run.
local S = {}

S.tmp = assert(os.getenv("TMP"))
S.home = assert(os.getenv("HOME"))

local function quote(s) return "'" .. tostring(s):gsub("'", [['\'']]) .. "'" end
S.quote = quote

local function read(path)
  local f = io.open(path)
  if not f then return nil end
  local text = f:read("*a")
  f:close()
  return text
end
S.read = read

function S.write(path, text)
  os.execute("mkdir -p " .. quote(path:match("^(.*)/")))
  local f = assert(io.open(path, "w"))
  f:write(text)
  f:close()
end

-- Runs a command as rex.exec does.
function S.exec(argv)
  local words = {}
  for i, a in ipairs(argv) do
    assert(type(a) == "string", "argument " .. i .. " is no string")
    words[i] = quote(a)
  end
  local out, err = S.tmp .. "/stdout", S.tmp .. "/stderr"
  local p = io.popen(table.concat(words, " ") .. " >" .. out .. " 2>" .. err .. " </dev/null; echo $?")
  local code = tonumber(p:read("*a"))
  p:close()
  return { ok = code == 0, code = code, stdout = read(out), stderr = read(err) }
end

-- Runs a script for the test itself, which has to succeed. Returns its output.
function S.sh(script, ...)
  local r = S.exec{ "sh", "-euc", script, "sh", ... }
  if not r.ok then error("failed: " .. script .. "\n" .. r.stderr, 2) end
  return (r.stdout:gsub("%s+$", ""))
end

-- A repository owner/name with one commit on main, pushed to its origin.
function S.repo(label)
  local path = S.tmp .. "/src/" .. label
  S.sh([[
    rm -rf "$1" "$3"
    git init -q --bare -b main "$3"
    git init -q -b main "$1"
    cd "$1"
    git remote add origin "git@example.com:$2.git"
    git config "url.$3.insteadOf" "git@example.com:$2.git"
    git commit -q --allow-empty -m first
    git push -q origin main
    git remote set-head origin main
  ]], path, label, S.tmp .. "/origin/" .. label)
  return path
end

-- A transcript of Claude Code whose last message was some seconds ago.
function S.talked(dir, seconds)
  S.write(S.home .. "/.claude/projects/" .. dir:gsub("[^A-Za-z0-9]", "-") .. "/a.jsonl",
    ('{"cwd":"%s","type":"user","timestamp":"%s"}\n'):format(dir, os.date("!%Y-%m-%dT%H:%M:%S.000Z", os.time() - seconds)))
end

function S.forget() S.sh('rm -rf "$HOME/.claude" "$HOME/.codex" "$HOME/.copilot"') end

-- Compares two values, tables by what is in them.
local function show(v, indent)
  if type(v) ~= "table" then return type(v) == "string" and ("%q"):format(v) or tostring(v) end
  local keys, lines = {}, {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  indent = indent or ""
  for _, k in ipairs(keys) do
    lines[#lines + 1] = indent .. "  " .. tostring(k) .. " = " .. show(v[k], indent .. "  ")
  end
  return "{\n" .. table.concat(lines, "\n") .. "\n" .. indent .. "}"
end
function S.eq(got, want, what)
  local g, w = show(got), show(want)
  if g ~= w then error((what and what .. ": " or "") .. "got " .. g .. "\nwant " .. w, 2) end
end

function S.fails(want, run, ...)
  local ok, err = pcall(run, ...)
  if ok then error("did not fail", 2) end
  if not tostring(err):find(want, 1, true) then error("failed with: " .. tostring(err), 2) end
end

local ICONS = {}
for name in ("document folder branch terminal code server database package globe link person tag clock star gear plus"):gmatch("%S+") do
  ICONS[name] = true
end

-- Sets up the rex global. Returns what the test looks at and changes:
--   sessions  { label, session_id, windows = { { window_id, panes = { { block_id, label, records } } } } }
--   answers   what is answered to rex.ui, in order; none left cancels
--   asked     the options of each prompt
--   queued    what was sent to the app
--   hidden    the blocks made outside any tab
--   focused   the directory of the focused pane
function S.rex(world)
  world = world or {}
  world.sessions = world.sessions or {}
  for _, key in ipairs{ "answers", "asked", "queued", "hidden", "actions" } do world[key] = world[key] or {} end
  local attached, ids = { here = true }, 0
  local function new_id(prefix) ids = ids + 1 return prefix .. ids end

  local function session(id)
    for _, s in ipairs(world.sessions) do
      if s.session_id == id then return s end
    end
  end
  -- The panes of a layout, as a window has them
  local function panes_of(layout, found)
    found = found or {}
    if layout.block then
      found[#found + 1] = { block_id = new_id("block"), label = layout.block.label, options = layout.block.options }
    else
      for _, part in ipairs(layout.parts) do panes_of(part, found) end
    end
    return found
  end
  local function split(_, ...) return { parts = { ... } } end
  local function ask(o)
    world.asked[#world.asked + 1] = o
    local answer = table.remove(world.answers, 1)
    if answer == nil then return nil, "cancelled" end
    return answer
  end

  rex = {
    exec = setmetatable({}, { __call = function(_, argv) return S.exec(argv) end }),
    action = function(a) world.actions[a.name] = a end,
    layout = {
      block = function(b)
        assert(b.flavor == "com.superlogical.terminal.shell")
        return { block = b }
      end,
      horizontal = split,
      vertical = split,
    },
    call = function(method, args)
      if method == "session.list" then return { sessions = world.sessions } end
      if method == "session.attach" then attached[args.session_id] = true return {} end
      assert(method == "session.create", method)
      local s = { label = args.label, session_id = new_id("session"), windows = {} }
      for i, w in ipairs(args.initial_windows) do
        s.windows[i] = { window_id = new_id("window"), panes = panes_of(w.layout) }
      end
      world.sessions[#world.sessions + 1] = s
      return { session_id = s.session_id }
    end,
    client = { queue = function(method, args)
      assert(method == "session.select")
      world.queued[#world.queued + 1] = { args.session_id, args.window_id }
    end },
    session = {
      view = function(args)
        if not attached[args.session_id] then return nil, "session is not attached" end
        local windows = {}
        for i, w in ipairs(session(args.session_id).windows) do
          windows[i] = { window_id = w.window_id, layers = { { blocks = w.panes } } }
        end
        return { windows = windows }
      end,
      new_window = function(args)
        if not attached[args.session_id] then return nil, "session is not attached" end
        local w = { window_id = new_id("window"), label = args.window_label, panes = panes_of(args.layout) }
        table.insert(session(args.session_id).windows, w)
        return { window_id = w.window_id }
      end,
      new_block = function(args)
        world.hidden[#world.hidden + 1] = args
        return { block_id = new_id("block") }
      end,
    },
    block = { call = function(flavor, method, args)
      assert(flavor == "com.superlogical.terminal")
      if method == "process" then return { foreground = { cwd = world.focused } } end
      assert(method == "program_status", method)
      for _, w in ipairs(session(args.session_id).windows) do
        for _, p in ipairs(w.panes) do
          if p.block_id == args.block_id then return { records = p.records or {} } end
        end
      end
      return nil, "block not found"
    end },
    ui = {
      input = ask,
      -- Rex refuses a picker whose rows are not right
      pick = function(o)
        local seen = {}
        for i, item in ipairs(o.items) do
          assert(type(item.id) == "string" and item.id ~= "" and not seen[item.id], "items[" .. i .. "]: bad id")
          assert(type(item.title) == "string" and item.title ~= "", "items[" .. i .. "]: bad title")
          assert(item.icon == nil or ICONS[item.icon], "items[" .. i .. "]: bad icon")
          seen[item.id] = true
        end
        return ask(o)
      end,
    },
  }
  return world
end

-- The plugin, loaded anew, with its actions in world.actions.
function S.setup(opts)
  for name in pairs(package.loaded) do
    if name:find("^rex%-worktree%-tabs") then package.loaded[name] = nil end
  end
  local plugin = require("rex-worktree-tabs")
  plugin.setup(opts)
  return plugin
end

-- A prompt's rows, one line each: icon, title, subtitle, detail.
function S.rows(prompt)
  local lines = {}
  for i, item in ipairs(prompt.items) do
    lines[i] = table.concat({ item.icon or "", item.title, item.subtitle or "", item.detail or "" }, " | ")
  end
  return lines
end

return S
