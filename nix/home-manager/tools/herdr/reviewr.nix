# herdr-reviewr: herdr plugin that shows an agent's diff in a pane beside it
# and sends line comments back. Also works as a plain CLI outside herdr.
# Its settings live in home/.config/herdr/plugins/config/persiyanov.reviewr/config.toml.
{ pkgs, ... }:
let
  herdr-reviewr = pkgs.rustPlatform.buildRustPackage (finalAttrs: {
    pname = "herdr-reviewr";
    version = "0.52.0";

    src = pkgs.fetchFromGitHub {
      owner = "persiyanov";
      repo = "herdr-reviewr";
      tag = "v${finalAttrs.version}";
      hash = "sha256-wVpBhzVZOH9OKqs5581LnaF04F/ff0dXSrChHwvpyWc=";
    };

    cargoHash = "sha256-piexaA8EOs9DaE3HGjkIMLm2Omans6c3mN8BYF8q6gg=";

    # The tests drive git and herdr
    doCheck = false;

    # The plugin root is $out: the manifest runs bin/herdr-reviewr under it.
    # herdr/ holds only the release installer, which a linked plugin skips.
    postInstall = ''
      cp herdr-plugin.toml $out/
    '';
  });
in
{
  home.packages = [ herdr-reviewr ];

  # The CLI outside herdr, under the name the plugin goes by
  my.human.aliases.reviewr = "herdr-reviewr";

  my.herdrPlugins."persiyanov.reviewr" = herdr-reviewr;

  # The plugin links its binary into ~/.local/bin on every action
  # (a "stable launch path" for layouts), re-pointing it at the plugin root
  # herdr has now. It duplicates the one above, so it is harmless; once this
  # file is gone, the stray-bins warning names the leftover link to delete.
  my.knownBins.".local/bin" = [ "herdr-reviewr" ];
}
