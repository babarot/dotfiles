---
name: pull-main
description: Bring what others merged or landed in main into the current worktree branch with git pull-main (fetch, fast-forward main in the main worktree, rebase the branch), resolve conflicts, and say what came in. Use when the user asks to catch the branch up with main, also as a step before other work ("mainに追いついて", "origin/mainを取り込んで", "最新のmainを取り込んで", "mainに合わせて", "最新化して"). Not for putting the branch's work into main ("mainに取り込んで", land), or for finding out where a piece of work stands (catch-up).
metadata:
  category: repo
---

# pull-main

The opposite of land: main comes into the branch, and nothing leaves this machine. Use `git pull-main` (an alias in babarot's `~/.gitconfig`) instead of putting together a fetch and a rebase or merge by hand. It fetches main, fast-forwards it in the main worktree, and rebases the branch onto it. It takes local main when that has landed commits not pushed yet.

In Japanese one particle tells the directions apart: 「main**を**取り込んで」 is this skill, 「main**に**取り込んで」 is land. When the sentence can be read both ways, ask.

## 1. Before

- Note where the branch is: `git rev-parse HEAD`, called `<old>` below.
- Look at `git status`. The rebase does not start with uncommitted changes to tracked files. Commit those this session made, when they make a commit that can stand; otherwise make a temporary commit and take it back afterwards with `git reset HEAD^`. If some are not this session's, stop and ask. Do not stash: the stash is shared by every worktree.
- If others commit to the branch, or a review is under way on its PR, say that a rebase rewrites its commits, and ask before going on.
- Stop a dev server or a watcher this session started, if files changing under it would break it, and start it again at the end.

## 2. Pull

Run `git pull-main` from the worktree. In the main checkout itself it only fast-forwards main.

- Conflict: read both sides and what the commit from main was for (`git log -p <old>..origin/main -- <file>`). Resolve it when keeping the intent of both is clear, `git add` the file and run `GIT_EDITOR=true git rebase --continue`. When the two sides want different things, ask the user, with the two and a recommendation. `git rebase --abort` goes back to the start.
- It says it could not fast-forward main in the main worktree: the branch may be up to date all the same. Report the message and leave the main worktree as it is.
- It says main and origin/main have diverged: report it. Do not reset or force anything.
- The alias is missing: say so. Do not replace it with other commands silently.

## 3. After

- Look at what came in: `git log --oneline <old>..origin/main` (`main` instead when local main is ahead), and the diff of the files this work touches or depends on. A change can break the work without a conflict: a renamed function, a new rule, a new check.
- Run the repository's checks when anything came in, those that cover this work at least. Fix what the new main broke in this branch.
- A branch pushed before now needs `git push --force-with-lease`, and the command says so. Push only when the user asked for a push in this request.

## 4. Report

A few lines, then go on with the rest of the request if there is one:

- What came in, by what it changes for this work rather than commit by commit. When nothing did, say the branch was already up to date.
- Conflicts, and how each was resolved.
- What the checks showed, and whether a force-push is left to do.
