## [Tommy] 2026-12-15 — Send game state to a recorded dev call (#349)

- New "Join a call" section in the Feedback window: type the 6-character call code (and a name) and press Join to share your game state (not your voice or screen) with a recorded studio call. While joined, a small `Call ABC123` label with a red dot and a Leave button shows in every screen; a closed call shows "call ended".
- The game sends scene changes, round starts and ends, boss rounds, shop buys and a state snapshot every 30 s (only when something changed) to the hive hub, so the call notes show what was happening beside what was said. No personal data.
- Code: `scripts/CallLink.gd` (queue, batching, answer rules), `FeedbackOverlay` (state, UI, scene watch), one-line `call_event` hooks in `Main.gd` and `Shop.gd`, playtest keys `call=` and `name=`, `tools/call_probe.gd`, and a `call_hooks` scenario check.
