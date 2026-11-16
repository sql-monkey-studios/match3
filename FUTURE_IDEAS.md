# Future Ideas & Backlog

Brainstormed features, mechanics, and design ideas. Not prioritized — just a place to capture everything so it isn't lost.

---

## Vouchers

The voucher pool currently sits at 23 catalog entries (3 pre-existing + Tommy's 12 + Austin's 8). Four more are designed but deferred (see below), with constants pre-staged in `Vouchers.gd`. The notes below cover what's still on the backlog.

### Design notes (read before implementing more)

- **Reroll-related vouchers stack into "free rerolls" territory fast.** Half-Price Rerolls + Free Reroll + Stable Rerolls in one run makes the shop trivial. Decide whether overlapping vouchers stack freely or whether some pairs should be mutually exclusive in a run.
- **Per-ante voucher rolls mean rarer is fine.** Only one voucher is offered per ante (max ~8 per run). A roster of 15–20 means players see different ones each run — don't worry about variety being "wasted."
- **Don't duplicate joker effects.** Vouchers should hit *meta* levers (economy, shop, slots, pacing). Anything that changes tile-swap rules or per-match scoring is the jokers' job.
- **Watch for cost compounding.** "% off everything" vouchers stack multiplicatively with sell-value vouchers (you buy at a discount, sell at a premium). Tune percentages knowing the worst case.

### Foresight Permit (~$100) — deferred from May 14 PR
During RoundIntro, lets the player reroll the alt-condition card once per round. Counters bad-luck draws on the random alt offer. Deferred because Tommy's Branching Path (3-card layout) complicates the integration — per-card reroll? Top-level reroll? Constant `VOUCHER_FORESIGHT_PERMIT` is already declared in `Vouchers.gd`.

### Wider Selection (~$150) — deferred from May 14 PR
Shop offers 4 items instead of 3. `Shop.gd` already calls `RunData.effective_shop_offer_count()` which returns 3 with a TODO marker. Needs a runtime Card4 duplicate in `Shop.gd` + layout pass; `Shop.tscn` only has 3 `$Card1..$Card3` panels. Constant `VOUCHER_WIDER_SELECTION` is already declared.

### Skip Insurance (~$175) — needs survivable-loss path
If you fail a round once per run, refund 50% of gold spent in the prior shop visit. Implementation needs per-shop spend tracking. **Cut from Tommy's May 14 voucher pack PR** because losing a round currently calls `delete_save()` and ends the run — there's no continue path for the refund to land at the next shop. Revisit once Austin's Saving Grace (or another continue-from-loss mechanic) lands.

### Easier access to swap-pool increases — Tommy feedback May 16
Tommy: "it should be easier for the player to find ways to increase their swap pool." Existing sources today: Loose Pockets (permanent +1 swap/copy, $80), Banked Swap consumable, Quick Hands voucher, Saving Grace voucher, Buffer joker (requires Reckless). Vague request — multiple levers to pick from: drop Loose Pockets cost; introduce a low-priced common consumable that's strictly worse than Banked Swap but more available; bias the shop pool slightly toward swap-related entries when the player has < N swaps reserve; add a starter "+1 swap" perk on ante 1 R1. Pick a knob deliberately rather than reaching for the first one.

### Voucher reroll (no $ yet) — Tommy feedback May 15
Give the player a way to reroll the offered ante voucher in the shop. Currently the ante voucher is locked once `ante_voucher_id` is rolled in `start_new_run` / `advance_round` — you see the same offer across all 3 shops in the ante with no way to swap. Could be a consumable, a voucher itself (probably bad — meta-voucher), or a paid shop button (most likely). Open question: does it cost gold like a normal reroll, and does Half-Price Rerolls apply?

---

## Items / Mechanics rework

### Color Sense → "stuck-hint" passive (replace the consumable)
Right now Color Sense is a $15 consumable that calls `BoardMatcher.find_potential_swap_match_cells` and highlights every swap that produces a match — typically a lot of tiles light up at once, which is closer to a cheat-sheet than a hint. Rework idea:

