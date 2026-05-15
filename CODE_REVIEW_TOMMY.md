# Full-Codebase Code Review — Tommy (Opus 4.7)

_Date: 2026-05-15. Branch: feature/balance-pass-tommy. Companion file: BALANCE_PROPOSAL_TOMMY.md (separate balance work)._

## Process notes
- Read CLAUDE.md, CHANGELOG.md (top entries), FUTURE_IDEAS.md (skimmed), project.godot, export_presets.cfg, and `.github/workflows/deploy-web.yml`.
- Read every `.gd` file under `scripts/` in full at least once: `RunData.gd`, `Board.gd` (read in 4 segments), `BoardMatcher.gd`, `BoardScorer.gd`, `Main.gd` (3 segments), `Items.gd`, `Jokers.gd`, `Bosses.gd`, `Vouchers.gd`, `Shop.gd`, `RoundIntro.gd`, `JokerHud.gd`, `JokerPicker.gd`, `ShapeColorPicker.gd`, `GameUI.gd`, `Tile.gd`, `JellyLayer.gd`, `JellyBadgeLayer.gd`, `BombDefuseZone.gd`, `ColorSenseOverlay.gd`, `StartMenu.gd`, `DebugMenu.gd`.
- Cross-grep for invariant violations: `joker_slots.count(` callers, every `*_used` round-scoped flag's reset sites, every `catalog()` consumer, every `move_refunded` / `move_made` emission, every `RunData.consume(...)` site.
- Severity criteria: **Critical** = run-breaking / crashes / save corruption. **High** = silent logic bug, dead feature, save divergence. **Medium** = fragility / idiom violation / mild dead code. **Low** = cleanup / style.
- Every finding has been verified by reading both call site and dispatch path; speculative reports were dropped before drafting.

## Executive summary
- **F-001 (Critical-leaning High):** Compound Sweetness silently does nothing unless the player also owns at least one Cascade Bonus (or Cascade Boost voucher). The early-return in `BoardScorer.cascade_multiplier` skips the +5% block entirely. Effectively dead content at default purchase.
- **F-002 (High):** `RunData.echo_used`, `first_strike_used`, `apprentice_used`, and `max_cascade_depth_this_round` are reset ONLY in `start_new_run`. They are never zeroed at fresh round entry, contradicting CLAUDE.md's "round-scoped" promise. Echo fires once per RUN, First Strike fires on round 1 only, Apprentice fires once per run, and Cash Cascade pays based on the run's all-time deepest cascade.
- **F-003 (High):** Apprentice fires for `joker_slots[0]` (the leftmost slot), but `_sort_joker_slots` orders `passive` before `on_match`. Anyone who owns a passive joker (Reckless, Shiny Candy, Buffer, Connoisseur, Patience is Key, Last Stand, Diagonal Hop, Long Reach) has a leftmost passive — and Apprentice silently sets `apprentice_used = true` and does nothing for the round.
- **F-004 (High):** `BombDefuseZone._ready` calls `set_process(false)` because Board's `_ready` runs before `Main._ready` sets `RunData.current_boss_id`. On a fresh boss-round entry, the defuse strip never renders. Only mid-round-reload saves into a bomb round work because the boss id was already on disk.
- **F-005 (High):** Magpie super effect double-multiplies on Joker Polish — pays 4× instead of intended 2×. It reads `count_joker_copies` (which already adds +1 for Polish) AND the outer dispatch loop fires twice. Other quantitative super effects (Score Spike, Gold Vein, Score Nuke, Combo Seed, etc.) double correctly because they don't read `count_joker_copies`.
- **F-006 (High):** `RoundIntro.gd` Branching Path pool is out of sync with `roll_alt_offer`. It is missing `WIN_CASCADE_SCORE` entirely and does not gate `WIN_WAVE_SCORE` to ante ≥ 4. Players with Branching Path can be offered Wave Score at ante 1 and will never see Cascade Score.
- **F-007 (Medium):** Sugar Rush leaks consumable entries when bought multiple times — only one `consumables.append` is removed when charges drain to zero. Buying two Sugar Rush in one shop puts you at 6 charges + 2 entries; after charges drain, one entry stays in `consumables` forever as junk.
- **F-008 (Medium):** Stale documentation/UI strings say "all 5 colors" for the Rainbow win condition — actual implementation correctly tracks 6 colors. Affects the round-cleared dialog and one source comment.

## Critical findings

### [F-001] Compound Sweetness is dead unless Cascade Bonus is also owned
- **Severity:** Critical (a $80 permanent item silently does nothing in the most common case)
- **Location:** `scripts/BoardScorer.gd:52-67`
- **Description:** `cascade_multiplier` early-returns `1.0` when `stacks == 0` (`stacks = count_permanent("cascade_bonus") + effective_cascade_bonus_stacks()`). The Compound Sweetness block on lines 64-66 is below that early return:
  ```
  if stacks == 0:
      return 1.0
  var base: float = 1.0 + 0.25 * float(stacks) * float(cascade_depth)
  var cs_copies: int = RunData.count_permanent("compound_sweetness")
  if cs_copies > 0 and compound_sweetness_wave_index > 0:
      base += 0.05 * float(cs_copies) * float(compound_sweetness_wave_index)
  ```
  So with zero Cascade Bonus stacks, Compound Sweetness's per-wave +5% × index is never applied. The item description says "Each successive wave in one cascade gets +5% score multiplier per copy" — no mention of a Cascade Bonus prerequisite.
