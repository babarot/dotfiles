# Terminal operations

Skills name the operations below instead of terminal commands, so that one skill works in Rex, in Herdr and in a plain terminal. How each is done depends on the terminal Claude Code runs in. When a rule for that terminal is loaded and its condition holds (`terminal-rex.md` when `REX_BLOCK` is set, `terminal-herdr.md` when `HERDR_ENV=1`), it says how and wins over this file for the operations it covers. A tool's rule may cover an operation too (`markdown-preview.md`, for the Markdown operations); a terminal's rule wins over it. Otherwise, do as below.

- Open in a new tab (run a command where the user can use it, closing when it ends): do not open anything; tell the user the command, with full paths.
- Show the user (a URL or a local file, opened on the screen the user is looking at): run `open <url-or-path>` and also give the URL or the full path in the chat. When `SSH_CONNECTION` is set, the user is on another machine: do not run `open`; give the URL or the path only.
- Clean up after showing: nothing to do.
- Copy for the user (onto the clipboard of the machine the user is at): `pbcopy` through a quoted heredoc, so nothing is expanded. Skip it when `SSH_CONNECTION` is set. The text is in the chat as well either way, and say whether it is on the clipboard.
- Find a session by ID (the working directory of another agent's session, from its session ID): not available.
- Show a Markdown file (a draft or a plan for the user to read while Claude waits on them, beside the chat; the caller names a views file, such as `$dir/run/views`): write the file's content in the chat message. Each way of showing it that a rule adds appends one line, `<way> <id>`, to the views file, and says whether it follows later edits to the file. When the user asks to see it another way as well (the pane, the browser), show it that way too, as the rule of that way says; its line is appended beside the first.
- Show a Markdown file in the browser (as well as the way it is already shown, when the user or a skill asks for it): not available. A skill offers it only when a rule makes it available.
- Show the Markdown file again (after an edit): for each line of the views file whose way does not follow edits, as its rule says; in the chat, write what changed.
- Close the Markdown views (once the user is done with it): close each line of the views file as the rule of its way says, then remove the file. A way with no rule loaded is skipped.

When the user is looking at the terminal from another machine (Rex over Tailscale), a command that opens something on this machine (`open`, a tool's own browser launch) shows it to nobody. So a tool that would open a browser by itself is started with that turned off (`gh md --disable-auto-open`, `crit --no-open`), and the URL it prints goes through Show the user.
