---
name: review-draft
description: The confirm step before creating an issue or a PR. Shows the title and body beside the chat (leaf in a floating Rex block, else the browser) and fixes them until they are approved; changes can be given in words, as inline comments in crit, or by rewriting the body in the user's own editor. Loaded from the confirm step of create-pr and create-issue (both the personal and the work ones). Not used on its own.
allowed-tools: Read, Edit, Write, AskUserQuestion, mcp__markdown-preview__show, mcp__markdown-preview__close, Bash(echo:*), Bash(crit:*), Bash(herdr:*), Bash(rex:*), Bash(open:*), Bash(diff:*), Bash(cp:*), Bash(kill:*)
---

# review-draft

Show the content before an issue or a PR is created, and get it approved. This skill decides only how to show it and how to fix it. What to create, what goes in the table and the options for creating are up to the calling skill.

A body pasted in the chat can be pushed off the screen by the AskUserQuestion dialog that follows, and the output of a command (`cat` and the like) is not shown to the user. So the body is shown beside the chat with Show a Markdown file, and the chat gets only the gist. In Rex it opens in a floating block that does not take the focus and can be scrolled while the dialog is up; elsewhere it opens in the browser, as before.

Write what you show the user (the gist, questions, reports) in the language of the conversation.

## Terminal operations

This skill names terminal operations (show a Markdown file, show a Markdown file in the browser, show it again, close the Markdown views, show the user, clean up after showing, open in a new tab) as `~/.claude/rules/terminal.md` defines them. How each is done depends on the terminal Claude Code runs in (Rex, Herdr or neither), and the rules for those say how; this skill does not branch on the terminal itself. The user may be watching from another machine, so never let crit open a browser by itself: its URL goes through show the user. Append each URL shown to `$dir/run/shown`, for the cleanup in step 4.

## What the caller does first

- Make a temporary directory `dir=$(mktemp -d)`, write the body to `body.md` (`body-1.md` and so on when there are several), and the whole thing to confirm to `preview.md`. The content of `preview.md` is up to the caller
- When the body (or the title) is in English and the conversation is in Japanese, `preview.md` has a Japanese translation after the original, so the user can review the meaning as they read. The translation is only in `preview.md`, never in `body.md`
  - Right under the translation's heading, put this line, so it is clear that the translation is not posted: `> 確認用の訳です。投稿されません。`
  - When the caller's layout for `preview.md` has no translation, add one at the end under `# 日本語訳` (after a `# 原文` heading before the body, as the separator), with that line. Translate close to the original
  - The translation is the whole body, so it can be read without going back to the original. Tables, diagrams (Mermaid and the like), code blocks, commands, templates, links and images go in it too, in full and in the same place as in the original; never "same as the original", "omitted" or a pointer back. Translate the prose inside tables and diagrams; keep code, commands and identifiers as they are
- When there are several bodies, lay out `preview.md` so that where one body ends and the next begins can be seen at a glance, whatever the caller's layout says. Pasted one after another, the bodies' titles and their own headings look alike, and the boundaries are lost
  - After the caller's table, a list of the bodies: number, title, and what each is for (the repositories it goes to, and the like)
  - Each body under a heading of its own, `# 1. <title>`, `# 2. <title>` and so on, with what it is for in a line under the heading, and `---` between bodies. leaf's outline (`t`) then lists the bodies, and the user can jump between them
  - The body's own headings are moved down so that the highest is `###`. Only in `preview.md`; `body-N.md` keeps them as they are
  - A translation goes inside each body's section, under `## 原文` and `## 日本語訳`, never one translation of all the bodies at the end
- Decide the options for creating (one or two, such as "Create as draft") and the gist to write in the chat

## Step 1: Show the preview

Make `$dir/run` (`mkdir "$dir/run"`), then show `$dir/preview.md` with Show a Markdown file, its views file `$dir/run/views`. Which way it is shown (leaf in a floating Rex block, the browser) is up to the rules; this skill does not pick one.

## Step 2: Ask

In the chat, write only the gist the caller decided and where the body is shown (as the way of showing reported it). Then ask with AskUserQuestion, with the options in this order:

1. The caller's options for creating (one or two; add (Recommended) to the recommended one)
2. "Open in the browser": only when Show a Markdown file in the browser is available and `$dir/run/views` has no `browser` line yet
3. "Fix": fix it in crit or in the user's own editor
4. "Cancel"

