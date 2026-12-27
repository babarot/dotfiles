# Shell startup

Which files a zsh reads here, in what order, and where it splits between a human and an AI agent. Read it before moving a setting between them, or when a variable or an alias is there in one shell and not in another. The options that fill the generated files (`my.env`, `my.ai`, `my.human`) are in [modules.md](./modules.md); why agents get a plain shell is in [ai-agents.md](./ai-agents.md#shell).

## The order

```mermaid
flowchart TD
  etc["/etc/zshenv<br>nix-darwin: environment, completions"] --> zshenv["~/.zshenv<br>is_human, PATH"]
  zshenv --> env["~/.config/zsh/env.zsh<br>my.env, my.path"]
  env --> who{"is_human?"}
  who -- yes --> hv["EDITOR=nvim, PAGER=less"]
  who -- no --> av["EDITOR=true, PAGER=cat"]
  av --> ai["~/.config/zsh/ai.zsh<br>my.ai"]
  hv --> int{"interactive?"}
  ai --> int
  int -- no --> run["runs the command"]
  int -- yes --> rc["~/.zshrc"]
  rc --> who2{"is_human?"}
  who2 -- no --> plain["sh_word_split, no_nomatch<br>and stop"]
  who2 -- yes --> human["~/.config/zsh/human.zsh<br>my.human, ~/.zsh"]
```

[.zshenv](../../home/.zshenv) and [.zshrc](../../home/.zshrc) are written by hand and linked from this repo. The three files in `~/.config/zsh` are generated from the tool files at each switch, so they are never edited. Before the first switch they do not exist, and `.zshenv` skips the two it reads.

## What tells a human from an agent

`is_human`, a function at the top of `.zshenv`, is true only when both hold:

- stdin and stdout are a terminal
- none of the variables agents set (`CLAUDECODE`, `CODEX_SANDBOX`, `GEMINI_CLI`, `CURSOR_AGENT`, `AI_AGENT`) has a value

Neither `$TERM` nor an interactive shell can tell: an agent inherits `$TERM` from the terminal it was started in, and Claude Code reads `.zshrc` through `zsh -i`. An agent not in the list is still caught when it runs commands without a terminal. `export AI_AGENT=1` makes any shell the agents' one, which is also how to see what they see.

A script run with `zsh script.zsh` from a terminal counts as human in `.zshenv`, but does not read `.zshrc`, so no alias or plugin reaches it.

## Why PATH is in .zshenv

A shell that runs one command (`zsh -c`) reads `.zshenv` and not `.zshrc`, so what is on PATH only from `.zshrc` is missing there. `.zshenv` also sets `no_global_rcs`, which skips every file in `/etc` after `/etc/zshenv`. The `/etc/zprofile` macOS ships runs `path_helper`, which puts the system directories back in front; nix-darwin replaces that file with one that does not, and the option keeps the order from depending on it.

The order in `.zshenv` decides which command wins when two directories have the same name:

1. mise's shims, so the version a project pins comes first
2. `~/bin` and `~/.local/bin`
3. the Nix profiles: the user's, the system's, the default one
4. Homebrew
5. what was on PATH already, macOS's own directories included
6. what tools add through `my.path`, at the end

## Seeing what a shell got

`whence -v` says what a name is, and `whence -a` lists everything of that name in the order it is looked up.

```bash
whence -v rm                         # alias, function, or the path of a command
whence -a awk                        # every awk, the one that runs first
AI_AGENT=1 zsh -ic 'whence -v rm'    # the same question in an agent's shell
```

After a change to PATH or a variable, open a new tab. A program that is already running, Claude Code included, keeps the environment it was started with.
