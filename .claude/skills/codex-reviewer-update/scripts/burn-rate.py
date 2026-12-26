#!/usr/bin/env python3
"""Measure what `codex exec` runs really used, from Codex's own session logs.

usage: burn-rate.py [--days N] [--cwd TEXT] [--id SESSION_ID]... [--rate MODEL=IN,CACHED,OUT]...

Prints one row per model and effort. --rate gives credits per 1M tokens, from the
rate card of the day; every --rate model is also priced on the tokens of each row,
to answer "what would these same runs have cost on that model".

"5h % per run" and "week % per run" are the mean rise of each window between the first and last
count of a run. They are what the plan really charged, but rough: Codex reports whole
percents, the first request of a run is missed, and runs going on at the same time
are counted in each other. Compare them between models only over many runs.
"""
import argparse
import json
import statistics
import time
from collections import defaultdict
from pathlib import Path

ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
ap.add_argument("--days", type=float, default=30)
ap.add_argument("--cwd", default="", help="only sessions whose directory contains this")
ap.add_argument("--id", action="append", default=[], help="only these sessions")
ap.add_argument("--rate", action="append", default=[], metavar="MODEL=IN,CACHED,OUT")
args = ap.parse_args()

rates = {}
for r in args.rate:
    model, _, prices = r.partition("=")
    rates[model] = tuple(float(p) for p in prices.split(","))

KEYS = ("input_tokens", "cached_input_tokens", "output_tokens")
rows = defaultdict(list)  # (model, effort) -> [(input, cached, output)] per session
WINDOWS = (300, 10080)  # minutes: 5 hours, a week
rises = defaultdict(float)  # (model, effort, window) -> percent of that window
latest = None  # (timestamp, rate_limits)
unreadable = 0

for path in (Path.home() / ".codex/sessions").rglob("*.jsonl"):
    if path.stat().st_mtime < time.time() - args.days * 86400:
        continue
    meta, turn, seen, windows = None, ("?", "?"), None, {}
    rise = defaultdict(float)
    used = defaultdict(lambda: [0, 0, 0])
    for line in path.open(errors="replace"):
        try:
            event = json.loads(line)
        except ValueError:
            unreadable += 1
            continue
        p = event.get("payload")
        if not isinstance(p, dict):
            continue
        if event.get("type") == "session_meta" and meta is None:
            meta = p
        elif event.get("type") == "turn_context":
            turn = (p.get("model", "?"), p.get("effort") or "default")
        elif p.get("type") == "token_count":
            stamp = event.get("timestamp", "")
            if p.get("rate_limits") and (latest is None or stamp > latest[0]):
                latest = (stamp, p["rate_limits"])
            for name in ("primary", "secondary"):
                now = (p.get("rate_limits") or {}).get(name)
                if not now:
                    continue
                size = now["window_minutes"]
                before = windows.get(size)
                # A moved reset time is a new window, whose percent starts over.
                if before and now["used_percent"] > before["used_percent"] and abs(now["resets_at"] - before["resets_at"]) < 600:
                    rise[(*turn, size)] += now["used_percent"] - before["used_percent"]
                windows[size] = now
            info = p.get("info") or {}
            total = info.get("total_token_usage")
            # The same count can be reported twice; only a changed total is new use.
            if total and total != seen:
                seen = total
                for i, k in enumerate(KEYS):
                    used[turn][i] += info["last_token_usage"].get(k, 0)
    if meta is None or meta.get("originator") != "codex_exec" or args.cwd not in meta.get("cwd", ""):
        continue
    if args.id and meta.get("id") not in args.id:
        continue
    for key, tokens in used.items():
        rows[key].append(tokens)
        for size in WINDOWS:
            rises[(*key, size)] += rise[(*key, size)]


def credits(tokens, rate):
    inp, cached, out = tokens
    return ((inp - cached) * rate[0] + cached * rate[1] + out * rate[2]) / 1e6


print("model\teffort\truns\tmedian input\tmedian cached\tmedian output\t5h % per run\tweek % per run" + "".join(f"\tmedian credits at {m}" for m in rates))
for (model, effort), runs in sorted(rows.items(), key=lambda kv: -len(kv[1])):
    cells = [model, effort, len(runs)] + [f"{statistics.median(r[i] for r in runs):.0f}" for i in range(3)]
    cells += [f"{rises[(model, effort, size)] / len(runs):.2f}" for size in WINDOWS]
    cells += [f"{statistics.median(credits(r, rate) for r in runs):.1f}" for rate in rates.values()]
    print(*cells, sep="\t")

if latest:
    stamp, limits = latest
    print(f"\nlimits as of {stamp} (plan: {limits.get('plan_type')})")
    for name in ("primary", "secondary"):
        w = limits.get(name)
        if w:
            resets = time.strftime("%Y-%m-%d %H:%M", time.localtime(w["resets_at"]))
            print(f"  {w['window_minutes'] / 60:.0f}h window: {w['used_percent']}% used, resets {resets}")
if unreadable:
    print(f"\n{unreadable} log lines could not be read")
