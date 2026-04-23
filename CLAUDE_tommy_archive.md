# Claude Context — Tommy — Archive

Detailed session logs and notes that have been moved out of `CLAUDE_tommy.md` to keep it lean. This file is rarely needed — check `CHANGELOG.md` first for a readable summary of any session.

---

## Note on archived content

The full session logs from April 17–20, 2026 (core prototype, shop system, joker system Phases 1–3, HUD restructure, rarity system, etc.) are already documented in detail in `CHANGELOG.md`. Rather than duplicate them here, refer to the CHANGELOG entries for that date range.

What was archived out of `CLAUDE_tommy.md` on April 20, 2026:
- Session Log — April 17, 2026 — Core Match-3 Prototype Built
- Session Log — April 17, 2026 (later) — Shop System + Run Progression
- Session Log — April 18, 2026 — Joker System Phase 1 (architecture only)
- Session Log — April 18, 2026 (later) — Phase 1 playtest fixes
- Session Log — April 18, 2026 (even later) — Phase 2 (19 effects wired)
- Session Log — April 19, 2026 — Phase 3 (all 34 jokers) + starting-board fix
- Session Log — April 19, 2026 (continued) — Shop-side joker HUD
- Original brainstorm notes (April 17) — joker ideas, match-shape designs, shop architecture — now superseded by the implemented game
- Phase 2 and Phase 3 playtesting checklists — features are wired and tested

All of the above are either fully captured in CHANGELOG.md or are now reflected in the live code.

---

## Archived April 23, 2026

### Joker Catalog Summary (all 34 wired)

**on_match (7):** Penny (+1g/match), Lucky Refund (10% swap refund), Streak (+2 chips/clean swap, cap 10), Oversize (+15 chips/tile beyond 3), Trickle (+1 swap/10 matches), Magnet (recolor 1 tile → most common), High Roller (20% swap refund)

**shape_4 (6):** Scatter (destroy 3 random, scored), Row Clearer, Column Clearer, Score Spike (+75 chips), Swap Refund (+1 swap), Gold Vein (+50g)

**shape_intersection (7):** Transmute (recolor all of one color → another), Area Bomb (3×3 destroy), Gravity Flip (gravity → right for cascade), Color Sweep (5×5 same-color destroy), Gilded (0.25×gold → chips), Free Lookahead (next swap free, 2 banked swaps per activation), Multiplier Surge (+1 virtual depth)

**shape_5 (7):** Swap Surge (+3 swaps), Jackpot (+1g per on-board tile of super's color), Full Cross (row+column clear), Score Nuke (+200 chips), Demolisher (5×5 destroy), Color Bomb (all tiles of super's color), Multiplier Lock (freeze cascade mult at current value for rest of round)

**shape_square (6):** Void (remove least-common color, unscored), Freeze Frame (pause gravity 1 cascade), Gold Cube (+round×10g), Score Mirror (×1.25 current score), Interest Spike (double-dip interest), Combo Seed (+3 virtual depth, persists in cascade)

**passive (2):** Shiny Candy (~12% tiles are shiny, +5g when scored), Reckless (matchless swaps commit at 2-swap cost; banked swap absorbs full cost for 0 net)

### Future Plans (brainstorm)

#### Voucher ideas (one per ante, more powerful than shop items)
1. **Cascade Bonus** — move out of regular shop into voucher slot when ante system is built.
2. **Raise interest cap** — from 50g/round to 100g or uncapped.
3. **Extra joker slot** — +1 beyond base 5.
4. **Half-price rerolls** — each reroll rounded up (5g → 3g, 7g → 4g, ...)
5. **+1 chip per candy** — raises `BASE_SCORE_PER_TILE` from 10. Could stack.

#### Ante system (do not build until joker system is stable)
- Bundles multiple rounds under one ante (like Balatro's Small/Big/Boss blind).
- Beating all rounds → voucher offer → next ante.
- Boss round at end of each ante.
- When building: (1) move Cascade Bonus out of `Items.catalog()` into a voucher catalog, (2) add ante tracking to RunData, (3) wire boss round trigger, (4) add voucher offer screen.

#### Boss rounds (one per ante)
- **Color blackout** — one or more candy colors don't spawn this round.
- **Bomb tiles** — matching adjacent to a bomb subtracts score (or costs extra swaps). Matching the bomb itself gives bonus.
- **Gravity shift** — gravity direction randomizes each turn.
- **Wave-spawn** — tiles don't refill naturally; clear a threshold of tiles per turn to trigger a new wave.
- **Gold tax** — every swap costs 5g; lose if gold hits 0.
- **Board reshape** — circular, triangular, or reduced grid size.

#### New joker / item ideas (brainstormed)
- **Double Vision** — when one swap creates two separate match groups simultaneously (not from cascade), trigger a powerful effect. May not be rare enough on a dense board.
- More TBD after ante/boss system shapes up.

#### Goal variety (future)
- Currently only "reach target score". Planned: cotton candy obstacles (match adjacent to clear), jelly tiles (match inside to clear), match X of a given color, etc.
- Boss rounds always have one forced goal; normal rounds offer 2-3 choices.

#### Art / audio (lower priority)
- Art: swap `Tile.gd`'s `_draw()` for `Sprite2D` textures; replace unicode HUD symbols with `[img]` BBCode. Type integer system (0–5) means no other code changes.
- Audio: Tommy composes (jazz style). Adaptive music / cascade sound escalation planned.

### Architectural Notes for Austin
- **RunData is the single source of truth.** Main, Shop, Board never hold their own gold/item/round state — always read/write RunData. Keeps scene transitions trivial.
- **Items as static data (Dictionaries in Items.catalog()).** New items = append to the list + add a handler in RunData.apply_purchase(). Board scoring reads permanent_items counts.
- **Jokers use the same pattern.** Jokers.catalog() is static data. RunData.joker_slots[] holds ids. Board dispatches on the ids at cascade/match time.
- **Board resets per round** (scene reload). Cross-round state lives entirely in RunData. Board's own state (`_streak_bonus`, `_trickle_counter`, `_round_mult_lock`, `_free_move_armed`, etc.) resets automatically.
- **Signal ordering matters.** `move_refunded` must emit BEFORE `move_made` when refunding in the same swap, so `moves_remaining` is correct before the decrement. This is especially critical in the Reckless + banked swap case.
- **`_free_move_armed_this_swap` promotion** prevents a Free Lookahead activation in swap N from being consumed by swap N's own refund check. The promotion happens at the END of `_try_swap`, after the consume path.
- **Model guidance:** Sonnet 4.6 for most tasks. Reach for Opus for large multi-file architecture or complex design work.
