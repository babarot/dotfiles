# Maintenance

Short recipes for keeping this flake up to date: updating inputs, bumping pinned ones, dealing with a switch that fails or a command that gets hidden, and moving skills in and out. Patching a package is in [patch-package.md](./patch-package.md). Rules that live in a file's own comments are not repeated here. Checking a change and applying it follow the steps in [AGENTS.md](../../AGENTS.md#checking-and-applying-changes); they are not repeated here.

## Update flake inputs

```bash
nix flake update           # every input
nix flake update babarot   # only my own tools (babarot/nur-packages)
```

`agent-skills` is a private repo fetched over SSH with my key, which root does not have. After updating it, build as yourself so the source is in the store before `sudo darwin-rebuild` looks for it:

```bash
nix flake update agent-skills
nix build ".#darwinConfigurations.$(scutil --get LocalHostName).system" --no-link
```

## Pushing after a nixpkgs bump

[.githooks/pre-push](../../.githooks/pre-push) builds every Mac before a push that changes Nix files. It is usually quick because the local store already holds nearly everything. After nixpkgs moves, it rebuilds what cache.nixos.org does not have, such as the patched Herdr and the packages built here from source, so expect the push to take a while. If a Mac does not build, fix it and push again; do not skip the hook.

## Bump a flake input pinned to a tag

Tools that are not in nixpkgs but ship a flake, like crit, are inputs pinned to a release tag in [flake.nix](../../flake.nix). Change the tag in the input's `url`, then relock it:

```bash
nix flake update crit
```

crit's Claude Code skills come from the same pinned source ([crit.nix](../../nix/home-manager/tools/crit.nix)), so they follow the binary.

## When a switch fails

- "would be clobbered": home-manager moves existing regular files aside as `*.before-hm`, but not symlinks. Remove the old symlinks it reports and switch again.
- A command not found in an activation script: activation scripts run with a minimal PATH (no awk, grep). Use bash builtins or store paths.

## When an install replaces another command

A package puts all of its commands on PATH, and one of them can hide a command of the same name from macOS or another tool ([dependencies.md](../concepts/dependencies.md#extra-commands-on-path)).

1. See which one runs. The first line wins, and its link names the package it comes from.

   ```bash
   whence -ap awk
   readlink -f "$(whence -p awk)"
   ```

2. List what the package brings, to see which commands are wanted.

   ```bash
   ls "$(nix build --no-link --print-out-paths '.#darwinConfigurations.pro23.pkgs.gawk^out')/bin"
   ```

3. In the tool's file, replace the package in `home.packages` with a small one that links only those, and say in a comment which name it keeps off PATH.

   ```nix
   home.packages = [
     (pkgs.runCommand "gawk" { } ''
       mkdir -p $out/bin
       ln -s ${pkgs.gawk}/bin/gawk $out/bin/gawk
     '')
   ];
   ```

4. Build, switch and open a new tab, then run step 1 again.

The package itself stays in the store, since the link references it. Anything else that uses `pkgs.gawk` by store path is unaffected.

## Move a skill between home/skills and agent-skills

Which repo a skill belongs in is in [where-things-go.md](../reference/where-things-go.md). Both link into `~/.agents/skills`, and the core plugin of agent-skills links there without a prefix, so a skill under the same name in both makes the build fail with conflicting definitions of `.agents/skills/<name>`. Keep it in one repo at every commit:

From agent-skills to here:

1. Read the skill and take out anything from work; translate it to English. Copy only its current files, not its history.
2. Remove it from agent-skills and merge that there. Do not merge agent-skills' release yet: Claude Code would lose the skill before this Mac has it.
3. Here, add `home/skills/<name>` and run `nix flake update agent-skills` in the same commit, then build as yourself, as in [Update flake inputs](#update-flake-inputs).
4. Land and switch on both Macs, then merge agent-skills' release.

From here to agent-skills, the other way round: add it there and release it, then delete `home/skills/<name>` and update the input in one commit here.
