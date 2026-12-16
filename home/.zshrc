# .zshrc
#   zshenv -> zprofile -> zshrc (current)
#
# | zshenv   : always
# | zprofile : if login shell
# | zshrc    : if interactive shell
# | zlogin   : if login shell, after zshrc
# | zlogout  : if login shell, after logout
#
# https://zsh.sourceforge.io/Doc/Release/Files.html#Files
#

# Everything below is human UX: aliases, plugins, prompt, keybinds, setopts.
# AI agents get plain zsh; what they need (PATH, env) lives in .zshenv.
if ! is_human; then
    # Agents write bash, and zsh breaks it without an error: an unquoted
    # $var stays one word, and an unmatched glob (nixpkgs#foo) aborts the
    # command. Claude Code snapshots these options from `zsh -i` into every
    # command it runs; scripts do not read .zshrc, so zsh scripts keep zsh's
    # semantics. ksh_arrays is left out: it would break the zsh functions
    # the snapshot carries.
    setopt sh_word_split no_nomatch
    return 0
fi

autoload -Uz add-zsh-hook
autoload -Uz is-at-least
autoload -Uz compinit && compinit -u
autoload -Uz colors && colors

# word split: `-`, `_`, `.`, `=`
export WORDCHARS='*?[]~&;!#$%^(){}<>'

# Plugins, aliases and env from nix/home-manager/tools/*.nix (my.human), plus the
# hand-written ~/.zsh/[0-9]*.zsh
source ~/.config/zsh/human.zsh
