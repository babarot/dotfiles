---
name: crons
description: List this session's cron jobs (made with CronCreate, /loop or /wait), and stop the ones named by ID. Use for "/crons", "cron 一覧", "cron 止めて".
allowed-tools: CronList, CronDelete
argument-hint: "[delete <job-id>... | delete all]"
metadata:
  category: status
---

# crons

Arguments: `$ARGUMENTS`

## No arguments: list

Call CronList and show the jobs in this table. When there are none, say only "No cron jobs".

| ID | Schedule | Kind | Prompt |
|---|---|---|---|

- Kind: `recurring` for a repeating job, `once` for a one-shot one
- Prompt: the first 60 characters or so. For a prompt that starts with `[wait:<id>]`, write only `wait: <id>`

After the table, add one line: stop a job with `/crons delete <ID>`. When a `[wait:...]` job is listed, also say that `/wait list` shows the details of the waits.

## `delete <ID>...` / `delete all`

CronDelete each ID given (every job from CronList for `all`), and print the result one line each (`deleted <ID>` / `not found <ID>`).
When a `[wait:<id>]` job was deleted, add that the wait keeps its state: `/wait resume <id>` starts it again, and `/wait stop <id>` stops it for good.
