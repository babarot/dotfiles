# Rex: Superlogical's terminal and multiplexer, in invite-only preview.
#
# Rex.app itself is installed by hand into /Applications, a declared
# exception: it is in neither nixpkgs nor Homebrew, the download needs an
# invited account, and it updates itself. This file holds what is built
# around it: the CLI on PATH, its Agent Skill, newdev, and the themes it
# imports.
{ lib, pkgs, ... }:
let
  # The rex CLI ships inside the app, at a path with spaces in it; a
  # wrapper puts it on PATH for humans and for agents, whom Rex's skill and
  # its SessionStart hook (in home/.claude/settings.json) tell to run `rex`.
  rex = pkgs.writeShellScriptBin "rex" ''
    bin="/Applications/Rex.app/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex"
    if [[ ! -x $bin ]]; then
      echo "rex: $bin not found; Rex.app is installed by hand" >&2
      exit 127
    fi
    exec "$bin" "$@"
  '';

  # worktrunk by store path, so newdev works without worktrunk.nix. Like
  # there, it gets a newer git than macOS's, which it refuses.
  wt = pkgs.writeShellScript "wt" ''
    PATH=${lib.makeBinPath [ pkgs.git ]}:$PATH exec ${lib.getExe pkgs.worktrunk} "$@"
  '';

  # Rex has no theme directory: a Ghostty theme file is imported into the
  # app, which keeps it in its defaults (Workspace.customThemes) and names it
  # after the file. So the files are copied under the names to show.
  themes = pkgs.runCommand "rex-themes" { } ''
    mkdir $out
    src=${pkgs.vimPlugins.tokyonight-nvim}/extras/ghostty
    cp $src/tokyonight_day   "$out/TokyoNight Day"
    cp $src/tokyonight_moon  "$out/TokyoNight Moon"
    cp $src/tokyonight_storm "$out/TokyoNight Storm"
    cp $src/tokyonight_night "$out/TokyoNight Night"
  '';
  jq = lib.getExe pkgs.jq;
in
{
  home.packages = [ rex ];

  # Import the themes the app does not have yet, by name. Importing needs
  # the running app, so with Rex closed this does nothing and the next
  # switch catches up. Removing a theme here does not remove it from Rex;
  # delete it in Rex's settings. Already imported names are skipped rather
  # than imported again, since the app may answer that with a dialog.
  home.activation.rexThemes = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    rex_client=$(${lib.getExe rex} --autostart=false client ls --json 2>/dev/null \
      | ${jq} -r 'first(.clients[] | select(.info.kind == "app") | .client_id) // empty' || true)
    if [[ -n $rex_client ]]; then
      rex_have=$(/usr/bin/defaults export com.superlogical.rex - 2>/dev/null \
        | /usr/bin/plutil -extract 'Workspace\.customThemes' raw -o - - 2>/dev/null \
        | /usr/bin/base64 -D | ${jq} -r '.[].name' 2>/dev/null || true)
      for f in ${themes}/*; do
        name=''${f##*/}
        if ! /usr/bin/grep -qxF "$name" <<<"$rex_have"; then
          run ${lib.getExe rex} --autostart=false -C "$rex_client" do client.theme.import "path=$f" \
            || warnEcho "Rex: importing the theme $name failed"
        fi
      done
    fi
  '';

  # The stub `rex skill setup` writes: it has the agent run
  # `rex __internal skill`, so the guide always matches the installed Rex
  # and the stub never needs updating. Declared here instead of running
  # `rex skill setup`, which would copy it into ~/.claude by hand.
  my.skills.rex = pkgs.writeTextDir "SKILL.md" ''
    ---
    name: rex
    description: Use the rex CLI to manage Rex sessions, open tabs, arrange panes, run commands, inspect terminal output, and control connected Rex apps.
    ---

    Run `rex __internal skill` and follow the guide it prints. The guide comes from
    the installed Rex CLI, so it describes the commands available in that version.

    If the command fails, the installed Rex version predates the guide. Start with
    `rex whoami --json`, then use `rex --help` and `rex COMMAND --help`.
  '';

  # newdev [branch]: a new worktree of the repository at $PWD with Claude
  # Code in it, in a new Rex tab labeled with the branch. What Herdr's new
  # worktree space did; work is then asked of that Claude directly.
  # Without a branch, it makes up one like Herdr's (rapid-harbor-bf26):
  # the words make it easy to tell apart in `wt list`, the hex keeps two
  # from clashing.
  # claude is run by name: it is the official installer's (claude-code.nix),
  # and rex runs the command in the login shell's environment, where
  # .zshenv has put ~/.local/bin on PATH.
  my.human.init = ''
    newdev() {
      if (( $# > 1 )); then
        print -u2 "usage: newdev [branch]"
        return 2
      fi
      local branch=$1
      if [[ -z $branch ]]; then
        local -a adj=(amber brave calm crisp swift eager gentle golden
          happy keen lively lucky mellow nimble quiet rapid silver sunny
          tidy vivid bold clever fresh noble)
        local -a noun=(harbor field river meadow forest canyon island
          valley summit garden comet falcon maple cedar willow lagoon
          breeze ember pebble orbit glacier prairie beacon quarry)
        # printf -v, not $(...): RANDOM read in a subshell does not move
        # the parent's sequence on, so every call would get the same hex
        local hex
        printf -v hex %04x $RANDOM
        branch=''${adj[RANDOM % $#adj + 1]}-''${noun[RANDOM % $#noun + 1]}-$hex
      fi
      ${lib.getExe rex} run -c "$PWD" --label "$branch" -- ${wt} switch --create "$branch" --execute claude
    }
  '';
}
