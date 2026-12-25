#!/usr/bin/env bash
# Wait until a worker looks stuck, print which one, and exit: the end of a
# background command is what wakes the supervisor. It covers what an idle
# notice does not, a turn that never ends (a permission prompt, a hung command).
#
#   watch-workers.sh <state dir> <worktree>=<session_id>/<window_id>...
#
# A sign of life is a write to the worker's transcript, or to one of its
# subagents'. That a session waits for the user (a permission prompt, a
# question) is read from the file Claude Code keeps for each running session.
# That file is not documented: if it changes, QUIET still catches the worker,
# only later.
#
# Seconds that can be set: INTERVAL between looks (60), WAITING for the user
# before it is reported (120, as they may be answering right now), QUIET without
# a sign of life (1200). One wait is reported once; a quiet worker again after
# QUIET more seconds. The state dir keeps what was reported.
# Prints lines starting with WAITING, QUIET, GONE or ERROR.
set -u

dir=${1:?state dir}
shift
if [ $# -eq 0 ]; then
  echo "ERROR no worker given"
  exit 2
fi
mkdir -p "$dir" || exit 2
interval=${INTERVAL:-60}
waiting=${WAITING:-120}
quiet=${QUIET:-1200}
claude=${CLAUDE_CONFIG_DIR:-$HOME/.claude}
projects=$claude/projects
start=$(date +%s)
awake=$start
failures=0

# When the session in worktree $1 began to wait for the user, and for what;
# nothing when it does not wait
waits() {
  local file pid since what
  for file in "$claude"/sessions/*.json; do
    IFS=$'\t' read -r pid since what < <(jq -r --arg tree "$1" 'select(.status == "waiting" and .cwd == $tree) | [.pid, ((.statusUpdatedAt // 0) / 1000 | floor), .waitingFor // "input"] | @tsv' "$file" 2>/dev/null)
    if [ -n "${pid:-}" ] && kill -0 "$pid" 2>/dev/null; then
      printf '%s\t%s\n' "$since" "$what"
      return
    fi
  done
}

# The tools the last record of worktree key $1 called and that have not ended
doing() {
  local main
  # shellcheck disable=SC2012
  main=$(ls -t "$projects/$1"/*.jsonl 2>/dev/null | head -1)
  [ -n "$main" ] && tail -n 50 "$main" | jq -rs 'map(select(.type == "assistant" or .type == "user")) | last | if .type == "assistant" then [.message.content[]? | select(.type == "tool_use") | .name] | join(", ") else "" end' 2>/dev/null
}

while :; do
  now=$(date +%s)
  found=
  failed=
  for worker in "$@"; do
    tree=${worker%%=*}
    tab=${worker#*=}
    key=$(printf %s "$tree" | tr -c 'A-Za-z0-9' '-')

    if ! windows=$(rex window ls -s "${tab%%/*}" -q --short=false 2>&1); then
      failed="$tree: $(printf %s "$windows" | head -c 300)"
    elif ! grep -qxF -- "${tab#*/}" <<<"$windows"; then
      echo "GONE $tree: its tab is closed"
      found=1
      continue
    fi

    IFS=$'\t' read -r since what < <(waits "$tree")
    if [ -n "${since:-}" ]; then
      if [ $((now - since)) -ge "$waiting" ] && [ "$(cat "$dir/$key.waiting" 2>/dev/null)" != "$since" ]; then
        in=$(doing "$key")
        echo "WAITING $tree: for the user since $(((now - since) / 60)) minutes ($what${in:+, $in})"
        echo "$since" >"$dir/$key.waiting"
        found=1
      fi
      continue
    fi

    # The time of the last write. BSD stat, by path: a GNU one may come first
    last=$(find "$projects/$key" -name '*.jsonl' -exec /usr/bin/stat -f %m {} + 2>/dev/null | sort -n | tail -1)
    seen=${last:-$start}
    # Time in which this Mac slept is not time without a sign of life
    [ "$awake" -gt "$start" ] && [ "$awake" -gt "$seen" ] && seen=$awake
    told=$(cat "$dir/$key" 2>/dev/null)
    [ "${told:-0}" -gt "$seen" ] && seen=$told

    if [ $((now - seen)) -ge "$quiet" ]; then
      in=$(doing "$key")
      if [ -n "$last" ]; then
        echo "QUIET $tree: nothing written for $(((now - last) / 60)) minutes${in:+, in the middle of $in}"
      else
        echo "QUIET $tree: no transcript, the agent may not have started"
      fi
      echo "$now" >"$dir/$key"
      found=1
    fi
  done
  [ -n "$found" ] && exit 0
  if [ -n "$failed" ]; then failures=$((failures + 1)); else failures=0; fi
  if [ "$failures" -ge 3 ]; then
    echo "ERROR three looks in a row failed, last on $failed"
    exit 1
  fi
  sleep "$interval"
  [ $(($(date +%s) - now)) -gt $((interval * 2 + 60)) ] && awake=$(date +%s)
done
