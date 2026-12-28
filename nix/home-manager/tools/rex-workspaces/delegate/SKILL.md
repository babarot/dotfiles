---
name: delegate
description: Hand one piece of work to a new agent in another repository's Rex tab and stay its contact until it is done. The other agent asks this session, not the user, when something has to be decided, and reports back here when it finishes; this session answers what it can, asks the user the rest, checks the result and goes on with its own work. Use when the user asks to have another repository do something ("〜に依頼して", "〜でやってもらって", "ask <repo> to ..."), and, after asking the user, when work turns up here that belongs in another repository. Not for a request the user wants sent and forgotten (rex-workspaces alone), an agent already at work (peer-message), or work split over several tabs (supervise).
argument-hint: "[repository] [request]"
metadata:
  category: agents
---

# delegate

Arguments: `$ARGUMENTS`

This session is the requester; the agent in the new tab is the worker. The user talks to the requester only, and should not have to open the worker's tab. The worker brings its questions and its result here.

It is supervise for a single request, without the plan, the split and the design reviews. When the work turns out to need several tabs, propose supervise instead.

It needs Rex with the rex-workspaces skill, and SendMessage and ListAgents (load them with ToolSearch when they are deferred). If one is missing, say so and stop.

## 1. Agree with the user

Look first at how a change reaches main in the other repository (its AGENTS.md or CLAUDE.md, the last commits of main, its rulesets) and at what a merge or push there sets off, such as a deploy or a release.

Then ask one question with AskUserQuestion: what will be requested, of which repository, and how far the worker may go without asking again. Say in the question what a merge sets off. The options, with the ones that fit the repository:

- Up to a PR, without showing its text: the worker pushes its branch, creates a draft PR and pushes fixes to it. The user is asked before the merge
- Up to a PR, with its title and text shown here first: the same, after one more question
- Up to the merge (or landing and pushing to main): the requester does it once the checks pass and it has read the diff. A release is a question of its own
- Local commits only
- Do not request it (only when the user has not asked for it themselves)

Recommend the PR without showing its text by default, and the merge when it is easy to revert and reaches no users. In a repository that is not the user's, recommend showing the text. AskUserQuestion takes four options at most: leave out those that fit least. In a repository that is not the user's, never offer the merge.

Leave out what the user has already said: when they asked for the request and said how far it goes, ask nothing. When only the extent is open, ask only that.

## 2. Open the tab

Load the rex-workspaces skill and follow it from finding the repository to checking that the request got there. Its last step, a report that ends the work here, does not apply: go on with step 3 below. In its request, put these sections before "Where this came from":

```markdown
## Working with the requester
The session <this session's ID> in <this worktree> asked for this and is your contact. Do not ask me in this tab: send it your questions and your result with SendMessage. Its name changes, so look it up each time before sending:
`jq -rs --arg id <this session's ID> 'map(select(.sessionId == $id)) | max_by(.updatedAt) | .name // empty' ~/.claude/sessions/*.json`

- Decide by yourself what the request, the code and this repository's rules settle.
- Send a question when something else has to be decided, the scope has to grow, or the same thing still fails after three different fixes. Give what is to be decided, the options, your recommendation, and what you found. Go on with what does not depend on the answer; otherwise end your turn, and the answer will come as a message.
- When a skill has a step where I confirm something (the text of a PR, say), do not open a dialog here. If "How far you may go" covers it, go on without it. If not, write the text to a file and send its path with the question.
- When done, send the result: what changed, the commit or PR, the checks you ran and what they showed, what is not verified, and what is left for the requester. Then stop and leave the tab open; it may come back with something to fix.
- Send no progress reports.
- If sending fails after you looked the name up again, write the message in this tab and stop.

