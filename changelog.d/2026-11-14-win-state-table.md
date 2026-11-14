## [Austin] Nov 14, 2026 — One win-condition table + win_state (#89)

Refactor, no gameplay change. Every win condition used to need edits in ~6 places (RunData fields, `start_new_run`, `apply_win_condition`, save/load, `Main._on_score_changed`, HUD/RoundIntro/result text). Now `RunData.WIN_CONDITIONS` holds the target formula, mode, HUD/card/result/debug text and alt-pool gating per condition, and per-round progress lives in one `RunData.win_state` dictionary behind `win_target` / `win_progress` / `add_win_progress` / `raise_win_progress` / `win_met`. Adding a condition is one table entry plus a HUD label node and a Board hook (steps in CLAUDE.md). Save format bumped to v2: `_migrate_save` folds the old per-condition fields into `win_state`, so old saves still load. `win_condition_picks` and `repeat_pick_factor` are unchanged.

Behaviour proof: targets (every condition, antes 1/2/4/8/9, rounds 1-3, picks 0-2, Modest Goals, Steady Hand), HUD label text, and win flags were captured from the old code by driving the real Main scene, hard-coded into `tests/suite.gd` (`_test_win_table`), and the same driver run on the new code produced byte-identical output. Boss-round pool now reuses `eligible_alt_pool` (same gates, same order).

### Files touched
`scripts/RunData.gd`, `scripts/Main.gd`, `scripts/Board.gd`, `scripts/RoundIntro.gd`, `scripts/FeedbackOverlay.gd`, `tests/suite.gd`, `CLAUDE.md`

---