- **Impact / repro:** Buy 1 Compound Sweetness ($80, uncommon), do NOT buy Cascade Bonus. Set up any 2+ wave cascade. Score will be identical to a player with no Compound Sweetness.
- **Proposed fix:** Hoist the Compound Sweetness contribution above the `stacks == 0` early-return, e.g.:
  ```gdscript
  var stacks: int = RunData.count_permanent("cascade_bonus") + RunData.effective_cascade_bonus_stacks()
  var cs_copies: int = RunData.count_permanent("compound_sweetness")
  var base: float = 1.0
  if stacks > 0:
      base += 0.25 * float(stacks) * float(cascade_depth)
  if cs_copies > 0 and compound_sweetness_wave_index > 0:
      base += 0.05 * float(cs_copies) * float(compound_sweetness_wave_index)
  return base
  ```

## High-severity findings

### [F-002] Round-scoped flags reset only on new run, not new round
- **Severity:** High (degrades multiple items to once-per-run)
- **Location:** `scripts/RunData.gd:342-348`, `scripts/Main.gd:111-143`
- **Description:** `start_new_run()` clears `first_strike_used`, `echo_used`, `apprentice_used`, `max_cascade_depth_this_round`. `Main._ready` (fresh round entry block, lines 111-143) clears `polished_joker_id`, `quick_hands_available`, `mulligan_armed` — but NOT the four flags above. CLAUDE.md explicitly says:
  > **Joker Polish:** Round-scoped `RunData.polished_joker_id` ... Cleared at fresh round start in `Main._ready`
  > **First Strike** ... Round-scoped `RunData.first_strike_used` flag prevents double-fire; cleared at fresh round start.
  > **Echo** ... Round-scoped `RunData.echo_used` flag.
  > **Apprentice** ... Round-scoped `RunData.apprentice_used` flag.
- **Impact / repro:**
  - **First Strike**: works correctly round 1; after round 1, `first_strike_used` stays true for the rest of the run.
  - **Echo**: same — fires once on first super activation of round 1, then dead.
  - **Apprentice**: fires once round 1 (if the leftmost slot is on_match — see F-003), then dead.
  - **Cash Cascade**: `max_cascade_depth_this_round` is monotonic across the run. After hitting depth 5 once, every round pays at least `(5-1) × copies` gold even if you never chain again.
- **Proposed fix:** Add these to `Main._ready`'s fresh-round block:
  ```gdscript
  RunData.first_strike_used = false
  RunData.echo_used = false
  RunData.apprentice_used = false
  RunData.max_cascade_depth_this_round = 0
  ```

### [F-003] Apprentice targets the wrong slot — passive-first sort breaks it
- **Severity:** High (item silently no-ops in nearly all loadouts)
- **Location:** `scripts/Board.gd:1827-1845`, `scripts/RunData.gd:934-948`
- **Description:** Board fires Apprentice via `RunData.joker_slots[0]`. `_sort_joker_slots` (`RunData.gd:935`) orders categories `passive < on_match < shape_*`. So slot 0 is always a passive joker if the player owns one. The dispatch then guards on `category == "on_match"` and silently skips, BUT `RunData.apprentice_used = true` has already been set on line 1839 BEFORE the category check. Apprentice is now consumed for the round with no effect. Description: "Once per round, the leftmost joker's on-match effect fires twice on the first match" — the description's literal "leftmost" is what's wired up, but the rendered HUD layout puts on_match jokers in the middle of the row, and most builds have a passive joker on the far left.
- **Impact / repro:** Equip Apprentice + any passive (Reckless / Shiny / Buffer / Connoisseur / Patience / Last Stand / Diagonal Hop / Long Reach) + any on_match. First match of the round: nothing extra fires. Once a save burns past round 1 (also F-002), Apprentice is dead for the whole run.
- **Proposed fix:** Scan for the first `on_match` slot rather than literal slot 0, and only mark `apprentice_used = true` if we actually found one and fired it. Or change the description to "your leftmost on-match joker." Suggested code:
  ```gdscript
  if run_apprentice:
      var first_on_match_id: String = ""
      for jid in RunData.joker_slots:
          if Jokers.by_id(jid).get("category", "") == "on_match":
              first_on_match_id = jid
              break
      if first_on_match_id != "":
          RunData.apprentice_used = true
          for _ac in range(apprentice_copies):
              _dispatch_on_match_effects_for_joker(first_on_match_id, groups, wave)
  ```

