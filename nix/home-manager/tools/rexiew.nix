# babarot/rexiew: shows a coding agent's diff in a Rex pane beside it and
# sends the comments written on its lines to the agent. Published to
# babarot/nur-packages by GoReleaser.
#
# Upstream installs with `rexiew install`, which edits init.lua by hand and
# cannot write into the store. Here, as with rex-workspaces.nix, the Lua
# module goes next to init.lua instead: the package ships it with its own
# store path in it. The key and the layout are in home/.config/rex/init.lua,
# which goes without rexiew when this file is deleted.
#
# What rexiew shows is set in home/.config/rexiew/config.toml, hand-written
# and linked from the repo, so that `s` in rexiew's settings (`,`) saves to
# it and Git shows the change.
{ inputs, pkgs, ... }:
let
  rexiew = inputs.babarot.packages.${pkgs.stdenv.hostPlatform.system}.rexiew;
in
{
  home.packages = [ rexiew ];

  xdg.configFile."rex/plugins/rexiew.lua".source = "${rexiew}/share/rexiew/rexiew.lua";
}
