# macmon: load monitor for Apple Silicon (CPU, GPU, memory, power and the
# processes behind them), without sudo. Kept beside btop (packages.nix), which
# needs 80 columns: macmon fits a phone in portrait, where Rex is often read.
{ lib, pkgs, ... }:
let
  # The process list is missing from 0.8.2, which the locked nixpkgs has.
  # Version and hashes are those of nixpkgs-unstable's 0.11.0. Once
  # `nix flake update nixpkgs` brings it, replace this file with a line in
  # packages.nix.
  macmon = pkgs.macmon.overrideAttrs (
    final: prev:
    lib.optionalAttrs (lib.versionOlder prev.version "0.11.0") {
      version = "0.11.0";
      src = pkgs.fetchFromGitHub {
        owner = "vladkens";
        repo = "macmon";
        tag = "v${final.version}";
        hash = "sha256-TWrT5NG8XW/C7rgKMw06s+Ynsvly6bM1s+ffcV19tgo=";
      };
      cargoHash = "sha256-H6CaEsLR1yXtMTU8m30P1nUSG2QidK+IaOwzn6zgRxk=";
      # Reads launchd through /bin/ps, which the build sandbox lacks
      checkFlags = [ "--skip=procs::tests::samples_current_process" ];
    }
  );
in
{
  home.packages = [ macmon ];
}
