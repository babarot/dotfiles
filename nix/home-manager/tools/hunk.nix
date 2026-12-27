# hunk: diff viewer an agent can drive and comment in with its hunk-review skill,
# and the pager of `git diff`.
# Its settings live in home/.config/hunk/config.toml.
{ lib, pkgs, ... }:
{
  home.packages = [ pkgs.hunk ];

  # `git -P diff` (or `git -c pager.diff=less diff`) for the plain diff
  my.gitConfig.pager.diff = "${lib.getExe pkgs.hunk} pager";

  my.skills.hunk-review = "${pkgs.hunk}/share/skills/hunk/hunk-review";
}
