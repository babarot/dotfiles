# Terminal operations

Skills name the operations below instead of terminal commands, so that one skill works in Rex, in Herdr and in a plain terminal. How each is done depends on the terminal Claude Code runs in. When a rule for that terminal is loaded and its condition holds (`terminal-rex.md` when `REX_BLOCK` is set, `terminal-herdr.md` when `HERDR_ENV=1`), it says how and wins over this file for the operations it covers. Otherwise, do as below.

- Open in a new tab (run a command where the user can use it, closing when it ends): do not open anything; tell the user the command, with full paths.
- Show the user (a URL or a local file, opened on the screen the user is looking at): run `open <url-or-path>` and also give the URL or the full path in the chat. When `SSH_CONNECTION` is set, the user is on another machine: do not run `open`; give the URL or the path only.
- Clean up after showing: nothing to do.
- Copy for the user (onto the clipboard of the machine the user is at): `pbcopy` through a quoted heredoc, so nothing is expanded. Skip it when `SSH_CONNECTION` is set. The text is in the chat as well either way, and say whether it is on the clipboard.
- Find a session by ID (the working directory of another agent's session, from its session ID): not available.

When the user is looking at the terminal from another machine (Rex over Tailscale), a command that opens something on this machine (`open`, a tool's own browser launch) shows it to nobody. So a tool that would open a browser by itself is started with that turned off (`gh md --disable-auto-open`, `crit --no-open`), and the URL it prints goes through Show the user.
