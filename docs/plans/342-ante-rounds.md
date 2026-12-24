# Ante rounds: optional challenge in round 2 only (issue #342)

Status: draft, not approved by a person. Planned at `5772f7c` on `feat/issue-342-ante-rounds`.
Red-team: required (it changes player saves). Verdict PASS on
the second pass; the first found one blocker (step 7's test allowlist), fixed below.

## 1. Contract

Decision D67 (2026-12-23, agage-JG, on #342) replaces the ticket body where they differ:
"Tiers in round 2 only: keep the optional tiers but offer them only in round 2, and make the same target and
Steady Hand changes."

| Round of the ante | Result |
|---|---|
| 1 | Score. Shop goes straight to the board, no RoundIntro. |
| 2 | RoundIntro as today: Score, plus an optional Bronze / Silver / Gold challenge. |
| 3 | Boss, unchanged apart from the repeat-pick bump below. |

Also: targets no longer rise with repeat picks, for any condition. Steady Hand is no longer offered.

These parts of the ticket body are **superseded, do not build them**: the required challenge, losing the run on a
missed one, the flat 10g x ante reward, and removing the tiers or the Joker. #317, #387 and #389 behaviour stays:
a miss costs nothing, and the round plays on past the Score goal while a challenge is open.

## 2. Scope

In scope:
- `scripts/RunData.gd`, `scripts/Shop.gd`, `scripts/RoundIntro.gd`, `scenes/RoundIntro.tscn` (label texts only),
  `scripts/Vouchers.gd`, `scripts/DebugMenu.gd`, comments in `scripts/Main.gd` and `scripts/PlaytestBoot.gd`.
- `tests/suite.gd`, `scripts/Scenarios.gd`, `tools/scenario_suite.gd`.
- `CLAUDE.md`, `README.md`, `docs/grill-decisions.md`, one `changelog.d/` fragment, `test-results/342/`.

`DebugMenu.gd`, `PlaytestBoot.gd`, `scenario_suite.gd` and the docs are not in the ticket's Touches. Say so in a
ticket comment before editing.

Out of scope:
- **#343** (decided: retire Steady Hand for good and refund saves that own it). Here the catalog entry and owned
  copies stay. Until #343 lands, an owned copy is harmless: its text is true for everyone.
- Challenge targets, tier rewards and the challenge pool.
- `ante_alt_offers_used`. With one offer per ante it rarely matters, but the ticket asks for no repeats within an
  ante, and it stops a run saved mid-ante from seeing its round 1 challenge again.

## 3. Steps

Write the section 4 tests with each step and see them fail first.

1. **Round rule.** In `RunData.gd`, next to `is_boss_round()`, add `is_challenge_round()`: true when
   `get_round_in_ante() == 2`. It is the only place that knows which round has a challenge.
2. **Routing.** `Shop._on_next_round_pressed`: a challenge round saves `"round_intro"` and opens RoundIntro; any
   other round saves `"main"` and opens Main. Work out the hint once and pick the scene from it, so the saved scene
   and the opened one cannot differ. Main already defaults an empty pending condition to Score.
3. **Continue.** At the end of `load_game()`, when the saved scene is `"round_intro"` and it is not a challenge
   round, return `"main"` and clear `pending_win_condition`, `pending_win_condition_color` and the three
   `pending_challenge_*` fields. Without the clearing, a save made as the player clicked a card would start round 1
   with that challenge, or, from before #317, with that condition instead of Score. `StartMenu` needs no change.
4. **Repeat-pick bump.** Delete `repeat_pick_factor`, `win_condition_picks` and `current_round_chosen_type`, with
   every use: declarations, `start_new_run`, `advance_round`, `compute_target_for`, `challenge_full_target`,
   `SAVED_FIELDS`, `SAVE_SPECIAL_LOAD`, `load_game`, RoundIntro, DebugMenu. In `compute_target_for` keep the
   `int()` truncation used at zero picks, so no first-pick target changes. Modest Goals still applies. Keep
   `CHALLENGE_TARGET_CAPS`: endless antes reach the caps without picks.
5. **RoundIntro.** Delete `_apply_picks_hint`. The challenge card's PicksLabel reads "Missing it costs nothing" and
   its HintLabel is empty. Clear the stale "First pick" and "Next time: 1.5× harder" texts in the `.tscn`. Branching
   Path keeps its three cards.
6. **DebugMenu.** Remove "Reset Pick Counts" and the pick tracking in `_on_force_win_condition`. Forcing a condition
   works as before.
7. **Steady Hand.** Add it to `Vouchers.NOT_OFFERED`. Steps 4 and 5 remove its last uses, so also add
   `"steady_hand"` to `NO_HANDLER_ALLOWLIST` in `tests/suite.gd` (reason: no effect since #342, retired by #343) and
   update the "currently none" comment above it. Otherwise `_test_handlers` fails. It scans source text, so do not name
   `VOUCHER_STEADY_HAND` in a comment in `RunData.gd`, `RoundIntro.gd` or the other handler files. Do not delete the catalog entry
   to fix that: #343 owns it.
8. **Saves.** Bump `SAVE_VERSION` to 7. Move the existing "erase an unpurchased offer that is in `NOT_OFFERED`"
   block from the `version < 3` step to a new `version < 7` step, so it covers both Lucky Spawn and Steady Hand.
   `load_game` then rolls a new voucher, as it does today for an absent key.
9. **Comments.** Fix the ones that describe picks or a choice in both rounds: `RunData.gd` (pending condition,
   challenges, caps, `apply_win_condition`, the "to add a condition" note above `WIN_CONDITIONS`), `RoundIntro.gd` header and `_commit_choice`, `Main.gd`
   `_consume_pending_win_condition`, `PlaytestBoot.gd` `scene=intro` (use it with `round=2`).
10. **Docs.** `CLAUDE.md` win-condition choice, win-condition table ("to add a condition") and Rainbow lines.
    `README.md`: the optional challenge is in round 2 of each ante, and the `RoundIntro.tscn` line in the file list
    no longer says "non-boss rounds". `docs/grill-decisions.md`: a dated D67 entry,
    and "amended by #342" notes on Q12, Q23, Q74 and Q77. `BALANCE_PLAN_AUSTIN.md`: "superseded by #342" on
    both repeat-scaling rows (lines 24 and 109). README's voucher count stays 24, because it counts catalog entries.
11. Run section 5, then `/wrapup`, then open the PR with the section 6 risks.

## 4. Tests

`tests/suite.gd`:
- `_test_repeat_pick` becomes a Modest Goals rounding test (keep its two existing checks).
- `OLD_TARGETS`: keep the first of every three numbers (zero picks) and drop the picks loop. The kept numbers must
  not change.
- `OLD_VOUCHER_TARGETS`: drop Steady Hand. Modest Goals at ante 3 round 1, worked out from the formula:
  `[1296, 22, 9, 14, 12, 5, 5, 5, 360, 9, 720]`.
- `CHALLENGE_GOLD` stays as it is. The cap check loops over rounds only; the "repeat pick adds 50%" check goes.
- Remove both deleted fields from the save sentinel, the minimal-save skip list and the saved-field lists.
- New routing check: `is_challenge_round()` over rounds 1 to 6 is false, true, false, false, true, false.
- New voucher check: Steady Hand is not in `Vouchers.available([])`, and `by_id` still finds it.
- New save checks, through a real file inside `_test_save_roundtrip`:

| Save (version 6) | After loading |
|---|---|
| Steady Hand offered, not bought | another voucher is offered |
| Steady Hand bought | still owned |
| `win_condition_picks` collect_color 3, plus `current_round_chosen_type` | loads; at round 5, `compute_target_for` is 21 and `challenge_full_target` is 30 (Collect Color); `RunData.get("win_condition_picks")` is null |
| scene `round_intro`, round 4, pending condition and pending challenge set | returns `main`; all five pending fields are empty |
| scene `round_intro`, round 5 | returns `round_intro` |
| scene `main`, round 4, a Silver challenge in progress | type, tier, target and progress all kept |

- Version checks that say 6 become 7. The "a v6 save is unchanged" check becomes "only the version changes".

`Scenarios.gd`: add `"round": 2` to `challenge_big_pop`, `challenge_missed`, `challenge_gold_reward` and
`paint_chain_total`. Their expected values do not change.

`scenario_suite.gd`:
- New `round_flow` check with the `--all` extras: open the real Shop after rounds 1, 2, 3 and 4, press the next-round
  button, and check the screen that opens: RoundIntro, Main, Main, RoundIntro. After round 3, Main must have a Score
  goal and no challenge. Set `tree.current_scene` to the Shop first, and unload the opened scene after each case.
- `play_on` stays on round 1. It also covers a round 1 challenge that was saved before this change. Say so in its
  comment.

## 5. Acceptance and verification

Run surface: local Godot plus CI. No deployed check, no external fixtures. Unit tests back up and restore the real
save; scenarios run with saving off.

| # | Criterion | Check | Expected | Evidence | Rerun if this changes |
|---|---|---|---|---|---|
| A1 | Round 1 has no intro, round 2 has one, round 3 is the boss | `round_flow` in `godot --headless --path . -s tools/scenario_runner.gd -- --all` | the four screens in section 4 | `test-results/342/checks.txt` | `Shop.gd`, `Main.gd`, `RunData.gd` |
| A2 | An accepted challenge still pays, a missed one costs nothing, the round plays on | `challenge_*` and `play_on`, same command | pass | same | gameplay code |
| A3 | Targets do not rise with repeat picks | `godot --headless --path . -s tests/run.gd` | the save with 3 picks gives zero-pick targets, for the condition and the challenge; frozen tables match | same | `RunData.gd` |
| A4 | Steady Hand is not offered | same | voucher checks pass | same | `Vouchers.gd` |
| A5 | Old saves load | same | the save table in section 4 | same | `RunData.gd` |
| A6 | Boss rounds unaffected | both commands | existing boss checks pass | same | `Main.gd` |
| A7 | Game boots | boot check in `docs/agents/testing.md` | prints nothing | same | any script |
| A8 | The intro reads right in both looks | `godot --path . -- --playtest scene=intro round=2 mood=day shot=<path>`, again with `mood=night`, and once with `vouchers=branching_path` | no repeat-pick text, nothing overlaps | three PNGs in `test-results/342/` | `RoundIntro.*` |
| A9 | Real play | play ante 1 round 1 to ante 2 round 1 | the intro shows once, before round 2 | notes in the PR | gameplay code |

A1 is testable from step 2, A3 from step 4, A8 from step 5, and A4 and A5 from step 8.

**Candidate evidence** (scratch copy of `5772f7c`, Godot 4.6.2, macOS). It shows the approach works; it does not
replace the runs above.
- Baseline scenarios: 90 passed, 0 failed.
- Baseline unit tests: 2176 passed, 1 failed. The failure is `shuffle (heavy tilt): a shuffle stays quick`
  (8176 ms for 40), a timing check on a busy machine. It fails without any change. If it still fails, record it as
  such and rely on CI for it.
- A trial of steps 1 to 3 (before the pending fields were cleared) with a trial `round_flow`: all routes correct.
- The red-team reviewer applied the code of steps 1 to 8 and most unit test changes in its own copy (also before the
  pending fields were cleared, and without the `.tscn` texts): 90 scenarios
  passed, with the four moved to round 2. With the allowlist entry, only the shuffle timing check failed.

No human gate before the PR.

## 6. Risks to put in the PR

- **Less income.** One challenge per ante instead of two, so at most one Gold-tier Joker and 45g (ante 1) per ante.
- **Branching Path** (125g) now helps once per ante instead of twice. Its price is unchanged; an owner may want to
  look at it.
- **The new ante's boss** no longer appears on an intro before round 1. The player sees it in the round label's
  tooltip in round 1, then in the shop banner after round 1.
- **Old saves** get slightly easier: any repeat-pick rise is gone from the next target on. A challenge or boss goal
  already in progress keeps its saved target. A Score round saved before #388 has no saved goal, so it can drop
  mid-round. That only helps the player.
- A round 1 challenge already in progress when the player updates is still played and paid.
