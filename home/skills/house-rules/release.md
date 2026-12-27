# Release v0.1.0 with tagpr

Start only after the user has said to release. Follow the steps in order.

tagpr writes `CHANGELOG.md` from the titles of merged PRs. v0.1.0 has none, since its changes were landed, so its notes are written by hand. tagpr also makes the branch of the release PR again at every push to main, and anything added to it by hand is lost. That is why the notes go in right before the merge.

## Before

- `CHANGELOG.md` is in main, with only the line `# Changelog`.
- The secrets the release needs are registered. The user does this; `.goreleaser.yaml` and the release workflow name them.
- The notes are written in the plan as `03-release-v0.1.0.md`, in English, and the user has read them:
  - One sentence on what the product does, then three to five `###` headings with one line for each thing it can do, seen by the person who uses it.
  - No internals, fixed bugs or PR numbers, and no heading with the version, which tagpr writes.
- The user has tried it where it will be used.

## Steps

1. Check that nothing is left to land and that CI on main passes.
2. Put the label `tagpr:minor` on the release PR, which makes 0.0.0 into 0.1.0. tagpr reads it at the next push to main.
3. Remove the note in the README that it is not released yet. Have the change reviewed, and land and push it.
4. Wait for tagpr. Check that the PR's title, the version file and `CHANGELOG.md` say 0.1.0.
5. From here on push nothing to main. Check the PR's branch out in a worktree of its own, and add the notes:

   ```sh
   python3 -I <this skill's directory>/scripts/release-changelog.py CHANGELOG.md <plan directory>/03-release-v0.1.0.md v0.1.0
   git diff   # right below the heading of the version?
   ```

   Commit with a message that does not mention the plan, and push to the PR's branch. If the script finds no heading of v0.1.0, the version is not 0.1.0 yet: go back to step 2.
6. Read the PR's diff again, see that its checks pass, and merge it as soon as the user agrees. If main was pushed to in between, the notes are gone: do step 5 again.
7. Wait until the release workflow has finished.
8. Put the same notes at the top of the release's body with `gh release edit v0.1.0 --notes-file <file>`. Keep the Full Changelog line. If the section on installing is missing, add it: GoReleaser can leave its footer out when tagpr has already written the draft.
9. Check what was published, in each place that was agreed: the attestation (`gh attestation verify`), the version each package prints, and the notes the product itself shows, if it does.
10. Move the lasting rules into AGENTS.md (SKILL.md, "Which rule wins"), as the first PR, and update the plan. From now on every change is a PR.
