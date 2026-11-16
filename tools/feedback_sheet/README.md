# Tester Feedback Pipeline

> **PAUSED 2026-11-16.** `FeedbackOverlay.FEEDBACK_ENABLED` is `false`, so the in-game button no longer posts to the Form, and `/tf` is on hold until feedback is rebuilt around Discord (pickfight-style). Existing sheet rows are kept as-is. Set the flag back to `true` to restore this pipeline.

The in-game `FeedbackOverlay` POSTs to a Google Form which writes rows to a Google Sheet. `/tf` reads the sheet via CSV export, triages new rows with the developer, implements fixes as a batch PR, then writes resolution notes back to the sheet via the Apps Script web app in this directory.

This file is the canonical reference for URLs, endpoint, payload shape, and gotchas — `/tf` reads from here so both Tommy and Austin's Claudes have the same source of truth. Per-developer state (the `last_processed_timestamp` cutoff) lives in each Claude's own auto-memory, not here.

## URLs

- **Form (edit view):** https://docs.google.com/forms/d/1h0RP8OLXot70WE7seiPLbgQagnpdkVkhFZTP4HcjOnA/edit
- **Sheet (responses):** https://docs.google.com/spreadsheets/d/1LIVgA5NbfddC_80U1VBySknva5twtcsSResYzR2W9Rg/edit
- **CSV export** (no auth — sheet is Anyone with link → Viewer):
  ```
  https://docs.google.com/spreadsheets/d/1LIVgA5NbfddC_80U1VBySknva5twtcsSResYzR2W9Rg/export?format=csv
  ```
- **Form POST endpoint** (used by `FeedbackOverlay` to submit new rows):
  ```
  https://docs.google.com/forms/d/e/1FAIpQLSfUChaKNWromZdVw1rLmyrH2E02oAApk5xlWLGqJ4I_XFRskA/formResponse
  ```
  Entry IDs: `entry.1686804` (Feedback), `entry.1366345654` (Type), `entry.1616798117` (Name), `entry.1179478470` (Context).
- **Mark-resolved endpoint** (Apps Script web app, used by `/tf` Step 8.5):
  ```
  https://script.google.com/macros/s/AKfycbymn8K15OwGSWzpF0vqV3tz250IfRmlYZ8wZeN0WVPT0uc7h1VA7dTpXEy7pvAta8p4ow/exec
  ```
  Source: `mark_resolved.gs` in this directory. Deployed as Anyone-anonymous web app, executes as Tommy. The deployment URL stays stable across redeploys (new versions of the same deployment).

> **Security note:** The Mark-resolved endpoint is effectively a credential — anyone with the URL can flip `Resolved?` flags and write `Resolution notes`. The repo is private so committing it here is acceptable; do not paste this URL into public PRs, screenshots, or external issue trackers. If the URL ever leaks, regenerate via Apps Script → Deploy → Manage deployments → New deployment (and update this file).

## Sheet columns

```
Timestamp, Feedback, Type, Your name (optional), Context, Dev notes, Resolved?, Resolution notes
```

- **Context** — multiline plaintext snapshot from the in-game `FeedbackOverlay`: Build, Scene, Ante/Round, Gold/Swaps, Win condition + progress, Boss, Jokers, Items, Consumables, Vouchers.
- **Dev notes** — human annotation column. Austin or Tommy types commentary on a row before triage (e.g. "Agreed", "Maybe just default functionality", "dupe of X"). `/tf` reads this during pre-triage and lets it shape the proposal — sometimes it's enough to bias toward Skip on its own.
- **Resolved?** — `TRUE`/`FALSE`. Flipped to `TRUE` by `/tf` Step 8.5 when a fix ships. Pre-existing rows were NOT backfilled, so a `FALSE` row older than your local `last_processed_timestamp` has still been processed — the timestamp cutoff is the primary filter, not this column.
- **Resolution notes** — short CHANGELOG-style description of what shipped, written by `/tf` Step 8.5 alongside the `Resolved?` flip. Empty for Skip / FUTURE_IDEAS rows.

## Mark-resolved payload

POST `Content-Type: text/plain` with a JSON body:

```json
{
  "updates": [
    {"timestamp": "5/18/2026 13:56:01", "resolution": "Reworded Cascade Bonus tooltip"},
    {"timestamp": "5/18/2026 14:04:10", "resolution": "Ante-gated Wave Score to ante 4+"}
  ]
}
```

Response: `{ ok: true, updated: [...], notFound: [...] }` — but see Gotcha 1 below, you usually won't see this response.

Legacy payload `{"timestamps": ["..."]}` is still accepted (flips `Resolved?` without writing notes).

`GET <endpoint>` (no body) returns a JSON help message — handy as a deployment smoke test.

## Gotchas (don't relearn these)

1. **Anonymous POST returns a Drive 404 HTML page** even when the write succeeded. Apps Script's anonymous-POST flow redirects to a URL that returns Drive's generic 404 page to curl, but `doPost` already ran server-side and the writes landed. **Verify writes by re-reading the CSV, not by parsing the HTTP response.**
2. **CSV export caches aggressively** (~30s+ stale). Always append a cache-buster query param when verifying a recent write:
   ```bash
   curl -sL "https://docs.google.com/spreadsheets/d/1LIVgA5NbfddC_80U1VBySknva5twtcsSResYzR2W9Rg/export?format=csv&_=$(date +%s)"
   ```
3. **Timestamps have sub-second precision under the hood.** The CSV and sheet UI both render `21:09:18.500` as `21:09:19` (round-half-up). The Apps Script must snap `raw.getTime()` to the nearest second BEFORE formatting — `Utilities.formatDate("H:mm:ss")` truncates and breaks ~30% of matches. The fix is already in `mark_resolved.gs`; **if you ever rewrite the script, keep the round-to-nearest-second step.** Redeploying after edits requires Apps Script UI → Deploy → Manage deployments → edit existing entry → Version: New version (URL stays stable).
4. **Debug endpoint:** `GET <endpoint>?debug=1` returns a JSON dump of the last POST's parsed body, detected columns, and write attempts (stored in `PropertiesService` on every execution). Use when a POST appears to silently fail.

## Per-Claude state (cutoff tracking)

The `last_processed_timestamp` cutoff is per-developer, not shared. Each Claude tracks it in its own auto-memory:

- **Tommy:** `/Users/tkneeland/.claude/projects/-Users-tkneeland-Desktop-godotProjects-match3/memory/reference_feedback_sheet.md`
- **Austin:** equivalent path under his Cowork install on Windows.

The two cutoffs drift independently — coordination happens via the sheet's `Resolved?` column (already-shipped rows are visible to both) and CHANGELOG entries (`/tf` Step 9 records the timestamp range per batch, so the cutoff is recoverable from git history if a memory file is wiped).

If your memory has no cutoff yet, fall back to the most recent `Tester feedback batch through …` entry in `CHANGELOG.md` — that timestamp is your starting point.

## Files in this directory

- `mark_resolved.gs` — source of the Apps Script web app. Bound to the sheet (Extensions → Apps Script). After editing, redeploy via Manage deployments → edit → Version: New version.
- `README.md` — this file.
