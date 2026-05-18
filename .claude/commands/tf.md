---
name: tf
description: Pull the tester feedback Google Sheet, triage each unaddressed row via multiple-choice prompts, then implement the chosen fixes as a batch. Trigger whenever the user says "/tf", "tester feedback", "check feedback", "process feedback", "playtest feedback", or similar.
---

You are processing tester feedback from the Google Sheet pipeline. Work through every step in order. Use `AskUserQuestion` for each row so Tommy can triage quickly — don't try to decide for him.

## Step 1 — Pull the sheet

Read the memory file at `/Users/tkneeland/.claude/projects/-Users-tkneeland-Desktop-godotProjects-match3/memory/reference_feedback_sheet.md` and note the `last_processed_timestamp` value at the bottom — that is the cutoff. You'll need it for filtering and you'll need to update it later.

Then curl the CSV:

```bash
curl -sL "https://docs.google.com/spreadsheets/d/1LIVgA5NbfddC_80U1VBySknva5twtcsSResYzR2W9Rg/export?format=csv"
```

Columns: `Timestamp, Feedback, Type, Your name (optional), Context, Dev notes, Resolved?, Resolution notes`. The `Context` column is a multiline plaintext snapshot of run state (Build / Scene / Ante / Gold / Jokers / Items / etc.) — quote-escaped in the CSV. `Dev notes` is a human-authored annotation column (Austin or Tommy edits it in the sheet to leave commentary on a row before triage). `Resolved?` is TRUE/FALSE — flipped to TRUE by Step 8.5 after a fix ships. `Resolution notes` is the short per-row description of what shipped (written by Step 8.5 in parallel with the `Resolved?` flip). **Do not treat `Resolved?` as the primary filter** — pre-existing rows were not backfilled. Keep using the `last_processed_timestamp` cutoff as the source of truth for "what's new."

## Step 2 — Filter

Build the working list:

1. **Drop rows at or before** `last_processed_timestamp`. The sheet timestamp format is `M/D/YYYY H:MM:SS` — compare as datetime, not string.
2. **Drop test/junk rows** — `Feedback` containing "test", "pipeline", "delete this row", "ignore this", or that is empty / whitespace.
3. **Sort ascending by timestamp** so triage proceeds in submission order.

Report the count: "Found N new rows since {cutoff}, M after junk filter."

If M is 0, stop here and say so — no PR needed.

## Step 3 — Pre-triage scan

Before prompting, read each remaining row carefully and for each one decide:

- **What is the player actually asking for?** Bug report, balance complaint, feature request, UX nit, confusion (= docs/tooltip problem)?
- **Read the `Dev notes` column.** Any commentary there is Austin or Tommy talking to themselves about the row — agreement, alternate suggestions, "this might be a dupe of X". Let it shape your proposal; if Dev notes explicitly resolve the row (e.g. "won't fix" or "already done"), call that out in the prompt and bias toward Skip.
- **Is this already fixed or in flight?** Check `CHANGELOG.md` (top 2 entries) and `git log --oneline -20`.
- **What would the fix look like?** Identify the likely file(s) — `Board.gd`, `RunData.gd`, `Jokers.gd`, `Items.gd`, a scene, a tooltip string, etc. Don't write code yet — just know where it lives.
- **Build version drift:** the `Build:` line in the Context column tells you which PR the player was on. If it's several versions behind a fix that's already merged, the row is probably stale — flag that in the prompt.

This pre-work means each triage prompt to Tommy is concrete ("change X in Y from A to B"), not open-ended.

## Step 4 — Triage each row

For each row, in order, call `AskUserQuestion` with:

- **question:** Quote the feedback verbatim (truncate to ~200 chars if huge), include the timestamp and the player's name if given, then state your proposed implementation in one sentence. Mention any stale-build or already-fixed observations.
- **header:** A short label like "Row 3/7" or the topic ("Joker balance", "Boss bug").
- **options (typically 4):**
  1. **Implement as proposed** — your suggestion goes in this batch.
  2. **Implement with changes** — Tommy will describe the modification in the follow-up.
  3. **Log to FUTURE_IDEAS.md** — not for this batch, but worth keeping.
  4. **Skip** — stale, disagree, already done, or junk that slipped through the filter.

If the row is ambiguous or you genuinely don't have a proposal, drop option 1 and replace it with **"Discuss before deciding"** so Tommy can talk it through.

Track Tommy's answer for each row in a running list — id, timestamp, choice, and any inline notes he typed via "Other". Do NOT start writing code mid-triage; finish the whole list first.

## Step 5 — Confirm the batch

Print a summary table before any edits:

```
Row  Timestamp           Topic                                    Action
1    5/16/2026 09:12     Cascade Bonus tooltip wrong              Implement
2    5/16/2026 10:01     Blackout boss too punishing at ante 1    Implement (modified)
3    5/16/2026 11:44     Add Joker-Polish-style item              FUTURE_IDEAS
4    5/16/2026 12:30     Rainbow target unwinnable on Blackout    Skip — already fixed in #62
...
```

Ask Tommy to confirm before proceeding. If he wants to change any row, re-prompt just that row.

