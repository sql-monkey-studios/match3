# Claude Context — Tommy
**Last updated:** April 20, 2026 — Reckless rename, banked swap Reckless fix, "Swaps" terminology, save migration.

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
- [x] Banked Swap shop item (common, 16g, repeatable instant)
- [x] Free Lookahead buff: each super candy activation banks **2** swaps (was 1)
- [x] Joker renamed: "Free Swap" → **"Reckless"** (id: `"reckless"`)
- [x] Save migration: `load_game()` replaces `"free_swap"` → `"reckless"` in loaded joker_slots
- [x] Reckless + banked swap interaction: armed banked swap absorbs the full cost of a Reckless matchless commit (0 net swaps)
- [x] Terminology: all user-facing "Moves" / "moves" display text → "Swaps" / "swaps" (Main.gd, Main.tscn)

**Pending:**
- Playtest + balance pass (full system: jokers, rarity, Free Lookahead banking, Sweet Glaze, shop persistence)
- Ante system + vouchers (do not build until joker system is stable)
- Boss rounds / special blind modifiers
- Goal variety (currently only "reach target score")

---

## Key Mechanics Reference

### Scoring formula
```
wave_base = Σ (BASE_SCORE_PER_TILE × shape_multiplier(tile.type)) over scored tiles
wave_base += bonus_chips  (Streak, Oversize, Score Spike, etc.)
wave_total = int(wave_base × cascade_multiplier(virtual_depth))
```
- `BASE_SCORE_PER_TILE = 10` — const in Board.gd. Future voucher idea: +1 per copy.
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

### Save file migration
`RunData.load_game()` iterates `joker_slots` after loading and replaces `"free_swap"` with `"reckless"`. Tommy's live save (with old id) is automatically upgraded on first load.

### Interest system
Snapshot gold BEFORE the leftover-swap payout. Interest = `min(floor(gold_before / 50) × 10, 50)`. Pays at round end only. Interest Spike joker double-dips (pays mid-round too; round-end interest still fires).

### Shop weighting
Items and jokers share one weighted pool: `WEIGHT_COMMON=100, WEIGHT_UNCOMMON=30, WEIGHT_RARE=10`. Jokers are excluded from the pool if already owned (no stacking); items are never excluded (Banked Swap, shape boosts stack freely).

---

## Joker Catalog Summary (all 34 wired)

**on_match (7):** Penny (+1g/match), Lucky Refund (10% swap refund), Streak (+2 chips/clean swap, cap 10), Oversize (+15 chips/tile beyond 3), Trickle (+1 swap/10 matches), Magnet (recolor 1 tile → most common), High Roller (20% swap refund)

**shape_4 (6):** Scatter (destroy 3 random, scored), Row Clearer, Column Clearer, Score Spike (+75 chips), Swap Refund (+1 swap), Gold Vein (+50g)

**shape_intersection (7):** Transmute (recolor all of one color → another), Area Bomb (3×3 destroy), Gravity Flip (gravity → right for cascade), Color Sweep (5×5 same-color destroy), Gilded (0.25×gold → chips), Free Lookahead (next swap free, 2 banked swaps per activation), Multiplier Surge (+1 virtual depth)

**shape_5 (7):** Swap Surge (+3 swaps), Jackpot (+1g per on-board tile of super's color), Full Cross (row+column clear), Score Nuke (+200 chips), Demolisher (5×5 destroy), Color Bomb (all tiles of super's color), Multiplier Lock (freeze cascade mult at current value for rest of round)

**shape_square (6):** Void (remove least-common color, unscored), Freeze Frame (pause gravity 1 cascade), Gold Cube (+round×10g), Score Mirror (×1.25 current score), Interest Spike (double-dip interest), Combo Seed (+3 virtual depth, persists in cascade)

**passive (2):** Shiny Candy (~12% tiles are shiny, +5g when scored), Reckless (matchless swaps commit at 2-swap cost; banked swap absorbs full cost for 0 net)

Square matches only exist when at least one `shape_square` joker is owned — 2×2 clusters are invisible otherwise.

---

## Future Plans

### Voucher ideas (one per ante, more powerful than shop items)
1. **Cascade Bonus** — move out of regular shop into voucher slot when ante system is built.
2. **Raise interest cap** — from 50g/round to 100g or uncapped.
3. **Extra joker slot** — +1 beyond base 5.
4. **Half-price rerolls** — each reroll rounded up (5g → 3g, 7g → 4g, ...)
5. **+1 chip per candy** — raises `BASE_SCORE_PER_TILE` from 10. Could stack.

### Ante system (do not build until joker system is stable)
- Bundles multiple rounds under one ante (like Balatro's Small/Big/Boss blind).
- Beating all rounds → voucher offer → next ante.
- Boss round at end of each ante.
- When building: (1) move Cascade Bonus out of `Items.catalog()` into a voucher catalog, (2) add ante tracking to RunData, (3) wire boss round trigger, (4) add voucher offer screen.

### Boss rounds (one per ante)
- **Color blackout** — one or more candy colors don't spawn this round.
- **Bomb tiles** — matching adjacent to a bomb subtracts score (or costs extra swaps). Matching the bomb itself gives bonus.
- **Gravity shift** — gravity direction randomizes each turn.
- **Wave-spawn** — tiles don't refill naturally; clear a threshold of tiles per turn to trigger a new wave.
- **Gold tax** — every swap costs 5g; lose if gold hits 0.
- **Board reshape** — circular, triangular, or reduced grid size.

### New joker / item ideas (brainstormed)
- **Double Vision** — when one swap creates two separate match groups simultaneously (not from cascade), trigger a powerful effect. May not be rare enough on a dense board.
- More TBD after ante/boss system shapes up.

### Goal variety (future)
- Currently only "reach target score". Planned: cotton candy obstacles (match adjacent to clear), jelly tiles (match inside to clear), match X of a given color, etc.
- Boss rounds always have one forced goal; normal rounds offer 2-3 choices.

### Art / audio (lower priority)
- Art: swap `Tile.gd`'s `_draw()` for `Sprite2D` textures; replace unicode HUD symbols with `[img]` BBCode. Type integer system (0–5) means no other code changes.
- Audio: Tommy composes (jazz style). Adaptive music / cascade sound escalation planned.

---

## Architectural Notes for Austin

- **RunData is the single source of truth.** Main, Shop, Board never hold their own gold/item/round state — always read/write RunData. Keeps scene transitions trivial.
- **Items as static data (Dictionaries in Items.catalog()).** New items = append to the list + add a handler in RunData.apply_purchase(). Board scoring reads permanent_items counts.
- **Jokers use the same pattern.** Jokers.catalog() is static data. RunData.joker_slots[] holds ids. Board dispatches on the ids at cascade/match time.
- **Board resets per round** (scene reload). Cross-round state lives entirely in RunData. Board's own state (`_streak_bonus`, `_trickle_counter`, `_round_mult_lock`, `_free_move_armed`, etc.) resets automatically.
- **Signal ordering matters.** `move_refunded` must emit BEFORE `move_made` when refunding in the same swap, so `moves_remaining` is correct before the decrement. This is especially critical in the Reckless + banked swap case.
- **`_free_move_armed_this_swap` promotion** prevents a Free Lookahead activation in swap N from being consumed by swap N's own refund check. The promotion happens at the END of `_try_swap`, after the consume path.
- **Model guidance:** Sonnet 4.6 for most tasks. Reach for Opus for large multi-file architecture or complex design work.
