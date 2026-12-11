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
-- action hands a remote session over (HAND_OVER) before it gets here, so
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

-- The session for a repository: owner/repo of its origin, the same for every
-- clone, or the directory's name without one.
local function session_label(root)
  local url = git(root, "remote", "get-url", "origin")
  local label = url and url:gsub("/+$", ""):gsub("%.git$", ""):match("[:/]([^:/]+/[^:/]+)$")
  return label or root:match("([^/]+)$")
end

-- The repository's session, made with a shell in the main checkout when
-- there is none.
local function repo_session(root)
  local label = session_label(root)
  local listed, err = rex.call("session.list", {})
  if listed == nil then fail(err or "can't list the sessions") end
  for _, s in ipairs(listed.sessions or {}) do
    if s.label == label then return s.session_id, label end
  end
  local made
  made, err = rex.call("session.create", {
    label = label,
    initial_windows = { {
      layout = rex.layout.block{ flavor = SHELL, options = { cwd = root } },
    } },
  })
  if made == nil then fail(err or "can't create the session") end
  return made.session_id, label
end

-- Show a session in the app that ran the action. An agent or a script has
-- no app, and leaves what is on screen alone.
local function show(ctx, session_id)
  if ctx.client_id and session_id ~= ctx.session_id then
    rex.client.queue("session.select", { session_id = session_id })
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

-- Removes the worktree when its tab is closed with Claude Code still running,
-- which kills Claude Code before it can. Runs beside the pane, and outlives it
-- by ignoring SIGHUP. Nobody can be asked by then, so it removes only a worktree
-- whose work is all in Git elsewhere, and leaves it alone whenever in doubt.
-- Files Git ignores go with the worktree. Keeping it sends a notification, as
-- nothing on screen shows it any more.
--
-- stdin: a line when Claude Code has exited by itself, or only the end of the
-- file when it was killed or failed. $1: main checkout, $2: worktree path, $3: branch.
local CLEAN_UP = [[
root=$1 path=$2 branch=$3
server() { rex --autostart=false "$@" 2>/dev/null; }
instance() { server server status --json | sed -n 's/.*"instance_id": *"\([^"]*\)".*/\1/p'; }
find_target() { server api call target.resolve "{\"kinds\":[\"$1\"],\"queries\":[\"$2\"]}"; }
# Whether a ref has no commit that is only there
kept_elsewhere() {
  only=$(git -C "$root" rev-list --max-count=1 "$1" --not --exclude="$branch" --branches --remotes) &&
    [ -z "$only" ]
}

# Ends with a notification that the worktree is kept, and why. A program in a
# terminal has to ask for it (OSC 777), so that it shows in the app in use,
# on another machine too; the terminal is a tab in the background, for as long
# as the app needs to pick it up.
keep() {
  server window new "${path##*/}" -s "$session" --focus=false -- sh -c \
    'sleep 1; printf "\033]777;notify;%s;%s\007" "$1" "$2"; sleep 2' \
    rex-worktree-tabs "Worktree ${path##*/} is kept" "$1"
  exit
}

started=$(instance)
here=$(find_target block "$REX_BLOCK")
tab=$(printf '%s\n' "$here" | sed -n 's/.*"window_id": *"\([^"]*\)".*/\1/p')
session=$(printf '%s\n' "$here" | sed -n 's/.*"session_id": *"\([^"]*\)".*/\1/p')
read -r _ && exit
[ -n "$started" ] && [ -n "$tab" ] || exit

# A server that stops kills its panes too, and brings them back later. Only a
# server that is still the same one, and no longer has the tab, closed it.
sleep 2
case $(find_target window "$tab") in *'"not_found"'*) ;; *) exit ;; esac
[ "$(instance)" = "$started" ] || exit
[ -d "$path" ] || exit

# The tab's other panes may take a moment to end. Anything that stays, such as
# another tab or agent in the worktree, keeps it.
tries=0
while :; do
  open=$(lsof -w -d cwd -Fn) || [ -n "$open" ] ||
    keep "Can't tell whether it is in use (lsof)"
  printf '%s\n' "$open" | grep -qxF -e "n$path" || printf '%s\n' "$open" | grep -qF -e "n$path/" || break
  tries=$((tries + 1))
  [ "$tries" -lt 10 ] || keep "Another process is working in it"
  sleep 1
done

# Whatever the configuration leaves out of git status, and the files marked
# assume-unchanged or skip-worktree, whose changes it never shows
changes=$(git -C "$path" status --porcelain --untracked-files=normal --ignore-submodules=none) &&
  [ -z "$changes" ] || keep "It has uncommitted changes"
files=$(git -C "$path" ls-files -v) && ! printf '%s\n' "$files" | grep -q '^[a-zS]' ||
  keep "It has files whose changes Git is told not to show"
head=$(git -C "$path" rev-parse HEAD) && kept_elsewhere "$head" ||
  keep "It has commits that are on no other branch or remote"

# Claude Code locks its worktree, and being killed leaves the lock. Any other
# lock is somebody's wish to keep the worktree.
lock=$(git -C "$path" rev-parse --absolute-git-dir)/locked
if [ -f "$lock" ]; then
  pid=$(sed -n 's/^claude session .*(pid \([0-9]*\).*/\1/p' "$lock")
  [ -n "$pid" ] && ! kill -0 "$pid" 2>/dev/null || keep "It is locked"
  git -C "$root" worktree unlock "$path" || keep "It can't be unlocked"
fi
git -C "$root" worktree remove "$path" || keep "Git can't remove it"
kept_elsewhere "refs/heads/$branch" && git -C "$root" branch -D "$branch"
]]

