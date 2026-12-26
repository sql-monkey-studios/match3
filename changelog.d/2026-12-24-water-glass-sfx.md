## [Tommy] Dec 24, 2026 — Water and glass sound effects (#426)

- The game has sound effects: a water plip when you swap, a bubble pop when candies pop, a glass clink when a shell shatters or a super candy forms, and a bell chime that climbs a step with each cascade wave.
- Settings has a new "Sound effects" choice: On, Quiet or Off. It is remembered. On is the default.
- All four sounds are made by the game's own code (`scripts/Sfx.gd`); there are no audio files.
- Checks: `_test_sfx_setting`, `_test_sfx_streams`, and the `sfx` screen check in `tools/scenario_suite.gd`.
