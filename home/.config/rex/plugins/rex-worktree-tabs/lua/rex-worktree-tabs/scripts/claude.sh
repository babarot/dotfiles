#!/bin/sh
# Claude Code only: runs Claude Code in its pane, with clean-up.sh beside it, and closes the tab
# once the worktree is gone.
#
# $1: main checkout, $2: worktree path, $3: branch, $4: the text of
# close-tab.lua, $5: that of clean-up.sh, the rest: the claude command.
# A failed start (a repository whose trust dialog was never answered, say)
# leaves a shell, so that its message can be read and acted on.

root=$1 path=$2 branch=$3 close_tab=$4 clean_up=$5
shift 5

# clean-up.sh reads from a pipe that only this shell holds open, so it sees the
# end of it however this shell is killed
exec 9>/dev/null
if pipe=$(mktemp -d) && mkfifo "$pipe/p"; then
  # In a process group of its own: Rex kills the pane's
  set -m
  (
    trap '' HUP
    cd / && exec sh -c "$clean_up" rex-worktree-tabs "$root" "$path" "$branch"
  ) \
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
  exec rex "do" -e "$close_tab" pane="$REX_BLOCK"
elif [ "$status" -ne 0 ]; then
  echo "claude exited with status $status; the worktree is kept"
  exec "${SHELL:-sh}"
fi
