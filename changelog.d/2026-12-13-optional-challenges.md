## [Austin] 2026-12-13 — Optional tiered challenges with gold and Joker rewards (#317, #316)

- Score is now always the round goal. The round intro offers an optional challenge (an old alt goal such as Cotton Candy, Jelly or Rainbow; two with Branching Path) at Bronze / Silver / Gold: half, three quarters or the full old target. Finish it before the round ends for 15 / 30 / 45 gold (+25% per ante, Greed Token applies); Gold also grants a free Joker you do not own (40 gold if the Joker bar is full). Missing it costs nothing. Boss rounds have none.
- `RunData`: `CHALLENGE_TIERS`, `challenge_type` / `challenge_tier` / `pending_challenge_*` (saved), `apply_challenge`, `tracks_win`, `settle_challenge`. Board and Main win hooks use `tracks_win` so a challenge accrues progress beside Score. New `UI/ChallengeLabel` HUD row. Decisions Q73-Q77 in `docs/grill-decisions.md`.
- Tests: `_test_challenges`; scenarios `challenge_big_pop`, `challenge_missed`.
