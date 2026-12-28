<h1>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="./docs/_site/src/assets/logo-dark.svg">
    <img height="64" alt="dotfiles" src="./docs/_site/src/assets/logo-light.svg">
  </picture>
</h1>

<img width="500" alt="" src="https://gazo.dev/assets/fbd1d096-9c65-4a2c-9ce6-b3b30e458deb.png">

<!-- Previous screenshot (Herdr): <img width="500" alt="" src="https://gazo.dev/assets/a46d01d1-8e23-4f5a-ab7e-02927df743fb.png"> -->
<!-- Previous screenshot: <img width="500" alt="" src="https://gazo.dev/assets/f0356fed-e559-47c4-8581-a1022a3adc8a.png"> -->

My macOS environment, shared by two Macs through one Nix flake.

Docs: https://babarot.me/dotfiles/ (the same pages are in [docs/](./docs/README.md))

## What I use

- Packages and settings: [Nix](https://nixos.org/), with [nix-darwin](https://github.com/nix-darwin/nix-darwin) and [home-manager](https://github.com/nix-community/home-manager)
- Terminal: [Rex](https://www.superlogical.com/rex/docs), with a session per repository and a tab per git worktree ([how I work in it](./docs/concepts/workflow.md))
- Shell: zsh
- Editor: [Neovim](https://github.com/neovim/neovim)
- AI agents: [Claude Code](https://code.claude.com/docs) and [Codex](https://github.com/openai/codex), with [skills of my own](./home/skills)

## Principles

What deleting a tool's file does can be told from that file alone. A tool's package, aliases, variables and plugins sit in one file ([an example](./nix/hosts/PC-M-2025-026/kubernetes.set.nix)), and three properties make it safe to delete:

- Cohesion: everything that was for the tool goes with it.
- Loose coupling: nothing else breaks.
- Reproducibility: a new Mac gets the same thing, since everything is declared here.

[How Nix makes them hold](./docs/concepts/dependencies.md)

The shell is plain by default. AI agents run more commands in it than I do, so aliases, prompts and plugins load only for a human. [How it tells them apart](./docs/concepts/shell.md#what-tells-a-human-from-an-agent)