### [F-004] BombDefuseZone overlay invisible on fresh boss-round entry
- **Severity:** High (boss UX broken — player gets no visual cue where to push bombs)
- **Location:** `scripts/BombDefuseZone.gd:11-12`, ordering vs. `scripts/Main.gd:127`
- **Description:** Board is a child of Main. Godot calls children's `_ready` before the parent's. So:
  1. `Board._ready` runs, adds `BombDefuseZone` via `add_child` — `BombDefuseZone._ready` fires.
  2. `BombDefuseZone._ready` reads `RunData.current_boss_id` (still `""`) → `set_process(false)`.
  3. `_draw` is called once by the engine for the initial paint; the early-return on line 22 (`if RunData.current_boss_id != Bosses.BOSS_BOMB_TILES: return`) skips drawing.
  4. `Main._ready` then sets `RunData.current_boss_id = RunData.ante_boss_id` (line 127). BombDefuseZone has no signal to re-arm — `_process` stays off, `queue_redraw` never fires.
- **Impact / repro:** Start a fresh boss round (Ante 1 round 3 with Minefield). The pulsing green floor strip never appears.
- **Proposed fix:** Either (a) move the BombDefuseZone overlay decision out of `_ready` and into `_process` with a state-check, or (b) call something like `defuse_zone.refresh()` from `Main._apply_boss_modifiers` for `BOSS_BOMB_TILES`, or (c) make `_process` always-on and have `_draw` early-return as today (cheap enough). Option (c) is the smallest diff:
  ```gdscript
  func _ready() -> void:
      position = Vector2(0.0, 7 * TILE_SIZE)
      set_process(true)  # always on; _draw early-returns when boss isn't bomb_tiles
  ```

### [F-005] Magpie super effect is quadruple-counted under Joker Polish
- **Severity:** High (silent 4× payout vs. the intended 2×)
- **Location:** `scripts/Board.gd:2110-2114`, in conjunction with the polish-loop at `scripts/Board.gd:2075-2082`
- **Description:** The super-effect dispatcher applies Polish via an outer "fire twice" loop:
  ```
  for eid in tile.effects:
      _dispatch_super_effect(eid, tile, cell, wave)
      if RunData.polished_joker_id == eid:
          _dispatch_super_effect(eid, tile, cell, wave)
  ```
  CLAUDE.md notes this is safe "because quantitative branches double naturally." But Magpie's branch reads `RunData.count_joker_copies("magpie")`, which itself is +1 under Polish. So with 1 Magpie polished:
  - `magpie_copies = 2` (1 slot + 1 polish bonus)
  - Outer loop fires twice
  - Final gold: `tiles × 2 × 2 × 2 = 8 × tiles` (where intended is `tiles × 2 × 2 = 4 × tiles`)
- **Impact / repro:** Equip 1 Magpie, polish it, activate a super of that color when the board has 10 tiles of that color → 80 gold instead of 40.
- **Proposed fix:** Either subtract 1 when Polish is active inside the Magpie branch, OR (cleaner) make Magpie's gold formula not use `count_joker_copies` — replace with `RunData.joker_slots.count("magpie")` so the outer polish doubling carries the entire effect:
  ```gdscript
  "magpie":
      var slot_copies: int = RunData.joker_slots.count("magpie")
      RunData.add_gold(int(float(_count_tiles_of_type(tile.type) * 2 * slot_copies + RunData.count_permanent("easy_money")) * RunData.gold_gain_multiplier()))
  ```
  Audit all `_dispatch_super_effect` branches for similar `count_joker_copies` usage — only Magpie has this pattern today; the other quantitative ones (Penny, Oversize, Lone Wolf, etc.) live in `_apply_on_match_per_group` which is NOT in a polish-double loop, so they're fine.

### [F-006] RoundIntro Branching Path pool is out of sync with `roll_alt_offer`
- **Severity:** High (one missing condition, one missing gate)
- **Location:** `scripts/RoundIntro.gd:39-43`
- **Description:** The Branching Path pool inline at `_ready` is:
  ```gdscript
  var fresh_pool: Array = [
      RunData.WIN_COLLECT_COLOR, RunData.WIN_COTTON_CANDY, RunData.WIN_JELLY,
      RunData.WIN_CASCADE_CHAIN, RunData.WIN_SUPER_ACTIVATION, RunData.WIN_LONG_MATCH,
      RunData.WIN_RAINBOW, RunData.WIN_WAVE_SCORE, RunData.WIN_BIG_POP,
  ]
  ```
  Compared to `RunData.roll_alt_offer` (RunData.gd:544-563), this is missing **`WIN_CASCADE_SCORE`** entirely, and does NOT apply the `WAVE_SCORE_MIN_ANTE` (=4) gate. Main.gd's `_consume_pending_win_condition` (boss-round random pool, line 1821-1830) DOES include Cascade Score and gates Wave Score — so this is a localized RoundIntro miss. CLAUDE.md says Branching Path should follow the same 9-alt rules; CHANGELOG.md mentions Cascade Score "added post-PR" and was applied in two of three places.
