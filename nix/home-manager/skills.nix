# my.skills: Agent Skills that ship with a tool, linked for both Claude
# Code (~/.claude/skills) and Codex and others (~/.agents/skills), so an
# agent knows how to use a tool as soon as the tool is installed.
#
# home/skills/<name> holds my own skills that are public-safe and tied to
# no work or private context; skills that are not stay in the private
# babarot/agent-skills. They link to the repo, not the Nix store, so edits
# apply without a switch (a new skill still needs one).
{ config, lib, ... }:
let
  inherit (config.my) repo;
  own = ../../home/skills;
in
{
  options.my.skills = lib.mkOption {
    type = lib.types.attrsOf lib.types.path;
    default = { };
    description = "Skill directories (containing SKILL.md) by skill name.";
  };

  config.my.skills = lib.mapAttrs (
    name: _: config.lib.file.mkOutOfStoreSymlink "${repo}/home/skills/${name}"
  ) (lib.filterAttrs (_: type: type == "directory") (builtins.readDir own));

  config.home.file = lib.mkMerge (
    lib.mapAttrsToList (name: src: {
      ".claude/skills/${name}".source = src;
      ".agents/skills/${name}".source = src;
    }) config.my.skills
  );
}
