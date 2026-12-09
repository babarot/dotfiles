---
name: review-draft
description: The confirm step before creating an issue or a PR. Previews the title and body in the browser and fixes them until they are approved; changes can be given in words, as inline comments in crit, or by rewriting the body in the user's own editor. Loaded from the confirm step of create-pr and create-issue (both the personal and the work ones). Not used on its own.
allowed-tools: Read, Edit, Write, AskUserQuestion, Bash(gh md:*), Bash(crit:*), Bash(herdr:*), Bash(rex:*), Bash(diff:*), Bash(cp:*), Bash(kill:*)
---

# review-draft

Show the content before an issue or a PR is created, and get it approved. This skill decides only how to show it and how to fix it. What to create, what goes in the table and the options for creating are up to the calling skill.

A body pasted in the chat can be pushed off the screen by the AskUserQuestion dialog that follows, and the output of a command (`cat` and the like) is not shown to the user. So the body is previewed in the browser, and the chat gets only the gist.

Write what you show the user (the gist, questions, reports) in the language of the conversation.

## When running in Rex

When `REX_BLOCK` is set, Claude Code runs in a Rex pane. That pane may be on another machine over Tailscale, with the user watching from the Rex app on the Mac or iPhone at hand. A browser opened there with `open`, or a `localhost` URL, never reaches the user. So in Rex, do the following. There is no need to check whether the machine is another one: the same steps work on the same machine.

- Do not let `gh md` or crit open the browser. Open the URL with `rex open -v "$url"`. `rex open` opens it in the Rex app showing the pane, and forwards a `localhost` URL first. Append each URL opened to `$dir/run/rex-urls`, so the forwards can be closed when cleaning up: they stay after the server stops
- `-v` prints which app opened it (`using <label> (...)`). Other apps may be connected to the session as well; list them with `rex client ls -s "$REX_BLOCK" --json | jq -r '.clients[] | select(.info.kind == "app") | .info.label'`. Rex does not tell which device the user is looking at, so do not ask before opening. Instead, when there are other apps, say in the question of step 2 where it opened and which other apps it can open on (for example: "Opened on PC-M-2025-026. To see it on iPhone or pro23, type so")
- When the user asks for another device ("iPhone で", "pro23 で見せて"), open the same URL there with `rex -C <label> open "$url"` and ask again. The URL is already in `rex-urls`; cleaning up closes the forwards of every app by port
- Open the editor in a new tab of the same session with `rex window new`
- When `rex open` fails (Remote Control is off in the Rex app at hand, and the like), tell the user the gist of its output and the URL in the chat

## What the caller does first

- Make a temporary directory `dir=$(mktemp -d)`, write the body to `body.md` (`body-1.md` and so on when there are several), and the whole thing to confirm to `preview.md`. The content of `preview.md` is up to the caller
- When the body is in English and `preview.md` has a Japanese translation, the translation is only in `preview.md`, never in `body.md`
- Decide the options for creating (one or two, such as "Create as draft") and the gist to write in the chat

## Step 1: Start the preview