- **Impact / repro:** Buy Branching Path, enter any non-boss RoundIntro at ante 1 — you may see Wave Score offered with no chance to clear it. You will never see Cascade Score even at high antes.
- **Proposed fix:** Add `WIN_CASCADE_SCORE` to the array, plus a `fresh_pool.erase(WIN_WAVE_SCORE)` when `RunData.get_ante() < RunData.WAVE_SCORE_MIN_ANTE`. Better: factor `roll_alt_offer`'s pool construction into a helper that both RoundIntro and Main can call, so the rules can't drift again.

### [F-007] Sugar Rush leaves orphan `consumables` entries when stacked
- **Severity:** Medium-High (cosmetic + corrupts the consumable-summary UI permanently)
- **Location:** `scripts/Board.gd:596-601`, `scripts/RunData.gd:756-758`
- **Description:** Sugar Rush purchases do TWO things:
  - `consumables.append("sugar_rush")` (one entry)
  - `sugar_rush_charges += 3` (3 charges)

  When charges drain to 0, Board calls `RunData.consume("sugar_rush")` which removes exactly ONE entry. With 2 purchases in one round, you have 2 entries and 6 charges. After 6 swaps, you have 1 entry and 0 charges → the consumable list still shows Sugar Rush ×1 indefinitely. The button keeps displaying "Sugar Rush (1 swap)" (Main.gd:1518) and the inline status line on Main.gd:1007-1008 shows `Sugar Rush ×0` if pressed at the wrong moment.