## Step 6 — Create the branch

```bash
git checkout -b feature/tester-feedback-$(date +%Y-%m-%d)
```

If a branch with the same date already exists, append `-2`, `-3`, etc. Don't reuse it.

## Step 7 — Implement

Work through the "Implement" rows one at a time. For each:

- Make the code change. Follow `CLAUDE.md` architecture rules — RunData is the source of truth, JokerHud is the slot widget, catalogs are memoized, etc.
- If the change adds a new joker / item / boss / voucher, follow the synergy-check step from `/new-feature` even though this isn't a new-feature flow.
- If a change introduces non-obvious behavior, add a Non-Obvious Mechanics blurb to `CLAUDE.md`.
- For "Implement with changes" rows, use Tommy's modification from the AskUserQuestion follow-up, not your original proposal.
- **Capture a resolution note as you go.** One short line (under ~120 chars) per actioned row, written like a CHANGELOG bullet. Examples: `"Capped Compound Sweetness multiplier at wave 5"`, `"Reworded Cascade Bonus tooltip to mention depth scaling"`, `"Ante-gated Wave Score to ante 4+"`. These get written back to the sheet's `Resolution notes` column in Step 8.5 and aggregated into the CHANGELOG entry in Step 9. Keep a running `{timestamp: resolution}` map alongside the action list.

Append rows marked **FUTURE_IDEAS** to `FUTURE_IDEAS.md` under the right section — one bullet per idea, with the player's wording quoted if it's pithy. Don't paraphrase into corporate-speak.

## Step 8 — Update the memory cutoff

Edit `/Users/tkneeland/.claude/projects/-Users-tkneeland-Desktop-godotProjects-match3/memory/reference_feedback_sheet.md` and set:

```
**last_processed_timestamp:** `<timestamp of the newest row in the batch>`
```

The cutoff advances to the newest row regardless of whether it was actioned or skipped — junk and "Skip" rows still count as processed. Format matches the sheet literally (`M/D/YYYY H:MM:SS`).

## Step 8.5 — Mark resolved rows in the sheet

Build an `updates` array for every row in this batch that was actioned — i.e. choices **Implement** or **Implement with changes**. Each entry is `{timestamp, resolution}` where `resolution` is the per-row note captured in Step 7. Rows that went to **FUTURE_IDEAS** or **Skip** are NOT included; the cutoff alone is enough for those.

Read the `Mark-resolved endpoint` URL from `reference_feedback_sheet.md`. If the endpoint URL is missing or marked `not deployed`, skip this step and tell Tommy the write-back didn't run — the cutoff still advances, so nothing is lost.

POST the batch:

```bash
curl -sL -X POST "$ENDPOINT_URL" \
  -H 'Content-Type: text/plain' \
  --data '{"updates":[
    {"timestamp":"5/18/2026 13:56:01","resolution":"Reworded Cascade Bonus tooltip to mention depth scaling"},
    {"timestamp":"5/18/2026 14:04:10","resolution":"Ante-gated Wave Score to ante 4+"}
  ]}'
```

**The POST response will be a junk HTML 404 page from Drive — ignore it.** Apps Script's anonymous-POST flow has a quirk where the redirect target returns a generic Drive 404 even though `doPost` already executed server-side. The side effect (flipping `Resolved?` to TRUE and writing the resolution note) succeeds anyway.

To verify the writes landed, re-pull the CSV with a cache-buster query param (the export endpoint aggressively caches and will return stale data without one) and confirm each timestamp in the batch shows `Resolved?` = TRUE and the resolution note appears in `Resolution notes`:

```bash
curl -sL "https://docs.google.com/spreadsheets/d/1LIVgA5NbfddC_80U1VBySknva5twtcsSResYzR2W9Rg/export?format=csv&_=$(date +%s)"
```

If any actioned timestamp is still FALSE in the re-pulled CSV (with cache-buster), surface it to Tommy — most likely a timestamp format drift (the script formats `Date` objects as `M/d/yyyy H:mm:ss` matching the sheet's display format, but a manually-edited row could break this). For deeper diagnosis the script logs every POST's parsed body, detected columns, and write attempts — read the last execution with `curl -sL "$ENDPOINT_URL?debug=1"`.

## Step 9 — CHANGELOG entry

Add a `## [Tommy] YYYY-MM-DD — Tester feedback batch through {newest timestamp}` entry to the top of `CHANGELOG.md`. List each actioned fix as a bullet. Mention the timestamp range covered so the cutoff is recoverable from git history if the memory file is ever wiped.

## Step 10 — Wrapup + PR

Run `/wrapup` (it bumps `RunData.VERSION`, refreshes the README content stats, checks for stale docs, etc.).

Then open the PR:

```bash
git push -u origin <branch>
gh pr create --title "fix: tester feedback batch through <newest timestamp>" --body "<see PR #62 for the format>"
```

The PR body should list each fix as a bullet under `## Fixes`, with a one-line `## Test plan` per actionable fix. Reference PR [apps#62](https://github.com/tkneeland/match3/pull/62) as the template if Tommy hasn't seen the format before.

Return the PR URL when done.
