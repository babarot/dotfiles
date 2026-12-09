#!/usr/bin/env bash
#
# wait.sh: observe and judge as a wait spec (spec.json) says. A verdict is met, unmet or unknown.
#
# usage:
#   wait.sh dry-run SPEC_FILE [--input JSON_FILE]   run observe and judge once, without touching the state
#   wait.sh register SPEC_FILE                      save the spec and mark the current candidates as seen
#   wait.sh update ID SPEC_FILE                     replace a confirmed spec (the state stays)
#   wait.sh check ID                                observe and judge once; print nothing when there is nothing to report
#   wait.sh ack ID KEY VERDICT [REASON]             record the verdict of the LLM
#                                                   candidate: match / no-match, unknown: treat-met / treat-unmet
#   wait.sh close ID                                mark the wait as reported
#   wait.sh list                                    list the waits (TSV)
#   wait.sh show ID                                 print the spec and the state
#   wait.sh clear ID                                delete all of its state
#
# output of check (a header line, then the details):
#   MET id=...         met is settled; printed on every check until close
#   UNKNOWN id=...     judge could not decide; printed on every check until ack
#   CANDIDATES id=...  candidates to judge by the rubric; printed on every check until ack
#   ERROR id=...       observe failed max_failures times in a row
#   STALE id=...       the observation has not changed for stale_after_hours
#
# The state lives in ${LLM_WAIT_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/llm-wait}/ID/.

set -uo pipefail

root="${LLM_WAIT_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/llm-wait}"

die() {
  echo "wait.sh: $*" >&2
  exit 2
}
usage() {
  sed -n '3,25p' "$0" | sed 's/^# \{0,1\}//' >&2
  exit 2
}
now() { date +%s; }
short_hash() { shasum -a 256 | cut -c1-12; }
read_num() {
  local v
  v="$(cat "$1" 2>/dev/null)"
  [[ $v =~ ^[0-9]+$ ]] && echo "$v" || echo "$2"
}

valid_id() { [[ $1 =~ ^[A-Za-z0-9._-]+$ ]] || die "invalid id: $1"; }

id_dir() {
  valid_id "$1"
  echo "$root/$1"
}

need_spec() {
  local dir
  dir="$(id_dir "$1")" || exit 2
  [[ -f "$dir/spec.json" ]] || die "no such wait: $1"
  echo "$dir"
}

# validate the spec and print it with the defaults filled in
normalize_spec() {
  local file="$1" out
  [[ -f $file ]] || die "spec not found: $file"
  out="$(jq -e '
    def req(f; t): if (f | type) == t then . else error("spec: \(t) field is required or has a wrong type") end;
    req(.id; "string") | req(.request; "string") | req(.interpretation; "string")
    | req(.observe; "array") | req(.judge; "string") | req(.interval; "string")
    | if (.observe | length) == 0 or (.observe | all(type == "string") | not) then error("spec: observe must be a non-empty array of strings") else . end
    | if (.id | test("^[A-Za-z0-9._-]+$") | not) then error("spec: id must match [A-Za-z0-9._-]+") else . end
    | .candidates //= null | .rubric //= null
    | if .candidates != null and (.rubric | type) != "string" then error("spec: rubric is required when candidates is set") else . end
    | .stale_after_hours //= 12 | .max_failures //= 3 | .observe_timeout_sec //= 60
  ' "$file" 2>&1)" || die "$out"
  echo "$out"
}

# run observe: normalized JSON on stdout; on failure, the reason on stderr and a non-zero status
run_observe() {
  local spec="$1" timeout rc raw errf
  timeout="$(jq -r '.observe_timeout_sec' <<<"$spec")"
  local cmd=()
  while IFS= read -r -d '' arg; do cmd+=("$arg"); done < <(jq -j '.observe[] | (., "\u0000")' <<<"$spec")
  errf="$(mktemp)"
  # macOS has no timeout command, so use perl's alarm (an alarm survives exec)
  raw="$(perl -e 'alarm shift @ARGV; exec @ARGV or die "exec failed: $!\n"' "$timeout" "${cmd[@]}" 2>"$errf")"
  rc=$?
  if [[ $rc -eq 142 ]]; then
    echo "observe timed out after ${timeout}s" >&2
    rm -f "$errf"
    return 1
  elif [[ $rc -ne 0 ]]; then
    echo "observe exited with $rc: $(tail -n 5 "$errf")" >&2
    rm -f "$errf"
    return 1
  fi
  rm -f "$errf"
  [[ -n $raw ]] || {
    echo "observe returned empty output" >&2
    return 1
  }
  printf '%s\n' "$raw" | jq -S . 2>/dev/null || {
    echo "observe output is not JSON" >&2
    return 1
  }
}

