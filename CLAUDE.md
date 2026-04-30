# Match3 — Claude Context

**Stack:** Godot 4.6.2 · GDScript · VS Code · 1280×800 viewport · board 576×576 at (352, 112)
**Team:** Tommy Kneeland (Mac, Cowork) + Austin Gage (Windows, Cowork). Both first game projects.
**Repo:** https://github.com/tkneeland/match3. Godot MCP unavailable on Jahnel accounts.

## Identity
Each developer has a gitignored `.claude/me.md` on their own machine that tells Claude who they are.
**Austin:** when you first pull this repo, create `.claude/me.md` with one line:
`You are talking to Austin. His collaborator is Tommy.`

## Session Protocol
- **Start:** Read the most recent 1–2 entries in `CHANGELOG.md` to catch up on what your partner did. Older entries live in `CHANGELOG_ARCHIVE.md` — only consult on demand.
- **End:** Append a `[Name] Date` entry to the top of `CHANGELOG.md`.
- **New ideas:** Add brainstormed features or boss ideas to `FUTURE_IDEAS.md`.
- **Roadmap / what's next:** see `FUTURE_IDEAS.md`.

## Git Workflow
- **Never commit to `main`.** Feature branches only: `feature/short-description`.
- **End of session:** push branch + open PR via `gh pr create`.
- Main is protected — direct pushes blocked on GitHub.
- Austin's gh CLI: `C:/Program Files/GitHub CLI/gh.exe`
- Lock files in `.git/`: remove with `find ... -name "*.lock" | xargs rm`

## Architecture
- **RunData is the single source of truth.** Never hold gold/items/jokers/round state in Main, Shop, or Board — always read/write RunData.
- **Board resets each round** (scene reload). All cross-round state lives in RunData only.
- **Items and Jokers use static catalog pattern.** New item = append to `Items.catalog()` + handler in `RunData.apply_purchase()`. New joker = append to `Jokers.catalog()` + case in `Board._dispatch_super_effect()` or `Board._dispatch_on_match_effects()`.

## Scoring Formula
```
wave_base = Σ (BASE_SCORE_PER_TILE × shape_multiplier(tile.type)) over scored tiles
wave_base += bonus_chips
wave_total = int(wave_base × cascade_multiplier(virtual_depth))
```
- `BASE_SCORE_PER_TILE = 10` const in `BoardScorer.gd`
- `shape_multiplier` = 1 + 0.25×(shape boost copies) + 0.05×(Sweet Glaze copies)
- `cascade_multiplier` = 1 + 0.25×(Cascade Bonus stacks)×depth
- Square matches only exist when a `shape_square` joker is owned — 2×2 clusters are invisible otherwise.

## Non-Obvious Mechanics

**Reckless joker:** `move_refunded(+1)` must emit BEFORE `move_made` when a banked swap absorbs matchless cost — wrong order causes a brief incorrect `moves_remaining`.

**Free Lookahead:** Two-flag system — `_free_move_armed_this_swap` accumulates during a swap, promotes to `_free_move_armed` at END of `_try_swap`. Do not collapse — a swap would consume the bank it just created.

**HUD terminology:** Display says "Swaps". Internal vars still say "moves" — only display strings use "Swaps".
