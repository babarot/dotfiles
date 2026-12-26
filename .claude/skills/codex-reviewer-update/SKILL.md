---
name: codex-reviewer-update
description: Choose which Codex model and effort the tier 2 reviewer runs on, by what it costs and what it finds. Lists the models this account can use, measures the burn rate of past reviews from Codex's session logs, reads current pricing and plan limits, tries the candidates on the same review, recommends one, and updates the review commands in this dotfiles repo. Use when a new Codex model is out or the plan's limits run short, e.g. "レビュワーの codex モデルを見直して", "tier 2 のモデルを上げたい", "codex の新しいモデル出たから更新して", "レビューのコスパを見直して", "codex の消費が早い". Not for running a review, and not for the model Codex itself starts with (`~/.codex/config.toml`).
---

# codex-reviewer-update

The tier 2 reviewer is one model at one effort, used many times a day, so what a review takes from the plan matters as much as how good it is. The aim is the best reviewer the plan can carry at the current number of reviews. Tiers already split reviews by weight; do not split tier 2 by model or effort unless the user asks.

Take model names, prices and limits from the sources below each time, never from memory or from an earlier run.

## 1. What is set now

`git grep -nE 'gpt-[0-9]|GPT-[0-9]' -- home nix docs` finds every place. As of writing they are:

- `home/.claude/CLAUDE.md`, Review: the name in the text, the first run and the re-review
- `home/.claude/rules/PC-M-2025-026.md`: Copilot CLI, which stands in for Codex on the work Mac and has to be on the same model

## 2. What can be used

```bash
codex --version
jq -r '.fetched_at, (.models[] | select(.visibility == "list") | [.slug, .context_window, ([.supported_reasoning_levels[].effort] | join("/")), .description] | @tsv)' ~/.codex/models_cache.json
```

Codex refreshes this cache as it runs; when `fetched_at` is old, run any `codex exec` first. A model can need a newer Codex than the one installed, so compare the list with the models page in step 4.

Keep two or three candidates: the current model, the newest of its line, and the newest of the line above. Drop a model that another one beats at the same price.

## 3. What reviews use now

```bash
python3 -I .claude/skills/codex-reviewer-update/scripts/burn-rate.py --days 30 \
  --rate <current>=<in>,<cached>,<out> --rate <candidate>=<in>,<cached>,<out>
```

It reads `~/.codex/sessions` on this Mac and prints, per model and effort, the number of runs, the median tokens, the share of the 5-hour and weekly windows a run took, and what the same tokens cost on each `--rate` model. Below that is how full the 5-hour and weekly windows are. Rates come from step 4; run it once without them to see the volume.

The window shares are upper bounds: runs that overlap are counted in each other, which made the week come out about three times too high when this was written. Check runs since the weekly reset times the share against the `used` line, and scale the share down to match before projecting with it.

It counts every `codex exec`, not only reviews; `--cwd` narrows it to a repository. The other Mac has its own logs and may be on another plan (`plan:` in the output).

## 4. Prices and limits

Read the pages themselves, not search summaries, which have mixed up the numbers before:

- https://learn.chatgpt.com/docs/pricing.md: estimated messages per 5 hours, by plan and model
- https://help.openai.com/articles/12642688: credits per 1M tokens for Plus, Pro and Business
- https://learn.chatgpt.com/docs/models: what each model is for, and which are deprecated
- https://docs.github.com/en/copilot/reference/ai-models/supported-models: whether Copilot CLI has the candidate

Credits and the plan's allowance are two different meters. A model at four times the credits can have about the same message estimate, so the credit ratio alone does not say how fast the plan runs out. Weekly limits have had no published number. Step 5 measures it.

## 5. Try the candidates

Pick one or two past changes where a review found a real fatal issue, of about the median size from step 3, and put the state before the fix in a scratch repository of its own for each candidate (`git init`, then `git fetch <repo> <full sha>`), so the fix is not in the history a reviewer can read. Run the review command from `home/.claude/CLAUDE.md` on it with each candidate, changing only `-m` (and the effort, when that is what is compared).

- This spends the user's plan. Look at the windows from step 3 first; when a trial could use up what is left of either, ask before running it.
- One at a time, with no other Codex run going, or the windows cannot be told apart.
- Note the session ID each run prints and the time it took, then read its use with `burn-rate.py --id <session id>`. The script misses the first request of a run, so with trials back to back also compare the `used` line after each run with the one after the run before. One run may move a window by less than the whole percent Codex reports: say "too small to measure" rather than zero.
- Judge the findings against the known issue: found or missed, false alarms, and nitpicks despite being told not to. One or two samples show a clear miss, not a small difference in quality; say so.

## 6. Recommend

Work out the week: runs per week (step 3) times the share of the weekly window per run. When the trial was too small to measure that, work out from the `limits` lines how many percent of the 5-hour window make one percent of the week, and convert the 5-hour share, or say it is unknown. A candidate that would not fit in the weekly window is out, however good it is, unless the user wants fewer reviews or a bigger plan.

Among those that fit, take the best at finding the known issue; on a tie, the one that burns less. Changing nothing is a fine result.

Show one table (model, effort, found or missed, time, tokens, share of the window, projected week) with what was measured kept apart from what was read on a page, then the recommendation. Let the user choose with AskUserQuestion, unless they already named the model.

## 7. Update

- Change every place from step 1 together, both the slug and the display name, then grep for the old one.
- When Copilot CLI does not have the model, leave its file on the old one and correct its sentence saying it is the same model. Whether the work organization allows the model can only be checked on the work Mac: `copilot -p "Reply with only: ok" --model <slug>`.
- Run the new first-run command and the re-review command once each, as written in the file.
- Commit in the worktree: `Review with <model> in tier 2`, with the measured reasons in the body, so the next run of this skill can compare. Leave out plan balances and anything from work. Land and push only when the user asks.
- Tell the user to run step 3 again after a week of real use, since that measures the burn rate better than the trial does.