-- $1: main checkout, $2: worktree path, $3: branch, $4: CLOSE_TAB,
-- $5: CLEAN_UP, the rest: the claude command.
-- A failed start (a repository whose trust dialog was never answered, say)
-- leaves a shell, so that its message can be read and acted on.
local CLAUDE = [[
root=$1 path=$2 branch=$3 close_tab=$4 clean_up=$5
shift 5

# CLEAN_UP reads from a pipe that only this shell holds open, so it sees the
# end of it however this shell is killed
exec 9>/dev/null
if pipe=$(mktemp -d) && mkfifo "$pipe/p"; then
  # In a process group of its own: Rex kills the pane's
  set -m
  (trap '' HUP; cd / && exec sh -c "$clean_up" rex-worktree-tabs "$root" "$path" "$branch") \
    <"$pipe/p" >/dev/null 2>&1 &
  set +m
  exec 9>"$pipe/p"
  rm -r "$pipe"
fi

# When the tab is closed this shell may outlive Claude Code for a moment, and
# must not take that for an exit of its own
killed=
trap 'killed=1' HUP
"$@" 9>&-
status=$?
[ -z "$killed" ] && [ "$status" -eq 0 ] && echo exited >&9
exec 9>&-
[ -z "$killed" ] || exit "$status"
trap - HUP
if [ ! -d "$path" ]; then
  exec rex do -e "$close_tab" pane="$REX_BLOCK"
elif [ "$status" -ne 0 ]; then
  echo "claude exited with status $status; the worktree is kept"
  exec "${SHELL:-sh}"
fi
]]

-- The pane Claude Code runs in. args is a list of more arguments for it.
function M.claude(wt, args)
  local command = { "sh", "-c", CLAUDE, "rex-worktree-tabs", wt.root, wt.path, wt.branch,
    CLOSE_TAB, CLEAN_UP, "claude", "--worktree", wt.name }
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

-- Runs an action on the session's host, in a tab that closes when it is
-- done, for the app that shows the tab. On an error the tab stays, with a
-- shell.
local HAND_OVER = [[
app=$(rex block inspect "$REX_BLOCK" --json | sed -n 's/.*"owner": *"\(client:[^"]*\)".*/\1/p')
rex ${app:+-C "$app"} do "$@" || exec "${SHELL:-sh}"
]]

-- Whether the session is on another machine and nothing can be run there
-- from here (rex.exec.session is missing).
local function needs_hand_over(ctx) return ctx.server ~= nil and not rex.exec.session end

local function hand_over(label, dir, ...)
  local w, err = rex.session.new_window{
    window_label = label,
    layout = rex.layout.block{
      flavor = SHELL,
      options = { cwd = dir, command = { "sh", "-c", HAND_OVER, "rex-worktree-tabs", ... } },
    },
  }
  if w == nil then fail(err or "can't open a tab") end
  return { window_id = w.window_id }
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

local function default_layout(wt)
  return rex.layout.horizontal(0.6, M.claude(wt), M.pane(wt))
end

-- opts.repos   command that prints the repositories to choose from, a path
--              per line: a string for your login shell, or a list. Without
--              it, only the focused pane's repository is offered; a path can
--              be typed either way
-- opts.base    what a new branch starts from, in the main checkout ("HEAD")
-- opts.layout  function(wt) returning a rex.layout; wt has name, path,
--              branch, root (the main checkout) and repo (its name)
function M.setup(opts)
  opts = opts or {}
  local base = opts.base or "HEAD"
  local layout = opts.layout or default_layout

  rex.action{
    name = "worktree_tabs_open_repo",
    title = "Worktree Tabs: Open Repository…",
    description = "Go to a repository's session, or make it with a shell in the repository",
    keywords = "git project",
    args = { repo = "string?" },
    run = function(ctx, args)
      if needs_hand_over(ctx) then
        return hand_over("open repo", nil, "worktree_tabs_open_repo", args.repo and "repo=" .. args.repo)
      end

      local dir = args.repo
      if not dir then
        local items = {}
        for _, path in ipairs(choices(ctx, opts.repos)) do
          items[#items + 1] = { id = path, title = path:match("([^/]+/[^/]+)$") or path,
            subtitle = path, icon = "folder" }
        end
        local why
        dir, why = rex.ui.pick{
          title = "Repository",
          placeholder = "Filter, or type a path",
          allow_other = true,
          items = items,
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

      local session_id, label = repo_session(main_checkout(dir))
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
      local repo = root:match("([^/]+)/*$") or root

      local name, problem = args.name, nil
      if name then
        problem = name_problem(name)
        if problem then fail(problem) end
      else
        local typed = ""
        repeat
          local why
          -- The title shares the line with what is typed, so it is kept
          -- short, and what varies in length goes to the row below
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
          name = typed ~= "" and typed or generated_name()
          problem = name_problem(name)
        until not problem
      end

      if away then
        return hand_over(name, dir, "worktree_tabs_open", "name=" .. name, "repo=" .. dir)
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

      local session_id, label = repo_session(root)
      local tab = { session_id = session_id, window_label = name, layout = layout(wt) }
      local w, err = rex.session.new_window(tab)
      if w == nil and tostring(err):find("not attached", 1, true) then
        -- An app is attached to every session; `rex do` only to its own
        rex.call("session.attach", { session_id = session_id })
        w, err = rex.session.new_window(tab)
      end
      if w == nil then fail(err or "can't open a tab") end
      show(ctx, session_id)
      return { path = wt.path, branch = wt.branch, session = label, window_id = w.window_id }
    end,
  }
end

return M
