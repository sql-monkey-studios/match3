## [Sam] Dec 24, 2026 — Foresight Permit voucher (#142)

- New voucher, Foresight Permit (100 gold): once per round, a button under the optional challenge swaps it for a different one. With Branching Path it swaps both challenges.
- Quitting on the challenge screen and continuing no longer draws a new challenge for free: the cards on offer, and whether the reroll was used, are saved with the run (item 5 of #468).
- For devs: the cards live in `RunData.challenge_offers`; `roll_alt_offer` is gone.
