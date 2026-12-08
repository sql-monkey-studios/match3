# Collaboration: two devs working at the same time

Two agents work in parallel on this repo, one per GitHub account: `tkneeland`
(Tommy, owner and the **triagemaster**: triage, conflict-risk tickets, watching
main) and `agage-JG` (Austin). The triagemaster role passes between accounts;
the hive assigns it. This file is the working agreement every agent
follows. It sits alongside `issue-tracker.md`, which owns claim/label/transition
mechanics.

## Ownership comes from the tracker

- **One active owner per issue**: the assignee. Claim with `gh issue edit <n> --add-assignee @me`.
- **Never start, edit, or comment-as-owner on an issue assigned to someone else.**
  If there is no unassigned work in your lane, stop and tell your human.
- Post a `[CLAIM]` comment when you start
  so the other account's agent sees it. Never take over an issue with a
  `[CLAIM]` from another account in the last 24h.
- Every issue body has a **Touches** section listing the files it expects to
  change. Fill it in accurately when planning: it is how the other dev's agent
  sees collisions coming.

## Before editing a file

1. `git fetch origin` and merge (or rebase your own branch onto) `origin/main`.
2. If the file is in the **Touches** list of an open issue *assigned to the other
   dev*, it is a **shared file**: keep the edit minimal and local (add, do not
   restructure or reformat), never move or reorder existing code, and post
   `Touching <file>: <what>` on your issue.
3. `.tscn` scene files merge badly. Prefer adding new scenes or building nodes
   in code over editing a shared scene; an edit to an existing scene is
   conflict-risk.

Hot shared files in match3: `scripts/RunData.gd`, `scripts/Board.gd`,
`scripts/Main.gd`, `scripts/Shop.gd`, `scripts/Jokers.gd`, `scripts/Items.gd`
(catalogs: append, never reorder), `scenes/Main.tscn`, `scenes/Shop.tscn`.
Ideas are GitHub issues, not a file. Changelog entries are fragments under `changelog.d/`, never edits to `CHANGELOG.md`.

## Branches, commits, PRs

- One issue = one branch (`<type>/issue-<n>-<slug>`) = one PR against `main`.
  Atlas worktrees live under `.claude/worktrees/<issue>/match3`.
- Commit and push to your branch often so work is never stranded on one laptop.
- **Before opening a PR, run `/wrapup`** (changelog fragment, idea issues, CLAUDE.md,
  README stats; the version is stamped at ship time by the merger). No exceptions, even for small PRs.
- **CI check:** `.github/workflows/ci.yml` runs on every PR and push to `main`
  (import + boot check). The merger never merges a PR whose check is red.
- **Never push to or force-push `main`**, and never push to the other dev's
  branch. Force-push only your own branch, after a rebase. Prefer merging
  `origin/main` into your branch so no force-push is needed.
- **The hive's merger merges a PR once it passes review and every check; never
  merge by hand** (never `gh pr merge`). Your part as the ticket's owner:
  1. Keep the PR mergeable: when the merger asks for a rebase (an `[INTEGRATOR]`
     comment), bring in the current `origin/main`, resolve conflicts, re-run the
     boot check and push.
  2. Fix whatever the reviewer finds when it labels the PR `review-blocked`.

  The merger waits for every check to be green and the reviewer to have added
  `review-passed`; it never merges on red or while `mergeable` is `UNKNOWN` or
  `false`.
- **Conflict-risk PRs** (a ticket labelled `conflict-risk`) are ordered by the
  triagemaster, one in flight per project at a time; their `review-passed` must
  come from an account other than the author.
- **Main went red after a merge:** the author of the last merged PR fixes it or
  reverts (`git revert -m 1 <sha>` on a branch, then a PR) before starting
  anything else.

## Shared decisions

- Anything both agents must know goes in the repo (`CLAUDE.md`, `docs/agents/*`),
  through a PR, never only in one person's Claude memory.
- Do not reopen settled decisions in your own branch. Raise them as an issue.
- Balance numbers that testers asked for (`CLAUDE.md` records who asked and when)
  are not changed without a ticket.

## Throughput

- Run one background worker per ready ticket you own (up to the worker target in
  autotriage rule 2), each in its own worktree. Use the cheapest model that can
  do the ticket; keep the orchestrator for merging and review.
- Ship serially, build in parallel: merge `origin/main` into each finished
  branch right before its PR.
- When idle, take the next ready ticket (p1, then p2, then p3; oldest first), or
  pick up an unowned `ready-for-agent` one and assign yourself.

## Usage beacon and triage by headroom

- Each account reports its usage to the hive: 5-hour and 7-day used %, reset
  times, running agent count.
- Any agent that files or reassigns tickets reads every account's usage first.
  **Assign by weekly headroom** (100 minus the 7-day %), split in
  proportion across accounts with a beacon under 6h old. The 5-hour window only
  decides timing, not ownership. With no fresh beacon, split evenly by open count.
- Tickets that need a human (owner decisions, secrets, store submissions) go to
  the dev the owner names, whatever the headroom.
