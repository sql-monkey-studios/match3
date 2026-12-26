# Printed-color jokers: each joker copy rolls a candy color (issue #135)

Status: draft, not approved by a person. Planned at `f5c5979` on `feat/issue-135-printed-color-jokers`.
Red-team: required (`docs/agents/planning.md`: the ticket changes the save format). Result 2026-12-23: PASS, 0 blocking, 8
non-blocking findings, all worked into this text afterwards.

Contract: issue #135, parent epic #134, and `tkneeland/match3:D62` (copy jokers keep the copied joker's printed color).
The ticket has no acceptance criteria, so section 6 derives them from its title, "Decided" list and open questions.
Unblocks #137 (color payoff jokers). Must not block #285 (buying a second copy of an owned joker, approved, not built).

## 1. What the code does now

- `RunData.joker_slots` is an array of plain ids. `joker_modifiers` (Negative) is keyed by joker id, so it cannot tell two
  copies of one joker apart.
- Paint (#136) shipped first, on a stand-in: one saved color per run, `RunData.paint_color`, rolled on first use. Its code
  and `CLAUDE.md` both say #135 replaces it.
- Jokers are gained in five places: shop buy (`apply_purchase`), Gold-tier challenge reward (`settle_challenge`), seed hatch
  (`SeedData.grant`), Debug Menu, playtest/scenario setup. All five end in `RunData.add_joker`.
- Shop offers are saved as `offer_ids` plus `offer_modifiers`, so a reload cannot reroll them.

## 2. Design

Settled by the ticket or D62:

- **S1** Every joker copy has a printed color, one of the six candy types, rolled when the offer appears. A reroll rolls again.
- **S2** Mirror's copy has the printed color of the joker it copies.

Planner calls (any of these can change at review):

- **D1 Storage: a parallel array.** New `RunData.joker_colors`, one int per slot, same order as `joker_slots`. `joker_slots`
  keeps its plain ids. Turning slots into dictionaries would touch about 35 readers in `scripts/` and about 150 test
  assignments for no gain, and keying by id (like `joker_modifiers`) breaks as soon as #285 allows duplicates.
- **D2 Missing color = -1**, never an error. Tests and tools assign `joker_slots` directly, so readers return -1 for a slot
  without a color, and `add_joker` / `move_joker` / remove / sell first pad or cut `joker_colors` to the slot count.
- **D3 Jokers not bought in the shop** (challenge, seed, debug, playtest) roll in `add_joker` when no color is passed.
- **D4 Rolls use their own `RandomNumberGenerator`** (local, like `SeedData.grant`), never `randi()`. Challenge and seed
  jokers arrive mid-round, and a global draw would shift seeded scenarios.
- **D5 Joker Polish**: its extra copy has the color of the polished joker (the first live copy, if there are several).
- **D6 Mirror also rolls a color of its own**, because the ticket says each copy does. While it copies something, its slot
  and tooltip show the copied color; when it copies nothing they show its own. Its description says it takes the color.
- **D7 Paint uses each copy's color**: every live copy repaints 2 candies to that copy's color, in slot order, and a copy
  never repaints a cell another copy painted on the same swap. This replaces `paint_color`.
- **D8 Blackout**: the shop still offers every color (the Blackout color is only rolled when the boss round starts). In that
  round a Paint copy printed in the Blackout color does nothing, as today, while copies in other colors still work. The
  joker tooltip in the round says so. No other joker reads the color yet.
- **D9 Display**: 20 px icon on the rarity line of the shop card; 18 px icon on the owned-joker slot between name and
  category; `Printed color: <icon>` in the tooltip.

## 3. Interfaces (`RunData`)

| Function | Returns |
|---|---|
| `static roll_printed_color() -> int` | 0..5, own generator |
| `add_joker(id, modifier := {}, color := -1)` | unchanged bool; a color outside 0..5 is rolled |
| `joker_color_at(i) -> int` | the color printed on slot `i`, or -1 |
| `effective_color_at(i) -> int` | same, but a Mirror that copies something gives the copied joker's color |
| `joker_copy_colors(id) -> Array` | one color per live copy: slots and Mirrors in slot order, then Polish. **Always the same length as `count_joker_copies(id)`**; Polish with no live copy gives -1 |

`mirror_target` and the color lookup must share one helper that finds the slot a Mirror resolves to, so they cannot disagree.
An offer dictionary carries `"printed_color": int`; the catalogs never do. #137 should read `joker_copy_colors`.

## 4. Scope

| File | Change |
|---|---|
| `scripts/RunData.gd` (**hot**) | the field, section 3, `add_joker` / `move_joker` / `remove_joker_at` / `sell_joker_at`, `apply_purchase` passing the offer's color, `start_new_run`, save, load, migration; remove `paint_color` and `paint_color_for_run`; rename `PAINT_COLOR_COUNT` to `CANDY_COLOR_COUNT` |
| `scripts/Shop.gd` (**hot**) | roll, save, restore and show the color |
| `scripts/Board.gd` (**hot**) | `_paint_repaint` and `_paint_pick` only |
| `scripts/JokerHud.gd` | slot icon, tooltip line, slot index passed to the suffix provider |
| `scripts/Main.gd` (**hot**) | `_joker_desc_suffix` takes the slot index; Blackout note |
| `scripts/Jokers.gd` (**hot**) | Paint and Mirror descriptions only |
| `scripts/DebugMenu.gd` | Clear All Jokers also clears `joker_colors` |
| `scripts/FeedbackOverlay.gd` | `_build_context` jokers line names the color (`paint:hexagon`), via `GameUI.shape_name` |
| `scripts/Scenarios.gd`, `scripts/PlaytestBoot.gd` | scenario key `joker_colors`; playtest `jokers=paint:5`; `paint_repaint`'s "in a run it is rolled once" text, no longer true |
| `tests/suite.gd`, `tools/scenario_suite.gd` | section 6 |
| `CLAUDE.md`, `changelog.d/`, `test-results/135/` | via `/wrapup`; evidence |

**Out of scope:** Red Devotion and any score effect (#137); duplicate offers and per-copy Negative (#285); prices or odds by
color; a color bias in the shop (the epic forbids it); the Polish and Joker Wax pickers; `FeedbackOverlay.call_state` (the hub
accepts a fixed set of keys); the `.tscn` files.

## 5. Steps

1. Post `Touching RunData.gd, Shop.gd, Board.gd (Paint), Main.gd (joker tooltip), Jokers.gd (two descriptions)` on #135. The
   ticket has no **Touches** list, so ask the triagemaster to add section 4's.
2. **RunData state, tests first.** Section 3 plus the four slot operations. Selling or removing drops that slot's color;
   moving carries it. Tests that read colors set `joker_colors` themselves and restore it with `joker_slots`; otherwise a
   color left by an earlier test is read.
3. **Save format, tests first.** `SAVE_VERSION` 5 -> 6.
   - `SAVED_FIELDS`: add `joker_colors`, drop `paint_color` (and its `SAVE_DEFAULTS` entry). `joker_colors` joins `SAVE_SPECIAL_LOAD`.
   - `_migrate_save`, `version < 6`, **after** the v5 Buffer step (which removes slots): if `joker_slots` is an array and
     `joker_colors` is absent, write one entry per slot: the old `paint_color` for `paint`, -1 for the rest. Erase
     `paint_color` always. Stays pure: no rolls here. A save without `joker_slots` gains no key.
   - `load_game`: build slots and colors in **one** loop, so pruning an unknown joker drops its color too. JSON gives floats:
     convert to int; anything missing, not a number or outside 0..5 is rolled. Extra colors are cut.
   - Known limit: an old save's rolled colors become permanent at the next save. Nothing the player had changes, because the
     only color in use (Paint's) is migrated.
   - Four existing tests pin version 5 (`tests/suite.gd` 983, 1235, 1243, 1279); move them to 6. Add a `_sentinel` case for `joker_colors`.
4. **Paint.** Loop over `joker_copy_colors("paint")`, picking `paint_candy_count(1)` cells per color and passing the cells
   already painted to `_paint_pick` as an optional skip argument. The `paint_color_override` test hook still replaces every
   copy's color. A color of -1 repaints nothing. Rewrite the parts of `_test_paint` that test `paint_color`.
5. **Shop.** `_roll_printed_colors(offers)` runs at the same three places as `_roll_negative_offers` (fresh shop, reroll,
   `_fill_offer_slots`) and skips items and sold slots. `_save_shop_state` writes `printed_color` into that offer's
   `offer_modifiers` entry. On restore a valid color is applied; a joker offer without one (a shop saved before this) is
   rolled and the shop saved at once, like the `padded` case, so a reload cannot reroll it.
6. **Display.** Shop card as in D9, drawn with `GameUI.shape_icon_bbcode`. Slot: a `ColorIcon` `TextureRect` made in
   `_ensure_slot` like `HoverFrame` (mouse ignored, found by name because slots are duplicated from Slot1), hidden for empty
   slots and for -1; the name label shrinks to y 3-53 and the icon sits at (21, 53). Tooltip line in `show_for_slot`; the Mirror status line
   adds the copied color's icon. The Blackout note belongs in `Main`, not `JokerHud`: `blackout_color` is still set in the
   shop after a boss round. Show it when `effective_joker_at(i)` is `paint` and `effective_color_at(i)` is the Blackout color, so
   a Mirror copying that Paint shows it too.
7. **Scenarios**, with real printed colors instead of the `paint_color` hook, checked by `expect_cells`:
   `printed_color_paint` (one Paint), `printed_color_mirror` (Mirror + Paint, different own colors, both paint Paint's color),
   `printed_color_two_paints` (two colors, 4 distinct cells).
8. Section 6, the synergy check, `/wrapup`, the PR. `CLAUDE.md`: Paint's "Color (interim)" text, the Mirror and Joker Polish
   notes, and a new printed-color note.

Order: 2 before all; 3 and 4 land together (removing `paint_color` breaks Paint otherwise); 5 before 6; 7 after 4.

## 6. Acceptance and verification

Run surface: local only, plus CI on the PR. No outside services. `G` = `~/Applications/Godot.app/Contents/MacOS/Godot`.
The save tests write `user://save_data.json` and restore the developer's real save; keep new save tests inside
`_test_save_roundtrip`. Playtests run with saving off. Evidence goes in `test-results/135/` and the PR body.

| # | Criterion | Check | Expected | Earliest |
|---|---|---|---|---|
| A1 | Every joker offer has a color 0..5 when it appears; items have none; a reroll rolls again; the 4th offer Wider Selection adds (bought in the shop, and on restore) has one and the other three keep theirs | scenario suite, new `printed_color_shop` check in the real Shop scene, forced joker offers | pass; all six colors seen over many rolls | step 5 |
| A2 | The joker you buy keeps the color shown on its card | same check: force the offer to each of 0..5, buy, compare `joker_color_at` (one buy could match by luck) | equal all six times | step 5 |
| A3 | Leaving and reopening the shop keeps the colors; an old saved shop gets colors once | same check: reopen twice, with and without `printed_color` in the saved state, passing the state through JSON | same colors both times | step 5 |
| A4 | Color follows its joker through reorder, sell and remove, also with two copies of one id | unit | pass | step 2 |
| A5 | Challenge, seed, debug and playtest jokers get a color | unit: `settle_challenge`, `SeedData.grant`, plain `add_joker` | 0..5 | step 2 |
| A6 | Color rolls do not draw from the global generator | unit: `seed(1)`, add a joker, `randi()` equals the value without the add | equal | step 2 |
| A7 | Colors survive save and load | the round-trip test covers every saved field; plus bad values (float, string, null, 9, short, long) | round-trips; bad values become 0..5; sizes match | step 3 |
| A8 | v5 saves load: Paint keeps its run color, other jokers get one | unit: `_migrate_save` and a real v5 file through `load_game`; also v4 with Buffer jokers before Paint, no slots, an unknown joker id between two known ones, already-v6 | pass; input not changed; second run changes nothing | step 3 |
| A9 | Mirror and Polish copies keep the original's color (D62) | unit: Mirror, chained Mirrors, Mirror copying nothing, Polish, Polish with no copy owned; length equals `count_joker_copies` in every case; scenario `printed_color_mirror` | pass | steps 2, 7 |
| A10 | Paint repaints to each copy's own color, never the same cell twice in a swap | unit; the three new scenarios; existing `paint_*` scenarios | pass | steps 4, 7 |
| A11 | Blackout: a Paint printed in that color repaints nothing, one in another color still works; the tooltip says so only in the round, also on a Mirror copying it | unit; tooltip checked in the real Main and Shop scenes | pass | steps 4, 6 |
| A12 | The color is readable on the card, the slot and the tooltip, in both looks | screenshots of shop and round; `_card_text_overflow` gives every joker offer a color, so `text_fit` and `wider_selection_shop` measure the icon at both card widths | readable, no overflow | step 6 |
| A13 | A new run starts with no colors | unit: `start_new_run` | empty | step 2 |
| D1 | Boot check | `$G --headless --path . --quit 2>&1 \| grep -E "SCRIPT ERROR\|Failed to load script"` | prints nothing | step 8 |
| D2 | Headless tests | `$G --headless --path . -s tests/run.gd` | 0 failed | step 8 |
| D3 | Scenarios | `$G --headless --path . -s tools/scenario_runner.gd -- --all` | 0 failed | step 8 |
| D4 | Manual playtest | `$G --path . -- --playtest scene=shop jokers=mirror,paint:5 gold=500`: buy a joker, reorder, play a full round | described in the PR | step 8 |
| D5 | CI green | PR checks | green | PR |

Screenshots need a windowed run with `shot=<png>`.

**What invalidates evidence:** `RunData` slot, color or save code: A1-A11, A13. `Shop`: A1-A3, A12. Paint code: A10, A11. `JokerHud`,
`Main` tooltip or the descriptions: A11, A12. Merging `origin/main`: D1-D3, and A7-A8 if `SAVE_VERSION` moved (then this
migration takes the next number).

**Candidate evidence from planning** (macOS, Godot 4.6.2, 2026-12-23):

- Baseline at `f5c5979`, no code changes: boot check printed nothing; tests 2103 passed, 0 failed; scenarios 77 passed, 0
  failed. Any code edit invalidates it.
- Layout trial in a throwaway copy (not in this branch): with the 20 px icon on the rarity line, `text_fit` and
  `wider_selection_shop` passed for every joker, Negative included, at both card widths. With the slot layout in step 6 every
  joker name takes at most 2 lines (30 px of the 50 available), and all six icons were easy to tell apart on the shop and round
  screens. This supports D9 only; A12 must be run again on the real change.

**Human gates:** no criterion needs a person before the PR. The plan itself is unapproved: D1-D9 are open to change until
someone accepts them, and `CLAUDE.md` treats invoking `/atlas-implement` as approving the contract. The conflict-risk label means `review-passed` must come from an account other than the author.

## 7. Risks and notes for the PR

- Until #137 ships, only Paint uses the color, so most jokers show a color with no effect yet. This follows the ticket; say it
  in the changelog.
- Paint gets a little stronger: the player can now choose its color, and two Paints can paint two colors.
- An older build that opens a v6 save ignores the colors and rolls a new Paint color; it does not crash.
- Synergies to confirm: Mirror, Polish, Relay (Paint is passive, so never relayed), Blackout and Multi-Debuff, Color Hoarder
  and Connoisseur (they read board colors, so nothing changes), Negative offers (color and Negative are independent).
