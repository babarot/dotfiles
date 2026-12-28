#!/usr/bin/env bash
# Checks the skills in <dir>, a throwaway copy of this repo's SKILL.md files
# and nix/skills-policy. A copy, because regomark reads the files on disk
# (the hook has to check what is staged) and only in a git repository (the
# Nix sandbox has none). regomark is taken from PATH.
set -euo pipefail

cd "$1"
# Set by git while a hook runs; they would point git at the real repository
# shellcheck disable=SC2046 # one variable name per word
unset $(git rev-parse --local-env-vars)
git init --quiet
git add --all --force
regomark check --config nix/skills-policy/regomark.yaml
