# nur-outdated: list the packages of babarot/nur-packages (the babarot
# input) with the version installed here and the latest one, marking those
# that `nix flake update babarot` would bring up. The installed versions are
# read from the input at build time, so they are those of the last switch,
# not of a flake.lock edited since.
{
  inputs,
  pkgs,
  ...
}:
let
  system = pkgs.stdenv.hostPlatform.system;
  installed = pkgs.writeText "nur-installed.json" (
    builtins.toJSON (builtins.mapAttrs (_: p: p.version or "?") inputs.babarot.packages.${system})
  );
in
{
  home.packages = [
    (pkgs.writeShellApplication {
      name = "nur-outdated";
      runtimeInputs = [ pkgs.jq ];
      # nix is called by name: Determinate Nix installs it outside this
      # flake (nix.enable = false in darwin.nix), and it is always there.
      text = ''
        latest=$(nix eval --refresh --json \
          "github:babarot/nur-packages#packages.${system}" \
          --apply 'builtins.mapAttrs (_: p: p.version or "?")')

        jq -rn --slurpfile a ${installed} --argjson b "$latest" '
          ["PACKAGE", "INSTALLED", "LATEST", ""],
          (($a[0] + $b) | keys[] as $k
            | [$k, ($a[0][$k] // "-"), ($b[$k] // "-"),
               (if $a[0][$k] == $b[$k] then "" else "outdated" end)])
          | @tsv' | column -t -s "$(printf '\t')"
      '';
    })
  ];
}
