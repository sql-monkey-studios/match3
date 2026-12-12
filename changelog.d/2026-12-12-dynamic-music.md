## [Tommy] 2026-12-12 — Dynamic music system: music builds with performance (#170)

- New `Music` autoload plays any stems in `assets/music/stems/` (named in play order, e.g. `01_base.ogg`, `02_drums.ogg`; equal length so they loop in sync) as stacked layers: the first always plays, later ones fade in as intensity rises.
- Intensity (`MusicIntensity`, 0..1) blends round score progress, the cascade depth of the swap in flight and the streak of cascading swaps; it rises fast and falls slowly. Weights and rates are `@balance` constants.
- The repo ships no audio: the soundtrack is composed by the team (#171), no AI music. With no stems the system is silent and does nothing. Unit tests in `_test_dynamic_music`.
