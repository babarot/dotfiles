#!/usr/bin/env bash
# Read babarot's Go repositories as they are now on GitHub, so that what the
# skill compares against is never a copy kept in the skill.
#
#   survey.sh                 one line per Go repository: which setup files it
#                             has, its mise tasks, its workflows, and whether
#                             github-config manages it
#   survey.sh compare PATH    the repositories that have PATH, grouped by its
#                             content (the repository's own name masked), each
#                             with the date PATH last changed; the variant
#                             changed most recently comes first
#
# OWNER (default babarot) picks another owner. Archived repositories and
# forks are left out. Needs gh, logged in.
set -euo pipefail

owner="${OWNER:-babarot}"
cache="$(mktemp -d)"
trap 'rm -rf "$cache"' EXIT

repos() {
  gh repo list "$owner" --source --no-archived --language go --limit 500 \
    --json name -q '.[].name' | sort
}

raw() { gh api -H 'Accept: application/vnd.github.raw' "repos/$owner/$1/contents/$2" 2>/dev/null; }

fetch_trees() {
  local r
  for r in $(repos); do
    gh api "repos/$owner/$r/git/trees/HEAD?recursive=1" \
      -q '.tree[] | select(.type == "blob") | .path' >"$cache/$r" 2>/dev/null &
  done
  wait
}

overview() {
  fetch_trees
  # The manifests of github-config are named after the repository they manage
  local managed
  managed="$(gh api "repos/$owner/github-config/git/trees/HEAD" -q '.tree[].path' 2>/dev/null || true)"

  local signals=(
    "mise:^mise\.toml$"
    "make:^Makefile$"
    "tagpr:^\.tagpr$"
    "gorel:^\.goreleaser\.ya?ml$"
    "lint:^\.golangci\.ya?ml$"
    "octo:^\.octocov\.ya?ml$"
    "ver:^internal/version/version\.go$"
    "VER:^VERSION$"
    "tape:\.tape$"
    "agents:^AGENTS\.md$"
    "adr:^docs/adr/"
    "arch:(^|/)arch_test\.go$"
    "golden:(\.golden$|testdata/golden)"
  )
  local s header="repo"
  for s in "${signals[@]}"; do header+=$'\t'"${s%%:*}"; done
  printf '%s\tcfg\tmise tasks\tworkflows\n' "$header"

  local f r line m tasks cfg
  for f in "$cache"/*; do
    r="$(basename "$f")"
    line="$r"
    for s in "${signals[@]}"; do
      if grep -qE "${s#*:}" "$f"; then m=y; else m=-; fi
      line+=$'\t'"$m"
    done
    cfg=-
    grep -qx "$r.yaml" <<<"$managed" && cfg=y
    tasks=-
    if grep -qx mise.toml "$f"; then
      tasks="$(raw "$r" mise.toml | sed -nE 's/^\[tasks\."?([^]"]+)"?\]$/\1/p' | paste -sd' ' -)"
    fi
    printf '%s\t%s\t%s\t%s\n' "$line" "$cfg" "${tasks:--}" \
      "$(sed -nE 's#^\.github/workflows/(.+)\.ya?ml$#\1#p' "$f" | paste -sd' ' -)"
  done
}

compare() {
  local path="$1"
  fetch_trees
  local f r h date
  for f in "$cache"/*; do
    r="$(basename "$f")"
    grep -qxF "$path" "$f" || continue
    # The repository's own name differs in every copy; mask it so that copies
    # that differ only by it fall into one group
    h="$(raw "$r" "$path" | sed "s/$r/REPO/g" | shasum | cut -c1-8)"
    date="$(gh api "repos/$owner/$r/commits?path=$path&per_page=1" -q '.[0].commit.committer.date[0:10]' 2>/dev/null)"
    printf '%s\t%s\t%s\n' "$h" "$date" "$r"
  done >"$cache/.compare"
  # Variants newest first, by the latest change among their copies
  awk -F'\t' '$2 > max[$1] { max[$1] = $2 } END { for (h in max) print max[h] "\t" h }' "$cache/.compare" |
    sort -r | while IFS=$'\t' read -r _ h; do
    echo "variant $h:"
    awk -F'\t' -v h="$h" '$1 == h { print "  " $2 "  " $3 }' "$cache/.compare" | sort -r
    echo
  done
}

case "${1:-}" in
"") overview | column -t -s $'\t' ;;
compare)
  [ $# -eq 2 ] || {
    echo "usage: $0 compare PATH" >&2
    exit 2
  }
  compare "$2"
  ;;
*)
  echo "usage: $0 [compare PATH]" >&2
  exit 2
  ;;
esac
