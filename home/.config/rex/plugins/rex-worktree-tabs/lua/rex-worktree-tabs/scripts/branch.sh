#!/bin/sh
# Prints a checkout's path, its branch, the default branch, and how many commits
# it is ahead of and behind that, which is the remote's and the local one
# together: a commit in either is not ahead. $1: the checkout.
#
# It runs Git as few times as it can, as that is most of the wait: twice for a
# checkout on the default branch.
# shellcheck disable=SC2046 # Git prints words that are to be split

path=$1
cd "$path" 2>/dev/null || exit 0
set -- $(git rev-parse --abbrev-ref HEAD refs/remotes/origin/HEAD 2>/dev/null)
branch=${1:-HEAD} remote=$2
[ "$branch" != HEAD ] || branch=detached
case $remote in origin/?*) ;; *) remote= ;; esac
main=${remote#origin/}
ahead=0 behind=0
if [ -n "$main" ] && [ "$branch" = "$main" ]; then
  set -- $(git rev-list --left-right --count "$remote...HEAD" 2>/dev/null)
  behind=$1 ahead=$2
else
  set --
  [ -z "$remote" ] || set -- "$remote"
  for name in ${main:-main master}; do
    git show-ref --verify -q "refs/heads/$name" || continue
    main=$name
    [ "$name" = "$branch" ] || set -- "$@" "refs/heads/$name"
    break
  done
  if [ $# -gt 0 ]; then
    ahead=$(git rev-list --count HEAD --not "$@" 2>/dev/null)
    behind=$(git rev-list --count "$@" --not HEAD 2>/dev/null)
  fi
fi
printf "%s\t%s\t%s\t%s\t%s\n" "$path" "$branch" "$main" "${ahead:-0}" "${behind:-0}"
