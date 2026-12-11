#!/bin/sh
# Runs an action on the session's host, for the app that owns the pane the
# key was pressed in. It runs in a terminal that is in no tab, as it may wait
# for an answer; only an error opens a tab, to be read.
# $1: that pane, $2: a label for the tab, the rest: the action.
# shellcheck disable=SC2016 # expanded by the sh in the tab

pane=$1 label=$2
shift 2
app=$(rex block inspect "$pane" --json | sed -n 's/.*"owner": *"\(client:[^"]*\)".*/\1/p')
err=$(rex ${app:+-C "$app"} "do" "$@" 2>&1 >/dev/null) ||
  rex window new "$label" -- sh -c 'printf "%s\n" "$1"; exec "${SHELL:-sh}"' rex-worktree-tabs "$err"