# evaluate judge: print met / unmet / unknown and the reason, tab-separated
run_judge() {
  local spec="$1" obs="$2" judge out
  judge="$(jq -r '.judge' <<<"$spec")"
  if ! out="$(jq -r "$judge" <<<"$obs" 2>&1)"; then
    printf 'unknown\tjudge failed: %s\n' "$(head -n 1 <<<"$out")"
    return
  fi
  case "$out" in
  met | unmet) printf '%s\t\n' "$out" ;;
  unknown) printf 'unknown\tjudge returned unknown\n' ;;
  *) printf 'unknown\tjudge returned an unexpected value: %s\n' "$(head -c 200 <<<"$out")" ;;
  esac
}

# evaluate candidates: print one JSON object ({key, ...}) per line
run_candidates() {
  local spec="$1" obs="$2" expr
  expr="$(jq -r '.candidates // empty' <<<"$spec")"
  [[ -n $expr ]] || return 0
  jq -c "($expr) | .[] | .key |= tostring" <<<"$obs"
}

is_seen() { [[ -f "$1/seen" ]] && jq -e --arg k "$2" 'select(.key == $k)' "$1/seen" >/dev/null 2>&1; }
pending_file() { echo "$1/pending/$(printf '%s' "$2" | short_hash).json"; }

lock() {
  local dir="$1" pid
  if ! mkdir "$dir/lock" 2>/dev/null; then
    pid="$(cat "$dir/lock/pid" 2>/dev/null)"
    if [[ -n $pid ]] && kill -0 "$pid" 2>/dev/null; then
      return 1
    fi
    rm -rf "$dir/lock"
    mkdir "$dir/lock" 2>/dev/null || return 1
  fi
  echo $$ >"$dir/lock/pid"
  trap 'rm -rf "'"$dir"'/lock"' EXIT
}

cmd_dry_run() {
  local file="${1:-}" input="" spec obs verdict reason
  [[ -n $file ]] || usage
  shift
  [[ ${1:-} == "--input" ]] && input="${2:-}"
  spec="$(normalize_spec "$file")" || exit 2
  if [[ -n $input ]]; then
    obs="$(jq -S . "$input")" || die "input is not JSON: $input"
  else
    obs="$(run_observe "$spec")" || die "observe failed"
  fi
  IFS=$'\t' read -r verdict reason < <(run_judge "$spec" "$obs")
  echo "verdict: $verdict${reason:+ ($reason)}"
  if [[ "$(jq -r '.candidates // empty' <<<"$spec")" != "" ]]; then
    local cands
    if cands="$(run_candidates "$spec" "$obs" 2>&1)"; then
      echo "candidates: $(grep -c . <<<"$cands" || true)"
      [[ -n $cands ]] && sed 's/^/  /' <<<"$cands"
    else
      echo "candidates: failed: $cands"
    fi
  fi
  echo "observation:"
  sed 's/^/  /' <<<"$obs"
}

cmd_register() {
  local file="${1:-}" spec id dir obs
  [[ -n $file ]] || usage
  spec="$(normalize_spec "$file")" || exit 2
  id="$(jq -r '.id' <<<"$spec")"
  dir="$root/$id"
  if [[ -f "$dir/spec.json" && ! -f "$dir/done" ]]; then
    die "wait $id already exists and is not closed (use update, or clear it first)"
  fi
  rm -rf "$dir"
  mkdir -p "$dir/pending"
  echo "$spec" >"$dir/spec.json"
  : >"$dir/seen"
  now >"$dir/registered_at"
  # the observation at registration is the baseline; the candidates already there count as seen
  if obs="$(run_observe "$spec" 2>"$dir/register.err")"; then
    rm -f "$dir/register.err"
    echo "$obs" >"$dir/last.json"
    now >"$dir/last_change"
    run_candidates "$spec" "$obs" 2>/dev/null | while IFS= read -r c; do
      jq -c --arg at "$(now)" '{key, verdict: "baseline", reason: "existed at registration", at: ($at | tonumber)}' <<<"$c" >>"$dir/seen"
    done
  fi
  if [[ -f "$dir/register.err" ]]; then
    echo "registered $id (warning: baseline observation failed: $(cat "$dir/register.err"))"
    rm -f "$dir/register.err"
  else
    echo "registered $id (baseline candidates: $(grep -c . "$dir/seen" || true))"
  fi
}

