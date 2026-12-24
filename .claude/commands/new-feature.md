---
name: new-feature
description: Add a new joker, shop item, or game mechanic following established patterns
argument-hint: "joker | item | mechanic — brief description"
---

You are adding a new feature to the Match3 game. Follow the established patterns exactly.

## Step 1 — Identify the type
Determine if this is a:
- **Joker** (triggered by match shapes, passive, or on-match)
- **Shop Item** (instant, permanent, or consumable)
- **Game Mechanic** (board behavior, round structure, UI)

## Step 2 — Spec it out
Before writing any code, output a spec:
- Name, id (snake_case), category, rarity, cost, sell price (jokers: 50% floor)
- Effect description (plain English)
- Which files need to change
- Edge cases to consider

**Wait for approval before proceeding.**

## Step 3 — Implement
### For a new Joker:
1. Add entry to `Jokers.catalog()` in `scripts/Jokers.gd`
2. Add effect case in `Board._dispatch_super_effect()` or `Board._dispatch_on_match_effects()` in `scripts/Board.gd`
3. Add any new Board state vars at the top of `Board.gd` with a comment
4. If it needs a HUD element, add to `scenes/Main.tscn` + wire in `scripts/Main.gd`

### For a new Item:
1. Add entry to `Items.catalog()` in `scripts/Items.gd`
2. Add handler in `RunData.apply_purchase()` in `scripts/RunData.gd`
3. Add any RunData state needed (follow `pending_bonus_moves` pattern for round-start effects)
   - If the player uses it from a button in the round, add its row to `Main._make_item_rows` and a line to the `item_buttons` check (see "Item buttons" in `CLAUDE.md`)
4. If it needs a Board hook, add to `Board._resolve_cascade()` or scoring pipeline

### For a Mechanic:
Read `CLAUDE.md` architecture notes before touching anything. Changes to Board.gd cascade widely.

## Step 4 — Verify
- Does it follow the RunData-as-source-of-truth rule?
- Does it handle the round-reset correctly (Board resets, RunData persists)?
- If it touches signals: is `move_refunded` emitted BEFORE `move_made`?
- Add a one-line entry to CHANGELOG.md under today's date

## Step 5 — Check for synergies (mandatory)
Before reporting done, scan the existing catalog for jokers/items that could
interact with the new effect — both supportive (combos) and conflicting
(double-firing, ordering hazards, mutual exclusion). For each plausible
synergy:

- Trace the code path with both owned and confirm the behavior is correct.
- If it works, mention it in the joker/item description so players discover it.
- If it doesn't work or the right behavior is unclear, **stop and ask Tommy**
  rather than guessing. Don't ship a silent edge case.

Common interaction surfaces to check: Reckless (matchless commits), Free
Lookahead / banked swaps, Mult Lock (freezes cascade mult), Stonks (sell
value), boss modifiers (Blackout, Gold Drain, Minefield), and any joker in
the same category as the new one.
