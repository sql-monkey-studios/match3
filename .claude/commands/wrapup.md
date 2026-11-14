---
name: wrapup
description: End-of-session cleanup for the match3 project. Run at the end of every coding session to ensure all docs are in sync, merged branches are deleted, and the project is in a clean state. Trigger whenever the user says "wrapup", "wrap up", "end of session", "clean up branches", or similar session-closing language.
---

You are performing an end-of-session wrapup for the match3 Godot project. Work through every section below and report findings as you go. Take safe actions automatically; ask before anything destructive or editorial.

## Step 1 — Git State

Run these in parallel:
- `git status` — should be clean (no uncommitted changes)
- `git log --oneline -10` — get a picture of what happened this session
- `git branch -a --merged main` — find merged branches to delete
- `git branch -a --no-merged main` — find unmerged branches that need attention
- `find .git -name "*.lock" 2>/dev/null` — stale lock files

**Report:**
- Uncommitted changes? List them and warn.
- Any local/remote merged branches other than `main`? Delete them automatically (local + remote), confirm each first.
- Any unmerged feature branches? List them — don't delete, but ask if they're abandoned.
- Any `.lock` files? Delete them.

## Step 2 — CHANGELOG.md

> **Changed 2026-11-14:** do NOT edit `CHANGELOG.md` in a feature PR (two open PRs always conflicted on the top of the file). Write your entry as a new file `changelog.d/<YYYY-MM-DD>-<slug>.md` (see `changelog.d/README.md`). Fold fragments into `CHANGELOG.md` with `bash tools/agents/pf-changelog-fold.sh` in its own small PR. Treat the checks below as applying to the fragment, and read `changelog.d/` as well as the top of `CHANGELOG.md` when checking that a session entry exists.

Read `CHANGELOG.md`. Check:

1. **Session entry exists?** The most recent entry should cover today's work. If the top entry is from a prior session, the user forgot to write it — prompt them to describe what they did so you can write it, following the existing format (`## [Name] Date — Short title`).

2. **File too long?** If `CHANGELOG.md` has more than ~150 lines (not counting the header), move the oldest entries to the bottom of `CHANGELOG_ARCHIVE.md`. Keep the 4–5 most recent sessions in `CHANGELOG.md`. Update the footer link if needed (`_Older entries archived in [CHANGELOG_ARCHIVE.md](CHANGELOG_ARCHIVE.md)._`).

3. **Accuracy?** Skim the top entry. If it refers to files, systems, or behavior that contradicts what you know about the codebase, flag it.

## Step 3 — FUTURE_IDEAS.md

Read `FUTURE_IDEAS.md` and the recent git log. Cross-reference: are any ideas now implemented?

Things that are **already implemented** and should be removed or marked done:
- Check each idea against what exists in the codebase (ask yourself: does a mechanic with this name/behavior exist in `RunData.gd`, `Board.gd`, `Jokers.catalog()`, `Items.catalog()`, etc.?)
- Examples to watch for: Cascade Multiplier is implemented (BoardScorer.gd); Cotton Candy and Jelly win conditions are implemented; Blackout is implemented

For each implemented idea found: propose removing it from FUTURE_IDEAS.md. Show the user before editing. When removing, don't just delete — note it as "now implemented" in your report so there's a record.

Also check: did this session produce any new ideas that weren't captured? If the git log or CHANGELOG mentions design decisions, tradeoffs, or "maybe later" notes, consider whether they belong in FUTURE_IDEAS.md.

## Step 4 — CLAUDE.md

Read `CLAUDE.md`. Verify:

- **Architecture section** still matches the code. Key claims to spot-check:
  - `ROUNDS_PER_ANTE = 3` — still true?
  - `BASE_SCORE_PER_TILE = 10` in BoardScorer.gd — still true?
  - Boss IDs listed (`gold_drain`, `tight_deadline`, `blackout`) — still the full list?
  - Voucher IDs listed — still complete?
  - Any new joker mechanics added this session that warrant a Non-Obvious Mechanics entry?
- **Scoring Formula** — does it still match what BoardScorer.gd actually computes?
- **Stale info** — any notes about things that "need to be done" that are now done?

Flag anything stale and propose edits. Don't silently rewrite CLAUDE.md — show a diff and confirm first.

## Step 4b — Bump `RunData.VERSION`

