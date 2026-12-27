## [Austin] Dec 26, 2026 — Board code: copied blocks share helpers (#472, part 1)

A refactor with no change in play: same order of calls and random rolls, so seeded scenarios don't shift.

- Items: one tail for destroy, score and settle (`BoardConsumables._destroy_score_settle`, `_destroy`, `_bank`).
- Board: one constructor for a wave (`_new_wave`), one "plain candy" test (`_is_plain`, `_is_obstacle`, `_is_bare_candy`), one color count over cells (`_count_colors`) and over the board (`_board_color_counts`), and `_shuffle_type` for every "any color but Blackout" roll.
- The cascade settles through `_settle_board` instead of repeating its body.
- `_score_wave` looks up per-wave values once, not for every candy.
