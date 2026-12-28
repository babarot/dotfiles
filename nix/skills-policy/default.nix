# The skills check of `nix flake check`: the policy's own tests, then the
# policy on every skill. .githooks/pre-commit runs the same check.sh on what
# is staged.
{
  lib,
  runCommand,
  git,
  open-policy-agent,
  regomark,
}:
let
  root = ../..;
  skillsIn = lib.fileset.fileFilter (file: file.name == "SKILL.md");
  src = lib.fileset.toSource {
    inherit root;
    fileset = lib.fileset.unions [
      ./.
      (skillsIn (root + "/home/skills"))
      (skillsIn (root + "/nix/home-manager/tools"))
      (skillsIn (root + "/.claude/skills"))
    ];
  };
in
runCommand "skills-policy"
  {
    nativeBuildInputs = [
      git
      open-policy-agent
      regomark
    ];
  }
  ''
    export HOME=$TMPDIR
    cp -r ${src} repo
    chmod -R u+w repo
    opa check --strict repo/nix/skills-policy/policy
    opa test repo/nix/skills-policy/policy
    bash repo/nix/skills-policy/check.sh repo
    touch $out
  ''
