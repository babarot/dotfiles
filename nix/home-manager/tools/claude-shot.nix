# claude-shot: a skill that screenshots Claude Code running in Rex for a
# README: it opens tabs of a fixed size and theme, drives them, and redraws
# Rex's capture as Rex blocks on an iPad, a transparent PNG for dark and
# light. SKILL.md and the Deno script it runs live in a secret gist (the
# claude-shot input in flake.nix); `nix flake update claude-shot` takes an
# edit. The tests run at build time, so an edit that breaks them does not
# build.
{
  inputs,
  lib,
  pkgs,
  ...
}:
{
  my.skills.claude-shot =
    pkgs.runCommand "claude-shot"
      {
        nativeBuildInputs = [
          pkgs.deno
          pkgs.makeWrapper
        ];
      }
      ''
        export HOME=$TMPDIR DENO_DIR=$TMPDIR/deno
        deno test --allow-all --no-lock ${inputs.claude-shot}/claude-shot_test.ts

        mkdir -p $out
        cp ${inputs.claude-shot}/SKILL.md ${inputs.claude-shot}/claude-shot.ts $out/
        # The executable SKILL.md runs, with this deno. rex and Google Chrome
        # are apps installed outside Nix, run by name and path.
        makeWrapper ${lib.getExe pkgs.deno} $out/claude-shot \
          --add-flags "run --no-lock --allow-all $out/claude-shot.ts"
      '';
}
