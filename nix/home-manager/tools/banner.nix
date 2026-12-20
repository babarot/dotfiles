# Startup banner for interactive human shells, drawn as a small tree.
# The host is the root because a Rex pane may be a shell on the other Mac,
# and the prompt shows neither the host nor the full path (its path is
# abbreviated and transient). print -P expands the prompt escapes: %m is
# the host up to the first dot, %~ the cwd with ~ for $HOME.
#
# Under the path, the repository's origin as an https URL, when there is
# one. Looking it up takes about 10ms. git is run by store path so this file
# does not depend on git.nix.
{ pkgs, ... }:
{
  my.human.init = ''
    () {
      local origin
      origin=$(${pkgs.git}/bin/git remote get-url origin 2>/dev/null)
      # ssh://git@host/o/r, git@host:o/r and https://host/o/r.git -> https://host/o/r
      origin=''${origin#*://}
      origin=''${origin#*@}
      origin=''${origin/:/\/}
      origin=''${origin%.git}
      print -P "\n %B%F{green}%m%f%b\n %F{242}├── zsh $ZSH_VERSION%f\n %F{242}└──%f %F{blue}%~%f"
      [[ -n $origin ]] && print -P "     %F{242}└── https://$origin%f"
      print
    }
  '';
}
