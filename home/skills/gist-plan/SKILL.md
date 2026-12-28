---
name: gist-plan
description: Keep the design doc and progress table of work that spans sessions or several PRs outside the repository, either in a local git directory or in a secret GitHub Gist, and drive the work from it. The design is reviewed and approved before any code, the table is updated after each step, and the plan is closed at the end. Use when the user asks to put a plan, design doc, progress table or work note in a Gist or keep it locally outside the repository ("Gistに計画・進行表を作って", "設計書はGistに", "作業用のMarkdownをGist (secret)に", "計画をローカルに置いて"), or hands over a Gist URL or a plan directory to continue from ("このGistをベースに開発していました", "このGistのとおりに実装して"). Not for Gists used to pass messages between agents on different machines, or for scripts that Nix imports from a Gist.
metadata:
  category: plan
---

# gist-plan

The user keeps the plan of a long piece of work outside the repository. It is never committed by mistake, stays readable across sessions and compaction, holds several files with history, and can be thrown away when the work is done. The plan is the source of truth for what was decided and where the work stands; the conversation is not.

Either way the plan has the same shape, the files of a Gist; the only difference is whether it is uploaded. It lives in one of two places, chosen when it is created:

| Mode | Where | Who can read it | What it gives |
|---|---|---|---|
| local | A git repository at `~/.local/share/gist-plan/local/<YYYY-MM-DD>-<topic>/` | Only this Mac | Nothing leaves the Mac. `gh-mini` shows it in a browser rendered as GitHub does, with live reload |
| Gist | A secret Gist, cloned to `~/.local/share/gist-plan/<gist-id>/` | Anyone with the URL | Readable from either Mac or a phone. GitHub renders it with no tool, and the gist TUI opens it |

A local plan is never a Gist on GitHub: do not run `gh gist create` or push for it, unless the user asks to upload it. The plan directory below means the local repository or the Gist's clone. Gist IDs are 32 hex characters, so the `local/` directory never collides with a clone.

## When to suggest it

Suggest a plan, without creating one, when the work will take two or more PRs, will span sessions, reworks the shape of stored data or a state machine, or moves production data or files. Create it only after the user agrees.

## 1. Create the plan

- Ask the user every time, with AskUserQuestion, whether the plan is local or a Gist, with the table above in short. Say that a secret Gist is not private: anyone with the URL can read it, so work for an employer (its designs or code) belongs in local.
- In either mode, never write credentials, tokens, IP addresses or hostnames, or identifiers that should not leak.
- Local: create the directory, `git init` it, and commit after each round of edits; every review round then leaves a revision. To show it to the user, start `gh-mini --background <dir>`: it returns once serving and opens the browser. Run it again when resuming, if `gh-mini --list` does not show the directory.
- Gist: create it with `gh gist create` (secret is the default), then clone it to `~/.local/share/gist-plan/<gist-id>/` over HTTPS: `git -c credential.helper='!gh auth git-credential' clone https://gist.github.com/<gist-id>.git <dir>` (SSH can fail on the host key). Edit the clone, commit and push; every review round then leaves a revision.
- If the plan already exists as a file elsewhere, move it into the plan directory, check that the content is identical (pushed, for a Gist), and only then delete the old file. Mocks and other files go into the same plan.
- Write in the user's language, in plain words. Do not coin terms (metaphors used as names for parts of the design); the user would have to talk in them for the rest of the work. In Japanese, follow the japanese-tech-writing skill.

Files (flat, with no subdirectories, since a Gist has none and a local plan keeps the same layout; the number prefix sets the order):

| File | Content |
|---|---|
| `00-index.md` | Why the work is done (the goal and the problems it solves); the progress table; where the work is now and what is next; open questions with IDs (Q1, Q2, ...) for the user to answer; the session rules (which reviews run when); the IDs of the sessions that worked on it, so claude-recall can find their transcripts; the URL of the design doc, once there is one |
| `01-house-rules.md` | For a new product of the user's own: the answers to the questions of the house-rules skill, and where this product differs from its defaults. Never a copy of the defaults |
| `02-stages.md` | Optional. The stages up to the first release, each with its done condition and state, when they are too many for the table in `00-index.md`, which then points here |
| `03-release.md` | Optional. Where the first release differs from the steps in house-rules |
| `80-diagrams.html` | Optional. The plan drawn as figures, made with the teach-me skill (figures first) only when the user asks |
| `90-decisions.md` | Decisions with their reasons, appended and never rewritten |
| `NN-<topic>.md` | The design itself. One file while it is small; split by topic (data, states, components, migration, stages) when it grows |