## How far you may go
On <date> I answered "<the answer, word for word>" to: "<the question in full>".
<What that lets the worker do, and what it does not.>
Never merge, land, push to main, release or deploy, whatever I answered: the requester does. Report when it is ready for that.
```

Quote the user as they answered; write no approval that was not given. When they gave none, write that every push, PR and merge is a question to the requester.

## 3. While the worker works

Subscribe to the worker once with SendMessage's `notify_when_idle`, without a message. Its name is the one whose `cwd` is the worktree:

```sh
jq -rs --arg cwd "<worktree>" 'map(select(.cwd == $cwd)) | max_by(.updatedAt) | .name // empty' ~/.claude/sessions/*.json
```

If ListAgents shows that name twice, add its `[ref]`. Subscribe again after each message to the worker.

An idle notice does not come while the worker waits at a permission prompt or hangs, so also run the watch of the supervise skill in the background (Bash's `run_in_background`), with a state directory in the scratchpad:

```sh
bash ~/.claude/skills/supervise/watch-workers.sh <state directory> <worktree>=<session_id>/<window_id>
```

It exits when there is something to see. Stop it by its task ID while the worker waits for an answer and once it is done, and start it again when the worker goes on.

Tell the user in a line or two where the tab is, then go on with work here that does not need the result. If there is none, end the turn: messages and notices wake this session. Do not poll, and do not ask the worker how it is going.

## 4. When something comes back

| What | Do |
|---|---|
| A question | Step 5 |
| The result | Step 6 |
| Idle, without a question or a result | Read the tab once (`rex capture`, as in rex-workspaces). If the message is written there, take it from there. If the worker just stopped, send it what is missing |
| WAITING from the watch | Read the tab once. Tell the user which tab waits, for what exactly, and whether you would allow it. Only they can answer it, there. Never send keys to the tab |
| QUIET from the watch | Read the tab once. A long build or test is fine: start the watch again. If it hangs, tell the user in what and since when |
| GONE from the watch | The tab was closed. Say what is left (branch, PR) and ask the user how to go on |

Sending fails: tell the user at once.

## 5. Answer a question

Answer it yourself when the request, the code, the rules of either repository or something the user has said settles it, and say in the answer what settles it. Check facts before answering.

Ask the user, with AskUserQuestion, when it is a matter of what they want, or a one-way door (`~/.claude/CLAUDE.md`) that their answer in step 1 does not cover. That a push, a PR or a merge looks right to you is not an approval. The user has not seen the worker's messages, so the question has to stand by itself: what the worker was asked, what is to be decided, the options, your recommendation. A longer text, such as a PR's, goes through Show a Markdown file (`~/.claude/rules/terminal.md`) first.

Send the answer back with the user's words quoted, when they are the user's, and what they cover. Never pass off your own decision as theirs.

Who does what was approved:

- The worker: its branch and its PR, as the first request says. That request is the worker's own first message from the user, so the approval in it counts there.
- The requester: merging, landing, releasing and anything else that cannot be taken back. The user approved it in this session, while to the worker it would only be a message from another session, which its permission check may refuse. So do not hand it over in the first place.
- An approval given later for something only the worker can do goes to it as a message. If its rules or its permission check refuse it, do not do it from here instead: tell the user which tab to answer in.

## 6. Take the result

1. Check it against "Done when": read the diff, look at the checks and at what the report says is not verified. Do not take the report's word for what can be looked at.
2. Something is missing: send it back, with what and why. After two rounds on the same point, take it to the user.
3. Merge or land, when that is agreed; otherwise ask the user first, saying what it sets off. Before it, the checks have passed on the head, you have read the diff of that commit, and the worker is idle.
   - PR: `gh pr ready <n> -R <owner/repo>`, wait for checks that start only now, then `gh pr merge <n> -R <owner/repo> --match-head-commit <sha>` with the method the repository's history shows.
   - Land: `git -C <worktree> land`, with `--push` when pushing was agreed. It pushes all of local main, so look at `git log origin/<main>..<main>` first, and ask when a commit there is not from this request.
   - Then see that what it set off (CI on main, a deploy) succeeded. If the permission check here refuses it, tell the user; they can answer here.
4. Do what the result leaves for this side, within what the user asked of this session. Ask before anything beyond it.
5. Report to the user: what was done in the other repository with the PR or commit, what you decided for the worker, what is not verified, and what was done here with it. Say that the tab can be closed; close it only when they ask.
