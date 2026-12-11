#!/bin/sh
# Removes the worktree when its tab is closed with Claude Code still running,
# which kills Claude Code before it can. Runs beside the pane, and outlives it
# by ignoring SIGHUP. Nobody can be asked by then, so it removes only a worktree
# whose work is all in Git elsewhere, and leaves it alone whenever in doubt.
# Files Git ignores go with the worktree. Keeping it sends a notification, as
# nothing on screen shows it any more.
#
# stdin: a line when Claude Code has exited by itself, or only the end of the
# file when it was killed or failed. $1: main checkout, $2: worktree path, $3: branch.
# shellcheck disable=SC2015 # "a && b || keep" keeps it when either fails, as meant
# shellcheck disable=SC2016 # expanded by the sh that notifies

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

# Claude Code only: Claude Code locks its worktree, and being killed leaves the lock. Any other
# lock is somebody's wish to keep the worktree.
lock=$(git -C "$path" rev-parse --absolute-git-dir)/locked
if [ -f "$lock" ]; then
  pid=$(sed -n 's/^claude session .*(pid \([0-9]*\).*/\1/p' "$lock")
  [ -n "$pid" ] && ! kill -0 "$pid" 2>/dev/null || keep "It is locked"
  git -C "$root" worktree unlock "$path" || keep "It can't be unlocked"
fi
git -C "$root" worktree remove "$path" || keep "Git can't remove it"
kept_elsewhere "refs/heads/$branch" && git -C "$root" branch -D "$branch"