cmd_update() {
  local id="${1:-}" file="${2:-}" dir spec
  [[ -n $id && -n $file ]] || usage
  dir="$(need_spec "$id")" || exit 2
  spec="$(normalize_spec "$file")" || exit 2
  [[ "$(jq -r '.id' <<<"$spec")" == "$id" ]] || die "spec id does not match $id"
  cp "$dir/spec.json" "$dir/spec.$(now).json"
  echo "$spec" >"$dir/spec.json"
  echo "updated $id (previous spec kept as spec.<epoch>.json)"
}

cmd_check() {
  local id="${1:-}" dir spec obs verdict reason emitted=false
  [[ -n $id ]] || usage
  dir="$(need_spec "$id")" || exit 2
  [[ -f "$dir/done" ]] && return 0
  if [[ -f "$dir/met" ]]; then
    echo "MET id=$id"
    cat "$dir/met"
    return 0
  fi
  lock "$dir" || return 0
  spec="$(cat "$dir/spec.json")"
  mkdir -p "$dir/pending"

  local errf
  errf="$(mktemp)"
  if obs="$(run_observe "$spec" 2>"$errf")"; then
    echo 0 >"$dir/failures"
    local prev="{}"
    [[ -f "$dir/last.json" ]] && prev="$(cat "$dir/last.json")"
    if [[ $prev != "$obs" ]]; then
      echo "$prev" >"$dir/prev.json"
      echo "$obs" >"$dir/last.json"
      now >"$dir/last_change"
      rm -f "$dir/stale_notified"
    fi

    IFS=$'\t' read -r verdict reason < <(run_judge "$spec" "$obs")
    case "$verdict" in
    met)
      jq -n --argjson obs "$obs" --arg at "$(now)" '{source: "judge", at: ($at | tonumber), observation: $obs}' >"$dir/met"
      echo "MET id=$id"
      cat "$dir/met"
      rm -f "$errf"
      return 0
      ;;
    unknown)
      local key
      key="unknown:$(printf '%s' "$obs" | short_hash)"
      if ! is_seen "$dir" "$key" && [[ ! -f "$(pending_file "$dir" "$key")" ]]; then
        local diff=""
        [[ -f "$dir/prev.json" ]] && diff="$(diff -u --label before --label after "$dir/prev.json" "$dir/last.json" | head -n 200)"
        jq -n --arg key "$key" --arg reason "$reason" --argjson obs "$obs" --arg diff "$diff" --arg at "$(now)" \
          '{type: "unknown", key: $key, reason: $reason, detected_at: ($at | tonumber), observation: $obs, diff_from_previous: $diff}' \
          >"$(pending_file "$dir" "$key")"
      fi
      ;;
    unmet)
      local cands
      if cands="$(run_candidates "$spec" "$obs" 2>&1)"; then
        while IFS= read -r c; do
          [[ -n $c ]] || continue
          local key
          key="$(jq -r '.key' <<<"$c")"
          is_seen "$dir" "$key" && continue
          [[ -f "$(pending_file "$dir" "$key")" ]] && continue
          jq -n --arg key "$key" --argjson item "$c" --arg at "$(now)" \
            '{type: "candidate", key: $key, detected_at: ($at | tonumber), item: $item}' >"$(pending_file "$dir" "$key")"
        done <<<"$cands"
      else
        echo "$cands" >"$errf"
        obs=""
      fi
      ;;
    esac
  fi

  # observe or the evaluation of candidates failed
  if [[ -z $obs ]]; then
    local failures max
    failures=$(($(read_num "$dir/failures" 0) + 1))
    echo "$failures" >"$dir/failures"
    max="$(jq -r '.max_failures' <<<"$spec")"
    if ((failures % max == 0)); then
      echo "ERROR id=$id failures=$failures"
      head -n 20 "$errf"
      emitted=true
    fi
  fi
  rm -f "$errf"

  # print every pending item not acked yet, whatever this observation was
  local f
  for f in "$dir"/pending/*.json; do
    [[ -e $f ]] || continue
    if [[ "$(jq -r '.type' "$f")" == "unknown" ]]; then
      echo "UNKNOWN id=$id key=$(jq -r '.key' "$f")"
      jq . "$f"
      emitted=true
    fi
  done
  local header=false
  for f in "$dir"/pending/*.json; do
    [[ -e $f ]] || continue
    if [[ "$(jq -r '.type' "$f")" == "candidate" ]]; then
      $header || {
        echo "CANDIDATES id=$id"
        header=true
      }
      jq -c '{key, item}' "$f"
      emitted=true
    fi
  done

  if ! $emitted; then
    local stale_h last_change base t
    stale_h="$(jq -r '.stale_after_hours' <<<"$spec")"
    t="$(now)"
    last_change="$(read_num "$dir/last_change" "$(read_num "$dir/registered_at" "$t")")"
    base="$(read_num "$dir/stale_notified" "$last_change")"
    if awk -v d="$((t - base))" -v h="$stale_h" 'BEGIN { exit !(h > 0 && d >= h * 3600) }'; then
      echo "STALE id=$id unchanged_for=$(((t - last_change) / 60))m"
      echo "$t" >"$dir/stale_notified"
    fi
  fi
}

cmd_ack() {
  local id="${1:-}" key="${2:-}" verdict="${3:-}" reason="${4:-}" dir f type
  [[ -n $id && -n $key && -n $verdict ]] || usage
  dir="$(need_spec "$id")" || exit 2
  f="$(pending_file "$dir" "$key")"
  [[ -f $f ]] || die "no pending item with key: $key"
  type="$(jq -r '.type' "$f")"
  case "$type:$verdict" in
  candidate:match | candidate:no-match | unknown:treat-met | unknown:treat-unmet) ;;
  *) die "verdict $verdict is not valid for a $type (candidate: match/no-match, unknown: treat-met/treat-unmet)" ;;
  esac
  local t
  t="$(now)"
  # move to met together with the ack, so that an interruption after the ack loses nothing
  if [[ $verdict == "match" || $verdict == "treat-met" ]]; then
    jq --arg v "$verdict" --arg r "$reason" --arg at "$t" '{source: .key, verdict: $v, reason: $r, at: ($at | tonumber), detail: .}' "$f" >"$dir/met.tmp" && mv "$dir/met.tmp" "$dir/met"
  fi
  jq -nc --arg k "$key" --arg v "$verdict" --arg r "$reason" --arg at "$t" '{key: $k, verdict: $v, reason: $r, at: ($at | tonumber)}' >>"$dir/seen"
  rm -f "$f"
  echo "acked $key: $verdict"
}

cmd_close() {
  local id="${1:-}" dir
  [[ -n $id ]] || usage
  dir="$(need_spec "$id")" || exit 2
  now >"$dir/done"
  echo "closed $id"
}

cmd_list() {
  local dir id status pending last
  printf 'ID\tSTATUS\tPENDING\tLAST_CHANGE\tINTERVAL\tREQUEST\n'
  for dir in "$root"/*/; do
    [[ -f "$dir/spec.json" ]] || continue
    id="$(basename "$dir")"
    if [[ -f "$dir/done" ]]; then
      status=closed
    elif [[ -f "$dir/met" ]]; then
      status=met
    else status=waiting; fi
    pending="$(find "$dir/pending" -name '*.json' 2>/dev/null | grep -c . || true)"
    last="$(read_num "$dir/last_change" 0)"
    [[ $last -gt 0 ]] && last="$(date -r "$last" '+%Y-%m-%d %H:%M')" || last="-"
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$id" "$status" "$pending" "$last" \
      "$(jq -r '.interval' "$dir/spec.json")" "$(jq -r '.request' "$dir/spec.json")"
  done
}

cmd_show() {
  local id="${1:-}" dir
  [[ -n $id ]] || usage
  dir="$(need_spec "$id")" || exit 2
  echo "spec:"
  jq . "$dir/spec.json" | sed 's/^/  /'
  echo "met:"
  { [[ -f "$dir/met" ]] && jq . "$dir/met" || echo "(none)"; } | sed 's/^/  /'
  echo "seen:"
  { [[ -s "$dir/seen" ]] && cat "$dir/seen" || echo "(none)"; } | sed 's/^/  /'
}

cmd_clear() {
  local id="${1:-}"
  [[ -n $id ]] || usage
  valid_id "$id"
  rm -rf "${root:?}/$id"
  echo "cleared $id"
}

sub="${1:-}"
shift || true
case "$sub" in
dry-run) cmd_dry_run "$@" ;;
register) cmd_register "$@" ;;
update) cmd_update "$@" ;;
check) cmd_check "$@" ;;
ack) cmd_ack "$@" ;;
close) cmd_close "$@" ;;
list) cmd_list ;;
show) cmd_show "$@" ;;
clear) cmd_clear "$@" ;;
*) usage ;;
esac
