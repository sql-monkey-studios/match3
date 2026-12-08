# Voucher + Content Pack — Parallel Implementation Plan

**Status:** Drafted 2026-05-13. To be deleted/archived once both PRs merge.
**Purpose:** Coordinate Tommy + Austin implementing the FUTURE_IDEAS.md voucher/item/joker brainstorm in parallel with minimal merge conflicts.

---

## Ground rules (read first, both devs)

1. **Branch naming:** Tommy → `feature/voucher-pack-tommy`. Austin → `feature/content-pack-austin`. Both branched off `main` at the same commit.
2. **APPEND, don't insert.** When adding catalog entries or `apply_purchase` cases, append to the end of the existing block. Inserting mid-block guarantees a merge conflict.
3. **Unique IDs only.** Both devs MUST use unique string IDs for everything (voucher/item/joker ids, RunData state field names). The plan below pre-assigns IDs — don't rename them.
4. **Don't refactor.** Resist the urge to clean up unrelated code while you're in there — every line you touch outside your lane is a potential conflict.
5. **Pre-flight sync:** Before opening either PR, both devs `git pull` and run the game locally to make sure their work still loads. If a conflict is inevitable, the second PR rebases on the first.
6. **Run `/wrapup` before opening each PR.** It refreshes the CONTENT-STATS block in README — both PRs will both touch that block, that's expected and merge-trivial.

---

## File ownership matrix

| File | Tommy's lane | Austin's lane | Conflict risk |
|------|--------------|---------------|---------------|
| `scripts/Vouchers.gd` | append constants + entries for Tommy's 13 vouchers | append constants + entries for Austin's 10 vouchers | **Medium** — both append to same catalog and constants block. Resolve via append-only discipline. |
| `scripts/Items.gd` | — | append 6 consumables + 3 permanents | **None** — Austin only |
| `scripts/Jokers.gd` | — | append 6 jokers | **None** — Austin only |
| `scripts/RunData.gd` | new state vars (clearly named); apply_purchase voucher cases | new state vars; apply_purchase voucher/item/joker cases | **High** — both touch `start_new_run` resets, `apply_purchase` match block, `serialize`/`deserialize`. Use append discipline. |
| `scripts/Shop.gd` | reroll cost computation (Stable Rerolls), rare weight (Rare Magnet), negative chance (Negative Mirror), shape-item discount (Shape Library), sell-refund % (Pawn Shop) | `NUM_OFFERS` (Wider Selection), free-reroll flag (Free Reroll), Bargain Hunter %-off | **High** — see Shop.gd subsection below |
| `scripts/Main.gd` | end-of-round gold (Generous Pension), Ante Stipend gift, Modest Goals target adjustment integration | round-start gold (Endowment), Quick Hands free swap, Saving Grace loss-prevention, Skip Token UI | **Medium** — different functions but adjacent. |
| `scripts/Board.gd` | Cascade Boost (cascade multiplier), Lucky Spawn (shiny spawn injection) | joker dispatch for Risk Taker / Color Hoarder / Sniper / Magpie / Buffer / Connoisseur | **Low** — different dispatch functions |
| `scripts/BoardScorer.gd` | Modest Goals (target reduction) — possibly via RunData helper instead | — | **None** — Tommy only |
| `scripts/RoundIntro.gd` | Branching Path (2→3 cards) | Foresight Permit (reroll alt) — **WAIT FOR TOMMY'S BRANCHING PATH TO MERGE FIRST** | **Serial** — see Phase 3 |
| `scripts/Bosses.gd` | — | — | Untouched |
| `scripts/BoardMatcher.gd` | — | — | Untouched |
| `README.md` (CONTENT-STATS block) | refreshed by `/wrapup` | refreshed by `/wrapup` | Trivial merge |

### Shop.gd specific zones (both devs touch this — read carefully)

To minimize collision in `Shop.gd`:

