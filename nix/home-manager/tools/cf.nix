# cf: Cloudflare's CLI for its whole API (domains, DNS, Workers, ...).
# Not in nixpkgs, where cloudflare-cli and cloudfoundry-cli are other tools.
#
# The npm package ships built but without a lock file, so cf/ holds a
# package.json that depends on it, and the lock made from that. To update:
# change both versions in cf/package.json, run
# `npm install --package-lock-only --ignore-scripts` in cf/, and set
# npmDepsHash to what `nix run nixpkgs#prefetch-npm-deps -- package-lock.json`
# prints.
{ lib, pkgs, ... }:
let
  cf = pkgs.buildNpmPackage {
    pname = "cf";
    inherit (lib.importJSON ./cf/package.json) version;

    src = ./cf;
    npmDepsHash = "sha256-ujqj2UdA/bcCn75SCuwP+sSWhcdYDCMjW6tAKlidBS4=";

    dontNpmBuild = true;
    # workerd's script downloads its binary when npm did not install it, but the
    # lock has the one for each platform
    npmFlags = [ "--ignore-scripts" ];

    nativeBuildInputs = [ pkgs.makeWrapper ];
    # Only `cf`; the package also has the same command as `cloudflare`
    installPhase = ''
      runHook preInstall
      mkdir -p $out/lib/cf
      cp -r node_modules $out/lib/cf/
      makeWrapper ${lib.getExe pkgs.nodejs} $out/bin/cf \
        --add-flags $out/lib/cf/node_modules/cf/bin/cf
      runHook postInstall
    '';

    meta.mainProgram = "cf";
  };
in
{
  home.packages = [ cf ];
}
