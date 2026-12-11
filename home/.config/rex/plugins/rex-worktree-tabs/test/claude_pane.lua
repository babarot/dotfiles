-- Runs the command of Claude Code's pane for real, with a rex and a claude
-- that do as each test says, and closes the tab as Rex does: SIGHUP to the
-- pane's processes, and SIGKILL a moment later.
local S = require("support")

local bin, state = S.tmp .. "/bin", S.tmp .. "/state"

-- The commands of it that the plugin uses. $STATE holds what it answers:
-- instance (the server's id) and tab (there while the tab is); and what it is
-- asked to do: notified and closed.
S.write(bin .. "/rex", [[#!/bin/sh
[ "$1" = --autostart=false ] && shift
case "$1 $2" in
  "server status") echo "{ \"instance_id\": \"$(cat "$STATE/instance")\" }" ;;
  "api call")
    case $4 in
      *block*) echo '{ "window_id": "window:1", "session_id": "session:1" }' ;;
      *) [ -f "$STATE/tab" ] && echo '{ "window_id": "window:1" }' || echo '{ "code": "not_found" }' ;;
    esac ;;
  "window new") for last; do :; done; echo "$last" >"$STATE/notified" ;;
  "do -e") shift 3; echo "$*" >"$STATE/closed" ;;
  *) echo "unexpected: rex $*" >>"$STATE/unexpected" ;;
esac
]])
-- Locks its worktree as Claude Code does, and runs the test's script in it
S.write(bin .. "/claude", [[#!/bin/sh
echo "$*" >"$STATE/args"
if [ "$1" != --worktree ]; then
  # Answers as told, and waits to be ended
  echo "plain in $PWD" >>"$STATE/plain"
  touch "$STATE/trusted"
  [ -f "$STATE/answer" ] && cp "$STATE/answer" "$HOME/.claude.json"
  [ -f "$STATE/answer" ] || exit
  trap 'echo ended >>"$STATE/plain"; exit 143' TERM
  while :; do sleep 0.1; done
fi
root=$PWD
cd ".claude/worktrees/$2"
git worktree lock --reason "claude session $2 (pid $$ start now)" . 2>/dev/null
touch "$STATE/up"
. "$STATE/script"
]])
-- Nothing here takes as long as it may in Rex
S.write(bin .. "/sleep", "#!/bin/sh\nexec /bin/sleep 0.2\n")
S.sh('chmod +x "$1"/*', bin)

-- Runs the pane in a new worktree, fix. setup is run in the worktree before,
-- claude in Claude Code's place, which ends by itself, or hangs, until closing is
-- run and the tab is closed. Returns what became of it: what the pane printed, and
--   worktree, branch  whether they are still there
--   notified, closed  what rex was asked
local HANG = "while :; do sleep 0.1; done"
local function pane(o)
  local web = S.repo("alice/web")
  S.sh('rm -rf "$1"; mkdir "$1"; echo one >"$1/instance"; touch "$1/tab"', state)
  S.write(state .. "/script", (o.hangs or o.claude or HANG) .. "\n")
  S.rex()
  local plugin = S.setup()
  local path = web .. "/.claude/worktrees/fix"
  S.sh('git -C "$1" worktree add -q --no-track -b worktree-fix "$2"', web, path)
  S.sh('cd "$1"; ' .. (o.setup or ":"), path)

  local words = {}
  for i, word in ipairs(plugin.claude{ name = "fix", path = path, branch = "worktree-fix", root = web, repo = "web" }
    .block.options.command) do words[i] = S.quote(word) end
  S.write(state .. "/pane", table.concat(words, " ") .. "\n")
  -- Everything the pane starts holds the pipe to cat open, which so waits for
  -- the watcher too
  local printed = S.sh([[
    export STATE="$1" PATH="$2:$PATH" REX_BLOCK=block:1 SHELL=true
    cd "$3"
    { (
      set -m
      sh "$STATE/pane" </dev/null >"$STATE/out" 2>&1 &
      pane=$!
      if [ -n "$4" ]; then
        until [ -f "$STATE/up" ]; do sleep 0.1; done
        sleep 0.5
        eval "$4"
        kill -HUP "-$pane"
        sleep 0.3
        kill -KILL "-$pane" 2>/dev/null || :
      fi
      wait "$pane" 2>/dev/null || :
    ) 8>&1 >/dev/null 2>&1 | cat >/dev/null; }
    cat "$STATE/out"
  ]], state, bin, web, o.claude and "" or (o.closing or 'rm "$STATE/tab"'))
  S.eq(S.read(state .. "/unexpected"), nil)
  local function line(name) return (S.read(state .. "/" .. name) or ""):match("[^\n]+") end
  return {
    worktree = S.exec{ "test", "-d", path }.ok,
    branch = S.exec{ "git", "-C", web, "rev-parse", "-q", "--verify", "refs/heads/worktree-fix" }.ok,
    notified = line("notified"),
    closed = line("closed"),
  }, printed, web
