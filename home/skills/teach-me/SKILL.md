---
name: teach-me
description: Write a local HTML document that teaches the user, in depth and without metaphors, a problem, plan, investigation or design they have not fully followed, so they can decide, review or merge from it. Use when the user asks for an HTML page to understand something themselves ("解説用のHTMLを作って", "ドキュメントで解説して", "文章は少なくして図で解説して"), including a figures-first page of a gist-plan plan, or when gist-plan needs a fundamental decision explained before it goes into the plan. Not for one mechanism shown interactively through a worked example (explain-me), an interactive mock of a feature under design that looks like the real UI (mock-me), or a quick diagram (show-me). A design doc for other people to review is the design-doc skill.
metadata:
  category: explain
---

# teach-me

The user wants to understand something well enough to act on it: approve a design, review a PR, answer a question, merge. They are an engineer who has not followed every turn of the context. Write one local HTML document that takes them from the background to the decision in front of them.

What they asked for, again and again, and what made them send pages back:

- "Easy" means each step is spelled out from the premises, not that things are renamed. No metaphors, analogies or coined names ("ledger", "gatekeeper", a fridge for a cache). Use the real terms an engineer knows, untranslated, and the real names in the code and the infrastructure. Explain a term the first time it appears, or in a glossary at the top, instead of replacing it.
- Too hard is the usual complaint, never too simple. Do not skip a premise because it seems obvious.
- A wrong page is worse than none: the user decides from it. A wrong "this is the dangerous direction" or an option that cannot actually be chosen sends the work the wrong way.

## 1. Gather what is true

- Read the sources before writing: the code at the commit in question, the issue and PR threads, Slack or Notion, the gist-plan plan, command output. What this conversation established counts, but check what the page rests on.
- For a gist-plan plan, read `00-index.md`, the design files and `90-decisions.md`; the decisions, the progress table and the open questions (Q1, Q2, ...) become the page's spine.
- Keep apart what you confirmed, what you inferred and what you could not check. Every claim on the page will be one of the three.

## 2. Shape the page

Build it up so each chapter rests on the ones before. Drop a chapter that has nothing to say; keep the order:

1. The conclusion first, in a few lines: what is going on, and what the user has to decide.
2. Terms and premises the rest depends on.
3. How it works today, with the real path a request, a deploy or the data takes.
4. The problem, and why it is a problem: the concrete way it goes wrong, not "risk".
5. History, when it explains why things are this way: a vertical timeline with dates and links.
6. The options with pros and cons, and which one you recommend and why. Show only options that can actually be chosen.
7. Where the work stands and what comes next: stages, PRs, their state.
8. Open questions for the user, each with its ID and your recommendation.
9. What you did not confirm, and what is out of scope.

- Draw what has a shape: architecture, request paths, before and after, a timeline, an undecided point. Inline SVG or HTML and CSS, labeled with the real names. An open question can be a small diagram of its own.
- Show the real thing: code excerpts with file and line, actual values and measurements, actual resource names.
- Link everything that has an address: issues and PRs, commits and files as permalinks pinned to a full SHA, cloud console pages of the resources, the Slack message or Notion page a statement comes from (as a caption next to the statement).
- Tag inferred claims ("推測") and unchecked ones ("未確認") where they appear, not only in the last chapter.
- Write in the user's language. In Japanese, follow the japanese-tech-writing skill when it is available.

### Figures first

When the user asks for fewer words and more figures ("文章は少なく図で", "図多めで"), or the page explains a gist-plan plan, the prose already lives somewhere else and the page is for seeing it.

- Keep the chapters above, but make each one a figure, a table or a row of cards. Prose is only the conclusion box (a few lines, ending with the decision asked of the user) and a line or two of caption under a figure.
- How to draw the usual chapters:
  - Today and after the change: the same diagram twice with the same layout, what is new drawn dashed.
  - The problem: the concrete ways it goes wrong, each pointing at the part of the diagram it hits.
  - Who can do what, today against after: a table, marked good or bad per cell.
  - Numbers and periods (retention, deadlines, sizes): bars on one time axis, with the constraint between them in a box.
  - Options not taken: cards, each with the one reason it was not taken.
  - Stages: a strip of boxes with each stage's state; what a stage has to find out goes under it as cards.
  - Open questions: a table of ID, question and recommendation.
- Link each chapter to the file and section it is drawn from, so the reader goes there for the reasoning.
- The rules above do not loosen: a figure shows only what a source says, and "推測" and "未確認" sit in the figure or its caption.

For a gist-plan plan (a Gist or a local plan):

- `00-index.md` gives the conclusion, the stage strip (from the progress table) and the open questions; the design files give today, the problem and after; `90-decisions.md` gives what was decided and the options not taken.
- Save the page in the plan directory as `80-diagrams.html` and save it with the rest of the plan (commit, and push for a Gist); gist-plan's rules on what may go into the plan apply to it. On a follow-up, revise and save that file.
- Put the plan revision it was drawn from (short SHA and date) under the title, so a stale page shows.
- Link to the plan files: for a Gist by their anchors (`https://gist.github.com/<owner>/<id>#file-10-design-md`), for a local plan by relative paths (`10-design.md`).

## 3. Build and hand over

- One self-contained `.html`: inline CSS, no external scripts, a web font from a CDN at most with a system fallback. A light and a dark scheme (`prefers-color-scheme`), readable at a narrow width, a table of contents for a long page. If the user names a page as the style to follow, follow its layout and tone.
- Save it in the session's scratchpad (otherwise a new `mktemp -d` directory), named after the topic. Do not put it in the repository or publish it unless asked. A page of a gist-plan plan goes into the plan instead (see Figures first).
- In chat, give the full absolute path, then only what the page cannot say for itself: which chapter holds the decision, what you found while writing that was not known before, what is tagged unconfirmed. Do not repeat the page in prose. You have not seen it render; ask the user to point at what is unclear or broken. If the user asks to open it, show the user the file (the terminal operation in `~/.claude/rules/terminal.md`), which reaches them on another machine too, where a path does not.

## 4. Keep it current

The user often keeps reading the page while the discussion goes on.

- On a follow-up, revise the same file rather than writing a second one, unless the user asks for a separate page.
- When a question in chat settles something the page covers, or corrects it, offer to write it back into the page.
- When a page is sent back as hard to follow, rewrite the part from its premises; do not paraphrase it with a metaphor.
