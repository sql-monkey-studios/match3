## [Tommy] Dec 9, 2026 — Charged candies and chain lightning (#185)

New Board mechanic for the lightning build (epic #184). A candy can be **charged** (small flickering spark in its top-left corner); it matches and scores normally. When a charged candy pops in a cascade wave (matched, blasted or hit by another bolt) it fires bolts: each bolt random-walks up to 3 hops through the 8 neighbours, popping the plain candy on each cell it reaches (base 1 bolt per charged candy). A bolt that hits another charged candy makes that candy fire too. A bolt line is drawn hop by hop (`LightningOverlay`) before the pop.

- Bolts pop plain candies only: supers, wildcards, bombs and cotton candy are skipped and never cleared. Bolt pops don't peel jelly or clear adjacent cotton candy (they still score, and count for Big Pop / Collect Color / Rainbow like matched tiles).
- Safety cap (owner decision): at most 24 lightning pops per swap (per `_resolve_cascade` call).
- Charge is saved with the board (`"ch"`); old saves load uncharged, no save bump.
- Nothing in the shop produces charged candies yet: #186 (charging joker), #187-#189 (boosters) and #262 (Lightning upgrade) plug into `Lightning.chain_length()` / `fork_count()` / `Board._fire_lightning`.
- Side fix: `Tile._refresh_process()` replaces the copied `set_process(...)` flag lists, so `set_shiny`, `clear_super` and `set_cotton_candy` no longer forget some flags.

Scenarios `lightning_basic`, `lightning_chain`, `lightning_cap`; 45 new unit checks (675 total).

### Files touched
`scripts/Lightning.gd` (new), `scripts/LightningOverlay.gd` (new), `scripts/Tile.gd`, `scripts/Board.gd`, `scripts/RunData.gd`, `scripts/Scenarios.gd`, `tools/scenario_suite.gd`, `tests/suite.gd`, `docs/plans/185-chain-lightning.md`, `CLAUDE.md`
