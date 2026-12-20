# How the terminal operations that skills name (home/.claude/rules/terminal.md,
# from claude-code.nix) are done in herdr. A companion of herdr.nix, so that
# deleting herdr.nix takes it away too; it is loaded in every session, and
# applies only when HERDR_ENV=1, apart from the line saying where the
# work is done now.
{
  home.file.".claude/rules/terminal-herdr.md".text = ''
    # Terminal operations in Herdr

    Herdr is kept set up, but the user's work is done in Rex; Herdr's worktrees from before are under `~/.herdr/worktrees`.

    The rest applies when `HERDR_ENV=1`: Claude Code runs in a Herdr pane. Where this file and `terminal.md` differ, this file wins for the operations below. Show the user, clean up and copy for the user are not covered here: when `REX_BLOCK` is set as well (Herdr running in a Rex tab), Rex's rule takes them; otherwise `terminal.md` does.

    ## Open in a new tab

    Open it in a new Herdr tab and close the tab when the command ends. `herdr tab create` takes no command, so create the tab, then run the command in its pane:

    ```sh
    r=$(herdr tab create --focus --label "<label>" --cwd "<dir>")
    pane=$(echo "$r" | grep -o '"pane_id":"[^"]*"' | cut -d'"' -f4)
    tab=$(echo "$r" | grep -o '"tab_id":"[^"]*"' | head -1 | cut -d'"' -f4)
    herdr pane run "$pane" '<command>; herdr tab close '"$tab"
    ```

    Keep the command in single quotes so the new tab's shell expands variables from the user's environment: Claude Code's own shell differs (`EDITOR=true`, for one).

    ## Find a session by ID

    Herdr knows the working directory of the agents in its panes. Some agents do not report a session ID, so keep the `// ""`:

    ```sh
    herdr agent list | jq -r '.result.agents[] | select((.agent_session.value // "") | startswith("<id>")) | .cwd'
    ```
  '';
}
