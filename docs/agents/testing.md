<!-- atlas-v3:testing:start -->
# Testing and proof of work

This document is the authoritative repository policy for verification commands,
acceptance evidence, and `PASS`, `FAIL`, `BLOCKED`, and `SKIPPED` verdict
semantics.

Run surface: **local Godot, plus GitHub Actions CI** (`.github/workflows/ci.yml`).
match3 has no automated gameplay test suite. Proof is the boot check plus a
described manual playtest; add a scenario harness only through a ticket.

Read this guide while planning acceptance criteria, Definition of Done,
fixtures, and verification. Resolve the applicable commands and evidence rules
into each execution packet; implementation workers execute that packet without
rereading this guide.

## Commands

| Check | Command | Coverage | When | Status |
|---|---|---|---|---|
| boot-check | `godot --headless --path . --quit 2>&1 \| grep -E "SCRIPT ERROR\|Failed to load script"` (must print nothing) | GDScript parse errors and broken scene/resource references at project boot | Before opening a PR | verified |
| fresh-clone boot | `rm -rf /tmp/m3-fresh && git clone -q . /tmp/m3-fresh && godot --headless --path /tmp/m3-fresh --quit 2>&1 \| grep -E "SCRIPT ERROR\|Failed to load script"` (must print nothing) | Catches `class_name` references that only resolve through the gitignored `.godot/` cache | Before opening a PR that adds or renames a script | verified |
| playtest | Run the game (`godot --path .`), exercise the changed mechanic for at least one full round, and describe what you did and saw in the PR | Gameplay behaviour, HUD, shop flow | Any gameplay or UI change | manual |
| CI | `.github/workflows/ci.yml` on every PR and push to main: import, then the same boot check on Linux | Parse and load errors | Automatic; must be green before merging | verified |

The exit code of `godot --headless --quit` is 0 even when scripts fail to
parse, so always grep the output; any match means the check failed.

`verified` means the command ran successfully here. `manual` means a human or
agent performs and reports it. `unavailable` is an explicit gap.

## Evidence policy

- Repository-local proof-artifact root: `test-results`.
- Any screenshot, captured output or other artifact cited as `PASS` evidence is
  saved beneath `test-results/<ticket>/` and committed on the feature branch.
  The PR links to the committed path; it never describes an uncommitted local
  file as attached evidence.
- Screenshot is the default visual proof for UI changes; video only when motion
  or timing is material.
- A blocked or skipped check records the attempted command and raw failure.
- `BLOCKED`, `SKIPPED`, ambiguity, and worker self-report are never `PASS`.
- Sensitive data: not applicable (no user data). Never commit secrets, the
  ntfy channel topic or Discord/bot tokens (`tools/agents/pf-msg-leakcheck.sh`
  runs before every push).

Use `PASS` when evidence proves the criterion, `FAIL` when observable behavior is
incorrect, `BLOCKED` when it cannot be observed or exercised, and `SKIPPED` only
for an approved exception with the attempted command and reason.

## match3-specific verification rules

- **Synergy check (CLAUDE.md, `.claude/commands/new-feature.md` Step 5):** a new
  joker or item is not done until the existing catalog has been scanned for
  interactions (Reckless, Free Lookahead, Mult Lock, Stonks, same-category
  jokers, boss modifiers) and the result is in the PR body.
- **Docs in sync:** every PR runs `/wrapup` first (CHANGELOG, FUTURE_IDEAS,
  CLAUDE.md, README catalog stats, `RunData.VERSION`).
- **Web safety:** no glyph above U+00FF in user-facing text (CLAUDE.md, candy
  icons note).
<!-- atlas-v3:testing:end -->
