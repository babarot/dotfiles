# claude-markdown-preview: a Claude Code mod that renders a Markdown file in
# a pane beside the chat and redraws it as the file changes. The repository
# is the plugin itself (TypeScript hooks module, no build step).
{ inputs, ... }:
{
  # A plugin directory under ~/.claude/skills loads in place as
  # markdown-preview@skills-dir, like claude-image-view's, so flake.lock pins
  # it and no marketplace or enabledPlugins entry in settings.json is needed.
  home.file.".claude/skills/markdown-preview".source = inputs.claude-markdown-preview;
}
