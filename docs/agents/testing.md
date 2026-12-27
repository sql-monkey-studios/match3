<!-- atlas-v3:testing:start -->
# Testing and proof of work

This document is the authoritative repository policy for verification commands,
acceptance evidence, and `PASS`, `FAIL`, `BLOCKED`, and `SKIPPED` verdict
semantics.

Run surface: **local Godot, plus GitHub Actions CI** (`.github/workflows/ci.yml`).
match3 has a headless unit harness (`tests/run.gd`: BoardMatcher, BoardScorer,
RunData save/load round-trip, catalog invariants) and a gameplay scenario
suite (`tools/scenario_runner.gd` over `scripts/Scenarios.gd`): each scenario
sets up a run and a board, makes one swap in the real Main scene, and checks
the round stats. Proof is the boot check, the headless tests, the scenarios,
and a described manual playtest started from a scenario.

Read this guide while planning acceptance criteria, Definition of Done,
fixtures, and verification. Resolve the applicable commands and evidence rules
into each execution packet; implementation workers execute that packet without
rereading this guide.

## Commands

| Check | Command | Coverage | When | Status |
|---|---|---|---|---|
| boot-check | `godot --headless --path . --quit 2>&1 \| grep -E "SCRIPT ERROR\|Failed to load script"` (must print nothing) | GDScript parse errors and broken scene/resource references at project boot | Before opening a PR | verified |
| fresh-clone boot | n/a | match3 uses `class_name` globals, so a fresh clone needs an import first; CI covers this | | n/a |
| headless-tests | `godot --headless --path . -s tests/run.gd` (prints `N passed, M failed`; non-zero exit on failure or on any script error, #384) | Matcher, scorer, RunData save/load of every field, catalog id/key invariants | Before opening a PR | verified |
| scenarios | `godot --headless --path . -s tools/scenario_runner.gd -- --all` (or `--scenario=<name>`, `--scenarios=a,b`, `--list`); ends `N passed, M failed, T total`, exit 1 on failure, on any script error, on a wait that gives up or an unknown `expect` key (#465), or when a check hangs for 2 minutes (#384) | Gameplay: a set board, one swap through `Board._try_swap` in the real Main scene, then `expect` checks on `RunData.round_stats.cur` (supers, big_pop, cascades, ...) | Before opening a PR; add a scenario for every new joker, item or mechanic | verified |
| playtest | Run the game straight into the situation: `godot --path . -- --playtest scenario=<name>` (add a scenario for the feature if none fits; `scene=`, `jokers=`, `items=`, `gold=` work without one), exercise the changed mechanic for at least one full round, and describe what you did and saw in the PR | Gameplay behaviour, HUD, shop flow | Any gameplay or UI change | manual |
| CI | `.github/workflows/ci.yml` on every PR and push to main: import, the butler push retry test, the same boot check, then the headless tests and the scenarios on Linux | Parse and load errors, unit-level regressions | Automatic; must be green before merging | verified |

The exit code of `godot --headless --quit` is 0 even when scripts fail to
parse, so always grep the output; any match means the check failed.

A new `RunData` field must be added to `RunData.SAVED_FIELDS` (plus `SAVE_DEFAULTS` if its missing-key default is not the type zero), or to
`UNSAVED_ALLOWLIST` in `tests/suite.gd` with a reason, or the round-trip test
fails. The suite lives in `tests/suite.gd` and is loaded at runtime by
`tests/run.gd`, because autoload names are not compile-time identifiers while
a `-s` script is being compiled.

`run()` puts `RunData` back after every test, so a test sets what it needs and
saves or restores nothing of `RunData` afterwards. A test that writes the save
file calls `_back_up_save(path)` first (and writes only if it returns true),
then `_restore_save(path)`.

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
  ntfy channel topic or Discord/bot tokens.

Use `PASS` when evidence proves the criterion, `FAIL` when observable behavior is
incorrect, `BLOCKED` when it cannot be observed or exercised, and `SKIPPED` only
for an approved exception with the attempted command and reason.

## match3-specific verification rules

- **Synergy check (CLAUDE.md, `.claude/commands/new-feature.md` Step 5):** a new
  joker or item is not done until the existing catalog has been scanned for
  interactions (Reckless, Free Lookahead, Mult Lock, Stonks, same-category
  jokers, boss modifiers) and the result is in the PR body.
- **Docs in sync:** every PR runs `/wrapup` first (changelog fragment, idea issues,
  CLAUDE.md, README catalog stats; `RunData.VERSION` is set at build time, not in the PR).
- **Web safety:** no glyph above U+00FF in user-facing text (except the bundled coin, `CoinGlyph.CHAR`) (CLAUDE.md, candy
  icons note).
<!-- atlas-v3:testing:end -->