- Drop it from the shop catalog entirely (no longer buyable).
- Replace with a passive "anti-stuck" hint that triggers automatically after the player has been idle on a board for ~10s (or after N matchless swaps in a row, TBD). Surface 1–2 candidate swaps, not the full set.
- Pick candidates by preferring swaps that produce the largest / most-cascading matches so the hint is genuinely helpful, not noise.
- Keep `find_potential_swap_match_cells` — it's the right primitive, just call it with a "top-k by match size" filter.

Open question: should this be unconditional (always on, training-wheels for new players) or gated to ante 1–2 only? Probably unconditional with a settings toggle.

Implementation note: the existing ColorSenseOverlay can stay — it's the renderer. What changes is the trigger (idle timer instead of consumable activation) and the filter on the cell set.

### "Only one match available" highlight — Tommy idea May 16
Tommy: "if there's only 1 available match to make, maybe highlight it for the player? candy crush does this." Probably folds into the Color Sense rework above — when `BoardMatcher.find_potential_swap_match_cells` returns exactly one swap, surface it via ColorSenseOverlay automatically (no idle timer needed; the player's options are uniquely constrained). Could ship as a focused subset of the stuck-hint passive.

---

## Jokers

### Gold-scaling chips/mult joker — Tommy idea May 16
Tommy: "joker that slightly adds either to your base chips or mult based on how much gold you have." Direction: small flat bonus that scales sublinearly with current gold (e.g. `+sqrt(gold) / N chips` or `+gold / 100 mult`). Synergy with Greed Token / Spice Up / Interest Spike / Endowment voucher. Watch out for runaway loops where the joker funds itself via the gold it nets. Probably an on_match joker; rare; ~$150.

### Candy Crush (Legendary, ~$200)
Swapping any candy adjacent to a super candy activates the super — no match required. Costs 1 swap (the activation is its own recognized case in `_try_swap`, NOT treated as a matchless swap, so Reckless does not fire and the player is never penalized). The adjacent tile doesn't matter and returns to its original cell after activation; only the super's effect fires. The swap still calls `move_made` normally so HUD, Last Stand, and swap-count logic stay correct.

Key synergies:
- **Sniper** — deliberately activate a super to chain into the nearest other on-board super. The dream combo for a super-stacking build.
- **Echo** — first super activation each round fires twice; pairs with deliberate timing from this joker.
- **Patience is Key** — still rewards keeping supers on board; this joker just makes them easier to pull the trigger on.
- **Long Reach / Diagonal Hop** — more super-forming opportunities = more ammo for deliberate activations.

Implementation note: add a super-adjacent-swap check at the TOP of `_try_swap`'s matchless branch (before Sticky Candy, before Reckless) so it fully short-circuits.

---

## Boss Round Ideas (Balatro Boss Blind Inspired)

### Smaller / Alternate-Shaped Board
Board shrinks (e.g., 6×6) or changes shape (circular grid, triangle, etc.) to reduce room for maneuver.

### Adjacent-bomb auto-detonate — Minefield variant — Jory feedback May 19
Jory: "maybe 3+ bombs connected also blows them up or something." Companion idea to the May-19 defuse-zone widening for early antes. When 3+ bomb tiles are orthogonally adjacent (line of 3 or an L-shape), they auto-detonate together — counts as a defuse for objective purposes (no swap penalty) but doesn't score. Gives the player a second tool against stuck-bomb scenarios beyond the defuse zone, and creates a "match bombs to clear bombs" mini-mechanic. Hook site: end-of-cascade scan in `Board._resolve_cascade`, run a flood-fill over bomb tiles before `_check_bomb_defuses()` so connected clusters resolve before bottom-row defuse. Open questions: should the connected-bomb cluster also damage neighboring tiles like a normal detonation? Probably not — that would turn it into a free 3×3 blast and trivialize Minefield. Cluster threshold (3? 4?) is the main balance knob.

---

## Power-ups / Match-Spawned Items

### Supercandy Converter (Unnamed Rare Item)
A one-time-use rare item. When armed, the next candy the player clicks converts into a supercandy that inherits the ability of the player's rightmost supercandy-creating joker. Cannot be purchased or armed if the player owns no supercandy-creating jokers. High purchase cost. Needs shop gate logic to enforce the joker ownership requirement.

### Virus Tile
Turns all tiles adjacent to it into copies of a specified color (or directly clones a nearby tile's type/powerup).

### Grid Expansion
Voluntarily expand the board from 8×8 to 9×9 at the cost of starting turns. Could extend to 10×10 at even greater turn penalty. High risk, high reward.

### Foresight (Consumable, ~$20) — deferred from May 14 PR
Reveal the next 5 tiles queued to spawn from each column. Info-only, no swap cost. Combos with cascade planning and Drought boss management. Needs spawn-queue pre-roll + peek overlay UI — Board's `_refill` rolls tiles just-in-time today, so a preview path doesn't exist yet.

### Tile Freeze (Consumable, ~$30) — deferred from May 14 PR
Click a tile to lock it in place for the next 3 swaps. Gravity flows around it. Strong with Patience is Key / Mult Lock for keeping a super on the board longer. Needs a new `Tile.frozen_remaining` field + gravity-skip logic in `_apply_gravity`.

### Pre-loaded Super (Permanent, ~$60–$90 per variant)
Start each round with a specific super candy already placed on the board at a random valid cell. Could be one item per match type (one for 4-in-a-row, one for 5-in-a-row, one for T-shape, one for 2×2 square). Each is a passive round-start placement — no interaction with existing refill logic needed, just a `_place_starting_super()` call in Board's `_ready`. Multiple copies of the same item could place multiple starting supers. Natural synergy with Patience is Key, Mult Lock, Echo, and Sniper.

### Super Catalyst (Permanent, ~$90, design needs care)
Super-candy thresholds drop by 1 (4-in-a-row super becomes 3-in-a-row, 5-in-a-row becomes 4-in-a-row, intersection becomes one shorter, square stays). Likely too strong as written — may need to gate to a single shape category at a time. **Cut from May 14 content pack** per the locked design decision in `IMPLEMENTATION_PLAN.md`; revisit once playtesting establishes how strong existing shape multipliers feel at higher stacks.

---

## Item Brainstorm — 2026-05-14 — SHIPPED

All 19 items from this batch shipped in `feature/items-pack-tommy` (May 14, 2026). See CHANGELOG.md for implementation details. The design notes, synergy flags, and scrapped list are kept below for reference.

### Design notes (read before adding more items)

- **Don't duplicate native systems.** Leftover-swap gold already pays 10g/swap natively (`RunData.effective_leftover_swap_gold`), and Generous Pension voucher bumps it to 12 — any "unused swaps → gold" item is dead on arrival. Check `RunData` helpers before adding economy items.
- **Don't duplicate Banked Swap.** Any "free swap" or "+N swaps" consumable that's strictly stronger than Banked Swap ($16, +1 swap) is just power creep at a different price.
- **Don't duplicate stacking permanents.** Cascade Bonus and Sweet Glaze already scale linearly with copies. "Booster" items that multiply their per-copy value are redundant — players just buy more copies.
- **Permanent items with marginal effects fail.** Anything worth a permanent slot needs a clear identity. "+1 swap once per round" doesn't clear that bar.
- **Cursed/downside items need real costs.** A −1 swap penalty is too cheap; first draft of Greed Token (+50% gold, −1 swap) was net positive on most builds.

### Synergy & balance flags (worth modeling before any of these ship)

- **Compound Sweetness + Cascade Bonus + Cascade Boost voucher + Mult Lock joker** stacks 4 different cascade-amplifiers. Math could explode.
- **Spice Up / Greed Token + Loose Pockets** = explicit "undo the curse" loop. Could be intentional design.
- **Apprentice + Joker Polish on the leftmost joker** = double-fire on a doubled joker on the first match. Both are round-scoped so it's bounded, but model it.
- **Echo + Sniper** = first super fires twice AND chains to a nearby super. Likely the biggest power-spike combo in this batch.
- **Cash Cascade + Cascade Bonus** double-dips on cascading play (score AND gold). Probably fine — that's just engine-building working.

### Scrapped from this batch (do not re-propose)

- **Final Blow** — original idea: last swap of round scores 3×. Tommy: flavor doesn't make sense, doesn't pull its weight.
- **Tile Sculptor** — original idea: click 4 adjacent tiles, paint them to a chosen color, instant match. Strictly worse than Wildcard Candy.
- **Stockpile** — original idea: unused swaps → +2g each. Game already pays 10g/leftover-swap natively (`RunData.effective_leftover_swap_gold`), and Generous Pension voucher already exists to boost the payout. Fully redundant.
- **Lucky Streak** — original idea: every 3rd successful matching swap banks a free swap. Tommy: way too OP.
- **Pep Talk** — original idea: consumable +3 swaps mid-round. Strictly stronger Banked Swap at a similar price — just power creep.
- **Lucky Charm** — original idea: once per round, refund the final swap that would leave you at 0 unmet. Essentially "+1 swap once per round," overlaps with Saving Grace voucher (backlog) which fills the "save me" niche better; Tommy also dislikes it as a permanent.
- **Coin Magnet** — original idea: +1 gold per 4+ match group. Too weak to be worth a permanent slot.
- **Cascade Engineer** — original idea: Cascade Bonus stacks worth +0.30× each instead of +0.25×. Cascade Bonus already stacks linearly per copy — players just buy more copies. Redundant.
- **Sugar Refinery** — original idea: Sweet Glaze copies worth +0.10× each instead of +0.05×. Same problem as Cascade Engineer.

---

## Win Conditions — SHIPPED 2026-05-14

Pool as of May 14 2026: Score + 10 alts (Collect Color, Cotton Candy, Jelly, Cascade Chain, Super Activation, Long Match, Rainbow, Wave Score, Big Pop, Cascade Score) + 1 boss-locked (Defuse Bombs). Cascade Score was added post-PR after playtesting showed Wave Score is too punishing at low antes — Wave Score is now gated to ante ≥ `WAVE_SCORE_MIN_ANTE` (= 4), and Cascade Score is the friendlier always-available equivalent (sum across a cascade chain at ~40% of Score target).

### Design notes (read before adding more)

- **Pool size matters more than per-condition novelty.** The bug isn't that existing alts are boring; it's that there are only 3. Adding more alts of similar shape (collect-something tally) is fine. Each new alt should add a new RoundIntro pool entry and respect `ante_alt_offers_used` so we don't repeat within an ante.
- **Targets all flow through `RunData.compute_target_for`.** The pattern is `base + (ante - 1) × per_ante_growth`, multiplied by `1 + 0.5 × picks` (Steady Hand zeros picks; Modest Goals applies a final 0.9×). New conditions slot in as new `match` cases plus a constant pair (`BASE_X / X_PER_ANTE`).
- **Per-round progress lives in RunData fields.** Don't put round-scoped counters in Board — Board reloads each round and RunData is the single source of truth.
- **Each new alt needs a `WIN_*` constant in RunData** and an entry in `roll_alt_offer()`'s pool. Also add the constant to the CLAUDE.md cheat-sheet so neither dev fat-fingers it.
- **Boss compatibility.** Most alts are universally compatible; Rainbow conflicts with Blackout and Multi-Debuff bosses (one color unmatchable). When adding an alt, explicitly think about every boss and exclude incompatible pairs from `roll_alt_offer()` when the relevant boss is active.
- **UI: progress display.** RoundIntro/HUD shows a single "X / Y" target line per condition. Rainbow uses a 6-color tally widget (one chip per candy type) implemented as a single `RichTextLabel` with BBCode color segments.

---

## Systems to Build Later

### Settings Page
Pinned 2026-11-16. The main menu is getting crowded with options, so options belong on their own Settings screen reached from a single "Settings" button. First resident: the **idle hint** toggle (#92), removed from the main menu on 2026-11-16 and currently stuck at its default (ON), with no way to turn it off until this page exists. `scripts/Settings.gd` already persists it to `user://settings.cfg`. Candidates to move in later: the drag-to-swap input mode below, audio volume, and fullscreen.

### Drag-to-Swap Input Mode
Replace (or optionally supplement) the current click→click swap with a hold-drag-release flow: player holds down on a candy, drags toward an adjacent cell, and releases to initiate the swap. While dragging, highlight the candidate target cell with an overlay so the player can see what they're about to swap with before committing.

Implement as a **settings toggle** — both modes supported, player picks their preference. Current click→click stays as the default so nothing breaks for existing players.

Implementation notes for Godot:
- `_unhandled_input` already handles board clicks. Add a `_drag_origin` cell var; set it on `MOUSE_BUTTON_LEFT` pressed, resolve the swap on release if the cursor is over an adjacent cell, clear on release regardless.
- The highlight overlay can reuse or extend `ColorSenseOverlay.gd` (same `_draw()` + `queue_redraw()` pattern).
- Edge case: consumable armed-click flows (Color Convert, Swap Anywhere, Wildcard) use the same input path — make sure drag mode doesn't interfere with their click handling. Likely cleanest to skip drag logic when `_armed_consumable != ""`.

### More Match Shapes
Current: 3-in-a-row, 4-in-a-row (T/+), 5-in-a-row, intersection (5-point), 2×2 square.
Explore: L-shapes, zigzags, or other formations.

### Challenge / progression modes — Jory feedback May 19
Jory: "I dig it — it feels unique in good ways and familiar in good ways. Some sort of challenge / progression system on top of it would add a lot of replayability." Balatro-style alternate run modifiers — variants the player unlocks by completing the base run. Examples Jory floated: jokerless run, no-consumables run, unlock new jokers along the way (jokers locked behind a meta-progression gate). Implementation gates: persistent unlock state needs reliable save storage — itch.io's localStorage cache is unreliable, so this is realistically a "real production / Steam / mobile" feature, not an itch one. UI-side: a "Difficulty" or "Run modifier" picker on StartMenu with locked/unlocked entries, persisted to `user://unlocks.cfg` (which itch will probably still lose on cache clear, but at least it tries). Pairs naturally with the freemium-gate idea below.

### Mobile layout pass — Jory feedback May 19
The game runs on mobile-via-itch today but the 1280×800 layout is way too small — the joker HUD also gets wonky once the player owns 10+ jokers. Godot has a built-in mobile export, and the Pokermancer comparison (Godot, iOS, looks polished) confirms the pipeline works. Scope: a second `Main` layout variant optimized for portrait or tall-landscape phone aspect ratios, with the side panels (jokers, items, consumables) reflowed into collapsible drawers or a tab bar. Don't ship a half-baked mobile version on itch — wait for a proper mobile launch (App Store / Play Store) where the user expectations match. Touch input is already supported by Godot's input system; main work is layout.

---

## Design Philosophy

### Jokers vs Items — Identity Split
**Jokers** should be gameplay-changing: they alter the rules, open new strategies, or fundamentally shift how the board is played. Their slot limit is intentional — owning a joker should feel like a build decision. **Items** (especially permanents) should be incremental upgrades: more swaps, more gold, better scoring margins. They stack and compound without redefining the game. When designing new content, ask: does this *change how you play*, or does it *make you better at playing*? Former = joker, latter = item.

### Reduce Base Swaps — Let Players Buy More
Consider reducing the base starting-swap count and leaning on **Loose Pockets** (permanent, $80, +1 swap per copy) as the primary way players rebuild their swap budget. This creates meaningful shop decisions: buy a scoring joker or buy more swaps? Pairs well with the cursed permanents (Spice Up, Greed Token) which already chip away at the swap budget — players would need Loose Pockets to compensate. Tune carefully: the floor swap count needs to be enough to actually play a round without Loose Pockets.

---

## Balance & Tuning

### Playtest Round
Full playtest pass of the current catalog (see README "Content at a glance" for current counts). Barrel Roll feel/price tuning. Validate the new May-14 packs end-to-end: Greed Token / Spice Up balance, Echo + Sniper power spike, Rainbow win-condition pace at higher antes, Branching Path's expanded 9-alt pool.

### Economy revisit — Austin feedback May 18
Austin: "Eventually we might have to revisit how the economy in this game works, feels off to me rn, like I have a lot of gold and I'm maxing out on jokers by ante 2." Possible knobs once a real pass starts: reduce per-round leftover-swap payout, tighten interest curve (cap or per-level slowdown), raise joker prices in the early antes, slow joker-slot growth via vouchers, or just add gold sinks (cosmetic? round-skip cost? per-ante upkeep?). Don't lever any one knob in isolation — instrument first and pick the change with the largest delta per disruption.

---

## UI polish

### Hide / restyle Godot's [hint=] hover indicator — Tommy feedback May 16
Tommy: "some of the text in my items left in the top left has those little red-dashed typo underlines under it." Diagnosis: Godot's `RichTextLabel` renders `[hint=description]content[/hint]` BBCode with a dotted/dashed underline as the visual cue that the text is hoverable. PR #62 introduced these hints on the ItemsLabel in Main + Shop; PR #65 expanded to LeftItemsLabel. The underlines look like browser spellcheck marks at a glance.

Options to fix:
- **Theme override** on RichTextLabel to change/hide the hint underline color/thickness. May or may not be supported on Godot 4.6 — needs research; check `Theme` properties for `default_color`, `font_outline_color`, etc.
- **Custom tooltip widget** — drop `[hint=]` BBCode entirely, drive hover via `gui_input` / `mouse_entered` / `mouse_exited` signals on the RichTextLabel and show a Panel+Label tooltip. Adds boilerplate but full visual control. Could share code with the existing tooltip-positioning logic in `JokerHud`.
- **Different BBCode wrapper** — investigate whether `[u=color]` or a transparent style trick can override the hint's default underline.

Scope: not urgent (the underlines aren't *wrong*, just visually noisy), but worth tackling before the testing pool widens. Affects every item/joker/consumable description in the game.

### In-game stats overlay — Jory feedback May 19
Jory: "One thing I always love that not enough games do is show stats in some sort of overlay. You have them visible to a point but it definitely encourages those min max style games." Today the HUD shows score, swaps, gold, and per-condition progress — but nothing about the engine itself (per-joker contribution, per-shape multiplier, current cascade-mult curve, per-color tile counts on board, average score-per-swap, longest cascade, best wave). A toggleable stats panel (key binding? small "i" button?) would let min-maxers like Jory see what their build is actually doing per swap. Possible content: scoring formula trace for the last wave (chips → shape mult → cascade mult → final), joker activation log (which jokers fired this round and how many times), per-color tile distribution on the board, run-aggregate stats (gold earned by source, supers activated, highest single-wave score). Scope is large — start with a single "last wave breakdown" panel and grow from there.

---

## Visuals / Accessibility

### Colorblind Accessibility
Candies should have clearly distinct colors AND distinct shapes so color alone isn't required to play.

### Theme / Aesthetic
Current tiles are colored cubes — placeholder only. Explore whether the theme should stay candy-based or diverge from Candy Crush aesthetics entirely.

---

## Audio

### Dynamic Music
Music intensity scales up with performance: higher score, better cascades, or streak → music builds up.

### Jazz / Original Soundtrack
Tommy can compose tracks. Low priority — treat as a final polish step after core gameplay is complete.

---

## Distribution & Monetization

### Freemium gate — Jory feedback May 19
Jory: "I paid $4.99 last night for pokermancer since it did the classic 'play a few rounds then pay to unlock the full game.' I would do the same for a game like this even in its current state." Concrete model: first 3 antes are free, $3–$5 unlocks the full 8-ante run + endless mode. Tommy's preferred alternative (per the same conversation): keep the game totally free on itch / web, use it as a reputation builder, and monetize a follow-up game instead. Decision deferred — both are viable. If the freemium path is chosen, the gate needs a payment-processor integration (Stripe / Apple IAP / Play Billing) that doesn't exist today and is platform-dependent (itch has its own paywall mechanism; iOS / Android need their respective stores). Either way, **track total plays / completion-rate / hours-played telemetry** before locking in a model — the right pricing falls out of the data, not the gut.

---

## Dev tooling

### Debug-menu win-condition not sticky on round restart — Austin feedback May 18
Austin: "when I pick a win condition from the debug menu and restart the round, it randomly picks a win condition." Currently a debug-set win condition gets re-rolled when the round restarts (presumably `Main._consume_pending_win_condition` runs through its random path again on restart instead of honoring a debug override). Fix shape: either route the debug picker through a sticky `RunData.debug_pending_win_condition` field that survives restart, or short-circuit `_consume_pending_win_condition` when the debug flag is set. Dev-only — no player impact.
