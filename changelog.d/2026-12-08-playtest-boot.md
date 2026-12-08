## [Austin] Dec 8, 2026 — Playtest boot (dev tool)

`godot --path . -- --playtest scene=shop jokers=mirror,lone_wolf items=joker_polish gold=500` now skips the main menu and opens straight into a fresh run with those jokers (in that slot order), items and gold, in the round or the shop. Saving is off unless you add `save=1`, so a playtest never overwrites your real run. Unknown ids are skipped with a warning. Austin asked for it so every hands-on check starts at the thing being tested instead of the main menu.
