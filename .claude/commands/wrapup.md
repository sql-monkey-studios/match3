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

## Step 5 — README.md

Quickly read `README.md`. If it's a placeholder or clearly out of date with the current game state, flag it. Don't rewrite it automatically — just note it needs attention if so.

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
