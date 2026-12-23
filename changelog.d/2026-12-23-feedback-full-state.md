## [Sam] Dec 23, 2026 — Feedback sends the whole game state (#437)

- The Feedback report's context field now keeps up to 6000 characters, up from 700, so the full game state reaches the hub and the issue without being cut short. The hub keeps up to 8000 and the request stays under its 16 KB.
- Feedback text that starts with `[hive-test]` is a test: nothing is posted or filed, and the hub answers `test: true`. Any other report goes to the public `#match3-bugs` channel. The issue keeps the type, build and game state; the channel gets only the player's name and words.
