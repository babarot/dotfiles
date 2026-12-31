# Rex: Superlogical's terminal and multiplexer, in invite-only preview.
#
# Rex.app itself is installed by hand into /Applications, a declared
# exception: it is in neither nixpkgs nor Homebrew, the download needs an
# invited account, and it updates itself. This file holds what is built
# around it: the CLI on PATH, its Agent Skill and the themes it
# imports.
{
  inputs,
  lib,
  pkgs,
  ...
}:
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

  # The browser of every zsh (BROWSER, below), so that a tool that opens a
  # page (gh, gh-desk) opens it where the user is looking: in a Rex pane,
  # the Rex app that owns it, such as on an iPhone; elsewhere, this Mac's
  # browser. Rex's help says its terminals set BROWSER=rex-open, but they
  # do not, and the app ships `rex` alone.
  rex-open = pkgs.writeShellScriptBin "rex-open" ''
    if [[ -n ''${REX_BLOCK:-} ]]; then
      exec ${lib.getExe rex} open "$@"
    fi
    exec /usr/bin/open "$@"
  '';

  # rex-copy: put a file's or stdin's text on the clipboard of the device
  # this Rex pane is open on (Mac, iPhone, iPad), for Copy for the user in
  # the rule below. An app on this Mac gets it through pbcopy, one elsewhere
  # through OSC 52 written to the pane's terminal, which Rex passes to the app
  # that owns the pane. Not OSC 52 for both: an app takes it only while it is
  # in front with the pane focused, and pbcopy works without that.
  rex-copy = pkgs.writeShellApplication {
    name = "rex-copy";
    runtimeInputs = [
      rex
      pkgs.jq
    ];
    text = ''
      die() {
        echo "rex-copy: $*" >&2
        exit 1
      }

      if [[ $# -gt 1 || ''${1:-} == -* ]]; then
        echo "usage: rex-copy [FILE]  (without FILE, reads stdin)" >&2
        exit 2
      fi
      [[ -n ''${REX_BLOCK:-} ]] || die "not in a Rex pane (REX_BLOCK is not set)"

      tmp=$(mktemp -d)
      trap 'rm -rf "$tmp"' EXIT
      cat -- "''${1:-/dev/stdin}" >"$tmp/text" || die "cannot read the text"

      size=$(($(wc -c <"$tmp/text")))
      ((size > 0)) || die "the text is empty"
      # jq replaces what is not UTF-8. Not iconv: macOS's rejects valid
      # Japanese text of a few KB.
      jq -Rsj . "$tmp/text" | cmp -s - "$tmp/text" || die "the text is not UTF-8"

      # -s and -b both: with a pane that is gone, rex would otherwise take
      # the focused one
      pane() { rex block call -s "$REX_BLOCK" -b "$REX_BLOCK" "$@"; }

      # The terminal of the program Rex started in the pane, not of this
      # process: an agent's shell has none, and inside Herdr it is Herdr's
      pid=$(pane process | jq -r '.child.pid // empty') || die "cannot ask Rex about this pane ($REX_BLOCK)"
      [[ -n $pid ]] || die "no program runs in this pane, so its terminal cannot be found"
      tty=$(ps -o tty= -p "$pid" | tr -d ' ') || true
      [[ $tty == ttys* ]] || die "cannot find this pane's terminal"

      # Herdr's panes keep the REX_BLOCK its server was started with, which
      # may not be the tab Herdr is shown in now
      if [[ ''${HERDR_ENV:-} == 1 ]] && [[ $(ps -o comm= -t "$tty") != *herdr* ]]; then
        die "Herdr is not shown in the Rex pane it was started from, so where it is shown is unknown"
      fi

      owner=$(rex block inspect "$REX_BLOCK" --json | jq -r '.block.owner // empty') || die "cannot ask Rex who owns this pane"
      [[ -n $owner ]] || die "no Rex app has this pane open"
      app=$(rex client ls --json | jq -r --arg o "$owner" \
        '.clients[] | select(.client_id == $o and .info.kind == "app") | "\(.principal.transport) \(.info.label // .info.name)"') || die "cannot list the Rex apps"
      [[ -n $app ]] || die "this pane is owned by something other than a Rex app"
      label=''${app#* }

      if [[ ''${app%% *} == unix ]]; then
        # pbcopy reads its input in the locale's encoding
        LC_ALL=en_US.UTF-8 pbcopy <"$tmp/text" || die "pbcopy failed"
        echo "copied $size bytes to the clipboard of $label (this Mac)"
        exit 0
      fi

      # Rex drops a sequence whose base64 is over 8 MiB without a word
      # (measured on 1.1.0-preview.4: 6291453 bytes pass, 6291454 do not)
      max=6291453
      ((size <= max)) || die "the text is $size bytes; Rex takes $max at most"

      { printf '\033]52;c;'; base64 <"$tmp/text" | tr -d '\n'; printf '\a'; } >"$tmp/seq"

      # Whether Rex's server took exactly this text, from the copy it keeps
      received() {
        local offset=0 id=0 reply total
        : >"$tmp/got"
        while :; do
          reply=$(pane clipboard_read "{\"id\":$id,\"offset\":$offset,\"max_bytes\":983040}" 2>/dev/null) || return 1
          read -r id total < <(jq -r '"\(.id) \(.total)"' <<<"$reply")
          [[ $total == "$size" ]] || return 1
          jq -j .data <<<"$reply" >>"$tmp/got"
          [[ $(jq .eof <<<"$reply") == false ]] || break
          offset=$(($(wc -c <"$tmp/got")))
        done
        cmp -s "$tmp/text" "$tmp/got"
      }

      # What the pane's program draws meanwhile can land inside the sequence
      # and break it. One write (hence dd) makes that rare, and checking what
      # Rex took catches the rest.
      for _ in 1 2 3; do
        dd if="$tmp/seq" of="/dev/$tty" bs=16m 2>/dev/null || die "cannot write to this pane's terminal"
        for _ in 1 2 3 4 5; do
          if received; then
            echo "sent $size bytes to $label; it takes them only while Rex is in front with this pane focused, and whether it did cannot be seen from here"
            exit 0
          fi
          sleep 0.2
        done
      done
      die "Rex did not take the text whole in 3 tries; the clipboard of $label may hold a broken copy"
    '';
  };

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

  # The reader Show a Markdown file in the rule below runs in a floating
  # pane: DeepanshuMishraa/leaf (flake input leaf-reader). It draws in the
  # terminal's own colors, reflows when the pane's width changes and
  # reloads when the file is saved, so a draft fixed after review shows
  # without reopening. Run by store path only: its command is also named
  # leaf, like RivoLink/leaf from leaf.nix.
  leaf-reader =
    lib.getExe' inputs.leaf-reader.packages.${pkgs.stdenv.hostPlatform.system}.default
      "leaf";
in
{
  home.packages = [
    rex
    rex-open
    rex-copy
  ];
  my.env.BROWSER = "rex-open";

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

  # My own way of following Rex: what is new in its changelog and docs, told
  # against a copy of them it keeps in ~/.local/state/rex-news. Here and not
  # in home/skills because it is of no use without Rex. Linked for Claude Code
  # only, not through my.skills, since no other agent is meant to use it.
  home.file.".claude/skills/rex-news".source = ./rex/rex-news;

  # How the terminal operations that skills name (home/.claude/rules/terminal.md,
  # from claude-code.nix) are done in Rex. Here rather than in home/.claude/
  # so that deleting this file takes it away too; it is loaded in every
  # session, and applies only when REX_BLOCK is set.
  home.file.".claude/rules/terminal-rex.md".text = ''
    # Terminal operations in Rex

    Applies when `REX_BLOCK` is set: Claude Code runs in a Rex pane. That pane may be on another machine over Tailscale, with the user watching from the Rex app on a Mac or an iPhone elsewhere, so nothing opened on this machine reaches them. Where this file and `terminal.md` differ, this file wins. All of them work the same when the user is on this machine, so do not check which it is.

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

    Taken by Rex even inside Herdr, as Show the user is. Open a floating pane at the top right of this pane's tab that shows the file with leaf, and append `leaf <block id>` to the views file. It floats so that the tab's layout stays as it is. The pane takes the wheel and keys of its own, so the user can scroll it while a question from Claude is open; it does not take the focus.

    Calling it again for the same views file opens no second pane: when its `leaf` line names a pane that is still open, that pane is kept, since leaf follows edits. A line whose pane the user closed is dropped, and a new pane is opened.

    `rex split` cannot create a floating pane, so split one first and then float it with `session.float_block`, which keeps it in this pane's tab:

    ```sh
    views="<views file>"
    old=$(awk '$1 == "leaf" { print $2 }' "$views" 2>/dev/null)
    if [ -n "$old" ] && rex block inspect "$old" >/dev/null 2>&1; then
      echo "leaf $old is still open"
    else
      if [ -n "$old" ]; then
        grep -v '^leaf ' "$views" >"$views.tmp"; mv "$views.tmp" "$views"
      fi
      id=$(rex split -b "$REX_BLOCK" --split=right --ratio 45 --focus=false -- \
        ${leaf-reader} <path>)
      rex api call -s "$REX_BLOCK" session.float_block \
        "$(jq -nc --arg b "$id" '{block_id: $b, bounds: [0.5, 0.05, 0.48, 0.75]}')" >/dev/null
      echo "leaf $id" >>"$views"
    fi
    ```

    leaf follows edits: it reloads the file when it is saved, so Show the Markdown file again needs nothing for a `leaf` line.

    ## Close the Markdown views

    For a `leaf` line: `rex block close <block id>`. A pane the user already closed is gone; ignore that error.

    ## Open in a new tab

    Inside Herdr (`HERDR_ENV=1`), Herdr's rule takes this: its tab is the one the user sees. Otherwise open a tab in this session; without `--keep-open` it closes when the command ends:

    ```sh
    rex window new <label> -c <dir> -- sh -c '<command>'
    ```

    Keep the command in single quotes so the new tab's shell expands variables from the user's environment: Claude Code's own shell differs (`EDITOR=true`, for one).

    ## Copy for the user

    `rex-copy` puts the text on the clipboard of the device this pane is open on, a Mac, an iPhone or an iPad. Call it the same way for all of them, without checking which it is; it takes a file (`rex-copy <path>`) or stdin, through a quoted heredoc so nothing is expanded:

    ```sh
    rex-copy <<'COPY'
    <the text>
    COPY
    ```

    The text is in the chat as well either way. Say what `rex-copy` printed, no more:

    - "copied ... to the clipboard of <label>": it is on that Mac's clipboard.
    - "sent ... to <label>": it went to that device, which takes it only while Rex is in front there with this pane focused. Say which device it was sent to, not that it arrived; if it did not, the user copies it from the chat or asks for it again.
    - It failed: give the reason it printed. Do not fall back to `pbcopy`, which would put the text on this machine, where the user may not be.
  '';
}
