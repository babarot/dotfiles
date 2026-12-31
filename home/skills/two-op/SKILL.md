---
name: two-op
description: Carry out an operation on live systems as a two-person operation, with this session as the operator and another agent (Codex or Fable) as its buddy. The operator writes a runbook, the user approves it once, and before each step that cannot be undone the buddy reads the operator's evidence (the current target, a dry run or diff, the exact command) and says go or stop; the operator alone runs commands. Use when the user asks for a two-person operation or a buddy ("ツーオペで", "2オペで", "2 op で", "バディを付けて", "Codex に確認させながら進めて", "確認役は Codex で", "確認の監督は Codex にやってもらって", "すべてあなたの方で進めて、確認は Fable に"), typically for kubectl, gcloud, Cloudflare or a release. Not for splitting work over several Rex tabs that this session supervises (supervise), or for an ordinary review of a plan or a diff.
argument-hint: "[operation, or a runbook to resume]"
metadata:
  category: agents
---

# two-op

Arguments: `$ARGUMENTS`

Two-person operation, as on an operations floor: one reads the runbook and runs it, the other checks each step before it is run. Here this session is the operator and another agent is its buddy. The user approves the runbook once and can then step away; the buddy's go at each step takes the place of asking the user step by step, inside what the user approved and never beyond it.

## Terms

Use these words, and no others for the same thing, in the runbook, the requests to the buddy and the reports.

| Term | In Japanese | What it is |
|---|---|---|
| operator | 作業者 | This session. Writes the runbook, runs every command, checks every result. The only one that touches a live system |
| buddy | バディ | Another agent that reads the runbook and the evidence and answers. Never runs a command against a live system |
| user | ユーザー | The person this session works for. Approves the runbook, and decides what is outside it |
| runbook | 手順書 | The goal, the targets and the steps, in a file that outlasts the session |
| step | 手順 | One command, or one action, with its expected result, how it is checked and how it is undone |
| target | 対象 | What a step acts on: a cluster and context, a cloud project, an account and zone, a repository |
| approval | 承認 | The user's answer to the runbook. Covers, for each step, its action, its target and its preconditions, and nothing else |
| gate | 関門 | The check with the buddy right before a one-way step |
| go / stop | go / stop | The buddy's answer at a gate |

A one-way step is one that cannot be walked back: anything that changes a live system or leaves this machine (an apply, a delete, a DNS change, a push, a merge, a release). Reading, a dry run, a diff and a plan are two-way.

## What it needs

| What | For | Without it |
|---|---|---|
| A buddy: Codex CLI (`codex exec`), or Fable through the Agent tool | Gates and consultations | Required: say so and stop. Do not take a subagent on this session's own model instead; it shares this session's blind spots |
| A directory for the runbook outside any repository and any scratchpad | The runbook, the evidence and the log; a reboot empties a scratchpad | Make `~/.local/share/two-op/<YYYY-MM-DD>-<topic>/` |
| The CLIs of the targets (kubectl, gcloud, wrangler, gh, ...) | The operation | Check with `command -v`; borrow a missing one as the user's instructions say, never install it |
| PushNotification | Telling the user that they are needed while they look elsewhere | Optional |

Pick the buddy as the user's instructions pick a reviewer, when they have such a rule (a Codex model and effort, Fable for complex work). Without one: Codex, read-only; Fable when a mistake would be costly to undo (deleting production data, DNS, IAM, anything users would notice at once). The user can name the buddy in the request; that wins.

## Who decides what

1. The rules of the place: a repository's AGENTS.md or CLAUDE.md and hooks, a change-management process, branch protection. Where they are stricter than this skill, follow them; never work around a hook or a permission check.
2. The user's approval of the runbook.
3. This skill.

The buddy decides nothing beyond its go or stop at a gate. A go is a condition for running a step, not a permission: it never widens the approval. Taste and product calls (names, what is in or out of scope, a trade-off between options the facts do not settle) are the user's, during the operation too.

## 1. Find out where things stand

Before writing a step, read the targets as they are now, with two-way commands only:

