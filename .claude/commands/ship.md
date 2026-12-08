---
name: ship
description: Ship the current feature branch to main — runs the wrapup flow, pushes the branch, opens or updates the PR, hands it to the hive's merger (which merges it once it passes review and every check; never merge by hand), and cleans up the local branch after the merge. Trigger whenever the user says "ship it", "ship the branch", "ship the PR", "wrapup, pr, merge", "wrapup pr merge clean", or any phrasing that strings together wrapup → PR → merge → cleanup. Do NOT trigger on just "merge" or just "wrapup" alone — those have their own commands.
---

You are shipping the current feature branch to main. This is a 5-stage flow: pre-flight → wrapup → PR → hand over to the merger → cleanup. Take safe actions automatically; pause and ask if anything looks off. Never bypass the wrapup — its checks (CHANGELOG, VERSION, idea issues, content stats) are what keep the docs in sync with what's actually shipping.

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

Wrapup typically produces edits (a changelog.d fragment, README content stats refresh). If those edits are uncommitted at the end of wrapup, you'll commit them in Stage 2 — wrapup does NOT commit by itself.

## Stage 2 — Commit pending edits + push

After wrapup, check the working tree:

```bash
git status
```

If there are uncommitted changes from wrapup, commit them. Group them under a single commit unless the changes are substantively different from each other:

- Pure doc / version updates from wrapup: commit message like `docs: wrapup updates (changelog fragment, content stats)` or roll them into the most recent feature commit via a separate commit (NOT `--amend` — keep commit history honest).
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

**If a PR exists and is OPEN:** Refresh its body (`gh pr edit <num> --body "$(cat <<'EOF' ... EOF)"`) so it reflects the final changelog fragment. If the PR title is significantly off from the final scope of the branch, update it too. Don't churn — only update if the change matters.

**If a PR exists and is CLOSED or MERGED:** Stop and ask the user. Either they meant to reopen, or this branch has already shipped and we shouldn't be here.

Report the PR URL to the user.

## Stage 4 — Hand over to the merger

Never run `gh pr merge`. The hive's merger merges the PR once it passes review (`review-passed`, no `review-blocked`) and every check is green. Your part is to keep it mergeable:

```bash
gh pr view <num> --json mergeable,mergeStateStatus,statusCheckRollup,labels
```

- **Checks red:** fix the failure on the branch and push.
- **`review-blocked`:** fix what the review found, push, and say in a PR comment what you fixed.
- **`BEHIND` / `DIRTY`, or an `[INTEGRATOR]` comment asking for a rebase:** bring in `origin/main`, resolve conflicts, re-run the tests and boot check, and push. If a conflict is unclear, stop and ask.
- **Otherwise:** nothing to do; the merger merges it.

## Stage 5 — Local cleanup (after the merger has merged it)

Once `gh pr view <num> --json state` says `MERGED`, switch back to main, pull the merge commit, and delete the local feature branch (the merger deletes the remote branch):

```bash
git checkout main
git pull
git branch -d <branch>
```

If `git branch -d` fails with "branch not fully merged", tell the user before running `git branch -D` — that's a destructive op and warrants a one-line confirmation.

After cleanup, verify:

```bash
git log --oneline -3
git branch -a
```

The top commit should be the merge commit of the PR. The feature branch should be gone from both local and `remotes/origin/`.

## Stage 6 — Final report

One short message back to the user with:

- ✅ **Shipped:** `<branch>` → main as commit `<sha>` ([#<PR>](url)), merged by the hive's merger
- ✅ **Cleanup:** feature branch deleted (local + remote), on main, up to date
- Optional ⚠️ line if there's anything carried over (e.g. content stats noted a discrepancy that's been flagged but not fixed).

End with one line: "Shipped. On main, clean."