Start the preview with `gh md` in the background and open it in the browser. `gh md` is a gh alias for [yusukebe/gh-markdown-preview](https://github.com/yusukebe/gh-markdown-preview) (the extension is named `gh markdown-preview`), and it is always installed here. Even when `gh extension list` shows no extension named `md`, do not conclude it is missing. Do not check for it; always start the preview with the commands below.

`gh md` keeps running in the foreground, so detach it with `nohup ... &`. `gh` runs an extension as a child process, and the server survives when the parent PID is stopped, so start it in a process group of its own with perl's `setpgrp`, and stop the whole group. So that it does not outlive a session that ends halfway, a watcher in the same group stops the group after 30 minutes. No port is given (when 3333 is taken, `gh md` picks a free one), so read the actual URL from the log. Remember `$dir`: stopping needs it. Changes to the files show up by themselves.

```bash
mkdir "$dir/run"                       # server.log and pgid go here: gh md watches the directory of preview.md, so a log written there would reload it endlessly
open_flag=; [ -n "$REX_BLOCK" ] && open_flag=--disable-auto-open   # in Rex, it opens through rex open below instead
(cd "$dir" || exit; nohup perl -e 'setpgrp(0,0); if (fork) { sleep 1800; kill "TERM", -getpgrp(); exit } exec @ARGV' \
  gh md $open_flag preview.md >run/server.log 2>&1 & echo $! >run/pgid)
for _ in 1 2 3 4 5 6 7 8 9 10; do
  url=$(grep -o 'http://localhost:[0-9]*/' "$dir/run/server.log" 2>/dev/null | tail -1)
  [ -n "$url" ] && break
  sleep 0.5
done
echo "$url"
[ -n "$REX_BLOCK" ] && [ -n "$url" ] && rex open -v "$url" && echo "$url" >>"$dir/run/rex-urls"
```

Do not skip the preview and write the table and the body in the chat instead. When no URL comes out, read `run/server.log`, fix the cause and start it again. Only when it still does not start, tell the user the gist of `run/server.log`, write the content of `preview.md` in the chat message, then ask.

## Step 2: Ask

In the chat, write only the gist the caller decided and "the body is shown in the browser (<url>)" (in Rex, also where it opened and the other apps, as above). Then ask with AskUserQuestion, with the options in this order:

1. The caller's options for creating (one or two; add (Recommended) to the recommended one)
2. "Comment in crit": select lines in the browser and comment on them
3. "Edit in the editor": rewrite the body in the user's own editor
4. "Cancel"

AskUserQuestion takes at most four options. When the caller has two options for creating and they do not fit, drop "Cancel" and write in the question: to cancel, type "やめる" (or its equivalent in the conversation's language).

Go on by the answer. Do not create anything until it is approved.

- An option for creating: clean up in step 4, then go back to the caller's steps for creating
- "Comment in crit": go to crit in step 3
- "Edit in the editor": go to the editor in step 3
- A request for another device (in Rex): open it there as described in "When running in Rex", and ask again from step 2
- Free text (Type something) pointing out something to fix: fix `body.md` and `preview.md` (and the translation too, when there is one), and ask again from step 2. For a point about the wording, write the before and after in the reply as the writing skill says; when asked to record it, call the capture of writing:feedback
- "Cancel": clean up in step 4 and stop

The preview follows every fix. If it has stopped after 30 minutes, start it again with the steps of step 1.

## Step 3: Fix

### Comment in crit

Open `preview.md` in crit. `crit` does not end until the user presses Finish Review, so run it with `run_in_background: true` of the Bash tool and wait for the notification that it ended. Do not read the comment files while waiting.

```bash
cd "$dir" && crit preview.md
```

In Rex, start crit without letting it open the browser, and open the URL with `rex open` as in the steps below.

```bash
cd "$dir" && crit --no-open preview.md
```

1. Tell the user the URL from the start-up output: "Opened crit at <url>. Select lines, comment, and press Finish Review". In Rex, once the URL is read from the output, open it with `rex open -v "<url>" && echo "<url>" >>"$dir/run/rex-urls"` before telling
2. When it ends, read the comments as its stdout says (`crit comments --json` if that is not enough). When a comment has a `quote`, fix around that string. Line numbers are those of `preview.md`, so apply a comment on a row of the table to the title or the labels, and a comment on the body to `body.md`. For a comment on the translation, fix the original and update the translation to match. After fixing, bring the table, the body and the translation in `preview.md` in line. Otherwise the preview and the next round of crit show the old body, and the body shown differs from the body created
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

2. Open the editor. Inside Herdr (`HERDR_ENV=1`), open it in a new tab, and close the tab when the editor exits. `herdr tab create` takes no command, so create the tab, then run the command in its pane with `herdr pane run`. Inside Claude Code `EDITOR=true`, so wrap `$EDITOR` in single quotes and let the tab's shell expand it. When there are several bodies, pass them all.

```bash
r=$(herdr tab create --focus --label "draft" --cwd "$dir")
pane=$(echo "$r" | grep -o '"pane_id":"[^"]*"' | cut -d'"' -f4)
tab=$(echo "$r" | grep -o '"tab_id":"[^"]*"' | head -1 | cut -d'"' -f4)
herdr pane run "$pane" '$EDITOR body*.md; herdr tab close '"$tab"
```

Outside Herdr but in Rex (`REX_BLOCK` is set), open it in a new tab of the same session. Without `--keep-open`, the tab closes when the editor exits. As with Herdr, wrap `$EDITOR` in single quotes so the tab's shell expands it.

```bash
rex window new draft -c "$dir" -- sh -c '$EDITOR body*.md'
```

In neither Herdr nor Rex, do not open it; tell the user the command: "Rewrite it with `$EDITOR <full path of the body file>`".

3. Right away, ask with AskUserQuestion: "Done editing", "Stop editing". Add that the `gh md` preview follows every save
4. For "Stop editing", restore the body with `cp "$dir"/orig/body*.md "$dir/"` and go back to step 2
5. For "Done editing", read the diff

```bash
for f in "$dir"/orig/body*.md; do diff -u "$f" "$dir/${f##*/}"; done
```

- With no diff, say so and go back to step 2
- With a diff, write briefly in the reply what was changed where, and the intent it suggests. Rewrite the body in `preview.md` to match `body.md`, and redo the translation when there is one. Treat the changes as points about the wording; when asked to record them, pass the diff to the capture of writing:feedback. Then go back to step 2

## Step 4: Clean up

Once the answer is to create or to cancel, stop the preview and crit before creating. Stop them on a failure halfway too. When crit was not used, ignore a failure of `crit stop`.

```bash
kill -- -"$(cat "$dir/run/pgid")" 2>/dev/null
(cd "$dir" && crit stop preview.md) 2>/dev/null
```

When `rex open` was used in Rex, close the forwards it made too.

```bash
sort -u "$dir/run/rex-urls" 2>/dev/null | while read -r url; do
  port=${url#http://localhost:}; port=${port%%/*}
  rex forward ls --json | jq -r --arg c "localhost:$port" '.forwards[] | select(.connect == $c) | .block_id' |
    while read -r id; do rex forward close "$id"; done
done
```

The body to create from is `body.md` after the fixes (`body-1.md` and so on when there are several).