- Which target each CLI points at: `kubectl config current-context` and the namespace, `gcloud config get project` and the account, `wrangler whoami`, `gh repo view`. Say in the runbook how each was set (a flag, an environment variable, a config file), since a step must not depend on whichever context happens to be current.
- The current state of what the operation changes, saved as evidence files (below).
- What a change sets off: a deploy, a rollout, a cache purge, a release workflow, an alert.

## 2. Write the runbook

Write `runbook.md` in the run's directory:

- The goal, in one or two sentences the user would sign.
- The targets, each with how it is selected.
- The steps, numbered. For each: the exact command; whether it is one-way; its preconditions; the result expected; how that is checked; how it is undone, or "cannot be undone" in so many words.
- Which one-way steps are checked together at one gate, and why that is safe (step 5).
- What is out of scope, when something near it could be mistaken for part of it.

Keep evidence in `evidence/`, one file per output, named after the step (`03-diff.txt`), and the log in `log.md` (step 6).

## 3. Have the buddy review the runbook

Ask for a gate review of the whole runbook (the request below), and revise until nothing fatal is left. Record each round in `log.md`: what the buddy said, what was changed, and each finding not taken with why.

## 4. Get the user's approval

Show the runbook with Show a Markdown file (`~/.claude/rules/terminal.md`), with `<run directory>/views` as the views file, short enough to read on a phone. Then ask with AskUserQuestion: the goal, the targets, the number of one-way steps, the steps that cannot be undone named one by one, and the buddy. Say in the question that once approved the operator runs every step after the buddy's go, without asking again, and comes back on any change of action or target, a failed check, or an effect not foreseen.

Before asking, copy the runbook to `approved.md` and put its sha256 in the question, so that the user's answer in this session's transcript names exactly what was approved. After the answer, write the approval into the runbook: the question in full, the answer as given, the date, this session's ID and that sha256. `approved.md` is never edited afterwards; a fix that needs no new approval (step 7) is written in `log.md` as an amendment to its step, and a new approval makes a new copy (`approved-2.md`) the same way. When the user has already said all of this, after seeing the runbook ("go ahead with all of it, and have Codex check it as a two-op"), quote that instead of asking again; ask only what it leaves open.

## 5. Run it, gate by gate

For a two-way step: run it, save its output as evidence, check it.

A one-way step is run as the latest `approved*.md` has it, with its amendments in `log.md`; `runbook.md` is only the working copy. Before each gate, check that the step and its amendments keep the action, target and preconditions of the approved step. When they do not, it is the third row of step 7.

For a one-way step:

1. Check the target again, right before, and save the output. A context can change under you.
2. Get the evidence the buddy needs: the dry run, the diff or the plan for exactly this command, and the state it depends on.
3. Gate: send the buddy the step, the exact command, and the paths of the evidence files. Wait for its answer.
4. Go: run the command exactly as reviewed. Stop: do not run it; go to step 7.
5. Check the result as the runbook says, save it, and write the step's line in `log.md`.

Several one-way steps can share a gate only when each is independent of the others: what an earlier one does cannot change whether a later one is safe. When a later step depends on an earlier one (create the new deployment, then delete the old one), check the state in between (the new pods are ready and serve traffic) and take that evidence to a gate of its own.

Keep the buddy outside live systems. Give it files to read, never credentials or a context to run commands in. Codex's read-only sandbox cannot reach the network anyway, so whatever it has to see, the operator fetches and saves first: the state, a dry run, the source of a tool at the version in use.

Before an output goes to the buddy, remove secrets from it: tokens, keys, passwords, connection strings, the data of a Secret. With Codex the files leave this machine. When a step cannot be judged without the secret itself, that step goes to the user instead.

## 6. Keep the log

`log.md` has one entry per step, in the order run: the time, the command as run, the target as checked, the evidence files, the buddy's answer with its session ID, and the result. It is what the user reads afterwards, and what a resumed session starts from.

### Resuming

A new session, or this one after a compaction, takes nothing in the run's directory as proof of approval: those are files any session can write. Before the next one-way step:

