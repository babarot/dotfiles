#!/usr/bin/env bash
# Wait until a worker looks stuck, print which one, and exit: the end of a
# background command is what wakes the supervisor. It covers what an idle
# notice does not, a turn that never ends (a permission prompt, a hung command).
#
#   watch-workers.sh <state dir> <worktree>=<session_id>/<window_id>...
#
# A sign of life is a write to the worker's transcript, or to one of its
# subagents'. INTERVAL (seconds between looks, 300) and QUIET (seconds without
# a sign of life, 1200) can be set. A worker that was reported is reported
# again only after QUIET more seconds; the state dir keeps when that was.
# Prints lines starting with QUIET, GONE or ERROR.
set -u

dir=${1:?state dir}
shift
if [ $# -eq 0 ]; then
  echo "ERROR no worker given"
  exit 2
fi
mkdir -p "$dir" || exit 2
interval=${INTERVAL:-300}
quiet=${QUIET:-1200}
projects=${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects
start=$(date +%s)
awake=$start
failures=0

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

    # The time of the last write. BSD stat, by path: a GNU one may come first
    last=$(find "$projects/$key" -name '*.jsonl' -exec /usr/bin/stat -f %m {} + 2>/dev/null | sort -n | tail -1)
    seen=${last:-$start}
    # Time in which this Mac slept is not time without a sign of life
    [ "$awake" -gt "$start" ] && [ "$awake" -gt "$seen" ] && seen=$awake
    told=$(cat "$dir/$key" 2>/dev/null)
    [ "${told:-0}" -gt "$seen" ] && seen=$told

    if [ $((now - seen)) -ge "$quiet" ]; then
      # shellcheck disable=SC2012
      main=$(ls -t "$projects/$key"/*.jsonl 2>/dev/null | head -1)
      doing=
      [ -n "$main" ] && doing=$(tail -n 50 "$main" | jq -rs 'map(select(.type == "assistant" or .type == "user")) | last | if .type == "assistant" then [.message.content[]? | select(.type == "tool_use") | .name] | join(", ") else "" end' 2>/dev/null)
      if [ -n "$last" ]; then
        echo "QUIET $tree: nothing written for $(((now - last) / 60)) minutes${doing:+, in the middle of $doing}"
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
