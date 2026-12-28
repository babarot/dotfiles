# supervise

For people: what the skill does, what it asks you, and what it leaves to you. The agent follows [SKILL.md](./SKILL.md) and does not load this file. Where the two differ, SKILL.md is right.

You talk to one Claude Code session, the supervisor. It splits the work into units, opens a Rex tab with a worker for each, checks what they make, and merges or lands it. You can follow everything from the supervisor's tab.

## Who is who

| Who | Does |
|---|---|
| You | Agree on how the run goes, and decide what comes up |
| Supervisor | Splits, hands over, checks, merges or lands, asks you. Writes no code |
| Worker | One unit in one tab: design, code, and the PR up to where only an approval is missing |
| Reviewer | An agent (Fable by default) that a worker has read its design and its diff |
| Approver | Someone else whose approval on GitHub the merge needs, if the repository asks for one |

A unit is one PR, or one landing where the repository takes no PRs.

## Start one

Say 「監督して」 or run `/supervise <plan, report or work>`. To go on with an earlier one, ask to resume it and name its plan.

```mermaid
flowchart TD
  A["You ask for a supervision"] --> B["Read how each repository works"]
  B --> C["Split the work, show the proposal"]
  C --> D{"You answer the questions"}
  D -->|change the split| C
  D -->|agreed| E["Open a tab for each unit, five at a time at most"]
  E --> F["Each unit goes its way (below)"]
  F --> G{"Units left?"}
  G -->|yes| E
  G -->|no| H["Report, and ask what to keep of what was learned"]
```

No tab opens before you have answered.

Each unit has an ID and a name, which are the name of its tab: `3-client-switch`. Questions, reports and notifications call it by that. The ID says which unit it is, not when it runs, and is not used again in the same run, so there can be gaps and 5 can go before 3.

While it runs, an overview (`index.md`) stays open beside the chat: the questions, answered ones with ✅, the state of each unit, and what is done. The workers write their states themselves, so it stays true while a question is open; what waits for the supervisor goes on only after your answer. A question takes its place until you answer, with links at the top to the overview and the details. Move, fold or close it as you like; when closed, it opens again for the next question.

## What it asks first

The proposal opens beside the chat and starts with a table of the tabs. Then come two dialogs:

| Dialog | Question | Recommended |
|---|---|---|
| 1 | The split and the order | As proposed |
| 1 | Where to keep the plan, if there is none yet | |
| 2 | Who reviews what, and who approves designs | The supervisor, once the review is clean |
| 2 | Is the text of a PR shown to you first? | Depends on the repository |
| 2 | Who merges, or lands and pushes | The supervisor, once everything is in order |

What a repository's own rules settle is not asked, nor how to work when the plan you approved says it (`01-house-rules.md`). Pushing, merging and releasing are always yours to allow. You can always type a change instead of picking an option. The last answer starts the run.

## The way of a unit

```mermaid
flowchart TD
  A["Worker writes the design"] --> B["Reviewer reads it"]
  B --> C{"Supervisor: go?"}
  C -->|fix| A
  C -->|go| D["Worker writes tests and code"]
  D --> E["Reviewer reads the diff"]
  E --> F["Worker opens a draft PR, fixes CI and its comments"]
  F --> G{"Supervisor checks it"}
  G -->|something left| D
  G -->|fine| H{"Approver needed?"}
  H -->|yes| I["Wait for the approval"]
  I -->|changes requested| D
  I -->|approved| J["Merge, by whom you agreed on"]
  H -->|no| J
  J --> K["See that CI and the deploy succeed, close the tab"]
```

Where the repository takes no PRs, the worker commits and the supervisor lands and pushes. It pushes only the commit that was reviewed: when main moved meanwhile, the checks run again first.

## When it needs you

It asks in a dialog, never at the end of a chat message. A question that holds nothing up is listed in the overview first and asked later; answer it in the chat if you want to be done with it. A dialog is about one subject, with a page of background beside the chat and a link to the details; several subjects come one after another, numbered. A notification goes out in case you look elsewhere.

| What happens | What you do |
|---|---|
| A decision, a merge, the text of a PR or a reply | Answer in the supervisor's tab |
| A worker stops at a permission prompt or a login | Answer in the worker's tab. The supervisor says which one and what it asks, usually within a few minutes, and never answers for you |
| You want to know more first | Type the question into the dialog. It is answered, then you are asked again. A question never counts as a yes |

Whatever you agreed to, these are always asked separately: production data and its schema, production settings and secrets, releases, and anything in someone else's repository.

## What runs in the background

Two scripts wait without using tokens and wake the supervisor only when something happens. They end with its session and start again when it is resumed.

| Script | Wakes it when |
|---|---|
| `watch-workers.sh` | A worker waits for you, has been silent for 20 minutes, or its tab is gone |
| `watch-prs.sh` | A PR that waits for an approver gets an approval, a comment or a failed check, or is merged or closed |

## Good to know

- Workers must be Claude Code sessions on the same Mac, in Rex.
- The state is in the plan (`50-supervision.md`), not in the conversation, so a run survives a closed session.
- A tab is closed once its unit is in and what the merge set off has succeeded. One you have talked in stays open until that is settled.
- To change how a run works, tell the supervisor. To change it for every run, edit SKILL.md.
