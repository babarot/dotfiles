#!/bin/sh
# Claude Code only: runs Claude Code in its pane, with clean-up.sh beside it, and closes the tab
# once the worktree is gone.
#
# $1: main checkout, $2: worktree path, $3: branch, $4: the text of
# close-tab.lua, $5: that of clean-up.sh, the rest: the claude command.
# A start that fails twice leaves a shell, so that the message can be read
# and acted on.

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
since=$(date +%s)
"$@" 9>&-
status=$?

# Claude Code only: one that fails at once never got to work, most often as
# the repository was never trusted, which --worktree doesn't ask but refuses.
# Started plainly in the main checkout it asks, and is ended as soon as the
# answer is in its settings, so that nothing is done there by mistake; then it
# is tried again, once.
if [ -z "$killed" ] && [ "$status" -ne 0 ] && [ $(($(date +%s) - since)) -lt 15 ]; then
  echo
  echo "Claude Code didn't start in the worktree. It starts in the main checkout"
  echo "now, to ask whether to trust the folder, and ends once that is answered."
  echo "If it asks something else, answer and exit it to go on."
  echo
  # Only that one is ended, by the pid it leaves in $plain: this shell has
  # other children, clean-up.sh among them
  plain=$(mktemp)
  # shellcheck disable=SC2016 # for the sh and perl below
  sh -c '
    while sleep 1; do
      perl -MJSON::PP -e '\''
        local $/;
        open my $f, "<", ($ENV{CLAUDE_CONFIG_DIR} || $ENV{HOME}) . "/.claude.json" or exit 1;
        my $p = eval { decode_json(<$f>)->{projects}{$ARGV[0]} };
        exit !($p && $p->{hasTrustDialogAccepted});
      '\'' "$2" || continue
      pid=$(cat "$1")
      [ -z "$pid" ] || kill -TERM "$pid"
      exit
    done
  ' rex-worktree-tabs "$plain" "$root" 9>&- &
  trusted=$!
  sh -c 'echo "$$" >"$1"; cd "$2" && exec "$3"' rex-worktree-tabs "$plain" "$root" "$1" 9>&-
  kill "$trusted" 2>/dev/null
  rm -f "$plain"
  [ -n "$killed" ] || {
    "$@" 9>&-
    status=$?
  }
fi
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
