# Startup banner for interactive human shells, drawn as a small tree.
# The host is the root because a Rex pane may be a shell on the other Mac,
# and the prompt shows neither the host nor the full path (its path is
# abbreviated and transient). print -P expands the prompt escapes: %m is
# the host up to the first dot, %~ the cwd with ~ for $HOME.
{ ... }:
{
  my.human.init = ''
    print -P "\n %B%F{green}%m%f%b\n %F{242}├── zsh $ZSH_VERSION%f\n %F{242}└──%f %F{blue}%~%f\n"
  '';
}
