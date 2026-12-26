#!/usr/bin/env bash
# Keep the overview of a run up to date, also while a question holds the
# supervisor. index.src.md is what the supervisor wrote, with {{state:<n>}}
# where the state of unit <n> goes and {{updated}} for the time of the last
# change; each worker writes its state as one line to <state dir>/state-<n>.
#
#   overview.sh show <dir> <state dir> <page>   write index.md, and put <page>
#                                               (index.md, ask-1.md) in the view
#   overview.sh watch <dir> <state dir>         write index.md again whenever a
#                                               state changes, until stopped
#
# <dir> holds index.src.md, the pages, view.md (what is shown) and views, as
# Show a Markdown file writes it. The page in the view is remembered in .page.
# Seconds that can be set: INTERVAL between looks (10), MAX for all of watch
# (86400).
set -u

mode=${1:-} dir=${2:-} states=${3:-} page=${4:-}
if [ ! -f "$dir/index.src.md" ] || [ -z "$states" ]; then
  echo "ERROR no index.src.md in '$dir', or no state dir"
  exit 2
fi

# The workers write there, and may come first
mkdir -p "$states" || exit 2

# Whole files only: leaf reads them again as soon as they change
put() { cat >"$2.$$" <"$1" && mv "$2.$$" "$2"; }

# The states as "<n> <state> · <HH:MM>". A worker's line goes into a table
# cell, so what would break it is dropped, and it is cut short
states() {
  local file line
  for file in "$states"/state-*; do
    [ -f "$file" ] || continue
    IFS= read -r line <"$file" || [ -n "$line" ] || continue
    printf '%s\t%s · %s\n' "${file##*/state-}" \
      "$(printf %s "$line" | tr -d '\000-\037|<>[]`' | cut -c1-60)" \
      "$(/usr/bin/stat -f %Sm -t %H:%M "$file")"
  done
}

# Write index.md when something in it changed; fails when nothing did
render() {
  local new=$dir/.index.$$
  states | awk -F '\t' '
    NR == FNR { state[$1] = $2; next }
    {
      out = ""; rest = $0
      while (match(rest, /\{\{state:[^}]*\}\}/)) {
        n = substr(rest, RSTART + 8, RLENGTH - 10)
        out = out substr(rest, 1, RSTART - 1) (n in state ? state[n] : "-")
        rest = substr(rest, RSTART + RLENGTH)
      }
      print out rest
    }' - "$dir/index.src.md" >"$new"
  if [ -f "$dir/index.md" ] && cmp -s "$new" "$dir/.index"; then
    rm -f "$new"
    return 1
  fi
  mv "$new" "$dir/.index"
  sed "s/{{updated}}/$(date +%H:%M)/" "$dir/.index" >"$dir/.index.out"
  put "$dir/.index.out" "$dir/index.md"
}

case $mode in
show)
  if [ -z "$page" ] || { [ "$page" != index.md ] && [ ! -f "$dir/$page" ]; }; then
    echo "ERROR no page '$page' in $dir"
    exit 2
  fi
  echo "$page" >"$dir/.page"
  render
  put "$dir/$page" "$dir/view.md"
  # leaf stays on a page reached through a link, and where it was scrolled to:
  # H goes back, and g to the top once the page is there
  id=$(awk '$1 == "leaf" { print $2 }' "$dir/views" 2>/dev/null)
  if [ -n "$id" ] && rex block inspect "$id" >/dev/null 2>&1; then
    rex send -b "$id" HHHHHHHH && sleep 1 && rex send -b "$id" g
  else
    echo "not open: Show a Markdown file on $dir/view.md"
  fi
  ;;
watch)
  end=$(($(date +%s) + ${MAX:-86400}))
  while [ "$(date +%s)" -lt "$end" ]; do
    # No keys here: they would take the user away from what they are reading
    if render && [ "$(cat "$dir/.page" 2>/dev/null)" = index.md ]; then
      put "$dir/index.md" "$dir/view.md"
      # A question may have come up meanwhile
      now=$(cat "$dir/.page")
      [ "$now" = index.md ] || put "$dir/$now" "$dir/view.md"
    fi
    sleep "${INTERVAL:-10}"
  done
  echo "ended after ${MAX:-86400} seconds"
  ;;
*)
  echo "usage: overview.sh show <dir> <state dir> <page> | watch <dir> <state dir>"
  exit 2
  ;;
esac