end

local GONE = { worktree = false, branch = false }
local function kept(why) return { worktree = true, branch = true, notified = why } end

test("Claude Code exits and removes the worktree: the tab is closed", function()
  local got = pane{ claude = 'cd "$root"; git worktree unlock .claude/worktrees/fix; git worktree remove .claude/worktrees/fix; git branch -q -D worktree-fix' }
  S.eq(got, { worktree = false, branch = false, closed = "pane=block:1" })
  S.eq(S.read(state .. "/args"), "--worktree fix\n")
end)

test("Claude Code exits and keeps it: the tab stays, without a word", function()
  S.eq(pane{ claude = "exit 0" }, { worktree = true, branch = true })
end)

test("Claude Code fails at once: it is started plainly in the main checkout to ask, and tried again", function()
  local got, _, web = pane{ hangs = '[ -f "$STATE/trusted" ] || { echo "not trusted"; exit 1; }; ' .. HANG }
  S.eq(got, GONE)
  S.eq(S.read(state .. "/plain"), "plain in " .. web .. "\n")
end)

test("the plain one is ended once the repository is trusted", function()
  S.write(S.tmp .. "/answer", '{"projects":{"' .. S.tmp .. '/src/alice/web":{"hasTrustDialogAccepted":true}}}')
  local got, _, web = pane{
    setup = 'cp "$TMP/answer" "$TMP/state/answer"',
    hangs = '[ -f "$STATE/trusted" ] || { echo "not trusted"; exit 1; }; touch "$STATE/again"; ' .. HANG,
    closing = 'until [ -f "$STATE/again" ]; do sleep 0.1; done; rm "$STATE/tab"',
  }
  S.eq(got, GONE)
  S.eq(S.read(state .. "/plain"), "plain in " .. web .. "\nended\n")
  S.sh('rm -f "$HOME/.claude.json" "$TMP/answer"')
end)

test("Claude Code fails twice: the messages stay, with a shell", function()
  local got, printed = pane{ claude = "echo 'not trusted'; exit 3" }
  S.eq(got, { worktree = true, branch = true })
  S.eq(printed, table.concat({ "not trusted", "",
    "Claude Code didn't start in the worktree. It starts in the main checkout",
    "now, to ask whether to trust the folder, and ends once that is answered.",
    "If it asks something else, answer and exit it to go on.", "",
    "not trusted", "claude exited with status 3; the worktree is kept" }, "\n"))
end)

test("closing the tab removes a worktree with nothing in it", function()
  S.eq(pane{}, GONE)
end)

test("so it does when Claude Code ends without an error as the tab closes", function()
  S.eq(pane{ hangs = "trap 'exit 0' HUP; " .. HANG }, GONE)
end)

test("closing it removes one whose commits are elsewhere, and what Git ignores", function()
  S.eq(pane{ setup = [[
    echo node_modules >.gitignore; git add .; git commit -q -m work
    mkdir node_modules; touch node_modules/a
    git push -q origin worktree-fix:refs/heads/work; git fetch -q
  ]] }, GONE)
end)

test("closing it keeps work that is nowhere else", function()
  S.eq(pane{ setup = "git commit -q --allow-empty -m work" },
    kept("It has commits that are on no other branch or remote"))
  S.eq(pane{ setup = "echo a >a" }, kept("It has uncommitted changes"))
  S.eq(pane{ setup = "git config status.showUntrackedFiles no; echo a >a" }, kept("It has uncommitted changes"))
  S.eq(pane{ setup = "echo a >a; git add a; git commit -q -m a; git push -q origin HEAD:main; git fetch -q; echo b >a; git update-index --assume-unchanged a" },
    kept("It has files whose changes Git is told not to show"))
end)

test("closing it keeps one that something else works in", function()
  S.eq(pane{ setup = "sleep 30 8>&- >/dev/null 2>&1 & echo $! >\"$TMP/sleeper\"" }, kept("Another process is working in it"))
  S.sh('kill "$(cat "$TMP/sleeper")"')
end)

test("closing it keeps one that somebody locked", function()
  S.eq(pane{ closing = 'rm "$STATE/tab"; git worktree unlock .claude/worktrees/fix; git worktree lock --reason "mine" .claude/worktrees/fix' },
    kept("It is locked"))
end)

test("a server that stops keeps it, and so does one that started again", function()
  S.eq(pane{ closing = ":" }, { worktree = true, branch = true })
  S.eq(pane{ closing = 'rm "$STATE/tab"; echo two >"$STATE/instance"' }, { worktree = true, branch = true })
end)
