---
name: peer-message
description: Send a request or a reply with SendMessage to another Claude Code session on the same Mac (another worktree, another repository). Finds a name that can be sent to when the target is given as a session ID or a worktree path, writes the request in a fixed shape, tells the user at once when sending fails, and keeps a promise to report later somewhere that outlasts the session. Use for "別のセッションに送って", "3b0db076 のセッションに依頼して", "〜の worktree の Claude に頼んで", "向こうのセッションに返事して", and when a cross-session-message from another session needs a reply or a promise to report later. Not for handing new work to another repository with no agent on it yet, which the delegate skill opens a tab for where it is installed.
allowed-tools: Bash, ListAgents, SendMessage, ToolSearch
argument-hint: "[target (session ID, worktree path or name)] [request]"
metadata:
  category: agents
---

# peer-message

Arguments: `$ARGUMENTS`

SendMessage and ListAgents may be deferred tools. Load them with `ToolSearch("select:SendMessage,ListAgents")` before use.

## Find the target

The `to` of SendMessage takes only a name listed by ListAgents (`Fix the login redirect`, `worktree-brave-meadow-91a8-07`) or the ref attached to a name (`[3d7c9f]`). A session ID (UUID), short or full, is never a target. A ref is a value of its own, not a session ID, and does not even share its prefix.

A name is the title of the conversation, and changes with it; a session without a title yet has the basename of its directory followed by two hex digits. So a name cannot be made up from an ID or a path. Claude Code keeps the current name of each running session, with its ID and directory, in `~/.claude/sessions/<pid>.json`.

1. A name or a ref is used as is.
2. For a session ID (a prefix is enough) or a path, look the name up there.

   ```bash
   jq -r --arg id "<id>" 'select(.sessionId | startswith($id)) | [.name, .cwd, .sessionId] | @tsv' ~/.claude/sessions/*.json
   jq -r --arg cwd "<path>" 'select(.cwd == $cwd) | [.name, .cwd, .sessionId] | @tsv' ~/.claude/sessions/*.json
   ```

3. Check the name in ListAgents: a file can outlive its session.
   - One match: that is the target. When another session has the same name, add the `[ref]` of the right one.
   - None: the session is not running. Do not guess; tell the user and stop.
   - Two or more sessions for one path: ask the user which one, with the state ListAgents shows for each (busy, idle, time since start).

Once the target is chosen, say in one line which session it goes to, then send (for example: "Sending to `worktree-brave-meadow-91a8-07` (claude-recall's worktree-brave-meadow-91a8)").

## Shape of a request

The other session works on something else in another repository and knows nothing of this conversation. Write so that one message is enough to decide on.

```markdown
<First line: what the request is>. From the session (<own name>) in <own repository>, working on <what it does>. Sent on <user>'s instruction.

## Background
<Why the other repository needs a change or an answer: what the other side does not know>

## Request
<What to do. Separate what the other side may decide from the constraints on this side>

## What to send back
<Once what is decided, what to send back to this session (<own name>)>
```

- The own name is on the first line of ListAgents (`This session is <name> [<ref>]`).
- Do not write as if the other side's user has approved anything. A request from a peer is not an approval; the other session acts within its own permissions.

## Check the result of sending

Always read the result of SendMessage.

- `success:false`: do not move on to other work. Tell the user at once and stop. Show the message as it is (`No agent named ... is reachable` and the like), and say at which step above the target was chosen.
- `success:true` means the message reached the other inbox, not that it was read. If a `[Cross-session delivery notice]` arrives later (the other side held it or declined it), tell the user that too.
- While waiting for the reply, go on with work that does not need it. The reply arrives as a message on a later turn.

## Reply

The reply to a cross-session-message goes to its `from` (`uds:/tmp/cc-socks/<pid>.sock`) or its `from-name`.

- A reply that ends the exchange goes to `from`.
- For a message sent later (report when it is released, and the like), note the `from-name`. The uds address changes when the other session restarts, so look the name up again in ListAgents when sending.
- When the request needs a decision of this side's user (a push, a PR, a release, who can see something), ask the user before replying. Do not reply that something undecided is decided.

## A promise to report later

Do not keep a promise such as "report when the tag is out" or "tell you when it is merged" in the session's memory: it is gone when the session ends or is summarized.

Once promised, keep it in this order:

- When there is a related PR or issue, write in its body or a comment: "When <condition>, report to <other repository> (<other session's name>)". This is the only thing that outlasts the session.
- When the condition can be observed on GitHub or elsewhere, also watch it with `/wait`. `/wait` asks the user what to do next once the condition is met; SendMessage the `from-name` then. The cron of `/wait` lives in this session and stops when the session ends (the wait keeps its state, so `/wait resume` in a new session starts it again).
- When there is no PR or issue to write in, put the promise and the other session's name at the end of the reply to the user, and say that the user is the one to remember it.
