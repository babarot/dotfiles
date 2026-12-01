# worktrunk (wt): a git worktree manager made for running coding agents in
# parallel. `wt list` shows every worktree of a repository with its state,
# `wt switch` moves to one (a cd, through the shell integration below) or
# creates it with -c, and `wt remove` deletes one, with its branch once it
# is merged. Rex has no notion of a worktree, so worktrees are kept here
# instead of in the multiplexer; newdev in rex.nix opens one in a Rex tab.
{ lib, pkgs, ... }:
let
  # worktrunk refuses git older than 2.43, and the git on PATH is macOS's
  # (2.39). A newer git goes on wt's own PATH, prefixed so it wins there;
  # the rest of the shell keeps macOS's git.
  wt = pkgs.symlinkJoin {
    name = "worktrunk-with-git";
    paths = [ pkgs.worktrunk ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/wt --prefix PATH : ${lib.makeBinPath [ pkgs.git ]}
    '';
  };

  # The shell integration (a wt function that can cd, and completions),
  # generated at build time rather than by `wt config shell init zsh` on
  # every shell start. It calls wt by name, the one installed here.
  init = pkgs.runCommand "wt-init.zsh" { } ''
    HOME=$TMPDIR ${wt}/bin/wt config shell init zsh > $out
  '';
in
{
  home.packages = [ wt ];

  my.human.init = ''
    source ${init}
  '';

  # Only settings live here; wt keeps its approvals in approvals.toml next
  # to it and its state under each repository's .git/wt, so this file can
  # be read-only.
  xdg.configFile."worktrunk/config.toml".text = ''
    # Not the default sibling directory (../dotfiles.<branch>), which would
    # sit among the repositories under ~/src and show up in ghq list.
    worktree-path = "~/.worktrees/{{ repo }}/{{ branch | sanitize }}"
  '';
}