The progress table has one row per item or stage: what it does, its done condition, its state (open questions, designed, in progress, in review, merged), and its PR. Things deferred on purpose stay in the table or in a list below it, so the work can be picked up again from there.

Saving a change below means commit for a local plan, and commit and push for a Gist.

## 2. Leave the plan where the next session will look

- Save where the plan is in memory, and nowhere else: the directory's path for a local plan, the Gist URL and the clone's path for a Gist.
- The plan is temporary and leaves no trace in the repository, public or private: no file (`.claude/rules/`, docs, ADRs, READMEs), code comment, commit message or PR body names the plan, its Gist or URL, or its directory.
- That covers what is inside the plan too, since no reader of the repository can look it up: its file names (`10-feasibility.md`), its IDs (Q1, D78, and the names of spikes and measurements such as A4 or S1), its section titles, and text carried over in the plan's language. When a comment needs what a measurement or decision in the plan showed, write that fact and its reason in the repository's own words, or cite a file the repository has (an ADR, a doc).
- The same holds outside the repository, with no exception: a design doc, an issue, a Slack message or anything else other people read never links to the plan or says that it exists. Anyone with the URL can read a secret Gist, and a local plan's path means nothing to anyone else.

## 3. Settle the design before any code

- Answer the user's questions about the plan before doing anything else. A "yes" to how the work will proceed is not permission to start implementing; if it is unclear what a yes covers, ask.
- When a decision is fundamental (how data is stored, combined or shown), explain it first in a local HTML page with diagrams, current design against the proposal, written with the teach-me skill. Write it into the plan only after the user says they understand it.
- When the plan is for a new product of the user's own in a new repository, load the house-rules skill now. It asks how the work will go, the reviewers included, and keeps the answers in `01-house-rules.md`; those are then the session rules.
- Otherwise ask the user once per plan, with AskUserQuestion, which reviewers to use: Fable, Codex, or both. Record the answer in the session rules of `00-index.md`.
- Review loop:
  - Codex: call it as CLAUDE.md says (the model, "only fatal issues", and from the second round `resume` with the session ID of the first review, never `--last`). Give it the paths in the plan directory, not the Gist URL; it may have no network.
  - Fable: an Agent with `model: fable`, given the same local paths.
  - Fix what they raise, save, and review again until neither finds a fatal issue. When they disagree, decide, and tell the user which side was taken and why.
- Show the user the reviewed design, and say in one line that the plan can also be drawn as figures (`80-diagrams.html`) or written up as a design doc for reviewers (the design-doc skill). Do either only when asked. Write no code outside the plan until the user approves the design and says to start implementing.

## 4. Implement stage by stage

- Work on one stage at a time, in the order of the table.
- Before each PR, have the diff reviewed by the reviewers in the session rules: does it match the plan's design and the stage's done condition, is the code sound, and do the code, comments and commit messages stay free of what section 2 keeps out of the repository. Skipping a review is the user's decision, never the agent's.
- After a stage finishes or its PR merges, update the table (state, PR, what is next) and save before starting the next stage.
- When a review or the code changes the design, update the plan and record the decision in `90-decisions.md`. Then say in one line that the figures can be drawn or, if `80-diagrams.html` exists, that it is now out of date and can be redrawn. If `00-index.md` has a design doc's URL and the change touches what it says, say in one line that the doc is out of date too. Redraw or update only when asked.
- After rewriting a file, check that no section was lost, the progress table in particular.

## 5. Resume from a plan

When the user hands over a Gist URL or a plan directory, or memory points to one:

- For a Gist, pull the clone (clone it first if it is missing). For a local plan, check that the directory is there; if it is not, say so instead of starting a new one, since it may be on the other Mac.
- Read `00-index.md`, then the files it points to.
- For history the plan does not hold, read the transcripts of the sessions listed in it with claude-recall.
- If the plan and the code disagree, ask the user which one is right; do not quietly follow either.
- Add this session's ID to `00-index.md`.

## 6. Close

When every row of the table is done or deferred:

- Ask the user, with AskUserQuestion, whether to delete the plan (the Gist, or the local directory) or keep it.
- If the repository has an ADR directory, you may propose ADRs for settled decisions that set an important direction or design principle for the code. Write one only after the user agrees, so that it stands without the plan and does not mention it.
- Delete only after the user confirms: the Gist and its clone, or the local directory (stop its server first with `gh-mini --shutdown <dir>`). Then remove its memory entry.
- If it is kept, leave it closed: every row done or deferred, and the deferred list saying where to start again.
