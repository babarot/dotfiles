# gazo: my image hosting on Cloudflare (babarot/r2-image-hosting). There is
# nothing to install: Claude Code reaches it through its remote MCP server.
{ pkgs, ... }:
let
  # A plugin holding only the server. The config is just the URL: each Mac
  # signs in once in the browser and keeps a token of its own, so nothing
  # secret is here.
  manifest = pkgs.writeText "plugin.json" (
    builtins.toJSON {
      name = "gazo";
      description = "gazo's remote MCP server: upload images and get their URLs";
      author.name = "babarot";
      homepage = "https://github.com/babarot/r2-image-hosting";
      mcpServers.gazo = {
        type = "http";
        url = "https://mcp.gazo.dev/mcp";
      };
    }
  );
  plugin = pkgs.runCommand "gazo-claude-plugin" { } ''
    mkdir -p $out/.claude-plugin
    cp ${manifest} $out/.claude-plugin/plugin.json
  '';
in
{
  # A plugin directory under ~/.claude/skills loads in place as
  # gazo@skills-dir, so it needs no `claude mcp add`.
  home.file.".claude/skills/gazo".source = plugin;
}
