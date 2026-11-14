## [Austin] Nov 14, 2026 — Always-on round stats for alt-target calibration (#99)

Every round now records gameplay stats regardless of the active win condition, in a new saved `RunData.round_stats` (`{"cur": {...}, "hist": [last 24 rounds]}`): follow-on cascades, long matches (>= 4 tiles), supers activated, biggest pop, tiles and waves per colour, jelly/cotton cleared, best wave, best cascade total, swaps, plus round/ante/win type/won on close. Observation only: win_state, targets and win-condition behaviour are untouched. The FeedbackOverlay Context gets a `Round stats:` line (last 3 rounds) and a `This round:` line; `RunData.round_stats_summary()` builds it. Missing key loads as `{}`, no save version bump.

### Files touched
`scripts/RunData.gd`, `scripts/Board.gd`, `scripts/Main.gd`, `scripts/FeedbackOverlay.gd`, `tests/suite.gd`, `CLAUDE.md`

---
