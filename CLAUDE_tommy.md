# Claude Context — Tommy
**Last updated:** April 24, 2026 — Simplify Pass 2: extract BoardMatcher + BoardScorer, consolidate armed consumable state (PR #16).

This file is Claude's working reference for Tommy's context, decisions, and game state. Keep it lean — full session logs live in CHANGELOG.md and CLAUDE_tommy_archive.md.

---

## Session Protocol
- Start of session: read `CLAUDE_tommy.md` and `CLAUDE_austin.md`. Summarize anything Austin has done since Tommy's last session.
- End of session: append a `[Tommy] Date` entry to `CHANGELOG.md`, then update this file with anything new.

## Git Workflow — ALWAYS follow this
- **Never commit directly to `main`.** All work happens on a feature branch.
- **Branch naming:** `feature/short-description` (e.g. `feature/ante-system`, `feature/boss-rounds`)
- **At the start of every session:** create or check out a feature branch before making any changes.
- **At the end of every session:** push the branch and open a PR into `main` via GitHub Desktop or `gh pr create`.
- Main is protected — direct pushes are blocked on GitHub.

## Who Tommy Is
- Tommy Kneeland (tkneeland@jahnelgroup.com)
- Background: ~2 years BI reporting (JasperSoft, SQL, SSMS). First game project — no prior game dev.
- Using Claude via Cowork (desktop app). Godot 4, VS Code.
- Collaborator: **Austin** (Jahnel Group) — his context is `CLAUDE_austin.md`. Shared repo: https://github.com/tkneeland/match3

## Tech Stack
- **Engine:** Godot 4.6.2, GDScript, VS Code with godot-tools
- **Viewport:** 1280×800 landscape — board (576×576) centered at (352, 112), left/right HUD panels ~352px each
- **Save file:** `user://save_data.json` (outside repo, no .gitignore needed)
- **Git:** GitHub Desktop or CLI. Claude Code CAN run git commands; Cowork cannot. Lock files may appear in `.git/`; remove with `find ... -name "*.lock" | xargs rm`.
- **macOS note:** DisplayLink monitors blank the Godot project-creation dialog — create projects on the built-in display.

---

## What's Built (complete features)

- Round structure: target score (500 + 200×round), 20 starting swaps, win/lose state, board lock
- Gold system: 10g per leftover swap on win, interest (+10g per 50g banked, capped 50g/round)
- RunData singleton: persists gold, items, jokers, round number across scene changes
- Shop: 3 weighted-random offers per visit, reroll escalates (5g, 7g, 9g...), jokers + items in one pool
- Save/load: full mid-round save after every swap. Start Menu has Continue (Round N) / New Game (with confirmation dialog at round ≥ 2)
- Item catalog (Items.gd): Extra Turns, Cascade Bonus, Score Burst, 6 Shape Multipliers, Sweet Glaze, Banked Swap
- Joker system: all 34 jokers fully wired across 5 categories + 2 passives (see below)
- Rarity system: common/uncommon/rare with weights (100/30/10); rarity-colored outlines on shop cards + joker slots
- HUD: left panel (Round, Score, Swaps, Items + banked swap button), right panel (Match Stats, chips formula, Gold, joker slots)
- Shop joker HUD: joker slots visible in shop for selling without re-entering a round
- Joker auto-sort: slots sort by category (passive → on_match → square → 4 → intersection → 5)
- Shop persistence: offers + reroll count saved to JSON; shop restores previous state on reload
- Deadlock detection: auto-shuffles board if no valid swaps exist, flashes hint

---

## Current State

**In progress / just completed:**
- [x] Portfolio, Grizzled, Piñata, Barnstormer jokers (PR #10)
- [x] Barrel Roll item — consumable, 40g, rotates 3×3 grid 90° CW (PR #10)
- [x] Debug menu hover tooltips for joker/item names (PR #11)
- [x] Barrel Roll arc animation — tiles sweep along circular paths 90° CW (PR #12)
- [x] Debug tooltip custom floating PanelContainer — Panel→PanelContainer fix (PR #13 + #14)
- [x] Token optimization: context files trimmed, memory system initialized
- [x] Simplify Pass 1: bug fixes, shared GameUI helpers, consumable button consolidation (PR #15)
- [x] Simplify Pass 2: extract BoardMatcher.gd (match detection), BoardScorer.gd (scoring formulas), consolidate 3 armed-consumable bools → 1 string + shared _arm_consumable() (PR #16)

**Pending:**
- Playtest + balance pass (all jokers including new batch, Barrel Roll feel/price)
- Unnamed rare item: click a candy → convert to supercandy from rightmost joker (deferred — needs shop gate logic)
- Ante system + vouchers (do not build until joker system is stable)
- Boss rounds / special blind modifiers
- Goal variety (currently score or collect_color)

---

## Key Mechanics Reference

### Scoring formula
```
wave_base = Σ (BASE_SCORE_PER_TILE × shape_multiplier(tile.type)) over scored tiles
wave_base += bonus_chips  (Streak, Oversize, Score Spike, etc.)
wave_total = int(wave_base × cascade_multiplier(virtual_depth))
```
- `BASE_SCORE_PER_TILE = 10` — const in BoardScorer.gd (moved from Board.gd in Pass 2). Future voucher idea: +1 per copy.
- `shape_multiplier(type)` = 1 + 0.25 × (shape_boost copies) + 0.05 × (Sweet Glaze copies)
- `cascade_multiplier(depth)` = 1 + 0.25 × (Cascade Bonus stacks) × depth (depth 0 = 1×, never penalized)
- Mult Lock snapshots the multiplier mid-cascade and applies it for all subsequent scoring in that round.

### Reckless joker (id: `"reckless"`, category: `"passive"`)
Matchless swaps commit instead of reverting when this joker is owned. Normally costs **2 swaps** (-1 extra via `move_refunded` + -1 from `move_made`).

If a **banked swap is armed** (`_free_swap_queued == true`) when a Reckless matchless commit happens:
- Emit `move_refunded(+1)` **BEFORE** `move_made` — critical ordering so `moves_remaining` never briefly hits a wrong value.
- Net cost = 0 swaps. Banked swap is consumed.

Code location: `Board._try_swap()`, matchless branch. Constants: `FREE_SWAP_EXTRA_COST = 1`.

### Free Lookahead — two-flag promotion (id: `"free_lookahead"`, category: `"shape_intersection"`)
The swap AFTER the activating swap is free (0 swaps), not the activating swap itself.

Implementation uses two flags:
1. `_free_move_armed_this_swap` — incremented during `_activate_super_candy()` (+=2 per activation). Local accumulator for the current swap.
2. `_free_move_armed` — the real bank. Promoted from `_free_move_armed_this_swap` at the END of `_try_swap()`, AFTER the consume-check, so fresh banks can't self-consume.

When `_free_move_armed > 0` and the player manually clicks "Use Banked Swap" → `Board.arm_free_swap()` decrements the bank and sets `_free_swap_queued = true`. On the next successful swap, `_free_swap_queued` is consumed and `move_refunded(+1)` is emitted (swap costs 0 net). On a Reckless matchless commit, the armed flag absorbs the full 2-swap cost (see above).

### Banked Swap flow (shop item)
1. Player buys Banked Swap in shop → `RunData.pending_banked_swaps += 1`
2. On `Main._ready()` (next round start) → `Board.add_banked_swaps(RunData.pending_banked_swaps)` → `RunData.consume_pending_banked_swaps()`
3. `Board.add_banked_swaps(n)` → `_free_move_armed += n`
4. Mirrors `pending_bonus_moves` / Extra Turns pattern exactly.

### Interest system
Snapshot gold BEFORE the leftover-swap payout. Interest = `min(floor(gold_before / 50) × 10, 50)`. Pays at round end only. Interest Spike joker double-dips (pays mid-round too; round-end interest still fires).

### Shop weighting
Items and jokers share one weighted pool: `WEIGHT_COMMON=100, WEIGHT_UNCOMMON=30, WEIGHT_RARE=10`. Jokers are excluded from the pool if already owned (no stacking); items are never excluded (Banked Swap, shape boosts stack freely).

---

## Joker Catalog
See `Jokers.gd` for the full catalog (34 jokers: 7 on_match, 6 shape_4, 7 shape_intersection, 7 shape_5, 6 shape_square, 2 passive). Full descriptions archived in `CLAUDE_tommy_archive.md`. Square matches gate on owning any `shape_square` joker — 2×2 clusters are invisible otherwise.

---

## Future Plans
See `CLAUDE_tommy_archive.md` for the full brainstorm. Summary:
- **Ante system** — do not build until joker system is stable. Bundles rounds, adds vouchers + boss blinds.
- **Boss rounds** — color blackout, bomb tiles, gravity shift, wave-spawn, gold tax, board reshape.
- **Goal variety** — collect_color is wired; obstacles, jelly tiles, multi-goal choice TBD.
- **Art/audio** — lower priority; Tommy composes jazz-style.