- **Tommy's adds go after line 21 (`REROLL_COST_INCREMENT`).** Add new constants for Stable Rerolls flag check, Rare Magnet multiplier, etc. in a clearly delimited block comment `# --- Tommy voucher pack constants ---`.
- **Austin's adds go after Tommy's block** (or at the bottom of the constants section if Tommy hasn't landed yet). Use `# --- Austin voucher pack constants ---`.
- For `_roll_offers` / `_apply_negative_modifier` / `_on_reroll_pressed`: each dev modifies their own logic in-place. Reading existing surrounding code carefully is the only protection here.
- For `NUM_OFFERS`: Austin changes the constant value usage. If Tommy reads `NUM_OFFERS` anywhere, it'll keep working — Austin's change is a single-point edit.

---

## Phased rollout

### Phase 1 — Pure data additions (parallel, low risk)

Both devs add their catalog entries. No logic yet — just dict appends and ID constants. Verify game loads. Optional but **strongly recommended**: open a tiny "scaffolding" PR each, get them merged FIRST, then branch off again for Phase 2.

- Tommy: append voucher IDs + dict entries to `Vouchers.gd`. All vouchers should have `"effect"` keys but no `apply_purchase` cases yet — they become no-ops, which is fine for verifying the game still loads.
- Austin: append item IDs + dict entries to `Items.gd`, joker IDs + entries to `Jokers.gd`, voucher entries to `Vouchers.gd`.

### Phase 2 — Logic implementation (parallel, hot zone)

Each dev implements the runtime effects of their entries. This is where most of the work and most of the merge risk lives. Follow file ownership matrix strictly.

### Phase 3 — Serial-only items

These must happen after a specific prerequisite lands:

- **Austin's Foresight Permit** — depends on Tommy's Branching Path being merged first (both touch RoundIntro.gd).
- **Austin's Saving Grace** + **Skip Token** — flagged below as needing design clarification. Recommend doing these LAST, possibly on a follow-up branch, after both Phase 2 PRs are merged.

---

## Tommy's work — 13 vouchers

### Pre-assigned voucher IDs (use these exact strings)

```gdscript
const VOUCHER_STABLE_REROLLS:    String = "stable_rerolls"
const VOUCHER_RARE_MAGNET:       String = "rare_magnet"
const VOUCHER_NEGATIVE_MIRROR:   String = "negative_mirror"
const VOUCHER_GENEROUS_PENSION:  String = "generous_pension"
const VOUCHER_PAWN_SHOP:         String = "pawn_shop"
const VOUCHER_BRANCHING_PATH:    String = "branching_path"
const VOUCHER_STEADY_HAND:       String = "steady_hand"
const VOUCHER_MODEST_GOALS:      String = "modest_goals"
const VOUCHER_CASCADE_BOOST:     String = "cascade_boost"
const VOUCHER_SHAPE_LIBRARY:     String = "shape_library"
const VOUCHER_LUCKY_SPAWN:       String = "lucky_spawn"
const VOUCHER_ANTE_STIPEND:      String = "ante_stipend"
const VOUCHER_SKIP_INSURANCE:    String = "skip_insurance"
```

### Per-voucher implementation notes

| Voucher | Cost | Where the logic lives | Notes |
|---------|------|----------------------|-------|
| Stable Rerolls | 150g | `Shop.gd` — wherever reroll cost is computed. Make `REROLL_COST_INCREMENT` effectively 0 when owned. | Easy. |
| Rare Magnet | 175g | `Shop.gd._roll_offers` — when picking from item/joker weights, double the `weight` field for entries with `rarity == "rare"` before rolling. | Don't mutate the cached catalog — duplicate first. |
| Negative Mirror | 125g | `Shop.gd._roll_negative_offers` — use a doubled chance (`NEGATIVE_OFFER_CHANCE * 2`) when owned. | One-line change. |
| Generous Pension | 150g | `Main.gd` line 382 area — `RunData.leftover_swap_gold` adds +2 per swap when owned. | One-line change. |
| Pawn Shop | 150g | `RunData.sell_joker_at` and `Items.gd` sell handling — return `int(cost * 0.75)` instead of `cost / 2` when owned. | Touches a couple of spots. |
| Branching Path | 125g | `RoundIntro.gd` — show 3 cards (Score + 2 alts) instead of 2 (Score + 1 alt). Update card layout. Pool draw needs to pick 2 distinct non-Score conditions instead of 1. | UI work. |
| Steady Hand | 175g | `RunData.compute_target_for` — when owned, skip the `1 + 0.5 × picks` multiplier (or set picks effective to 0 for scaling purposes). | Thin guard. |
| Modest Goals | 200g | `RunData.compute_target_for` — multiply final target by 0.9 when owned. Applies to Score, Collect Color, Cotton Candy, Jelly. | Multiplies; rounds down. |
| Cascade Boost | 150g | `BoardScorer.cascade_multiplier` — treat as if player had +1 implicit `cascade_bonus` item when owned. | Easiest is a helper `RunData.effective_cascade_stacks()`. |
| Shape Library | 125g | `Shop.gd._format_price` (or wherever item cost is displayed/charged) — when owned and `effect == "shape_multiplier"` or `"spawn_tilt"`, halve the price. | Cost computed at purchase time too — both display and `apply_purchase` need the discount. |
| Lucky Spawn | 100g | `Board.gd` — wherever new tiles spawn and shiny chance is checked. Add 5% shiny chance from voucher in addition to the joker's chance. | Check that shiny logic respects voucher even without joker. |
| Ante Stipend | 125g | `Main.gd` start-of-ante logic (where `_roll_ante_voucher` is called). When ante advances, give 1 random common item via `Items.get_random_common()` + `RunData.apply_purchase`. | Trigger once per ante crossover, not per round. |
| Skip Insurance | 175g | **Complex.** Track `RunData.gold_spent_this_shop_visit: int`. On round loss, if this voucher owned and not yet used this run, refund 50% of last shop's spend at next shop. Add `RunData.skip_insurance_used: bool`. | Lowest priority — could land in follow-up PR. |

### State to add to RunData.gd

Tommy's new vars (put them in a clearly commented block):

```gdscript
# --- Tommy voucher pack state ---
var gold_spent_this_shop_visit: int = 0
var skip_insurance_used: bool = false
var pending_insurance_refund: int = 0
```

Reset all three in `start_new_run`. Reset `gold_spent_this_shop_visit` in `advance_round` when entering a new shop.

### Tommy's agent prompt (paste into a fresh Sonnet session)

```
You are implementing 13 new vouchers for a Godot 4 match-3 roguelike. The full plan
is in IMPLEMENTATION_PLAN.md at the repo root — read it before starting, especially
the "File ownership matrix" and "Tommy's work" sections.

CRITICAL boundaries:
- DO NOT touch scripts/Items.gd, scripts/Jokers.gd, or scripts/Bosses.gd.
  Austin owns those.
- DO NOT touch RoundIntro.gd for Foresight Permit — that's Austin's. Branching
  Path (changing 2 cards → 3 cards) IS yours.
- In shared files (Vouchers.gd, RunData.gd, Shop.gd, Main.gd, Board.gd) use
  APPEND-only edits. Add new entries/cases at the end of existing blocks.

Use the exact voucher IDs listed in IMPLEMENTATION_PLAN.md — don't rename them.

Work order (easiest first):
1. Add all 13 voucher ID constants + dict entries to Vouchers.gd. Verify game
   loads (vouchers appear as no-ops).
2. Stable Rerolls, Rare Magnet, Negative Mirror, Generous Pension (all
   Shop.gd / Main.gd tweaks).
3. Pawn Shop, Cascade Boost, Shape Library, Lucky Spawn.
4. Steady Hand, Modest Goals (touches RunData.compute_target_for).
5. Branching Path (RoundIntro layout — bigger change).
6. Ante Stipend (start-of-ante hook).
7. Skip Insurance LAST — it's the most complex; could be deferred to a
   follow-up PR if time-constrained.

For each voucher: implement the effect, then manually playtest the run to
confirm it fires. The DebugMenu (`DebugMenu.gd`, gated by DEBUG_MENU_ENABLED)
can grant vouchers directly for testing.

When all are working: run /wrapup, then open a PR titled
"feat: voucher pack — Tommy's 13 (stable rerolls, rare magnet, ...)" against main.
```

---

## Austin's work — 10 vouchers + 6 consumables + 2 permanents + 6 jokers

(Super Catalyst cut from the pack — see Design decisions.)

### Pre-assigned voucher IDs

```gdscript
const VOUCHER_CRYSTAL_BALL:      String = "crystal_ball"
const VOUCHER_FORESIGHT_PERMIT:  String = "foresight_permit"
const VOUCHER_BARGAIN_HUNTER:    String = "bargain_hunter"
const VOUCHER_COMPOUND_INTEREST: String = "compound_interest"
const VOUCHER_ENDOWMENT:         String = "endowment"
const VOUCHER_WIDER_SELECTION:   String = "wider_selection"
const VOUCHER_FREE_REROLL:       String = "free_reroll"
const VOUCHER_QUICK_HANDS:       String = "quick_hands"
const VOUCHER_SAVING_GRACE:      String = "saving_grace"
const VOUCHER_SKIP_TOKEN:        String = "skip_token"
```

### Pre-assigned item IDs

Consumables:
```gdscript
"foresight", "tile_freeze", "match_mulligan", "detonator", "mystery_box", "color_convert"
```

Permanents:
```gdscript
"loose_pockets", "easy_money"
```

### Pre-assigned joker IDs

```gdscript
"risk_taker", "color_hoarder", "sniper", "magpie", "buffer", "connoisseur"
```

### Per-voucher implementation notes

| Voucher | Cost | Where the logic lives | Notes |
|---------|------|----------------------|-------|
| Crystal Ball | 150g | `RunData._roll_boss` already populates `ante_boss_id` at ante start. Just expose it in UI when voucher owned. May need a `next_ante_boss_id` if it doesn't exist yet (it rolls fresh each ante). | UI work. |
| Foresight Permit | 100g | `RoundIntro.gd` — add a "Reroll alt" button when voucher owned. **Wait for Tommy's Branching Path to land before implementing.** | See Phase 3. |
| Bargain Hunter | 175g | `Shop.gd` price display + `RunData.apply_purchase` charge — 25% off all items/jokers (not vouchers). | Round down. |
| Compound Interest | 150g | `Main.gd:385` — interest is `(gold_before / 50) * 10`. Change to `(gold_before / 40) * 10` when owned (1g per 4g). | One-line. |
| Endowment | 200g | `Main.gd` `_ready` start-of-round hook — add 20g via `RunData.add_gold(20)` when voucher owned. | Every round, not every ante. |
| Wider Selection | 150g | `Shop.gd:21` — `NUM_OFFERS = 4` when owned. Layout may need to be checked for fit. | Test that 4 cards display correctly. |
| Free Reroll | 75g | `Shop.gd._on_reroll_pressed` — if `_reroll_count == 0` and voucher owned, skip charging gold. | Stacks with Half-Price Rerolls cleanly. |
| Quick Hands | 125g | `Main.gd` start-of-round — set a `RunData.quick_hands_available: bool = true` flag. First swap that consumes a move checks the flag, sets it false, refunds the move. | Adjacent to Reckless / Free Lookahead logic. |
| Saving Grace | 200g | **Complex — needs clarification.** Track `RunData.saving_grace_used: bool`. On round loss, if voucher owned and not used, grant +3 swaps and re-enter the round. Touches game-over flow. | **Confirm with user before coding the loss-prevention path.** |
| Skip Token | 150g | **Complex — needs clarification.** Track `RunData.skip_tokens_used_this_ante: int`. UI: add "Skip round" button on non-boss rounds. On skip: advance round, no shop reward. Reset counter on ante crossover. | **Confirm with user: does "auto-clears at minimum score" mean instant-win, or skip the round entirely?** |

### Per-item implementation notes

Most items follow the existing `Items.catalog()` + `RunData.apply_purchase` "consumable" branch + `Board.gd` consumable handler pattern. Reference Cherry Pick / Barrel Roll / Chromatic Bomb as templates.

| Item | Cost | Notes |
|------|------|-------|
| Foresight (consumable) | 20g | Reveal next 5 tiles per column. Needs a peek-overlay UI. Reads `Board._spawn_queue` or generates a deterministic preview. |
| Tile Freeze (consumable) | 30g | Click a tile to lock; tile ignores gravity for 3 swaps. Add `Tile.frozen_remaining: int`. |
| Match Mulligan (consumable) | 25g | Sets a `RunData.mulligan_armed: bool` flag. Next failed swap is forgiven once. |
| Detonator (consumable) | 55g | Click any tile, destroy 5-tile + shape. Score normally. No swap cost. Modeled on Cherry Pick. |
| Mystery Box (consumable) | 50g | On use: roll random uncommon (95%) or rare (5%) from Items.catalog and grant via `apply_purchase`. |
| Color Convert (consumable) | 25g | Two-step UI: pick color X, pick color Y. Convert one random X tile to Y. |
| Loose Pockets (permanent) | 80g | Reads in `Main._apply_round_state` — add `RunData.permanent_items.count("loose_pockets")` to starting swaps. |
| Easy Money (permanent) | 55g | Add +1 to each gold-paying joker trigger (Penny, Gold Vein, Jackpot, Gold Cube, Interest Spike) in `Board.gd` dispatch. Multiply per copy owned. |

### Per-joker implementation notes

All jokers go in `Jokers.gd` catalog + a dispatch case in `Board.gd` (`_dispatch_super_effect` for shape jokers at line 1446, `_dispatch_on_match_effects` for on_match/passive at line 1543).

| Joker | Category | Notes |
|-------|----------|-------|
| Risk Taker | on_match | +50% base chips while `moves_remaining ≤ 3`. Modify the `wave_base` calc. Combos with Last Stand. |
| Color Hoarder | on_match | Track per-round per-color match count in `Board._color_match_count: Dictionary`. +20 base chips for matches in a color you've matched 5+ times this round. |
| Sniper | shape_4 | On super activation, find nearest unactivated super on board and detonate it. |
| Magpie | shape_4 | On super activation, +2g per same-colored tile destroyed in the activation. |
| Buffer | passive | First failed swap each round doesn't cost a move. Track via `Board._buffer_used_this_round: bool`. |
| Connoisseur | passive | Track per-round colors matched in a `Board._connoisseur_colors_seen: Dictionary`. +0.05× cascade multiplier per unique color (cap +0.30×). |

### State to add to RunData.gd

```gdscript
# --- Austin voucher pack state ---
var quick_hands_available: bool = false
var saving_grace_used: bool = false
var skip_tokens_used_this_ante: int = 0
var mulligan_armed: bool = false
```

Reset on `start_new_run` and (for round-scoped flags) `advance_round`.

### Austin's agent prompt (paste into a fresh Sonnet session)

```
You are implementing a content pack for a Godot 4 match-3 roguelike:
10 vouchers + 6 consumables + 3 permanents + 6 jokers. The full plan is in
IMPLEMENTATION_PLAN.md at the repo root — read it before starting, especially
the "File ownership matrix" and "Austin's work" sections.

CRITICAL boundaries:
- DO NOT touch scripts/BoardScorer.gd — that's Tommy's.
- DO NOT implement Foresight Permit yet — it requires Tommy's Branching Path
  to merge first (both touch RoundIntro.gd). Save it for a follow-up.
- For Saving Grace and Skip Token: ASK THE USER for clarification on the loss
  prevention flow / skip behavior before coding. Don't guess.
- In shared files (Vouchers.gd, RunData.gd, Shop.gd, Main.gd, Board.gd) use
  APPEND-only edits.

Use the exact IDs listed in IMPLEMENTATION_PLAN.md — don't rename them.

Work order (easiest first):
1. Add all voucher/item/joker entries to Vouchers.gd / Items.gd / Jokers.gd.
   No logic yet. Verify game loads.
2. Voucher logic — easy ones first: Compound Interest, Endowment, Free Reroll,
   Wider Selection, Bargain Hunter, Crystal Ball.
3. Quick Hands (round-scoped state).
4. New items — start with Mystery Box, Color Convert, Detonator, Match
   Mulligan (modeled on existing consumables).
5. Foresight + Tile Freeze (need new UI).
6. Permanents: Loose Pockets, Easy Money. Skip Super Catalyst until user
   confirms the balance.
7. New jokers — Risk Taker, Color Hoarder, Sniper, Magpie, Buffer,
   Connoisseur. Each needs a Board.gd dispatch case.
8. DEFER: Saving Grace, Skip Token, Foresight Permit, Super Catalyst (all
   need either design clarification or to wait for Tommy's branch).

Reference existing patterns:
- Joker dispatch lives at Board.gd:1446 (_dispatch_super_effect) and
  Board.gd:1543 (_dispatch_on_match_effects).
- Consumable items: see Cherry Pick / Barrel Roll / Chromatic Bomb in Board.gd.
- New joker checklist: Jokers.gd catalog entry + Board.gd dispatch +
  description in tooltip + check synergies per CLAUDE.md.

The DebugMenu can grant items/jokers directly for testing.

When all are working: run /wrapup, then open a PR titled
"feat: content pack — Austin's 10 vouchers + 6 items + 3 permanents + 6 jokers".
```

---

## Design decisions (locked in 2026-05-13)

1. **Saving Grace → silent auto-restore.** When the player is about to lose a round, the voucher fires automatically with no prompt: refund +3 swaps, mark voucher used, player keeps playing. If they still can't win after that, normal loss.
2. **Skip Token → instant-win at minimum target.** Skipping a non-boss round auto-clears at exactly the target score (0 leftover swap gold). Player still proceeds to the shop normally. Skip counter resets per ante.
3. **Super Catalyst → cut from the pack.** Don't implement. Austin's permanent items drop from 3 → 2 (Loose Pockets, Easy Money). FUTURE_IDEAS.md keeps it for later reconsideration.
4. **Voucher stacking → all stack, reroll cost floored at 0g.** Order of application: (1) Free Reroll zeroes the first reroll. (2) Stable Rerolls drops escalation so base stays at `REROLL_BASE_COST`. (3) Half-Price Rerolls halves the result. (4) Floor at 0. Implementation lives in the `RunData.effective_reroll_cost()` helper (see below).

---

## Code reference anchors (verified 2026-05-13)

Paste these into the agent prompt so it doesn't burn time exploring.

### Voucher effect sites

| Lever | File:line | Notes |
|-------|-----------|-------|
| Reroll cost computation | [Shop.gd:319](scripts/Shop.gd:319) `_current_reroll_cost()` | Already reads `VOUCHER_HALF_PRICE_REROLLS`. Both new reroll vouchers wire here. |
| Reroll button handler | [Shop.gd:478](scripts/Shop.gd:478) `_on_reroll_pressed()` | Increments `_reroll_count`. |
| Interest calc | [Main.gd:384-386](scripts/Main.gd:384) | `(gold_before / 50) * 10`, capped. Compound Interest changes the divisor. |
| End-of-round gold | [Main.gd:382](scripts/Main.gd:382) | `RunData.leftover_swap_gold(moves_remaining)` (10g each for the first 5, 1g after). Generous Pension adds +2 per swap inside the helper. |
| Round-end flow | [Main.gd:357](scripts/Main.gd:357) `_end_round(won)` | Saving Grace's auto-restore intercepts here BEFORE `_end_round(false)` fires. |
| Win-condition target | [RunData.gd:275](scripts/RunData.gd:275) `compute_target_for(type)` | Steady Hand + Modest Goals both modify here. |
| Cascade multiplier | [BoardScorer.gd:35](scripts/BoardScorer.gd:35) `cascade_multiplier(depth, mult_lock)` | Cascade Boost adds +1 implicit stack. |
| Shape multiplier | [BoardScorer.gd:18-22](scripts/BoardScorer.gd:18) | Reads `Items.shape_multiplier_id_for_type`. |
| Joker sell-price | [RunData.gd:564](scripts/RunData.gd:564) `get_joker_sell_price`, line 581 sell flow | Pawn Shop returns `int(cost * 0.75)` instead of `cost / 2`. |
| Shop offer roll | [Shop.gd:108](scripts/Shop.gd:108) `_roll_offers(NUM_OFFERS)` | Wider Selection swaps the count. Rare Magnet doubles `weight` on rares before rolling. |
| Negative offer chance | [Shop.gd:240](scripts/Shop.gd:240) `if randf() < RunData.NEGATIVE_OFFER_CHANCE` | Negative Mirror doubles the threshold here. |
| Boss roll | `RunData._roll_boss` (called in `start_new_run` + the ante-crossing branch of `advance_round`) | Crystal Ball needs `next_ante_boss_id` exposed in UI — `ante_boss_id` is the current. |
| Shiny spawn | [Board.gd:309](scripts/Board.gd:309) and [Board.gd:2023](scripts/Board.gd:2023) | `if _player_has_joker("shiny_candy") and randf() < SHINY_SPAWN_CHANCE`. Lucky Spawn adds a voucher-or branch. |

### Pattern templates to mirror (existing implementations)

| New feature | Mirror this existing pattern |
|-------------|------------------------------|
| Foresight (preview spawns) | New territory — no exact precedent. Read `Board.gd` refill flow as background. |
| Tile Freeze (locked tile) | Closest analog: Blackout boss tiles in `BoardMatcher._is_matchable`. New `Tile.frozen_remaining` field. |
| Match Mulligan (forgive failed swap) | Set a `RunData.mulligan_armed` flag; check in the matchless-swap branch of `Board._try_swap`. |
| Detonator (click+blast) | Mirror Cherry Pick: `Board.gd:342` arm dispatch + `Board.gd:670-705` handler. |
| Mystery Box (random unwrap) | New territory but trivial — roll `Items.catalog()` filtered by rarity, call `RunData.apply_purchase`. |
| Color Convert (X→Y on board) | Mirror Chromatic Bomb (color-picker flow): `Board.gd:980-984`, `ShapeColorPicker.gd`. |
| Joker dispatch (Risk Taker, Color Hoarder) | On-match site: `Board.gd:1543` `_dispatch_on_match_effects` + Penny example at line 1579. |
| Joker dispatch (Sniper, Magpie) | Super-effect site: `Board.gd:1446` `_dispatch_super_effect` + Scatter example at line 1449. |
| Joker dispatch (Buffer, Connoisseur) | Passive site: not dispatched per-event — read state inline (e.g., Last Stand reads `moves_remaining` inside `cascade_multiplier`). |
| New consumable button on HUD | Wildcard Candy is the most recent — see `Main._refresh_wildcard_candy_button` + the constant declaration block at the top of `Main.gd`. |

### Where each voucher's `apply_purchase` case goes

[RunData.gd:471-474](scripts/RunData.gd:471) — the existing `"voucher":` case. Append `match item_id:` sub-cases (or `elif` clauses) for any voucher needing per-purchase setup (most just need `purchased_vouchers.append(item_id)` which is already handled). Examples needing extra setup: Quick Hands (set `quick_hands_available = true` only on round start, not on purchase).

---

## DebugMenu integration

**The good news:** [DebugMenu.gd](scripts/DebugMenu.gd) auto-iterates `Jokers.catalog()`, `Items.catalog()`, `Vouchers.catalog()`, and `Bosses.catalog()`. Every new entry in those catalogs **automatically gets an "Add" button in the debug menu** — no DebugMenu changes needed for the bulk of the work.

**What needs explicit DebugMenu additions:**

- *(Optional)* A "Force loss" or "Set swaps = 0" button for testing Saving Grace's auto-restore. The existing gold spinbox / round spinbox section is the right pattern to mirror — add a `swaps_remaining` SpinBox + Set button below Round.
- *(Optional)* A "Trigger Skip Token" button for fast-testing Skip Token's instant-clear path (otherwise testing requires a full round).
- No changes needed for items, jokers, or vouchers if they only require the standard catalog-add flow.

Recommended: skip DebugMenu changes in the initial PRs. Add them as a tiny follow-up if testing proves awkward.

---

## Pre-staged helpers (already added to RunData.gd)

Both agents should USE these helpers rather than reimplementing the voucher checks inline. The stubs are added to `RunData.gd` with `TODO` comments — each agent fills in their voucher's branch:

| Helper | Owner to wire it up | Used by |
|--------|---------------------|---------|
| `leftover_swap_gold()` | Tommy (Generous Pension) | `Main._end_round` line 382 |
| `effective_interest_divisor()` | Austin (Compound Interest) | `Main._end_round` line 385 |
| `effective_sell_refund_pct()` | Tommy (Pawn Shop) | `RunData.get_joker_sell_price` line 567 |
| `effective_shop_offer_count()` | Austin (Wider Selection) | `Shop._ready` line 108 + 484 |
| `effective_negative_chance()` | Tommy (Negative Mirror) | `Shop._roll_negative_offers` line 240 |
| `effective_cascade_bonus_stacks()` | Tommy (Cascade Boost) | `BoardScorer.cascade_multiplier` |
| `effective_reroll_cost(reroll_count)` | **BOTH** (Free Reroll + Stable Rerolls) | `Shop._current_reroll_cost` line 319 |

**Important — the reroll-cost helper is the only shared-write zone in the helpers.** Tommy fills in the Stable Rerolls branch; Austin fills in the Free Reroll branch; both apply in the order documented in the stub comments. Half-Price Rerolls stays in `Shop._current_reroll_cost` as it was (just operating on the helper's return value).

---

## Wrap-up checklist (each dev, before opening PR)

- [ ] `git pull` from main; rebase if needed
- [ ] Game loads without GDScript errors
- [ ] Each new voucher/item/joker tested via DebugMenu
- [ ] CHANGELOG.md entry written
- [ ] `/wrapup` run (refreshes CONTENT-STATS block in README)
- [ ] PR opened against main with clear title and per-feature checklist in body