AskUserQuestion takes at most four options. When they do not fit, drop "Cancel" and write in the question: to cancel, type "やめる" (or its equivalent in the conversation's language). Say in the question that a fix can also be typed in words.

Go on by the answer. Do not create anything until it is approved.

- An option for creating: clean up in step 4, then go back to the caller's steps for creating
- "Open in the browser": show `$dir/preview.md` with Show a Markdown file in the browser, views file `$dir/run/views`, and ask again from step 2 (the option is gone now)
- "Fix": ask with AskUserQuestion how, with "Comment in crit" (select lines in the browser and comment on them) and "Edit in the editor" (rewrite the body in the user's own editor), then go to crit or to the editor in step 3. Free text there is a fix in words, as below
- A request to see it another way (the browser, the pane): show it that way too, as Show a Markdown file says, and ask again from step 2
- Free text (Type something) pointing out something to fix: fix `body.md` and `preview.md` (and the translation too, when there is one), show the Markdown file again, and ask again from step 2. For a point about the wording, write the before and after in the reply as the writing skill says; when asked to record it, call the capture of writing:feedback
- "Cancel": clean up in step 4 and stop

After every fix, show the Markdown file again: a way that follows edits needs nothing, others are opened again.

## Step 3: Fix

### Comment in crit

Open `preview.md` in crit. `crit` does not end until the user presses Finish Review, so run it with `run_in_background: true` of the Bash tool and wait for the notification that it ended. Do not read the comment files while waiting.

```bash
cd "$dir" && crit --no-open preview.md
```

1. Read the URL from the start-up output, append it to `$dir/run/shown` and show the user it. Then tell them: "Opened crit at <url>. Select lines, comment, and press Finish Review"
2. When it ends, read the comments as its stdout says (`crit comments --json` if that is not enough). When a comment has a `quote`, fix around that string. Line numbers are those of `preview.md`, so apply a comment on a row of the table to the title or the labels, and a comment on the body to `body.md`. For a comment on the translation, fix the original and update the translation to match. After fixing, bring the table, the body and the translation in `preview.md` in line, and show the Markdown file again. Otherwise the preview and the next round of crit show the old body, and the body shown differs from the body created
3. After fixing, reply to each comment with what was done. Do not add `--resolve`: resolving is the user's call

```bash
echo '[{"reply_to": "<id>", "body": "<what was done>"}]' | crit comment --json --author 'Claude Code'
```

4. Go back to step 2 and ask. When "Comment in crit" is chosen again, the same command in `$dir` opens as a continuation of the previous round and shows the fixes as a diff. When Finish Review is pressed with no comments, take it as nothing to fix and go back to step 2 (an approval in crit is not an approval to create)

### Edit in the editor

1. Keep the body as it is before editing

```bash
mkdir -p "$dir/orig" && cp "$dir"/body*.md "$dir/orig/"
```

2. Open the editor: open in a new tab, in `$dir`, labeled `draft`, the command `$EDITOR body*.md` (all the bodies when there are several). Inside Claude Code `EDITOR=true`, so keep `$EDITOR` for the tab's shell to expand, as the terminal's rule says. When no tab can be opened, the user is told the command with the full paths of the body files.

3. Right away, ask with AskUserQuestion: "Done editing", "Stop editing". When the way of showing follows edits, add that it follows every save
4. For "Stop editing", restore the body with `cp "$dir"/orig/body*.md "$dir/"` and go back to step 2
5. For "Done editing", read the diff

```bash
for f in "$dir"/orig/body*.md; do diff -u "$f" "$dir/${f##*/}"; done
```

- With no diff, say so and go back to step 2
- With a diff, write briefly in the reply what was changed where, and the intent it suggests. Rewrite the body in `preview.md` to match `body.md`, redo the translation when there is one, and show the Markdown file again. Treat the changes as points about the wording; when asked to record them, pass the diff to the capture of writing:feedback. Then go back to step 2

## Step 4: Clean up

Once the answer is to create or to cancel, close the preview and stop crit before creating, right after the answer to the question. Do it on a failure halfway too. When crit was not used, ignore a failure of `crit stop`.

1. Close the Markdown views of `$dir/run/views`: the leaf block, the browser preview and the pane, whatever was opened.
2. Stop crit:

```bash
(cd "$dir" && crit stop preview.md) 2>/dev/null
```

3. Clean up after showing, for each URL in `$dir/run/shown` (`sort -u`; ignore it when the file is missing).

The body to create from is `body.md` after the fixes (`body-1.md` and so on when there are several).
