---
name: ship
description: Ship the current feature branch to main — runs the wrapup flow, pushes the branch, opens or updates the PR, merges it (merge commit, pickfight rules: needs CI green and review-passed), and cleans up local + remote branches. Trigger whenever the user says "ship it", "ship the branch", "ship the PR", "wrapup, pr, merge", "wrapup pr merge clean", or any phrasing that strings together wrapup → PR → merge → cleanup. Do NOT trigger on just "merge" or just "wrapup" alone — those have their own commands.
---

You are shipping the current feature branch to main. This is a 5-stage flow: pre-flight → wrapup → PR → merge → cleanup. Take safe actions automatically; pause and ask if anything looks off. Never bypass the wrapup — its checks (CHANGELOG, VERSION, FUTURE_IDEAS, content stats) are what keep the docs in sync with what's actually shipping.

## Stage 0 — Pre-flight

Confirm we're on a feature branch, not on `main`.

```bash
git rev-parse --abbrev-ref HEAD
```

If the answer is `main`, stop. Tell the user there's nothing to ship — they probably meant `/wrapup` only, or they forgot to switch branches.

Capture the branch name into a variable for the rest of the flow.

## Stage 1 — Wrapup

Run the `/wrapup` command (see `.claude/commands/wrapup.md`). Don't substitute your own version of the checks — defer to that command's protocol so the same invariants are enforced no matter how the session ends.

The wrapup may surface a `⚠️ Needs Attention` section. If it does, STOP. Report what needs attention and ask the user how to proceed. Do not ship through unresolved issues (stale docs, missing CHANGELOG entry, content stats mismatch, etc.).

Wrapup typically produces edits (CHANGELOG addition, VERSION bump, README content stats refresh, FUTURE_IDEAS pruning). If those edits are uncommitted at the end of wrapup, you'll commit them in Stage 2 — wrapup does NOT commit by itself.

## Stage 2 — Commit pending edits + push

After wrapup, check the working tree:

```bash
git status
```

If there are uncommitted changes from wrapup, commit them. Group them under a single commit unless the changes are substantively different from each other:

- Pure doc / version updates from wrapup: commit message like `docs: wrapup updates (CHANGELOG, VERSION, content stats)` or roll them into the most recent feature commit via a separate commit (NOT `--amend` — keep commit history honest).
- If the wrapup turned up a code change that needed fixing (e.g. a stale Non-Obvious Mechanics blurb pointed at a renamed function), use a more specific message.

Then push the branch:

```bash
git push -u origin <branch>
```

If the push is rejected (e.g. the branch tracks a remote that has diverged), STOP and ask the user. Don't force-push without explicit confirmation.

## Stage 3 — PR (create or update)

Check whether a PR already exists for this branch:

```bash
gh pr list --head <branch> --json number,state,url
```

**If no PR exists:** Open one with `gh pr create`. Use the format established by recent PRs ([match3#67](https://github.com/tkneeland/match3/pull/67), [match3#68](https://github.com/tkneeland/match3/pull/68) are good templates):
- Title: conventional-commit prefix (`feat:`, `fix:`, `docs:`, `refactor:`) followed by a short imperative description. Under 70 chars.
- Body: `## Summary` paragraph, optional `## Commits` list if there are 3+ commits worth highlighting, optional `## Test plan` checklist, ending with the Claude Code attribution footer.

Use a HEREDOC to pass the body to `gh pr create --body` so multiline formatting survives.

**If a PR exists and is OPEN:** Refresh its body (`gh pr edit <num> --body "$(cat <<'EOF' ... EOF)"`) so it reflects the final CHANGELOG entry. If the PR title is significantly off from the final scope of the branch, update it too. Don't churn — only update if the change matters.

**If a PR exists and is CLOSED or MERGED:** Stop and ask the user. Either they meant to reopen, or this branch has already shipped and we shouldn't be here.

Report the PR URL to the user.

## Stage 4 — Merge

Fetch latest main and check the PR's mergeable state:

```bash
git fetch origin
gh pr view <num> --json mergeable,mergeStateStatus,statusCheckRollup
```

Decision matrix on `mergeStateStatus`:

- **`CLEAN`**: proceed once the PR carries `review-passed`. **`UNSTABLE`**: checks are still running or failed: wait for `ci` to go green, never merge on red or pending.
- **`BLOCKED`**: required review or check is missing. Report what's missing and ask the user how to proceed.
- **`BEHIND`**: branch is behind main. Run `git pull --rebase origin main`, push, re-check. If conflicts during rebase, stop and ask.
- **`DIRTY`**: merge conflict with main. Stop. Show the user `gh pr view <num>` and ask whether to rebase, merge main in, or abandon. Don't silently resolve conflicts.
- **`UNKNOWN`**: GitHub hasn't computed it yet. Wait a few seconds and re-query once before falling back to asking the user.

When the state is acceptable, merge (not squash) with `--delete-branch` (deletes the remote branch as part of the merge):

```bash
gh pr merge <num> --merge --delete-branch
```

## Stage 5 — Local cleanup

Switch back to main, pull the merge commit, and delete the local feature branch:

```bash
git checkout main
git pull
git branch -d <branch>
```

If `git branch -d` fails with "branch not fully merged", tell the user before running `git branch -D` — that's a destructive op and warrants a one-line confirmation even though it's standard practice after a squash merge.

After cleanup, verify:

```bash
git log --oneline -3
git branch -a
```

The top commit should be the merge commit of the PR. The feature branch should be gone from both local and `remotes/origin/`.

## Stage 6 — Final report

One short message back to the user with:

- ✅ **Shipped:** `<branch>` → main as commit `<sha>` ([#<PR>](url))
- ✅ **Cleanup:** feature branch deleted (local + remote), on main, up to date
- Optional ⚠️ line if there's anything carried over (e.g. content stats noted a discrepancy that's been flagged but not fixed).

End with one line: "Shipped. On main, clean."
