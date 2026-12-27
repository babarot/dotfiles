# AI agents

How Claude Code, Codex and other coding agents are wired into this machine: where they come from, where they read settings and skills, and what a switch writes for them. The daily loop of Rex sessions, worktree tabs, review and landing is in [workflow.md](./workflow.md); the `my.*` options used below are described in [modules.md](./modules.md).

## At a glance

| Agent | Installed by | Settings | Skills |
|---|---|---|---|
| Claude Code | official installer, `~/.local/bin/claude` | `~/.claude/` (files linked from `home/.claude/`) | `~/.claude/skills`, plugin marketplace |
| Codex | official installer, `~/.local/bin/codex` | `~/.codex/`; only `AGENTS.md` is linked from `home/.codex/` | `~/.agents/skills` |
| Others reading `~/.agents/skills` | per tool | not managed here | `~/.agents/skills` |

## Claude Code

Claude Code updates itself, so it does not come from nixpkgs. [claude-code.nix](../../nix/home-manager/tools/claude-code.nix) runs the official installer during activation only when `~/.local/bin/claude` is missing, e.g. on a new Mac.

User settings live in [home/.claude/](../../home/.claude), linked into `~/.claude` one file at a time ([claude-code.nix](../../nix/home-manager/tools/claude-code.nix) has the list). The links point at this repo, not the Nix store, because Claude Code writes to `settings.json` itself (`/config`, plugins, permissions); those edits show up as git diffs and are expected.

Claude Code gets my private skills through babarot/agent-skills added as a plugin marketplace in `settings.json`, and my public ones from `home/skills/` linked into `~/.claude/skills`. It also connects to Neovim on start (claudecode.nvim), since it runs in a Herdr pane and would not find an IDE by itself.

### claude-recall

[claude-recall.nix](../../nix/home-manager/tools/claude-recall.nix) installs claude-recall (`recall`), which archives past agent sessions and finds them again from a TUI, the CLI or MCP. Its package ships a Claude Code plugin, linked into `~/.claude/skills` where it loads in place, so the plugin always matches the binary and needs no marketplace or hook in `settings.json`. Codex gets only the `recall` skill, in `~/.agents/skills`.

## Codex

[codex.nix](../../nix/home-manager/tools/codex.nix) installs Codex with the official installer, like Claude Code, so it follows the latest release instead of the pinned nixpkgs; activation runs it only when `~/.local/bin/codex` is missing. Codex does not update itself, so a launchd agent runs `codex update` at login and daily, logging to `~/.local/state/codex-update.log`.

The same file wraps Codex in a shell function. Codex runs commands inside the Seatbelt sandbox, which cannot read the Keychain, so `gh` fails to get its token there. The wrapper passes `GH_TOKEN` from `gh auth token` when Codex is launched. It is set in `my.human`, so it exists only in a human's shell.

Its global instructions, `~/.codex/AGENTS.md`, link to [home/.codex/AGENTS.md](../../home/.codex/AGENTS.md). `~/.codex/config.toml` is not managed by this repo, apart from what the Herdr integration adds: Codex rewrites it, and its list of trusted projects names work repositories.

Codex adds a `Co-authored-by: Codex` trailer to commits when the ChatGPT account's Codex settings say so. That setting is on the account, not in a local file, and the instruction Codex receives tells it to ignore other instructions that turn attribution off, so `AGENTS.md` cannot disable it.

## GitHub Copilot CLI

Both Macs have it. [copilot.nix](../../nix/home-manager/tools/copilot.nix) installs it with the official installer and links `~/.copilot/copilot-instructions.md` and `~/.copilot/settings.json` to [home/.copilot/](../../home/.copilot). Copilot writes `settings.json` itself (`/config`, `/settings`), so those edits show up as git diffs, as with Claude Code; `includeCoAuthoredBy: false` there stops the `Co-authored-by` trailer. Login and trusted folders stay in `~/.copilot/config.json`, which is not managed.

## Skills

Skills reach the agents from four sources:

