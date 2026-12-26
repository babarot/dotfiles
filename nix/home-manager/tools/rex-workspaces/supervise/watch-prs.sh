#!/usr/bin/env bash
# Wait until something happens on the PRs that wait for a review, print it,
# and exit: the end of a background command is what wakes the supervisor, so
# nothing is spent while nothing changes.
#
#   watch-prs.sh <state dir> <owner/repo#number>...
#
# What was seen last is kept in the state dir, one file per PR, so a change
# between two runs is reported by the next one. INTERVAL (seconds between
# looks, 900) and MAX (seconds until it gives up with STALE, 86400) can be set.
# Prints lines starting with CHANGED, STALE or ERROR.
set -u

dir=${1:?state dir}
shift
[ $# -gt 0 ] || {
  echo "ERROR no PR given"
  exit 2
}
mkdir -p "$dir" || exit 2
interval=${INTERVAL:-900}
max=${MAX:-86400}
start=$(date +%s)
failures=0
me=$(gh api user --jq .login) || {
  echo "ERROR gh cannot tell who is signed in"
  exit 1
}

# What matters of a PR. Comments and reviews by the user are left out: the
# agents write as the user. CLEAN, BEHIND and DIRTY say what to do next; the
# other merge states only say that something is still running or missing.
# shellcheck disable=SC2016
shape='{
  state, draft: .isDraft,
  decision: (if (.reviewDecision // "") == "" then "NONE" else .reviewDecision end),
  merge: (.mergeStateStatus | if IN("CLEAN", "BEHIND", "DIRTY") then . else "-" end),
  failed: [.statusCheckRollup[]? | select((.conclusion // .state) | IN("FAILURE", "ERROR", "TIMED_OUT", "CANCELLED", "ACTION_REQUIRED", "STARTUP_FAILURE")) | .name // .context] | unique,
  said: [(.comments[]? | {id, by: .author.login, what: "comment"}), (.reviews[]? | {id, by: .author.login, what: .state})] | map(select(.by != $me))
}'
# Before the first look: open, waiting for a review, nothing said
none='{"state":"OPEN","draft":false,"decision":"REVIEW_REQUIRED","merge":"-","failed":[],"said":[]}'
# The first look only remembers what is there (a draft, CLEAN, comments the
# supervisor has read), and reports what still asks for something
unremarkable='.state = "OPEN" | .failed = []
  | if .decision | IN("APPROVED", "CHANGES_REQUESTED") then .decision = "REVIEW_REQUIRED" else . end
  | if .merge | IN("BEHIND", "DIRTY") then .merge = "-" else . end'
# shellcheck disable=SC2016
diff='
  [ (if .state != $old.state then "state \(.state)" else empty end),
    (if .draft != $old.draft then "draft \(.draft)" else empty end),
    (if .decision != $old.decision then "review \($old.decision) -> \(.decision)" else empty end),
    (if .merge != $old.merge then "merge \(.merge)" else empty end),
    ((.failed - $old.failed)[] | "failed check: \(.)"),
    (($old.said | map(.id)) as $seen | .said[] | select(.id | IN($seen[]) | not) | "\(.what) by \(.by)")
  ] | join("; ")'

while :; do
  changed=
  ok=1
  for pr in "$@"; do
    file=$dir/$(printf %s "$pr" | tr '/#' '__').json
    old=$(cat "$file" 2>/dev/null)
    first=
    [ -n "$old" ] || {
      first=1
      old=$none
    }
    if raw=$(gh pr view "${pr##*#}" -R "${pr%#*}" --json state,isDraft,reviewDecision,mergeStateStatus,statusCheckRollup,comments,reviews 2>&1) &&
      new=$(jq -c --arg me "$me" --argjson old "$old" "$shape | if .merge == \"-\" then .merge = \$old.merge else . end" <<<"$raw" 2>&1) &&
      { [ -z "$first" ] || old=$(jq -c "$unremarkable" <<<"$new"); } &&
      what=$(jq -r --argjson old "$old" "$diff" <<<"$new" 2>&1); then
      if [ -n "$what" ]; then
        echo "CHANGED $pr: $what"
        changed=1
      fi
      printf '%s\n' "$new" >"$file.tmp" && mv "$file.tmp" "$file"
    else
      ok=
      last="$pr: $(printf %s "${raw:-}" | head -c 300)"
    fi
  done
  [ -n "$changed" ] && exit 0
  if [ -n "$ok" ]; then failures=0; else failures=$((failures + 1)); fi
  if [ "$failures" -ge 3 ]; then
    echo "ERROR three looks in a row failed, last on $last"
    exit 1
  fi
  if [ $(($(date +%s) - start)) -ge "$max" ]; then
    echo "STALE nothing changed for $((max / 3600)) hours: $*"
    exit 0
  fi
  sleep "$interval"
done
