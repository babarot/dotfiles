{
  config,
  inputs,
  pkgs,
  ...
}:
let
  babarot = inputs.babarot.packages.${pkgs.stdenv.hostPlatform.system};

  # Not in nixpkgs and ships no flake; built from the release tag
  gh-news = pkgs.rustPlatform.buildRustPackage rec {
    pname = "gh-news";
    version = "0.18.0";
    src = pkgs.fetchFromGitHub {
      owner = "chmouel";
      repo = "gh-news";
      rev = "v${version}";
      hash = "sha256-FzOcusIiwo2FNxfeXjj1rY13jXZq9j3snI2NYmUQxaI=";
    };
    cargoHash = "sha256-rCIpKXfwin0p1zT+N3ZfPdNhzPIa2112rEJs7pZc4XE=";
    inherit (config.my.forkPatches.gh-news) patches;
  };

  # gh-markdown-preview runs `open` by name and does not read BROWSER, so it
  # is given an `open` of its own, on its PATH alone, that does: in a Rex pane
  # the page then opens where the user is looking (rex.nix sets BROWSER).
  # Without BROWSER it is macOS's open, as before.
  open-browser = pkgs.writeShellScriptBin "open" ''
    exec "''${BROWSER:-/usr/bin/open}" "$@"
  '';
  gh-md = pkgs.runCommand "gh-md" { nativeBuildInputs = [ pkgs.makeWrapper ]; } ''
    makeWrapper ${pkgs.gh-markdown-preview}/bin/gh-markdown-preview $out/bin/gh-md \
      --prefix PATH : ${open-browser}/bin
  '';
in
{
  home.packages = [
    pkgs.gh
    # Used by gh-dash's config: delta as its diff pager, lazygit on ctrl+g
    pkgs.delta
    pkgs.lazygit
  ];

  # Local changes, one patch per feature; each patch's message says what it
  # does. They are exported from a fork branch, not edited here
  # (docs/guides/patch-package.md). Check the branch with a throwaway Rust
  # toolchain:
  #   nix shell 'nixpkgs#cargo' 'nixpkgs#rustc' 'nixpkgs#clippy' 'nixpkgs#rustfmt' \
  #     -c sh -c 'cargo fmt --check && cargo clippy --all-targets && cargo test'
  my.forkPatches.gh-news = {
    inherit (gh-news) src;
    dir = ./gh-news;
  };

  # Install extensions by linking their binaries where gh looks for them,
  # instead of programs.gh, which would make gh's config.yml read-only.
  xdg.dataFile = {
    "gh/extensions/gh-dash/gh-dash".source = "${pkgs.gh-dash}/bin/gh-dash";
    "gh/extensions/gh-infra/gh-infra".source = "${babarot.gh-infra}/bin/gh-infra";
    "gh/extensions/gh-md/gh-md".source = "${gh-md}/bin/gh-md";
    "gh/extensions/gh-news/gh-news".source = "${gh-news}/bin/gh-news";
  };
}