- **Impact / repro:** Buy Sugar Rush twice in the same shop. Spend 6 swaps. Inspect the consumables list / button — it claims you still have Sugar Rush.
- **Proposed fix:** Either consume all stale entries on drain (`while count_consumable("sugar_rush") > 0: consume("sugar_rush")` is overkill — better: track charges entirely and don't add to `consumables` at all) or simplify by not stacking purchases (block buying when charges > 0). Simplest one-line fix:
  ```gdscript
  # in RunData.apply_purchase, "consumable" branch, sugar_rush case:
  if item_id == "sugar_rush":
      sugar_rush_charges += 3
      # Don't also append to consumables — Sugar Rush is tracked solely by charges.
      return true
  ```
  ...then drop the append, and update Main HUD code (`Main.gd:1007-1008`, `_refresh_sugar_rush_button`) to read `sugar_rush_charges` directly (it already does).

### [F-008] Rainbow win condition says "5 colors" in UI and docs; tracks 6
- **Severity:** Medium (UX inconsistency — implementation is correct)
- **Location:** `scripts/Main.gd:569` (round-cleared dialog), `scripts/RunData.gd:451` (doc comment in `compute_target_for`)
- **Description:**
  - Implementation: Rainbow uses 6 keys (`rainbow_color_counts = {0..5}`); `is_rainbow_complete` checks all 6 (RunData.gd:572).
  - Strings: Main.gd:569 says `"Round %d cleared!\nAll 5 colors matched!\n"`. RunData.gd:451 comment says `# K = required matches per color; win requires all 5 colors reach K.`
  - The CHANGELOG (`# Win conditions pack — Rainbow`) and the RoundIntro card text (`"Match each of 6 colors %d+ times"`) both correctly say 6. So this is a stale string + comment from when the design was 5 colors.
- **Impact / repro:** Win a Rainbow round, see "All 5 colors matched!" in the dialog.
- **Proposed fix:** Change to "All 6 colors matched!" and update the doc comment in `compute_target_for` to say "all 6 colors".

## Medium-severity findings

### [F-009] BombDefuseZone `_process` calls `queue_redraw` every frame regardless of boss
- **Severity:** Medium (micro-perf; mostly cosmetic)
- **Location:** `scripts/BombDefuseZone.gd:17-19`
- **Description:** `_process(_delta)` unconditionally calls `queue_redraw()`. When set_process is true but the boss isn't bomb_tiles (which is most rounds, but currently never happens because of F-004), this still triggers an empty redraw every frame. If F-004 is fixed via always-on processing, this becomes wasted work on non-boss rounds.
- **Proposed fix:** Either guard in `_process` (`if RunData.current_boss_id == Bosses.BOSS_BOMB_TILES: queue_redraw()`) or call `set_process(false)` once `_draw` early-returns.

### [F-010] BombDefuseZone draws nothing when Multi-Debuff boss is active (no defuse rule, but blackout color is drained)
- **Severity:** Low-Medium (intentional? but `multi_debuff` doesn't drop bombs anyway)
- **Location:** `scripts/BombDefuseZone.gd:21-22`
- **Description:** The overlay only renders when `current_boss_id == BOSS_BOMB_TILES`. Multi-Debuff is documented as endless-only stacked modifiers — no bombs — so this is correct. Noted only because future endless bosses combining bombs with other effects would need this hook.

### [F-011] `VOUCHER_SKIP_INSURANCE`, `VOUCHER_FORESIGHT_PERMIT`, `VOUCHER_WIDER_SELECTION` are declared but un-implemented
- **Severity:** Medium (dead code / future trap)
- **Location:** `scripts/Vouchers.gd:45,49,53` (constants), `scripts/RunData.gd:811` (TODO referencing one)
- **Description:** Three voucher ID constants are declared with no catalog entry and no consumer logic. `VOUCHER_SKIP_INSURANCE` has no references anywhere else. `VOUCHER_FORESIGHT_PERMIT` and `VOUCHER_WIDER_SELECTION` are referenced only in scaffolding comments. Either implement or remove — they pollute the namespace and future devs may add UI references that silently dead-end.
- **Proposed fix:** Delete the three unused constants and the dangling TODO at `RunData.gd:811`, OR move them to a `# DEFERRED:` block in CLAUDE.md / FUTURE_IDEAS.md.

### [F-012] `BoardScorer.cascade_multiplier` ignores Compound Sweetness when Mult Lock is active
- **Severity:** Medium (intentional? but undocumented)
- **Location:** `scripts/BoardScorer.gd:53-54`
- **Description:** When `_round_mult_lock > 0`, `cascade_multiplier` returns the locked value immediately. This bypasses both Cascade Bonus AND Compound Sweetness for the rest of the round. CLAUDE.md describes Mult Lock as freezing the cascade multiplier — which is consistent with bypassing Cascade Bonus, but Compound Sweetness operates on the wave_index inside a single swap and is conceptually independent of cascade depth. Players who built Mult Lock + Compound Sweetness will be surprised the latter is suppressed.
- **Proposed fix:** Decide design: either (a) document that Mult Lock freezes Compound Sweetness too, or (b) layer Compound Sweetness on top of the locked multiplier. If (b):
  ```gdscript
  if round_mult_lock > 0.0:
      var cs_copies: int = RunData.count_permanent("compound_sweetness")
      if cs_copies > 0 and compound_sweetness_wave_index > 0:
          return round_mult_lock + 0.05 * float(cs_copies) * float(compound_sweetness_wave_index)
      return round_mult_lock
  ```

### [F-013] Sniper polish does not double the target count
- **Severity:** Medium (Polish on Sniper has zero quantitative effect)
- **Location:** `scripts/Board.gd:2103-2109`
- **Description:** Polish doubles the call to `_dispatch_super_effect("sniper", ...)`. The Sniper branch calls `_find_nearest_other_super(cell)` and inserts the target into `wave.extra_destroys` (a Dictionary). The second call finds THE SAME nearest super (the function doesn't exclude already-queued cells), and the dict re-insertion is idempotent. So Polished Sniper still detonates exactly one extra super.
- **Impact / repro:** Polish Sniper, activate a super in a board with 3 other supers. Only one additional super activates — same as without Polish.
- **Proposed fix:** Have Sniper accept a count, e.g. find N nearest supers where N = `joker_slots.count("sniper") + (1 if polish else 0)`, or have the function exclude `wave.extra_destroys` cells on subsequent calls.

### [F-014] `apprentice_used = true` is set before the category guard fires
- **Severity:** Medium (companion to F-003 — even if you fix the slot pick, this still leaves a bug if the player owns Apprentice with zero on_match jokers)
- **Location:** `scripts/Board.gd:1839-1845`
- **Description:** Even if F-003 is patched to scan for the first on_match joker, the current flow sets `apprentice_used = true` before checking if such a joker exists. With zero on_match jokers and Apprentice, the round flag burns to true on the first wave and the player gets nothing — even on subsequent rounds the F-002 bug compounds. Trivial fix: only set the flag once the dispatch is actually queued.
- **Proposed fix:** see proposed fix in F-003 (same code change).

### [F-015] `Restart Round` from DebugMenu doesn't reset `current_round_chosen_type`
- **Severity:** Medium (stale chosen-type can bump the wrong win condition)
- **Location:** `scripts/DebugMenu.gd:524-530`
- **Description:** `_on_action_pressed` calls `clear_saved_round_state()` and reloads Main fresh — but doesn't touch `current_round_chosen_type`. If the player chose Score in RoundIntro, then opened DebugMenu, force-changed the win condition to Long Match (`_on_force_win_condition` at line 605 sets `current_round_chosen_type` if non-boss), then restarted, the chosen_type matches the new force. OK in that path. But if Restart Round happens without a force-change (DebugMenu adjusts gold/jokers and restarts), and the player then wins, `advance_round` bumps the OLD type's pick count — usually correct, but if the type was changed via `apply_win_condition` directly (unlikely via DebugMenu, possible via boss-round random roll), the chosen_type may mismatch the actual played type.
- **Proposed fix:** Low-impact and the worst case is "one extra +1 pick bump on the wrong type." Document as a known low-severity quirk, or have `Main._ready` clear `current_round_chosen_type` if `is_boss_round()` (boss rounds shouldn't track player choice anyway).

### [F-016] `_buffer_used_this_round` is Board-scoped, persists across save/reload incorrectly
- **Severity:** Medium (save/load divergence)
- **Location:** `scripts/Board.gd:208`, `scripts/Board.gd:557-559`, `scripts/Board.gd:serialize`/`deserialize`
- **Description:** `_buffer_used_this_round` is a Board field initialized to false on Board reload. It is NOT included in Board.serialize or deserialize (Board.gd:2802-2841 / 2848+). So a mid-round save/reload resets Buffer's "once per round" budget — letting the player save after using Buffer, reload, and use it again. Same caveat applies to `_spread_cc_match_count`, `_color_match_count`, `_connoisseur_colors_seen`, `_compound_sweetness_wave_index`, and `_swap_in_progress`. Most of these are minor; Buffer is the most exploitable.
- **Proposed fix:** Add `_buffer_used_this_round` and `_color_match_count` / `_connoisseur_colors_seen` to Board.serialize/deserialize. The wave index can stay zero (only matters for the current swap which is also reset). Spread CC counter could matter for the boss; persist it too.

### [F-017] Boss-round random pool in Main duplicates the RunData logic instead of reusing it
- **Severity:** Medium (drift risk — already a near-miss with Cascade Score)
- **Location:** `scripts/Main.gd:1821-1831`, `scripts/RunData.gd:544-563`
- **Description:** Main rolls a boss-round win condition by inlining its own pool array, with its own Blackout / Multi-Debuff exclusion and Wave Score ante gate. Same logic as `RunData.roll_alt_offer`, but boss rounds also need to include WIN_SCORE and not record the pick in `ante_alt_offers_used`. The two arrays are intentionally similar but drift independently — F-006 is the smoking gun for this drift (Branching Path forgot Cascade Score). 
- **Proposed fix:** Extract a shared helper `RunData.eligible_alt_pool(include_score: bool = false) -> Array` that returns the filtered pool, and have RoundIntro / Main / `roll_alt_offer` all call it. Reduces future drift.

### [F-018] `apply_win_condition` resets `bombs_to_defuse`/`bombs_defused` only via blanket field clear, never explicitly for `WIN_DEFUSE_BOMBS`
- **Severity:** Low-Medium
- **Location:** `scripts/RunData.gd:488-490`
- **Description:** `bombs_defused = 0`, `bombs_to_defuse` is NOT explicitly cleared in the `WIN_DEFUSE_BOMBS` arm. Instead the boss modifier at `Main.gd:1852-1853` sets `bombs_to_defuse = 3 + (ante - 1) * 2` and `bombs_defused = 0`. This works today because only the boss sets the defuse condition. But it's a footgun — if a future code path needs to switch INTO defuse_bombs mid-round, `bombs_to_defuse` would carry from the prior call (or zero, since `apply_win_condition` doesn't set it). Make the contract explicit.
- **Proposed fix:** Either add `bombs_to_defuse = 0` to `apply_win_condition`'s blanket reset block, or document that the `WIN_DEFUSE_BOMBS` setup is delegated to `_apply_boss_modifiers`.

### [F-019] Wave threshold persistence comment + behavior partially mismatches the player UI
- **Severity:** Low-Medium
- **Location:** `scripts/Board.gd:2017`, `scripts/Main.gd:355-360`
- **Description:** `wave_state_changed` fires at the END of every cascade, even for a matchless swap (it emits with `cleared` unchanged from a previous emit). Main's handler updates the label but also overwrites `hint_label.text` with "🌊 Wave refilled!" if `refilled_this_cascade` is true — which can clobber the more important "+N swaps added" or "Quick Hands — first swap free" hints that fire on the same swap.
- **Proposed fix:** Don't overwrite `hint_label` if it's currently showing a high-priority message; or push wave notice to a different label.

### [F-020] `Items.get_random_common` and `Items._cached_catalog` — minor catalog mutation risk
- **Severity:** Low-Medium (no current bug, but the contract is loose)
- **Location:** `scripts/Items.gd:487-495`
- **Description:** `get_random_common` iterates `catalog()` (shared cached array), filters into a new array of shared dict refs, shuffles, returns `commons[0]` — a shared dict reference. Callers pass that ref to `RunData.apply_purchase` which doesn't mutate. OK today. But the CLAUDE.md contract is "DO NOT MUTATE the returned array OR ITS DICTS." If anyone ever sets a field on the returned dict (e.g. a debug "given_from_mystery_box: true" tag), they'd corrupt the cached catalog. The `Shop._combined_pool` and `Shop._offer_from_id` already use `.duplicate(true)` defensively — for symmetry, `get_random_common` could too.
- **Proposed fix:** Optional. Have `get_random_common` return `commons[0].duplicate(true)` to enforce the immutability contract uniformly.

### [F-021] `Jokers.gd:166-167` — Stonks dict is mutated AFTER being added to the catalog list
- **Severity:** Low (not actually a runtime bug; the catalog is built once)
- **Location:** `scripts/Jokers.gd:163-167`
- **Description:**
  ```gdscript
  var stonks: Dictionary = _make("stonks", ..., 30, "on_match", "common")
  stonks.sell_price = 0
  list.append(stonks)
  ```
  The order is: make → mutate → append. So the catalog ends up with `sell_price = 0`. This works, but reads as "mutating a catalog entry." A future reorder (append before mutating) would silently regress.
- **Proposed fix:** Either inline the override into `_make` or restructure to be obvious:
  ```gdscript
  list.append(_make_stonks_special())
  ```

## Low-severity / cleanup

- **L-001 — Magic numbers in scoring formula not promoted to constants.** `Board.gd:2616` (`base_total *= 2.0 * float(...)`) hardcodes 2.0 for First Strike. Same for the 1.5× in Sugar Rush (`Board.gd:2622`). Pulling these into `const FIRST_STRIKE_MULT: float = 2.0` and `const SUGAR_RUSH_MULT: float = 1.5` would make balance tweaking easier and reduce magic-number rot. Severity: cleanup only.
- **L-002 — `Color Sense` keeps `_color_sense_overlay.highlighted_cells = _color_sense_cells` referencing the same dict.** `Board.gd:1534`. Clearing `_color_sense_cells.clear()` (line 589) mutates the same Dictionary the overlay holds, then explicitly clears the overlay's copy — redundant. Either share the ref (skip the second clear) or copy on assignment. Confusing as-is.
- **L-003 — `_player_has_joker` (`Board.gd:616`) and `_player_has_joker_id` (`Main.gd:1802`) are duplicates with different names.** Same one-liner (`return RunData.joker_slots.has(id)`). Could be a single shared static helper or just inlined.
- **L-004 — `BombDefuseZone.GRID_WIDTH` / `TILE_SIZE`** are duplicated from `Board` (BombDefuseZone.gd:8-9). If Board's grid size ever changes, BombDefuseZone silently misaligns.
- **L-005 — `_color_sense_overlay`'s `_process` calls `queue_redraw()` only if non-empty (good), but the highlight pulse is too subtle when the underlying tiles already vary by color.** UX polish, not correctness.
- **L-006 — `RunData._sort_joker_slots` doesn't expose its ordering to UI.** The hardcoded `order` Dictionary at `RunData.gd:935-942` is duplicated logic — `Jokers.category_tag` and `slot_tint` already describe categories. Centralize.
- **L-007 — `Main.gd:1798` and `Main.gd:1801` (Reckless button comment, `_player_has_joker_id`)** — orphan comment block ("Reckless button — visible only if the passive joker is owned and the round") with no corresponding code. Dead comment.
- **L-008 — `BoardMatcher._first_shared_cell`** comment says "Shouldn't happen when called on a confirmed intersection component" but returns `Vector2i(-1, -1)`. Caller (`classify_match_shapes`) doesn't validate, so an unexpected -1 anchor could crash later draw/effect code. Add a `push_error` if hit.
- **L-009 — `Main.gd:_on_score_changed`** dispatches all 7 alt-condition refreshes via a giant match — would be cleaner to register each as `(type → refresh_func, completion_check)` in a Dictionary at `_ready`. Cosmetic refactor.
- **L-010 — RunData save schema has no version field.** If the save format changes meaningfully (e.g. rainbow → 6 keys → backfill), the loader can't distinguish v1 from v2. Today the backfills are field-by-field; long term, add `"save_version": 1` for clean migrations.
- **L-011 — `Shop._roll_offers`** picks weights without seeded RNG. RNG resets per `_ready` (line 71 `randomize()`); fine in single-process play, but reproducibility for bug reports requires a seeded run mode.
- **L-012 — `Tile.gd:_draw_blackout_overlay`** reads `RunData.blackout_color` directly in `_draw` — every blacked-out tile pays this lookup per frame. Cheap (autoload field), but for completeness a Tile-side cached flag (`is_blackout_color: bool` set when type changes or blackout_color changes) would shave work.
- **L-013 — `Main.gd:_show_joker_wax_picker`** rebuilds the modal from scratch each invocation; could share infrastructure with `JokerPicker.show_modal`.

## Invariants verified intact

- **Reckless: `move_refunded` emits BEFORE `move_made` in both the banked-swap branch (Board.gd:565-566) and the bottom-bomb defuse branch (519-520).** Verified.
- **Sticky Candy fires FIRST in the matchless branch — before Mulligan and Reckless.** Verified (Board.gd:525, in elif chain after only the bottom-bomb defuse branch which is a separate concern). The comment in CLAUDE.md is upheld.
- **Free Lookahead two-flag system.** `_free_move_armed_this_swap` accumulates inside `_resolve_cascade`'s super-effect dispatcher; promotion happens at the END of `_try_swap` (Board.gd:608-610) so the swap doesn't self-consume its own bank.
- **Last Stand `_swap_in_progress` flag.** Set true around `_resolve_cascade` only in the swap-success branch (Board.gd:593-595); consumable cascades leave the flag false. Verified.
- **`current_boss_id` vs `ante_boss_id` split.** `RunData._roll_boss` sets `ante_boss_id`; Main._ready copies it to `current_boss_id` ONLY on `is_boss_round()` (Main.gd:127) and clears `current_boss_id` on non-boss rounds (130). Boss in-round mechanics check `current_boss_id`. Verified.
- **`current_round_chosen_type` decoupling.** Set by RoundIntro / Skip Token / DebugMenu force; bumped + cleared by `advance_round` only. `apply_win_condition` does NOT bump it, so Restart Round / mid-round saves don't double-bump. Verified.
- **Catalog memoization, no mutation by callers.** Verified every `catalog()` caller. Most use `.duplicate(true)` (Shop._combined_pool, Shop._offer_from_id). DebugMenu and Items.get_random_common return shared refs but never mutate them. No bugs here.
- **`RunData.count_joker_copies` usage for QUANTITATIVE effects.** Verified all 11 hot-path call sites in Board.gd score wave / dispatch — all use the helper. The only place using raw `joker_slots.count` is `JokerPicker.gd:59` for a display label (×N indicator), which is fine.
- **Wildcard handling.** `_is_matchable` short-circuits true for wildcards, bypassing blackout-color check. `_scan_line_runs` and `_resolve_square_color` both reject pure-wildcard groups. `_scoring_color_for` returns -1 for wildcards outside a group → 1.0× neutral. Promotion to super-anchor (Board.gd:1984-1986) correctly drops `is_wildcard` and sets type before `mark_super`. Verified.
- **Echo + Joker Polish 4× super-effect interaction.** Both bounded by round scope (`echo_used`, `polished_joker_id`). Combined: Polish doubles inside `_activate_super_candy`'s dispatch loop, Echo doubles outside it. Intended per CLAUDE.md.
- **Joker Polish auto-clears when polished joker is sold.** Verified `RunData.sell_joker_at` (lines 994-996) and `remove_joker_at` (961-963) both clear `polished_joker_id` if the last copy of the polished joker is removed.
- **Drought boss `_wave_threshold` / `_wave_cleared` persist across mid-round save.** Verified Board.serialize (line 2839-2840) and deserialize (2903-2904).

## Test coverage gaps

This is a fully manual playtest codebase — no GUT / unit tests. Highest-value coverage to add (in order of leverage):

1. **`BoardMatcher.find_all_matches` / `classify_match_shapes` golden tests.** A frozen board fixture set covering: pure-color 3-in-a-row, 4-in-a-row, 5+, L/T intersection, 2×2 square (with and without Square joker), wildcard runs in every configuration. These are the most invariant-heavy pure functions and the easiest to property-test.
2. **`BoardScorer.cascade_multiplier` matrix.** All 4 axes: cascade_depth, mult_lock, cascade_bonus stacks, compound_sweetness_wave_index. F-001 would have been caught by this.
3. **`RunData` save / load round-trip.** Build a state by hand, serialize, parse JSON, deserialize, assert every field matches. F-016 (Board fields missing from serialize) would surface here.
4. **`Main._ready` fresh-round vs. mid-round reload state.** Cover the 4 flags F-002 reports. A simple harness that calls `_ready` twice (once with saved_round empty, once with a stub) and asserts the round-scoped flags are zero would catch the regression.
5. **`compute_target_for` arithmetic.** Lock down the +50% per pick scaling and the round-mult / ante-scaling.

## Out-of-scope-but-noted

- **Refactor recommendation:** Pull `roll_alt_offer`'s pool logic into a shared helper. RoundIntro (Branching Path), RoundIntro (single alt), Main (boss random), and DebugMenu all reimplement subsets of the same filtering. F-006 is exactly the kind of bug this drift produces.
- **Refactor recommendation:** The win-condition refresh-and-pending-win-check dispatch in `Main._on_score_changed` (lines 289-317) is a 7-arm match block that duplicates the structural shape (refresh label, check `progress >= target`, set `pending_win`). A small `WinCondition` value type with a `check_completion(progress, target) -> bool` method would compress this and make adding new conditions safer.
- **Polish ergonomics:** Joker Polish's picker silently no-ops if every owned joker is `POLISH_EXCLUDED` (Mult Lock / Reckless / Diagonal Hop / etc.). The hint "No polishable jokers owned" is shown but only after the user clicks. Disabling the button when zero jokers are polishable would be cleaner.
- **Endless-mode coverage:** `_pick_boss_for_ante` filters ENDLESS_ONLY at ante ≤ 8. Once you cross into ante 9+, every boss is in the pool — including ones that may never have been balanced for endless density (Tight Deadline gives 12 swaps regardless of ante, Gold Drain is harder per-swap as `gold_gain_multiplier` scales). Not a bug — flagged for FUTURE_IDEAS.
- **Web export readability:** All findings here are GDScript-side; the CI / web-export config in `.github/workflows/deploy-web.yml` and `export_presets.cfg` are clean and reflect the painful lessons described in CLAUDE.md (broth.itch.zone, /github/home/.local/share path, wget over curl, `--userversion` over here-string). No issues found.
