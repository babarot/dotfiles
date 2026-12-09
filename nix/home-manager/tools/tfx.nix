# babarot/tfx: a two-pane file manager for the terminal.
# Published to babarot/nur-packages by GoReleaser. Its config,
# home/.config/tfx/config.toml, is the empty file its first launch writes,
# tracked as the place to change a setting.
{
  inputs,
  lib,
  pkgs,
  ...
}:
let
  babarot = inputs.babarot.packages.${pkgs.stdenv.hostPlatform.system};

  # `f` finds files below a directory by running fd. fd goes on tfx's own
  # PATH, so it works without fd.nix. Appended, so an fd already on PATH
  # still wins.
  tfx = pkgs.symlinkJoin {
    name = "tfx-with-fd";
    paths = [ babarot.tfx ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/tfx --suffix PATH : ${lib.makeBinPath [ pkgs.fd ]}
    '';
  };
in
{
  home.packages = [ tfx ];
}