| Source | Declared in | Linked into |
|---|---|---|
| [babarot/agent-skills](https://github.com/babarot/agent-skills) (private, flake input over SSH) | [agent-skills.nix](../../nix/home-manager/tools/agent-skills.nix) | `~/.agents/skills`; Claude Code uses the marketplace instead |
| Skills that ship with a tool (crit, herdr, hunk, tuicr, ...) | `my.skills` in the tool's file | `~/.claude/skills` and `~/.agents/skills` |
| My own public-safe skills | [home/skills/](../../home/skills) | `~/.claude/skills` and `~/.agents/skills`, pointing at the repo |
| claude-recall's plugin | [claude-recall.nix](../../nix/home-manager/tools/claude-recall.nix) | `~/.claude/skills` (plugin), `~/.agents/skills` (skill only) |

My own skills are split by whether they can be public. `home/skills/` holds the ones that can, and that depend on neither work nor my private environment; babarot/agent-skills holds the rest (work, my writing voice, private infrastructure). Which repo a skill goes in is in [where-things-go.md](../reference/where-things-go.md), and moving one is in [maintenance.md](../guides/maintenance.md#move-a-skill-between-homeskills-and-agent-skills).

babarot/agent-skills is split into plugins, and each Mac picks which ones it links ([modules.md](./modules.md#myagentskillsscopes)). Updating it needs a build as yourself first; see [maintenance.md](../guides/maintenance.md#update-flake-inputs).

Tool skills are taken from the pinned package or source, so a skill always matches the binary it describes. A host can adjust one, as [pro23.nix](../../nix/hosts/pro23.nix) does for agent-browser so it does not take over from the Chrome extension.

A skill meant to run only on request says so twice: `disable-model-invocation` in `SKILL.md` for Claude Code and `allow_implicit_invocation` in `agents/openai.yaml` for Codex.

Repo-only skills, such as `nvim-plugin-audit`, live in [.claude/skills/](../../.claude/skills) and are not linked into `~`.

## Rex and Herdr

Rex is where the agents run. Every Claude Code session gets the same picture of it, wherever it runs, from a rule loaded in every session: how the user works in Rex, from [rex-workspaces.nix](../../nix/home-manager/tools/rex-workspaces.nix). Rex's SessionStart hook in [settings.json](../../home/.claude/settings.json) tells an agent in a Rex pane where it is, and the rex skill from [rex.nix](../../nix/home-manager/tools/rex.nix) how to drive Rex; the hook keeps the agent from renaming its session ([workflow.md](./workflow.md#a-session-per-repository)). Skills reach the user's screen through the terminal operations of `~/.claude/rules/terminal.md`, done in Rex as `terminal-rex.md` says. [rex.md](../reference/rex.md#what-agents-are-told) lists all of it.

Herdr, still set up ([herdr-and-rex.md](./herdr-and-rex.md)), keeps its integration too: [herdr.nix](../../nix/home-manager/tools/herdr.nix) reinstalls Herdr's Claude Code and Codex integrations on every switch, so Herdr can resume their conversations after its server restarts. They add a hook to each agent's settings (including this repo's `home/.claude/settings.json`) that does nothing outside Herdr.

## Shell

Agents run commands in the same zsh as I do, so the shell is plain by default. `.zshenv` decides whether a human is at the shell, and `.zshrc` stops there for agents. Every PATH entry agents need is set in `.zshenv`, since Claude Code restores the PATH of the terminal it was started from; after a PATH change, restart it from a new tab. Login shells read only `.zshenv` and `.zshrc`; there is no `.zprofile` on purpose. One alias reaches agents on purpose: `rm` is gomi for them too, through `my.ai` ([modules.md](./modules.md#myai)), so a mistaken delete can be restored; an alias in `my.ai` has to behave like the command agents know for every flag they write. Agents also write bash, which zsh breaks without an error, so `.zshrc` turns on `sh_word_split` and `no_nomatch` for them before it stops: an unquoted `$var` splits into words and an unmatched glob such as `nixpkgs#foo` is passed as is. Claude Code carries these options into every command through its snapshot of `zsh -i`; zsh scripts do not read `.zshrc` and keep zsh's own rules. Agents write BSD syntax (`sed -i ''`, `stat -f`), so macOS's BSD userland stays on PATH and GNU tools are only under other names (`timeout`, `gsed`). Which files the shell reads, and in what order, is in [shell.md](./shell.md).

## AGENTS.md

[AGENTS.md](../../AGENTS.md) at the repo root is the entry point for any agent working on this repo: the principles, how to check and apply a change for both Macs, and which doc to read before each kind of task. Claude Code reads it because the repo has no `CLAUDE.md`. Personal instructions for every project are in `home/.claude/CLAUDE.md`, linked to `~/.claude/CLAUDE.md`. Instructions only one Mac needs are in `home/.claude/rules/<host>.md`, linked to `~/.claude/rules/` by that Mac's host file.
