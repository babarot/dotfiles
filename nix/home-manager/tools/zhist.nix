# zhist: search zsh history in place, by directory and by repository. It
# reads $HISTFILE as zsh writes it (share_history and extended_history are
# set in ~/.zsh/50_setopts.zsh) and keeps where each command ran in
# ~/.local/share/zhist/records.tsv. Published to babarot/nur-packages by
# GoReleaser.
{ inputs, pkgs, ... }:
let
  zhist = inputs.babarot.packages.${pkgs.stdenv.hostPlatform.system}.zhist;
in
{
  home.packages = [ zhist ];

  # An init-only entry, so it can be ordered: after ~/.zsh, whose setopts
  # and HISTFILE `zhist init` expects, and before fast-syntax-highlighting,
  # which wraps only the widgets that exist when it loads, so the line is
  # highlighted after ^R picks an entry. It binds ^R in emacs, viins and
  # vicmd, so the `bindkey -v` in ~/.zsh does not matter.
  my.human.plugins.zhist = {
    after = [ "zsh-local" ];
    before = [ "fast-syntax-highlighting" ];
    init = ''
      eval "$(${zhist}/bin/zhist init zsh)"
    '';
  };

  # Generated rather than linked from the repo, so deleting this file drops
  # it too. Keys left out keep zhist's defaults.
  # unrecorded: hide drops, in the dir and repo scopes, commands zhist has
  # no record of (those imported from the old ~/.zsh_history). start_scope:
  # repo opens ^R in the repo scope inside a git repository, global outside.
  xdg.configFile."zhist/config.yaml".text = ''
    ui:
      unrecorded: hide
    controls:
      start_scope: repo
      keys:
        up: [up, ctrl+p, ctrl+k]
        down: [down, ctrl+n, ctrl+j]
      vim:
        enabled: true
        start: insert
        indicator:
          place: scope
        keys:
          normal:
            up: [k, up, ctrl+k, ctrl+p]
            down: [j, down, ctrl+j, ctrl+n]
        cursor_style:
          insert: block
          normal: block
  '';
}
