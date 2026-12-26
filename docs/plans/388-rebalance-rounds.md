# Rebalance rounds: fewer base swaps, higher early score curve (issue #388)

Status: draft, not approved by a person. Planned at `7d583cd` on `388-rebalance-rounds`.
Red-team: required since the section 7 amendment (it adds a key to the mid-round save).

Contract: issue #388 (approved 2026-12-23) plus its triage comment: check the curve against a lightning
build as well as a plain one (#318's score half). Use both levers, fewer swaps and higher targets.

## 1. Decision

| Constant in `scripts/RunData.gd` | Now | New |
|---|---|---|
| `STARTING_MOVES` | 20 | **16** |
| `ANTE_BASE_TARGETS` | 334, 600, 1100, 1900, 3300, 5700, 9700, 16000 | **400, 900, 1600, 2700, 4300, 6500, 10000, 16000** |

Unchanged: the 0.9 / 1.0 / 1.1 round ramp, the x1.75 endless growth, and every price and joker.

- 16 is the number Austin first proposed (`BALANCE_PASS_AUSTIN.md` M1).
- Ante 1 round 1 goes from 300 to 360 points.
- The curve is steeper over antes 1 to 4 (x6.75, was x5.7) and flatter after. Late targets barely move because
  the swap cut alone asks 25% more points per swap, and plain builds already struggle at ante 8.
- **This replaces "keep 20 swaps"** in `BALANCE_PLAN_AUSTIN.md` (M1), `BALANCE_PROPOSAL_TOMMY.md` and the #164
  answer of 2026-12-21. The later call and the approval of #388 are the newer decision. The PR must say so.

## 2. Evidence for the numbers

A bot played the real Main scene: 7 antes x 2 builds x 2 bots x 50 rounds. Scripts and full table:
`test-results/388/balance-sim/`. Cells are win rate and median swaps left on a win, random bot, round 2 of the ante.

| Ante | Plain, now | Plain, new | Lightning, now | Lightning, new |
|---|---|---|---|---|
| 1 | 100%, 12 | 100%, 7 | 100%, 15 | 100%, 9.5 |
| 2 | 100%, 12 | 100%, 4.5 | 100%, 13 | 96%, 6.5 |
| 3 | 100%, 10 | 88%, 3 | 100%, 14 | 98%, 8 |
| 4 | 100%, 9 | 64%, 2 | 100%, 14 | 100%, 8 |
| 5 | 98%, 7 | 58%, 2 | 100%, 11 | 100%, 5 |
| 6 | 88%, 5 | 40%, 1 | 100%, 10 | 100%, 5 |
| 8 | 36%, 2 | 16%, 1.5 | 86%, 2 | 22%, 1 |

Lightning stays ahead of plain, but after ante 1 it no longer wins with most of its swaps unused.

Limits: the bots use no consumables and do not plan ahead, so a person should do better. The builds are a guess at
about 250g of purchases per ante. Objective bosses and challenges were not simulated.

## 3. Scope

In scope:
- `scripts/RunData.gd`: the two constants, a short comment citing #388, and the pre-#388 table (section 7).
- `scripts/Main.gd`: the saved round keeps its Score goal (section 7).
- `tests/suite.gd`, `scripts/Scenarios.gd`, `tools/scenario_suite.gd`: expected values (section 4).
- `README.md`, `CLAUDE.md`, `docs/grill-decisions.md`, `BALANCE_PLAN_AUSTIN.md`, one `changelog.d/` fragment.

`Scenarios.gd`, `scenario_suite.gd` and the docs are beyond the ticket's Touches list. State that on the ticket.

Out of scope:
- Challenge tiers and count-based targets: #389. Wave Score and Cascade Score targets do rise here, because they
  are fractions of the Score base.
- Upgrade prices (#323, done), extra swap sources (#145), leftover-swap pay, and boss rules.

## 4. Steps

1. Add the new checks to `tests/suite.gd` first: starting swaps are 16 with no items; one Loose Pockets, Spice Up or
   Greed Token gives 17, 15 or 14; the ante table equals the new values, strictly rises, and is never below the old
   table. See them fail.
2. Change the two constants.
3. Update the frozen values in `tests/suite.gd`. A trial copy gave exactly 14 failures, all in the win table:
   - `OLD_TARGETS`: `score`, `wave_score`, `cascade_score`. Antes 8 and 9 do not change.
   - `OLD_VOUCHER_TARGETS`: Modest Goals 1944 / 540 / 1080 and Steady Hand 1440 / 400 / 800 for score, wave, cascade.
   - `OLD_HUD` at ante 2: Cascade Score 450, Wave Score 225. `OLD_TEXTS`: the Wave Score loss line ends in 225.
   - Fix the comments that say these come from the pre-#89 code. Work the numbers out from the formula; do not
     paste test output.
4. Update the leftover-gold fixtures. A round won on its first swap now leaves 15 swaps, which pay 60g (was 64g).
   - `Scenarios.gd`: `leftover_taper` 60, `challenge_big_pop` 75, `challenge_missed` 60, and their "try" texts.
   - `scenario_suite.gd` `play_on`: 63 -> 59, 64 -> 60, 65 -> 61 wherever the swap count comes from the base.
     Cases that set `moves_remaining = 19` themselves keep 64. The reload case expects 15 swaps and 60g.
     Update the comment above it. `call_hooks` reported the same 60g / 64g mismatch as `leftover_taper`; rerun it
     after that fix.
5. Docs: README "20 swaps" to 16; the CLAUDE.md ante-system line; a dated #388 entry in `docs/grill-decisions.md`
   that supersedes "keep 20" and marks the exact numbers as the hive's choice; a "superseded by #388" note on the M1 row.
6. Run section 5, then `/wrapup`, then open the PR with the before / after table and the risks below.
7. Section 7: add checks A7 and A8 to `play_on`, see them fail, change `Main.gd` and `RunData.gd`, then rerun
   A1, A2 and A4 to A6 and record the new commit in `checks.txt`.

## 5. Acceptance and verification

Run surface: local Godot plus CI. No external fixtures; tests and scenarios run with saving off.

| # | Criterion | Check | Expected | Evidence | Invalidated by |
|---|---|---|---|---|---|
| A1 | Fewer base swaps | `godot --headless --path . -s tests/run.gd` | 16 base; item changes still apply | `test-results/388/checks.txt` | `RunData.gd` |
| A2 | Higher curve, steeper early | same | table matches section 1 | same | `RunData.gd` |
| A3 | Checked on plain and lightning | simulation in section 2 | table above | **candidate evidence**, `test-results/388/balance-sim/results.txt`, Godot 4.6.2, macOS | scoring, lightning, upgrade, item or refill changes; not the two constants, which `analyze.py` applies afterwards |
| A4 | Gold, challenges and saves still work | `godot --headless --path . -s tools/scenario_runner.gd -- --all` | 69 passed, 0 failed | `checks.txt` | gameplay code |
| A5 | Game boots | boot check in `docs/agents/testing.md` | prints nothing | `checks.txt` | any script |
| A6 | A real round shows the new numbers | `godot --path . -- --playtest scene=Main`, play one full round | HUD starts at 16 swaps and 360 points | screenshot in `test-results/388/`, notes in the PR | `RunData.gd`, `Main.gd` |
| A7 | A round saved before #388 keeps its old goal and stays held | `play_on` scenario, save with no `target` key | goal 300, End round shown, round can be finished as a win | `checks.txt` | `Main.gd`, `RunData.gd` |
| A8 | A saved goal is used as written | `play_on` scenario, `target` 345 after a JSON round trip | `main.target_score` 345, and `_round_state()` writes 345 back | `checks.txt` | `Main.gd` |

Baseline before the change: 1890 unit tests passed, 0 failed.

Reading `results.txt`: each cell is win% / median swaps left, for rounds 1, 2, 3 of the ante, then `TD`, the win rate
on a Tight Deadline boss. Random bot, then greedy bot. `old20` is today, `new16` is this plan. Seed 388.

To repeat the simulation, run `sim.gd` with `--headless --fixed-fps 60 -s ... -- 50 <random|greedy> <plain|light>`,
save each output as `o_<bot>_<build>.txt` in one folder, then
`analyze.py <folder> new16:16:400,900,1600,2700,4300,6500,10000,16000`.

Not a gate: how it feels to play is for Austin and Tommy to judge after merge.

## 6. Risks to put in the PR

- **Tight Deadline gets much harder.** Its swap count is fixed separately, so only the higher target hits it. Plain
  random-bot wins: ante 1 100% to 96%, ante 2 100% to 52%, ante 3 66% to 24%. Easing it means editing `Main.gd` and
  the boss text, so it is a follow-up for the owners.
- Plain builds win far fewer rounds from ante 4 on. If that is too harsh in play, lower antes 4 to 6 first.
- Objective bosses and challenges have 4 fewer swaps for the same count. #389 should tune from this new base.
- Wins pay a little less: about 5g less early, more once fewer than 5 swaps are left.
- A round saved before the update keeps its saved swaps and its old Score goal when continued (section 7).

## 7. Amendment (2026-12-23, from the aggregate code review): saved rounds keep their goal

**Problem.** The Score goal is not saved. `Main._ready` recomputes it, then `board.add_score(saved_score)`
derives `pending_win` against it. A round saved before the update with the goal met and a challenge still open
(#387) comes back not won if its score is between the old and new goals: End round is gone and it can be lost.

**Change.**
- `Main._round_state()` also writes `"target": target_score`, inside the existing `round_state` dictionary.
- When `Main._ready` continues a saved round, it takes `target_score` from that key, before anything reads it.
- A saved round with no such key was saved before #388. Its goal is computed with the old table, kept as
  `RunData.PRE_388_ANTE_BASE_TARGETS`, passed as an optional argument to `compute_target_for`.
- No `SAVE_VERSION` bump and no new `SAVED_FIELDS` entry: `round_state` already carries optional keys
  (`gold_drain`, `bomb_spawn_ctr`) read with a default. An older build ignores the extra key.
- Saved swaps, and the Wave Score and Cascade Score targets in `win_state`, are already saved and stay as saved.

**Out of scope.** The Feedback window and call telemetry target lines recompute from the new table, so for that
one continued round they can show 360 while the HUD shows 300. Debug Menu grants made mid-round (Modest Goals) no
longer move the current goal; it applies from the next round.

**Checks.** A7: a new step in the `play_on` scenario saves while holding, removes the `target` key, sets a score
between the old and new goals, continues, and expects the old goal and a still-held win. A8: a round state with a
`target` key continues with exactly that goal. Both run in
`godot --headless --path . -s tools/scenario_runner.gd -- --all`.
