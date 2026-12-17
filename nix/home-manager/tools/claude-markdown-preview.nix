# claude-markdown-preview: a Claude Code mod that renders a Markdown file in
# a pane beside the chat and redraws it as the file changes. The repository
# is the plugin itself (TypeScript hooks module, no build step).
{
  inputs,
  lib,
  pkgs,
  ...
}:
let
  # The pane's external button runs this: serve the file with
  # gh-markdown-preview and show its URL where the person is looking (the
  # Rex app that owns the pane, else this Mac's browser). The mod stops it
  # with the pane, by SIGTERM to its whole process group; the trap closes
  # the forward `rex open` made for the port, which outlives the server.
  md-browser = pkgs.writeShellApplication {
    name = "claude-markdown-preview-browser";
    runtimeInputs = [ pkgs.jq ];
    text = ''
      log=$(mktemp)
      ${lib.getExe pkgs.gh-markdown-preview} --disable-auto-open "$1" >"$log" 2>&1 &
      server=$!
      port=
      cleanup() {
        kill "$server" 2>/dev/null || true
        # rex comes with the Rex app, not Nix; REX_BLOCK says it is there
        if [[ -n ''${REX_BLOCK:-} && -n $port ]]; then
          rex forward ls --json | jq -r --arg c "localhost:$port" '.forwards[] | select(.connect == $c) | .block_id' |
            while read -r id; do rex forward close "$id"; done
        fi
        rm -f "$log"
        exit 0
      }
      trap cleanup TERM INT HUP

      url=
      for _ in $(seq 40); do
        url=$(grep -o 'http://localhost:[0-9]*/' "$log" | tail -1 || true)
        [[ -n $url ]] && break
        sleep 0.25
      done
      if [[ -z $url ]]; then
        cat "$log"
        kill "$server" 2>/dev/null || true
        exit 1
      fi
      port=''${url#http://localhost:}
      port=''${port%/}
      echo "$url"
      if [[ -n ''${REX_BLOCK:-} ]]; then rex open "$url"; else /usr/bin/open "$url"; fi
      wait "$server"
    '';
  };

  # The upstream plugin, with the external button set to md-browser by
  # default. Set here rather than under pluginConfigs in the hand-edited
  # settings.json, so deleting this file takes the setting too.
  plugin = pkgs.runCommand "claude-markdown-preview" { nativeBuildInputs = [ pkgs.jq ]; } ''
    cp -R ${inputs.claude-markdown-preview} $out
    chmod -R u+w $out
    jq --arg cmd ${lib.getExe md-browser} \
      '.userConfig.externalCommand.default = [$cmd, "{path}"]' \
      ${inputs.claude-markdown-preview}/.claude-plugin/plugin.json > $out/.claude-plugin/plugin.json
  '';
in
{
  # A plugin directory under ~/.claude/skills loads in place as
  # markdown-preview@skills-dir, like claude-image-view's, so flake.lock pins
  # it and no marketplace or enabledPlugins entry in settings.json is needed.
  home.file.".claude/skills/markdown-preview".source = plugin;

  # How the terminal operations for Markdown (home/.claude/rules/terminal.md)
  # are done with the pane. Without it, "show me the draft" goes through
  # Show the user, which opens a .md file in the Mac's default app
  # (Obsidian). Here rather than in home/.claude/rules/ so that deleting
  # this file takes it away too.
  home.file.".claude/rules/markdown-preview.md".text = ''
    # Showing Markdown in the preview pane

    The `mcp__markdown-preview__show` tool draws a Markdown file in a pane beside the chat, and follows later edits to the file. These are the terminal operations of `terminal.md` done with it. A terminal's rule that takes Show a Markdown file (Rex's) wins; then this way is used only when the user asks for the pane or the browser.

    Do not show a Markdown file with Show the user (`open`, `rex open`): that opens it in another app on the user's Mac.

    - Show a Markdown file: call `mcp__markdown-preview__show` with the full path, and append `pane -` to the views file. It follows edits. When the result says the terminal is too narrow for the pane to open by itself, tell the user to press the Open button under the tool's row.
    - Show a Markdown file in the browser (when the user asks for it): call `mcp__markdown-preview__show` with the full path and `external: true`, and append `pane -` to the views file. It starts a browser preview (gh markdown-preview), shown where the user is looking; the result gives its URL. It follows edits.
    - Close the Markdown views, for a `pane` line: call `mcp__markdown-preview__close` once. It closes the pane and stops the browser preview with it.

    A Markdown file the user only wants to see, outside any views file, is shown and closed the same way, without the views file.
  '';
}