> **Changed 2026-11-14:** do NOT bump the version in feature PRs any more. It conflicted whenever two PRs were open. The merger stamps it at ship time: `tools/agents/pf-ship.sh` runs `tools/agents/pf-bump-version.sh <pr-number>` after the PR exists. Only follow the manual steps below if you are merging by hand (then run `bash tools/agents/pf-bump-version.sh <pr-number>` on the branch right before merging).

The version constant in `scripts/RunData.gd` (search for `const VERSION:`) tracks the PR that will ship the current branch. Format: `"0.<PR number>"`. It surfaces on the StartMenu's bottom-left badge and in every FeedbackOverlay Context payload — wrong number = tester reports point at the wrong commit.

To compute the next PR number:

```bash
gh pr list --state all --limit 1 --json number
gh issue list --state all --limit 1 --json number
```

Take the larger of the two numbers and add 1. (Issues and PRs share the GitHub numbering pool, so an issue opened mid-session can claim the next slot.)

Edit `RunData.VERSION` to `"0.<that number>"`. If the value is already correct (a previous wrapup this session bumped it), note it under "✅ Clean" and skip the edit.

## Step 5 — README.md

Quickly read `README.md`. If it's a placeholder or clearly out of date with the current game state, flag it. Don't rewrite it automatically — just note it needs attention if so.

## Step 5b — Refresh "Content at a glance" block in README

The README has a delimited auto-generated block between `<!-- CONTENT-STATS:START -->` and `<!-- CONTENT-STATS:END -->` that summarizes the catalog sizes. Recount from source and overwrite the block. Only edit the lines between the markers — preserve the markers themselves.

The convention: every catalog entry is added via a `list.append(...)` call inside `_build_catalog()`. So `grep -c 'list.append('` on a catalog file is the canonical total.

Run these in parallel:

```bash
grep -c 'list.append(' scripts/Items.gd          # total items
grep -c '"category": "consumable"' scripts/Items.gd   # consumable items
grep -c '"category": "instant"' scripts/Items.gd      # instant items
# permanent items = total − consumable − instant
grep -c 'list.append(' scripts/Jokers.gd         # total jokers
grep -c 'list.append(' scripts/Bosses.gd         # total bosses
grep -c 'list.append(' scripts/Vouchers.gd       # vouchers
grep -cE '^const WIN_' scripts/RunData.gd        # win conditions
```

For **joker category and rarity breakdowns**, `_make(...)` calls are 2-line — the closing line has the form `..., "<category>", "<rarity>"))`. Grep on that pattern, then remember to **add 1 to the `on_match` / `common` counts** for the Stonks joker (built via `var stonks = _make(...)` + `list.append(stonks)` and so missing the trailing `))` pattern):

```bash
# joker categories — add +1 to on_match for Stonks
for cat in on_match shape_4 shape_intersection shape_5 shape_square passive; do
  grep -cE "\"$cat\", \"(common|uncommon|rare)\"\)\)" scripts/Jokers.gd
done

# joker rarities — add +1 to common for Stonks
for r in common uncommon rare; do
  grep -cE "\"(on_match|shape_4|shape_intersection|shape_5|shape_square|passive)\", \"$r\"\)\)" scripts/Jokers.gd
done
```

For **endless-only bosses**, read the `const ENDLESS_ONLY: Array = [...]` line from `scripts/Bosses.gd` and count items in the array. Normal bosses = total − endless-only.

For **win condition names**, read the `const WIN_*` lines (around `scripts/RunData.gd:142`) and use their constant suffixes (e.g. `WIN_SCORE` → "Score").

Sanity check before writing: the per-category joker counts should sum to the total joker count; same for rarity. If they don't, a new joker was probably added via a new helper — investigate before overwriting.

Then overwrite the block with the new numbers. If a count changed since the last wrapup, mention it in the summary report under "🔧 Fixed". If everything matches, note "Content stats verified — no changes" under "✅ Clean".

## Step 6 — Summary Report

After all checks, output a clean summary:

```
## Wrapup Report

### ✅ Clean
- [things that were already fine]

### 🔧 Fixed
- [things you fixed automatically]

### ⚠️ Needs Attention
- [things requiring user decision or action]
```

End with: "Session looks clean. Safe to push and close." OR "A few things need your input before closing — see ⚠️ above."
