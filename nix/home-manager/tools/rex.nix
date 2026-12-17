# Rex: Superlogical's terminal and multiplexer, in invite-only preview.
#
# Rex.app itself is installed by hand into /Applications, a declared
# exception: it is in neither nixpkgs nor Homebrew, the download needs an
# invited account, and it updates itself. This file holds what is built
# around it: the CLI on PATH, its Agent Skill and the themes it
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

  # Pages a Markdown file with glow in a block, for Show a Markdown file in
  # the rule below. glow wraps once, at the width it starts with, and a
  # block's width is set by the Rex app that owns it, which can come
  # seconds later or change at any time; so a watcher ends less when the
  # width changes, and the file is rendered again at the new width.
  markdown-view = pkgs.writeShellApplication {
    name = "rex-markdown-view";
    runtimeInputs = [
      pkgs.glow
      pkgs.less
    ];
    text = ''
      file=$1
      out=$(mktemp)
      flag=$(mktemp -u)
      trap 'rm -f "$out" "$flag"' EXIT
      width() { stty size </dev/tty | cut -d' ' -f2; }
      while :; do
        cols=$(width)
        # glamour pads every line to the width; trailing blanks would wrap
        # into empty rows the moment the block is a little narrower
        glow -s auto -w $(( cols > 12 ? cols - 6 : 6 )) "$file" | sed 's/[[:space:]]*$//' >"$out"
        (
          while sleep 0.3; do
            [[ $(width 2>/dev/null) == "$cols" ]] && continue
            : >"$flag"
            /usr/bin/pkill -P $$ -x less || true
            exit 0
          done
        ) &
        watcher=$!
        less -R -P"?e(END):%pb\%." "$out" || true
        kill "$watcher" 2>/dev/null || true
        [[ -e $flag ]] || exit 0
        rm -f "$flag"
      done
    '';
  };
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

  # How the terminal operations that skills name (home/.claude/rules/terminal.md,
  # from claude-code.nix) are done in Rex. Here rather than in home/.claude/
  # so that deleting this file takes it away too; it is loaded in every
  # session, and applies only when REX_BLOCK is set.
  home.file.".claude/rules/terminal-rex.md".text = ''
    # Terminal operations in Rex

    Applies when `REX_BLOCK` is set: Claude Code runs in a Rex pane. That pane may be on another machine over Tailscale, with the user watching from the Rex app on a Mac or an iPhone elsewhere, so nothing opened on this machine reaches them. Where this file and `terminal.md` differ, this file wins. Showing and opening a tab work the same when the user is on this machine, so do not check which for those; only Copy for the user depends on it.

    ## Show the user

    Taken by Rex even inside Herdr (`HERDR_ENV=1` as well), since only Rex reaches the user's screen.

    - `rex open -v <url-or-path>`. It opens in the Rex app that owns this pane. A `localhost` URL is forwarded first; a file is sent to that machine and opened in its default app.
    - `-v` prints which app opened it (`using <label>, ...`). Other apps may be attached to the session: `rex client ls -s "$REX_BLOCK" --json | jq -r '.clients[] | select(.info.kind == "app") | .info.label'`. Rex does not tell which device the user is looking at, so do not ask before opening. When there are other apps, say where it opened and where else it can open (for example: "Opened on PC-M-2025-026. To see it on iPhone or pro23, say so").
    - When the user asks for another device ("iPhone で", "pro23 で見せて"), open it there with `rex -C <label> open <url-or-path>`.
    - When `rex open` fails (Remote Control is off in that app, and the like), give the gist of its output and the URL or the path in the chat.

    ## Clean up after showing

    A forward that `rex open` made for a `localhost` URL stays after the server behind it stops. When the server is stopped, close the forwards of each port shown, on every app:

    ```sh
    port=<port>
    rex forward ls --json | jq -r --arg c "localhost:$port" '.forwards[] | select(.connect == $c) | .block_id' |
      while read -r id; do rex forward close "$id"; done
    ```

    ## Show a Markdown file

    Taken by Rex even inside Herdr, as Show the user is. Split a block beside this pane that pages the file with glow, and append `glow <block id>` to the views file. The block takes the wheel and keys of its own, so the user can scroll it while a question from Claude is open; it does not take the focus.

    ```sh
    id=$(rex split -b "$REX_BLOCK" --split=right --ratio 45 --focus=false -- \
      ${lib.getExe markdown-view} <path>)
    echo "glow $id" >>"<views file>"
    ```

    The block renders the file again whenever its width changes, back at the top.

    glow does not follow edits. Show the Markdown file again: close the block, split a new one the same way, and replace its line in the views file. When the user asks for the pane or the browser as well, show it that way too, as Show a Markdown file in the pane or in the browser says (`markdown-preview.md`).

    ## Close the Markdown views

    For a `glow` line: `rex block close <block id>`. A block the user already closed is gone; ignore that error.

    ## Open in a new tab

    Inside Herdr (`HERDR_ENV=1`), Herdr's rule takes this: its tab is the one the user sees. Otherwise open a tab in this session; without `--keep-open` it closes when the command ends:

    ```sh
    rex window new <label> -c <dir> -- sh -c '<command>'
    ```

    Keep the command in single quotes so the new tab's shell expands variables from the user's environment: Claude Code's own shell differs (`EDITOR=true`, for one).

    ## Copy for the user

    `pbcopy` reaches only this machine's clipboard. Use it only when the app that owns this pane runs on this machine, that is, its transport is `unix`. Do not decide by whether some app on this machine is attached: one usually is, even when the user is elsewhere.

    ```sh
    owner=$(rex block inspect "$REX_BLOCK" --json | jq -r '.block.owner')
    rex client ls --json | jq -r --arg o "$owner" '.clients[] | select(.client_id == $o) | .principal.transport'
    ```

    Otherwise skip the clipboard; the text in the chat is what the user copies.
  '';
}
