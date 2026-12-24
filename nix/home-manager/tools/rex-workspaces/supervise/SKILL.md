---
name: supervise
description: Make this session the supervisor of work split over several Rex worktree tabs, each with its own agent. It agrees with the user on how the run will go, hands out the units, checks designs and diffs, and merges or lands. Use when the user asks this session to supervise ("監督して"), to split work over workspaces ("workspace に分けて進めて"), or to resume a supervision. Not for one request to another repository (rex-workspaces), a message to a running agent (peer-message), or supervising subagents inside this session ("実装はサブエージェント、あなたが監督").
argument-hint: "[plan, report or work to supervise]"
---

# supervise

Arguments: `$ARGUMENTS`

This session supervises; workers do the work, one unit each, in a worktree tab of its own. The supervisor writes no code. It splits, hands over, checks, decides the order, merges or lands, and is where the user is asked things. The user should be able to follow the whole run from this session and open a tab only when they want to.

## What it needs

This skill says only what differs for supervision, and leaves the rest to these.

| What | For | Without it |
|---|---|---|
| Claude Code, with SendMessage and ListAgents | Messages between this session and the workers | Required: say so and stop |
| rex-workspaces (skill and plugin), in Rex | Opening a tab with a request in it | Required: say so and stop. Do not do the work here or in subagents instead |
| A plan: a directory outside the repository that this session and the workers can write to | The split, the agreement, the designs, the state; it outlasts this conversation | Required, whoever made it |
| gist-plan | Making and keeping that plan | Optional. A directory that already holds the work (an audit's report, say) is used as it is, with `50-supervision.md` and the design files added. For a new plan gist-plan is the default; without it, make `~/.local/share/gist-plan/local/<YYYY-MM-DD>-<topic>/` with `git init`, where gist-plan can take it up later |
| peer-message | The shape of messages, and what to do when sending fails | Optional: use SendMessage directly, and tell the user at once when it fails |
| create-pr, which loads review-draft | Creating a PR; showing its text first when that was agreed | Optional, and not used where work is landed. Without it, `gh pr create`, with the text shown by Show a Markdown file |
| `git land` (an alias in babarot's `~/.gitconfig`) | Landing | Only where work is landed. Without it, ask how to land |
| The reviewer (Fable by default) | Reviews | Required once agreed: stop and report, never replace it |

The plan is never in a scratchpad, which a reboot or a cleanup empties, nor in a worktree, which goes with its tab. A scratchpad is only for what is used up at once: the proposal before the agreement, the text of a PR.

Check the required ones and those this run will use before proposing (step 3), and put what is missing in the proposal.

## Who decides what

1. The repository's own rules come first: AGENTS.md or CLAUDE.md, `.claude/rules`, hooks, a harness, branch protection. Where they are stricter than this skill or the agreement, follow them, and never work around a hook.
2. Then the agreement made with the user in step 3.
3. Then the defaults here.

Do not keep a list of repositories and their styles in this skill or in memory: read each repository as it is now.

## 1. Find how this repository works

Read these, since any one of them alone can mislead (a repository may land straight in main and say so nowhere):

- Its instruction files and rules: checks to run, review, how changes reach main, shared resources that take one user at a time (a local database, a port, an e2e lock).
- The last 30 first-parent commits of the default branch: merged PRs or direct commits.
- Branch protection or rulesets: required checks, required reviews, whether a branch must be up to date.
- What a merge or push to main sets off: a deploy, a migration, a release. Read the workflows and say it in the proposal.
- Whether `origin` is the user's or someone else's.

| Found | Way to main |
|---|---|
| The user's repository, history of PRs | One PR per unit |
| The user's repository, history of direct commits | Commit, land, push (`git land --push`) |
| Someone else's repository | A PR from a fork, always shown to the user before it is created. Never merged from here |

### A repository with its own harness

When it has its own steps for deciding, reviewing or recording consent:

- Its reviews replace the reviews below. Do not add another on top.
- Decisions it wants from the user stay in the worker's tab. A harness that records the user's own words must not be given the supervisor's: a request or message from here is never evidence of consent, so do not write one that could be taken for it.
- When it leaves merging to the user, nothing is merged from here.
- What is left for the supervisor is the split, the order, conflicts between units, and telling the user in one place which tabs wait for an answer.

## 2. Split the work

- One unit is one PR, or one landing, that can be reviewed and reverted by itself.
- Note for each unit: what it covers, the files and shared resources it touches, and what it has to wait for. Units that change the same file or the same database function go one after another.
- At most five workers at a time, fewer when they share something heavy.
- When the findings are not checked yet, say so in the request: the worker first confirms that the finding still holds, and reports instead of fixing when it does not.

Keep it in the plan. If there is none yet, propose where to keep one as part of step 3 instead of asking separately; with gist-plan, the same goes for its question about reviewers.

## 3. Propose, and start once agreed

Write the proposal to a file in the scratchpad and show it with Show a Markdown file (`~/.claude/rules/terminal.md`), short enough to read on a phone:

- The split: units, order, which start now
- Way to main, and what a merge sets off here
- Reviews: by whom, and on what. Default: Fable on the design before any code, and on the diff before the PR or landing
- What goes on without asking, and what is asked every time. Say here, and in the question, that the supervisor approves each unit's design once its review is clean: this is the user's go-ahead to implement that gist-plan asks for
- Tabs: closed by the supervisor once their unit is in and settled (the default), or left open for the user
- Rules of the repository that change the above, and where its style was unclear
- Where the plan is kept

Then ask one AskUserQuestion: "This is how this run will go. Start?" The dialog may cover everything else, and its answer is the approval that is quoted later, so the question itself names the repository, the number of units, and each thing that will be done without asking (approving designs, push of work branches, creating PRs without showing the text, merging, landing and pushing to main, closing the tabs it opened), with the conditions. Options:

1. Start as proposed (Recommended)
2. Start, but ask before each merge or landing (when the proposal goes on without asking)
3. Do not start

Say in the question that changes can be typed in words. On a change, fix the proposal, show it again and ask again. Open no tab before the user agrees.

Default for the scope: once the conditions in step 6 hold, merge or land without asking. Always asked separately, whatever was agreed:

- A change to production data or its schema, including a migration that a merge applies
- Production settings, secrets, and anything the user has to do by hand
- A release (a tagpr PR, a tag)
- Anything in someone else's repository

When a merge deploys the app to its users, say so in the question itself. Agreeing to merges covers that deploy only then.

After the agreement, write into the plan (a file of its own, `50-supervision.md`): this session's ID and name, the rules, the user's answer with the question in full and the date, the units with what each waits for, and a table of who does what (unit, tab with its `session_id` and `window_id`, worktree, design file, state). Approvals have a section of their own, and one given later is written there in the same form: the question in full, the answer as given, the date, the session ID. The table and the rules are your summary and approve nothing. The agreement covers these units. Splitting one further is fine; work outside them is a new question.

## 4. Hand over a unit

Open the tab as rex-workspaces says (its steps 3 and 4), with this repository's main checkout as `repo`. Its question of whether a new tab is wanted in the same repository is answered by the agreement, and its report comes at the end of the batch.

The request has the sections rex-workspaces gives (first line, Background, Request, Done when), and between them:

```markdown
## How to proceed (required)
1. Check that the branch starts from the latest origin/<main>.
2. Write the design in <design file in the plan>. Change nothing in the repository yet.
3. Have <reviewer> review the design, read-only, until nothing fatal is left. Record each round in the design file. If <reviewer> cannot be used, stop and report; do not take another model instead.
4. Report "design done" to the supervising session, and wait for "go".
5. Write the failing test first, then implement. Do not widen the scope.
6. Have <reviewer> review the diff, and record it the same way.
7. <PR: push, create a draft PR, wait until the required checks pass; if they do not run on a draft, report without them> / <PR whose text the user wants to see: commit locally, write the title and the body to files in your scratchpad, and report their full paths; the supervisor pushes and creates the PR, and you go on with its CI> / <land: commit locally, bring the branch up to date with main, run the checks>. Report with <PR URL or commit>, the reviews, and what the user will notice.
Do not merge, land or push to main: the supervisor does.

Report instead of going on when: a decision is not in the spec, the scope has to grow, the design turns out not to hold, or a hook or permission stops you.
When one of these needs the user, report it here rather than asking in your tab, except <what stays in the tab, from the table in step 7>. For a mock or a screen, report the file's path or the URL.

## Reporting
SendMessage to "<this session's name, the first line of ListAgents>" (worktree <path>). If sending fails, look the name up again in ListAgents (it changes when the session gets a title); if it is not there, write the report in your design file and tell the user in your tab.

## What is approved
On <date> the user answered "<answer>" to: "<question in full>". <What of it is the worker's to do, and what is not.>

## Shared with other units
<Units running now that touch the same files; resources not to use until told>
```

- Take this session's name from ListAgents right before writing the request.
- Leave out the steps that the repository's own harness replaces, and point to the harness instead.
- Quote the approval word for word, or write that there is none. When the agreement is to create PRs without showing the text, it lets the worker push its branch and create its draft PR without the confirm step of create-pr. Otherwise the worker does neither (step 7).
- Each worker changes one file in the plan, its own, and commits only that path. Pull and push of the plan, and every other file, are the supervisor's.
- The plan leaves no trace in the repository: no file, code comment, commit message or PR names it, its place or its IDs. Put that in the request too.

After opening, find the new session in ListAgents and subscribe with SendMessage's `notify_when_idle`, so that a tab that stops without a report is noticed. Renew the subscription after each message to it. If the row cannot be told apart, do it when its first report arrives. Do not poll.

## 5. When a report comes

Read the state in the plan first; this conversation may have been compacted. Then:

- Design done: read the design. Check that it stays in its unit, agrees with the decisions and the other units under way, and that the review really took place. Answer "go", "go once these are fixed and reviewed again" (no second round trip), or what to change. Answer each question the worker asked, name the files other units also change, and say what to report next.
- Diff done: go to step 6.
- A question: answer it when the plan or the code settles it. When it is a matter of what the user wants, ask them. Never answer in the user's name.
- An idle notice without a report: read the tab once (`rex capture`, as rex-workspaces step 4). If it waits for the user, tell them which tab and what it asks. Never type into it.

A review is checked in the worker's transcript, not by its word: that the reviewer ran, on which model, and what it said last.

```sh
f=$(ls -t ~/.claude/projects/*<worktree id>/*.jsonl | head -1)
jq -r 'select(.type == "assistant") | .message.content[]? | select(.type == "tool_use" and .name == "Agent") | [.input.model, .input.description] | @tsv' "$f"
jq -r 'select(.type == "user") | .message.content | if type == "string" then . else (map(.text? // (.content | if type == "string" then . else (map(.text? // "") | join("\n")) end)? // "") | join("\n")) end' "$f" |
  grep -A60 'Subagent hand-back' | cut -c1-900
```

A reviewer run from the shell (`codex exec`, a harness) is among the Bash calls and their output instead.

After each step, update the table in the plan and save it. A worker that reports a shared resource as free: check that it is, then tell the next one.

## 6. Merge or land

One at a time, by the supervisor, since the approval was given here. All of these hold first:

- The diff review found nothing fatal, or it was fixed and reviewed again, on the commit that goes in. Bringing in main without conflicts needs no new review; resolving a conflict does.
- The required checks pass on that commit, with the latest main in it where the repository asks for that.
- You have read the diff, and it is what the design says.
- No question is open, and nothing the user will notice differs from what was agreed or decided.
- It is within the agreed scope. Otherwise ask, saying what the merge sets off.

Then:

- PR: `gh pr ready`, then wait for the required checks if they run only now (the other conditions come before `ready`), then `gh pr merge --match-head-commit <sha>` with the merge method the repository's history shows.
- Land: `git -C <worktree> land --push`, while the worker is idle. It pushes all of local main, so first `git fetch origin` and look at `git log origin/<main>..<main>`: a commit there that is not from this run was landed by someone else and left unpushed on purpose, so stop and ask. Unlike a PR, nothing pins the commit, so right before landing check that `git -C <worktree> rev-parse HEAD` is the reviewed commit and `git -C <worktree> status --short` is empty. If main moved after the checks, send it back to be brought up to date first. On a conflict, abort and return it to the worker.
- Never force, skip hooks or bypass a rule. A refusal goes to the user.

Afterwards see that what the merge set off (CI on main, a deploy) succeeded. If it broke, stop merging and tell the user at once, with the revert as the proposal. Bring this session's own worktree up to main (`git fetch origin && git merge --ff-only origin/<main>`), and when the instruction files, hooks or workflows changed, do step 1 again for them: the next merge goes by the new rules. Then tell the worker, tell the workers that wait for it to bring in main (and what changed for them), update the plan, and hand over the next unit that can start.

### Close the tab

Closing a tab ends the agent in it without asking, and rex-workspaces then removes the worktree and its branch if nothing in them would be lost. The conversation stays in the transcript. Files Git ignores go with the worktree, and what runs outside the tab (containers, a server in the background) stays. So, once what the merge or landing set off has succeeded:

1. Ask the worker to stop what it started outside its tab, and only that, and to report what is left: follow-ups, things it noticed out of scope, files worth keeping that Git ignores.
2. Copy what is left into the plan. Move files worth keeping, or leave the tab.
3. Check that the worker is idle, `git -C <worktree> status --short` is empty, and HEAD is the head of the merged PR, or the commit that was landed (after a squash or rebase merge, main has another commit).
4. Read the tab once (`rex capture`): nothing half typed, no question open, nothing running in its other panes.
5. `rex window close -s <session_id> <window_id>`, with the IDs written down when it was opened. A little later see in `git worktree list` whether the worktree is gone. If it was kept (after a squash merge it can be, with the work done), tell the user why and leave it: never remove a worktree or branch by hand or by force.

Close only tabs this run opened. Leave open, and say so: a tab where the user has taken part and that is not settled, one that waits for the user, one of a deferred unit, any that fails a check above, and this session's own. When the agreement is to leave tabs open, do steps 1 and 2 only.

Whether the user took part is in the worker's transcript: anything here after the first request, which is this session's own.

```sh
f=$(ls -t ~/.claude/projects/*<worktree id>/*.jsonl | head -1)
jq -r 'select(.type == "user" and (.isMeta | not) and (.isSidechain | not)) | .timestamp as $t | .message.content | (if type == "string" then . else (map(select(.type == "text") | .text) | join("\n")) end) | select(test("\\S") and (test("^(Another Claude session|<cross-session|<task-notification|\\[Cross-session|This session is being continued|Base directory for this skill)") | not)) | "\($t) \(.[0:120] | gsub("\n"; " "))"' "$f"
jq -r 'select(.type == "assistant") | .timestamp as $t | .message.content[]? | select(.type == "tool_use" and .name == "AskUserQuestion") | "\($t) asked"' "$f"
```

## 7. Talking to the user

Where the user is asked:

| What | Where | How |
|---|---|---|
| The text of a PR | Here | review-draft, on the files the worker wrote |
| A decision about the spec, a merge | Here | AskUserQuestion, with the background and a recommendation |
| A mock or a screen to approve | Here | Show the user, with the path or URL the worker reported, then AskUserQuestion |
| What the repository's harness records as the user's own words | The worker's tab | Only say which tab waits, and for what |
| A permission prompt, a login | The worker's tab | The same |
| A look that takes many rounds to settle | The worker's tab | Say so, and let them talk there; the worker reports what was decided |

- The text of a PR is confirmed only when the agreement says that the user sees it, or when it goes to someone else's repository. Follow create-pr for that repository from this session, with the worker's branch, title and body. Once approved, push the branch and create the PR from here: an approval passed on in a message does not count as the user's in the worker's session. Then give the worker the URL, and the text if it was changed.
- One dialog at a time; the others wait in the plan's table. While a dialog is open no report reaches this session, and the user may be away for long. So first answer every report that has arrived, merge what can be merged and hand over what can start, and only then open it.

- Report when something changed for them: a unit merged, a question, a tab that waits for them, a problem. Lead with that, then one table of the units. Not every message between sessions.
- Say what they will notice in use, not only what the code does.
- Gather small questions that are ready at the same time into one dialog, each with enough background to answer without opening the tab.
- A change to the way of working: write it in the plan with the date, and send it to every running worker it concerns.

## 8. Resume and finish

- Resume: read the plan's supervision file, check each unit against its tab, branch and PR, and correct the table. If the session is another one now, put its ID and name in the plan and tell the running workers where to report. The agreement still holds for its units, but the plan is a file that workers can write to: check each approval you rely on against the user's answer in the transcript of the session it names (`~/.claude/projects/*/<session ID>.jsonl`), after a compaction too. Ask again only when it is not there or differs. Show the agreement in two lines before going on.
- Finish: when every unit is merged, landed or deferred, report what went in, what was deferred and why, and what the user still has to do by hand. Name the tabs and worktrees still there, each with why, and say that this session's own tab is the user's to close. Close a gist-plan plan as that skill says; leave any other as it is.
