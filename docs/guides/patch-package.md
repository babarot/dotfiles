# Patch a package

How to decide whether a package needs a local patch, and how to make one in a fork, bring it into this repo and carry it onto new releases. Checking a change and applying it follow the steps in [AGENTS.md](../../AGENTS.md#checking-and-applying-changes); they are not repeated here.

## Before proposing a patch

A patch has to be carried onto every upstream release, and it costs the binary cache. Before proposing one, go through these in order, and stop at the first that does what is wanted:

1. The latest version: does the latest upstream release, or the version in nixpkgs, already do it?
2. The documentation: can a setting, option, environment variable or plugin do it?
3. Precedent: do upstream's issues, pull requests or discussions have the same request, a workaround or a plan for it?
4. Other combinations: can it be done by wrapping the program, generating its config, combining it with another tool, or accepting the behavior and declaring it (`my.knownBins` for reviewr's link)?
5. Only then, propose a patch to the user, saying what 1-4 found and why each fell short, and offer an upstream issue or pull request as the alternative. Do not start a patch before the user agrees.

Once agreed, the patch is made in the fork and imported here, as below.

## Patch a package from a fork branch

Some packages carry local patches, applied from a directory in name order. Each declares its entry in `my.forkPatches` ([fork-patches.nix](../../nix/home-manager/fork-patches.nix)) next to the package, which names the fork, the upstream source and the patch directory; `git grep my.forkPatches` lists them.

The patch files are not edited by hand. Each one is a commit on the fork's `patches` branch, exported with `git format-patch`, so git does the rebasing onto a new release and every file carries its commit message. [.githooks/check-patches](../../.githooks/check-patches) holds this: it exports each package's patches again from the branch on GitHub, on the tag the package is built from, and fails when the committed files differ. pre-commit runs it when patch files are staged, and [patches.yaml](../../.github/workflows/patches.yaml) in CI when they change. It compares with the pushed branch, so push the branch before exporting. pre-push runs it too on the pushed main and warns, without stopping the push, when a fork's branch has moved ahead of the patch files, so a change made in the fork is not left out.

Each fork is cloned at `~/src/github.com/babarot/<name>`, with `origin` the fork and `upstream` the original. The examples below run there, with `<name>` the package and `<tag>` the release the branch sits on, the one the package is built from:

```bash
nix eval --raw "$HOME/src/github.com/babarot/dotfiles#darwinConfigurations.pro23.config.home-manager.users.babarot.my.forkPatches.<name>.check.tag"
```

Development stays in the fork and distribution in dotfiles: a change is made, tested and pushed on the `patches` branch, and dotfiles only exports the patches and builds. Two skills follow these steps: [fork-patches](../../home/skills/fork-patches/SKILL.md) in the fork, and [import-fork-patches](../../.claude/skills/import-fork-patches/SKILL.md) in this repo. dotfiles could instead take the `patches` branch itself as the source (a flake input or `fetchFromGitHub` pointing at it), so that shipping a change is only `nix flake update`. The patches are kept here anyway, so that what is added to each package can be read in this repo and every patched package is handled the same way. The export is one command (below).

Change a patch or add one:

```bash
git switch patches
# edit, then commit: one commit per feature
git commit                        # a new feature
git commit --fixup=<its commit>   # a fix to an existing one, then fold it in:
git rebase --autosquash <tag>
```

Check it as the package's .nix file says, in a comment by the package or its `my.forkPatches` entry, then push the branch. It is rebased, so the push rewrites it:

```bash
git push --force-with-lease origin patches
```

Then export the patches in dotfiles. This writes the pushed branch over the package's patch files with `git format-patch` and stages them; the Nix file picks up whatever the directory holds, so it needs no change:

```bash
.githooks/check-patches --write --only <name>
```

It exports with `--no-numbered`, `--zero-commit` and `--no-signature`, which keep a file unchanged when only the number of patches, commit hashes or the git version change, and with the histogram diff algorithm and no user git config, so every Mac and CI split the hunks the same way.

Follow a new release (for a package from nixpkgs, when a nixpkgs bump moves its version and the build log names a patch that failed to apply):

1. `git fetch upstream --tags`, then `git rebase --onto <new> <tag>`, which moves only the commits after `<tag>`. Some projects tag each release on a release branch (Herdr does), so an older tag is not an ancestor of a newer one and a plain `git rebase <new>` would try to replay that branch's other commits too. If a commit conflicts, resolve it; if upstream took the change, drop the commit.
2. Check, push and export as above, with `<new>`.
3. For a package built from its release tag in its tool file, set `version` to the new release and every hash in the file to `lib.fakeHash`, then build: each failure prints the right hash to put back. A package from nixpkgs follows nixpkgs and needs nothing more.

Patch another package: make a fork `babarot/<name>` with the patches on a `patches` branch based on the release tag, export them into `nix/home-manager/tools/<name>/`, and declare them next to the package, where `src` is the upstream source the patches apply to (fetched with `fetchFromGitHub` from that tag):

```nix
# How to check the patches branch: ...
my.forkPatches.<name> = {
  inherit (<package>) src;
  dir = ./<name>;
};
```

The package applies `config.my.forkPatches.<name>.patches`. Set `fork` when the fork has another name. check-patches picks the new entry up by itself.