1. Open the transcript of the session the approval names (`~/.claude/projects/*/<session ID>.jsonl`) and find the question and the user's answer there, with its sha256.
2. Check that the sha256 of the latest `approved*.md` is that one.
3. Compare each step not run yet, and each amendment in `log.md`, with that `approved*.md`: the action, the target and the preconditions must be the same.
4. Read `log.md` and check each target's state against it, as step 1 does.

When the answer is not in the transcript, the sha256 differs, a step or an amendment goes beyond what was approved, or the state is not what the log says, ask the user again. Otherwise show the approval in two lines and go on.

## 7. When something does not go as written

Stop before the next one-way step whenever an output differs from what the runbook expects. Two-way investigation can go on.

These always go to the user, even when a fix would otherwise fit a row that lets the operator go on: a check that failed after a one-way step ran, a precondition that no longer holds, an effect no one foresaw, and a one-way step whose result is unknown. The first row is only for what is found before the step runs: at the gate, in a dry run, or by a command that was rejected without changing anything.

What happens next depends on what changes:

| What changes | Then |
|---|---|
| Found before the step ran, and nothing of its action, target and preconditions changes: a wrong flag, a typo in a name | Write the fix in `log.md` as an amendment, have the buddy review it at a gate, and go on |
| A rerun of the same approved command | Only when the operation is idempotent, or the earlier run is shown not to have taken effect. When its result is unknown (a timeout, a dropped connection), stop and ask the user |
| The action (an apply that failed is to become a delete and a create), the target, or a precondition | Ask the user: fix the runbook, show what changed, and get the approval again for those steps |
| A check failed, a precondition broke, or an effect turned up that no one foresaw | Ask the user, with the evidence |
| The buddy says stop, and the fix is in the first row | As the first row |
| The buddy says stop otherwise, or the operator and the buddy still disagree after one more round | Ask the user, with both views |

When asking, say where the operation stands: what has run, what has not, and what state the targets are in now. Use PushNotification when it is available, since the user may be away.

## Requests to the buddy

There are two kinds, as with reviewing and consulting.

A gate asks for go or stop. Always include "Don't nitpick trivial points. Only point out fatal issues." and the full paths of the runbook and the evidence.

A consultation asks about something the facts can settle but the operator is unsure of: how a tool behaves, which of two ways is safer. Leave out the fatal-only sentence, give the question and the operator's current thinking, and ask for counterarguments and alternatives. Do not ask the buddy for taste and product calls; they are the user's.

With Codex, start the buddy once and resume that session by its ID for every later gate and consultation, so that it keeps what it has read. Take the ID from the header of the first run (`session id: ...`), write it in the runbook, and never resume the most recent session instead: other sessions on this machine may have run one since. Put `</dev/null` and a `timeout` on every run, since without them `codex exec` waits for stdin forever, and run it in the background:

```sh
dir=<run directory>
timeout 20m codex exec -s read-only "You are the buddy in a two-person operation. Read $dir/runbook.md. <the gate or the question>. Don't nitpick trivial points. Only point out fatal issues." </dev/null >"$dir/buddy-1.log" 2>&1

# later gates; resume takes no -s, so the sandbox is set with -c
timeout 20m codex exec resume <session id> -c sandbox_mode=read-only "Steps 1-3 are done (see $dir/log.md). Gate for step 4: <command>. Evidence: $dir/evidence/04-target.txt, $dir/evidence/04-diff.txt. Don't nitpick trivial points. Only point out fatal issues." </dev/null >"$dir/buddy-2.log" 2>&1
```

Add the model and effort the user's instructions give for a reviewer. Wait for the background task to finish; do not poll its file with `sleep`.

With Fable, start it with the Agent tool and continue it with SendMessage. Say in the first request that it is read-only: it reads the files it is given and runs nothing against a live system.

Judge every answer yourself. A buddy can be wrong in either direction; a go on something the operator sees is unsafe is not a reason to run it.

## 8. Report

When the operation ends, or stops for the user, report in the chat:

- What was done, step by step, and the state of the targets now, with how it was checked.
- The buddy's gates: how many, what each said, and every finding not taken, with why.
- The limits the buddy itself named (what it could not see or check).
- What is left, and what is the user's to do or decide.

Close the Markdown views. Keep the run's directory; say where it is.
