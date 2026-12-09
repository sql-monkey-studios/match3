## [Austin] Dec 9, 2026 — Stale bonus joker slots (#249)

When the bonus joker slot count drops (a Negative joker is sold or removed), `JokerHud.refresh_slots` now hides the slot panels past the new limit and removes their `slot_index`, so they no longer show the old joker or take a hover or drop (a drop there used to move a joker to a slot that doesn't exist). `_ensure_slot` shows a panel again when the limit grows. Three new tests in the joker HUD test.
