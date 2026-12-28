---
name: show-markdown
description: Show a Markdown file, or something from the conversation (a translation, a draft, a table, a diagram), beside the chat for the user to read, keep it up to date while it is fixed, and close it when they are done. Where it opens is left to the terminal's rules (leaf in a floating Rex pane, else the content in the chat), unless the user names the browser. Use when the user asks to see something that way ("floating pane で見せて", "floating block で見せて", "leaf で見せて", "プレビューして", "横に出して", "ブラウザで見せて", "show it beside the chat"). Not for the confirm step before creating an issue or a PR, which is review-draft.
allowed-tools: Read, Write, Edit, Bash(mkdir:*), Bash(rex:*), Bash(kill:*), Bash(awk:*), Bash(grep:*), Bash(mv:*), Bash(rm:*)
metadata:
  category: explain
---

# show-markdown

Show what the user asked to see, beside the chat, as it is. This skill decides only what goes in the file and when it is shown, shown again and closed. How it is shown is up to the terminal operations.

Write what you tell the user in the language of the conversation.

## Terminal operations

This skill names terminal operations (show a Markdown file, show a Markdown file in the browser, show the Markdown file again, close the Markdown views) as `~/.claude/rules/terminal.md` defines them. How each is done depends on the terminal Claude Code runs in (Rex, Herdr or neither), and the rules for those say how; this skill does not branch on the terminal itself, and does not ask the user which way to use.

## Step 1: Write the file

Make a directory for this view: `dir=$(mktemp -d)`. Its views file is `$dir/views`.

- When what is to be shown is a Markdown file already, show that file; do not copy it.
- Otherwise write it to `$dir/preview.md`.

Write exactly what was asked for, and nothing else. A request to show something "the way review-draft does" or "in a floating pane" is about how it is shown, not about what is in it.

- Do not restructure it, and do not add what was not asked for (a table of what it is about, a diff, the original beside a translation).
- Do not shorten it. Code blocks, commands and templates go in whole, never as "same as the original" or "omitted".
- A heading and one line at the top saying what it is are enough. When it is a translation that is not going anywhere, say so in that line.

## Step 2: Show it

Pick the operation by how the user asked:

- They named the browser: Show a Markdown file in the browser, views file `$dir/views`. When it is not available, say so and use Show a Markdown file instead.
- Anything else (nothing named, "floating", "leaf", "beside the chat"): Show a Markdown file, views file `$dir/views`. Which way it opens is up to the rules.

In the chat, say where it opened, as the operation reported it, and the full path of the file. When it was not shown in the browser and Show a Markdown file in the browser is available, add one line saying it can be opened in the browser too. Do not ask with AskUserQuestion.

Do not paste the content into the chat as well, unless the operation failed and the rules say to.

## Step 3: Keep it up to date

- A fix to what is shown: fix the file, then Show the Markdown file again with `$dir/views`. In the chat, write what changed, not the whole content.
- "Show it in the browser too" (or another way the rules offer): show it that way as well, with the same views file.
- When the file changed in a way you did not make, the user edited it: keep their edit, and say so.

## Step 4: Close it

When the user says they have finished reading, or the work it was shown for is done (it was committed, posted, or dropped), Close the Markdown views of `$dir/views` (which also removes the views file). Leave the file itself where it is, and tell the user its path if they may want it again.

When a new thing is to be shown in its place, close the old view first, then start again from step 1.
