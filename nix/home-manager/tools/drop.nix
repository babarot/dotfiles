# drop: my home for HTML pages on Cloudflare (babarot/drop). There is
# nothing to install: Claude Code reaches it through its remote MCP server,
# and people through the admin app in the browser.
{ pkgs, ... }:
let
  # A plugin holding only the server. The config is just the URL: each Mac
  # signs in once in the browser (Cloudflare Access, then drop's consent
  # page) and keeps a token of its own, so nothing secret is here. The
  # skills come from the server itself.
  manifest = pkgs.writeText "plugin.json" (
    builtins.toJSON {
      name = "drop";
      description = "drop's remote MCP server: put pages on drop, read, find and change them";
      author.name = "babarot";
      homepage = "https://github.com/babarot/drop";
      mcpServers.drop = {
        type = "http";
        url = "https://drop-mcp.babarot.dev/mcp";
      };
    }
  );
  plugin = pkgs.runCommand "drop-claude-plugin" { } ''
    mkdir -p $out/.claude-plugin
    cp ${manifest} $out/.claude-plugin/plugin.json
  '';
in
{
  # A plugin directory under ~/.claude/skills loads in place as
  # drop@skills-dir, so it needs no `claude mcp add`.
  home.file.".claude/skills/drop".source = plugin;
}
