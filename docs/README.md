# Docs

The docs are split by what the reader wants, following [Diátaxis](https://diataxis.fr/) cut down to three kinds:

| Folder | The reader wants to | Test |
|---|---|---|
| [guides/](./guides) | get something done, step by step | the title reads "How to ..." |
| [concepts/](./concepts) | understand how a part works and why | it explains, and has no steps to follow |
| [reference/](./reference) | look something up | it is consulted, not read through |

Rules for adding a page:

- Pick the folder with the test above. A page that needs two folders is two pages.
- One task per guide, so the file names read as a table of contents.
- Do not repeat what the code or its comments already say; link to the file instead. A copy has to be kept in sync and turns into a lie when it is not.
- Keep it one level deep. [AGENTS.md](../AGENTS.md) holds the rules every task needs; a table or procedure only one kind of task needs lives here, linked from AGENTS.md where that task starts.
- Add the page to the site's sidebar, which is split by subject ([_site/README.md](./_site/README.md#sidebar)). The build fails until it is there.
- A page has a Japanese translation beside it, `x.ja.md` for `x.md`. When you change the English, change the translation and its `source_sha256` in the same commit ([_site/README.md](./_site/README.md#translations)).

## Guides

- [setup-mac.md](./guides/setup-mac.md): set up a new Mac
- [migrate-mac.md](./guides/migrate-mac.md): move a Mac set up by hand to this flake
- [install-from-git.md](./guides/install-from-git.md): install a zsh plugin or a script from a git repository or gist
- [gist-cli.md](./guides/gist-cli.md): decide whether a command of your own may live in a gist, and write, test and change one
- [rex-plugin.md](./guides/rex-plugin.md): decide whether something for Rex should be a plugin, split it between Lua and a CLI, and install it here
- [maintenance.md](./guides/maintenance.md): update inputs, deal with a failed switch or a hidden command, move a skill between repos
- [patch-package.md](./guides/patch-package.md): decide whether a package needs a patch, make it in a fork, follow new releases

## Concepts

- [dependencies.md](./concepts/dependencies.md): why deleting a tool's file removes all of it and breaks nothing else (cohesion, loose coupling, reproducibility)
- [workflow.md](./concepts/workflow.md): a Rex session per repository, a tab per worktree, handing work to another repository, review and landing
- [herdr-and-rex.md](./concepts/herdr-and-rex.md): what Herdr is still kept for now that the work is in Rex, and what corresponds to what between them
- [modules.md](./concepts/modules.md): the `my.*` options and how they reach the Mac
- [shell.md](./concepts/shell.md): the files a zsh reads, in what order, and where a human and an AI agent part
- [ai-agents.md](./concepts/ai-agents.md): how Claude Code, Codex and their skills are wired in
- [github-keys.md](./concepts/github-keys.md): the key each Mac authenticates to GitHub and signs commits with, where it lives and why nothing prompts for it

## Reference

- [where-things-go.md](./reference/where-things-go.md): where each kind of thing is declared (tools, sets, apps, settings, skills, patches)
- [dropped.md](./reference/dropped.md): what was tried or used and dropped, and why, so it is not brought back
- [herdr.md](./reference/herdr.md): what is set up for Herdr, kept beside Rex: its keys for panes, tabs, spaces and copy mode, the commands that switch spaces, the patches on it and its companions
- [rex.md](./reference/rex.md): what is set up for Rex: its keys, rex-workspaces, rexiew and the skills built on them
