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
- **Catalog sizes** (jokers / items / bosses / vouchers / win conditions) live in the `<!-- CONTENT-STATS:START -->` block in `README.md`. Auto-refreshed by `/wrapup` (Step 5b). Read it for a quick scope snapshot.

## Git Workflow
- **Never commit to `main`.** Feature branches only: `feature/short-description`.
- **End of session:** push branch + open PR via `gh pr create`.
- **Before opening a PR — always run `/wrapup` first.** Keeps CHANGELOG / FUTURE_IDEAS / CLAUDE.md / README in sync with the work being merged. No exceptions, even for small PRs (it's fast when there's nothing to clean up).
- `/simplify` is opt-in — run it manually when the PR introduces a new module, refactors existing code, or touches more than ~50 lines of GDScript. Skip for trivial fixes (single-line bug, doc-only).
- Main is protected — direct pushes blocked on GitHub.
- Austin's gh CLI: `C:/Program Files/GitHub CLI/gh.exe`
- Lock files in `.git/`: remove with `find ... -name "*.lock" | xargs rm`

## Architecture
- **RunData is the single source of truth.** Never hold gold/items/jokers/round state in Main, Shop, or Board — always read/write RunData.
- **Board resets each round** (scene reload). All cross-round state lives in RunData only.
- **Items and Jokers use static catalog pattern.** New item = append to `Items.catalog()` + handler in `RunData.apply_purchase()`. New joker = append to `Jokers.catalog()` + case in `Board._dispatch_super_effect()` or `Board._dispatch_on_match_effects()`.
- **Always check synergies before reporting a new joker/item done.** Scan the existing catalog for plausible interactions (Reckless, Free Lookahead, Mult Lock, Stonks, same-category jokers, boss modifiers). If the combo works, mention it in the description; if it's broken or ambiguous, stop and ask. See `.claude/commands/new-feature.md` Step 5.
- **Bosses and Vouchers follow the same static catalog pattern** — `Bosses.catalog()` / `Bosses.by_id()` in `Bosses.gd`, `Vouchers.catalog()` / `Vouchers.available()` in `Vouchers.gd`. Both `extends RefCounted` with `class_name`.
- **Catalog memoization:** `Items.catalog()`, `Jokers.catalog()`, `Bosses.catalog()`, `Vouchers.catalog()` build their dict array once and return the same reference forever. **DO NOT MUTATE** the returned array or its dicts — call `.duplicate(true)` first if you need to sort, append, or set fields. `by_id()` is an O(1) hashmap lookup.
- **String discriminator constants:** Use these instead of raw strings — typos fail at parse time.
  - `RunData.WIN_SCORE / WIN_COLLECT_COLOR / WIN_COTTON_CANDY / WIN_JELLY / WIN_DEFUSE_BOMBS / WIN_CASCADE_CHAIN / WIN_SUPER_ACTIVATION / WIN_LONG_MATCH / WIN_RAINBOW / WIN_WAVE_SCORE / WIN_BIG_POP / WIN_CASCADE_SCORE`
  - `Bosses.BOSS_GOLD_DRAIN / BOSS_TIGHT_DEADLINE / BOSS_BLACKOUT / BOSS_BOMB_TILES / BOSS_SPREADING_CC / BOSS_SPREADING_CC_ENDLESS / BOSS_GRAVITY_SHIFT / BOSS_MULTI_DEBUFF / BOSS_JELLY / BOSS_WAVE`
  - `Vouchers.VOUCHER_EXTRA_JOKER_SLOT / VOUCHER_HALF_PRICE_REROLLS / VOUCHER_RAISED_INTEREST_CAP / VOUCHER_STABLE_REROLLS / VOUCHER_RARE_MAGNET / VOUCHER_NEGATIVE_MIRROR / VOUCHER_GENEROUS_PENSION / VOUCHER_PAWN_SHOP / VOUCHER_BRANCHING_PATH / VOUCHER_STEADY_HAND / VOUCHER_MODEST_GOALS / VOUCHER_CASCADE_BOOST / VOUCHER_SHAPE_LIBRARY / VOUCHER_LUCKY_SPAWN / VOUCHER_ANTE_STIPEND / VOUCHER_CRYSTAL_BALL / VOUCHER_BARGAIN_HUNTER / VOUCHER_COMPOUND_INTEREST / VOUCHER_ENDOWMENT / VOUCHER_FREE_REROLL / VOUCHER_QUICK_HANDS / VOUCHER_SAVING_GRACE / VOUCHER_SKIP_TOKEN`
- **JokerHud (`scripts/JokerHud.gd`):** the joker slot HUD + tooltip + sell flow. Both Main and Shop construct one in `_ready` and pass scene-node references plus per-scene config (layout mode, tooltip-prefer above/below, optional live-description suffix provider, optional on-sold callback). Don't reinvent slot rendering or tooltip math in scenes — extend JokerHud instead.
- **Ante system:** `ROUNDS_PER_ANTE = 3` (2 normal + 1 boss). `round_number` is the absolute counter — ante/round-in-ante are pure computed helpers (`get_ante()`, `get_round_in_ante()`, `is_boss_round()`). Score targets use `ANTE_BASE_TARGETS[ante-1]` × per-round multipliers `[0.8, 1.0, 1.25]`. Beating ante 8 boss triggers a win screen; player can continue into endless mode (targets extrapolate via `pow(1.75, ante - 8)`).
- **Boss modifiers** — `_roll_boss()` rolls a fresh boss into `RunData.ante_boss_id` at the start of every ante (`start_new_run` + the ante-crossing branch of `advance_round`). `Main._ready` activates it on the boss round by copying `ante_boss_id → current_boss_id` then calling `_apply_boss_modifiers()`; on non-boss rounds Main clears `current_boss_id = ""`. The split prevents in-round boss mechanics (Gold Drain swap, bomb timer, BombDefuseZone, Blackout color) from firing during the ante's normal rounds.
- **Vouchers** cost gold and persist for the run in `RunData.purchased_vouchers`. The shop offers one voucher per ante (`RunData.ante_voucher_id`) rolled by `_roll_ante_voucher()` in `start_new_run` (ante 1) and in `advance_round` when crossing into a new ante. Same offer is visible across all 3 shops in the ante.
- **Win-condition choice** — Non-boss rounds route Shop → `RoundIntro` (two cards: Score always, plus a randomized alt from a 9-type pool non-repeating within the ante). Boss rounds skip RoundIntro and roll a random condition in `Main._consume_pending_win_condition`. Difficulty scales via `1 + 0.5 × picks` in `RunData.compute_target_for(type)`. **The pick-bump is decoupled from `apply_win_condition` (idempotent)** and runs once per round transition in `advance_round()`, guarded by `RunData.current_round_chosen_type` — set on RoundIntro click, cleared on bump. This prevents Restart Round / mid-round saves from double-bumping difficulty. Win conditions pack added May 14 2026: `WIN_CASCADE_CHAIN`, `WIN_SUPER_ACTIVATION`, `WIN_LONG_MATCH`, `WIN_RAINBOW`, `WIN_WAVE_SCORE`, `WIN_BIG_POP` — see Non-Obvious Mechanics below for hook sites and design calls.
- **Joker copy counts:** `RunData.count_joker_copies(id)` is the canonical "how many copies do I own?" — it returns `joker_slots.count(id) + (1 if polished_joker_id == id else 0)`. Always use this helper instead of `joker_slots.count(...)` directly so Joker Polish doubling stays correct. Effects that are binary unlocks (Reckless, Diagonal Hop, Long Reach, Mult Lock) don't need it; effects with quantitative output (gold/chips/refund/multiplier) do.
- **Spawn Tilt items** follow the same per-color shape pattern as the shape multipliers (`tilt_circle`, `tilt_square`, ...). Each copy adds 0.05 to that color's relative weight in `Board._weighted_random_type()`. New shape-keyed items should follow the same `_spawn_tilt` / `_shape_mult` factory pattern in `Items.gd`.
- **Candy icons (HUD/Shop):** Use `GameUI.shape_icon_bbcode(tile_type, size)` (returns `[img=size]res://assets/icons/candies/X.svg[/img]`) in any RichTextLabel. The Unicode geometric shapes (`●■▲◆✚⬢`, U+25A0–U+25FF, U+271A, U+2B22) render fine natively but show as tofu boxes on web — Godot's bundled web font doesn't include them. For plain `Label` widgets that can't render `[img]` BBCode (e.g. round-result overlay), use `GameUI.shape_name(tile_type)` for plain text ("circle", "square", ...). The 6 SVG files in `assets/icons/candies/` are the hook for swapping in real art later.
- **Web export & deploy:** `export_presets.cfg` defines a single-threaded Web preset → `build/web/`. `.github/workflows/deploy-web.yml` runs on every push to `main`, builds via the `barichello/godot-ci:4.6.2` container, and pushes to itch.io (slug `tkneeland/match3`, channel `web`) via Butler. Requires `BUTLER_API_KEY` repo secret. Local test: `godot --headless --export-release "Web" build/web/index.html` then `python3 -m http.server 8080` from `build/web/`.
- **CI plumbing gotchas (don't relearn these):** (1) The container runs steps in POSIX `sh`, not bash — no `<<<` here-strings, no `[[ ]]`. (2) `curl` is not installed; use `wget`. (3) The barichello image bundles export templates under `/root`, but GitHub Actions runs the container with `HOME=/github/home` — Godot looks under `/github/home/.local/share/godot/export_templates/4.6.2.stable/`, so the workflow downloads templates into that exact path. (4) Butler CDN host is `broth.itch.zone`, not the old `broth.itch.ovh` (DNS no longer resolves). (5) One-time per itch.io project: the first Butler push creates the `web` channel; you have to manually mark that uploaded file as the "play in browser" one in the itch project's Uploads page before it goes live.

## Scoring Formula
```
wave_base = Σ (BASE_SCORE_PER_TILE × shape_multiplier(tile.type) × sweet_spot_mult(cell)) over scored tiles
wave_base += bonus_chips
wave_base *= spice_up_mult()          # flat Spice Up multiplier (1.0 if no copies)
wave_base *= 1.5 if sugar_rush active # one charge consumed per wave
wave_base *= 2.0 if first_strike      # first match of round, then first_strike_used = true
wave_total = int(wave_base × cascade_multiplier(virtual_depth, round_mult_lock, compound_sweetness_wave_index))
```
- `BASE_SCORE_PER_TILE = 10` const in `BoardScorer.gd`
- `shape_multiplier` = 1 + 0.25×(shape boost copies) + 0.05×(Sweet Glaze copies)
- `sweet_spot_mult(cell)` = 1 + 0.25×(sweet_spot copies) when cell is in inner 4×4 (cols/rows 2–5), else 1.0
- `cascade_multiplier` = 1 + 0.25×(Cascade Bonus stacks)×depth + 0.05×(Compound Sweetness copies)×wave_index
- `spice_up_mult()` = 1 + 0.25×(Spice Up copies)
- Square matches only exist when a `shape_square` joker is owned — 2×2 clusters are invisible otherwise.

## Non-Obvious Mechanics

**Reckless joker:** `move_refunded(+1)` must emit BEFORE `move_made` when a banked swap absorbs matchless cost — wrong order causes a brief incorrect `moves_remaining`. The bomb-bottom-defuse matchless commit honors the same invariant.

**Last Stand cascade-scoring:** Reads `RunData.moves_remaining` mid-cascade, but the swap that triggered the cascade isn't decremented until after `move_made` fires. Board sets `_swap_in_progress = true` around the cascade in `_try_swap`'s match-success branch only; Last Stand subtracts 1 when the flag is set. Consumable cascades (Cherry Pick / Barrel Roll) leave the flag false — they don't consume a swap.

**Free Lookahead:** Two-flag system — `_free_move_armed_this_swap` accumulates during a swap, promotes to `_free_move_armed` at END of `_try_swap`. Do not collapse — a swap would consume the bank it just created.

**HUD terminology:** Display says "Swaps". Internal vars still say "moves" — only display strings use "Swaps".

**Blackout boss:** `RunData.blackout_color` is set to a random candy type. Those tiles are excluded from match detection (`BoardMatcher._is_matchable`) and cannot form matches. When they reach the bottom row during gravity, `Board._pop_blackout_bottom_row()` scores and removes them (mini-wave pattern). Tiles already on the bottom row at round start won't auto-pop until the first cascade — v1 limitation.

**Gold drain boss at 0g:** If the player is broke, the swap still goes through (no gold deducted). Never block a swap due to gold drain — that would softlock the run.

**Minefield boss:** `bomb_tiles` boss. Bombs spawn in the top 4 rows on a timer (10 moves). Bombs fall with gravity and are swappable. Reaching the bottom row defuses the bomb; hitting 0 detonates (3×3 blast, no score, −3 swaps). Win condition is `"defuse_bombs"` — set by `_apply_boss_modifiers()`, never assigned by RoundIntro or the boss-round random roll. After each defuse, if no bombs remain, one spawns immediately. `BombDefuseZone.gd` is added as a child of Board in `_ready()` and draws the indicator overlay.

**Joker Polish:** Round-scoped `RunData.polished_joker_id` doubles one owned joker via `count_joker_copies()`. Cleared at fresh round start in `Main._ready` and auto-cleared when the polished joker is sold (`RunData.sell_joker_at` / `remove_joker_at`). Excluded jokers live in `RunData.POLISH_EXCLUDED` (Stonks, Mult Lock, Reckless, Diagonal Hop, Long Reach, Shiny Candy). Super-effect doubling fires via an extra `_dispatch_super_effect` call in `_activate_super_candy` when the polished id matches — idempotent set/dict effect branches stay safe because the second write hits the same keys.

**Drought boss (`BOSS_WAVE`):** In-cascade refills are suppressed. Two Board-scoped vars: `_wave_threshold` (current tile count needed for next refill) and `_wave_cleared` (cumulative bank, NOT per-cascade — accumulates across cascades and swaps until enough is banked to cross the threshold). Both persist in `serialize`/`deserialize` so mid-round saves preserve progress; both reset on Board reload (per-round). The refill check fires at the loop's `matches.is_empty()` break point: if `_wave_cleared ≥ _wave_threshold`, refill, deduct threshold, bump it, `continue` (don't `break`) so newly spawned tiles can cascade AND so a single huge swap can chain multiple refills back-to-back. The wave refill direction matches the cascade's current `gravity_direction` so Gravity Flip super stays consistent. Consumable cascades (Cherry Pick / Barrel Roll / Chromatic Bomb) route through their own `_refill` outside `_resolve_cascade` — they're NOT suppressed (acceptable: consumables cost gold).

**Layered Jelly boss (`BOSS_JELLY`):** Forces `WIN_JELLY` with `JELLY_LAYERS_BOSS = 3` layers per cell instead of 1. `Board.spawn_jelly_tiles()` reads `current_boss_id` and derives cell count as `jelly_target / layers_per_cell`. Existing `_damage_jelly_at()` already counts each cleared-cell-with-jelly as one layer peeled — no scoring or rendering changes needed. `JellyLayer.gd` already darkens cells based on remaining layer count.

**Win conditions pack (May 14 2026) — hook sites and design calls:**
- **Cascade Chain (`WIN_CASCADE_CHAIN`):** Hooked at top of `_resolve_cascade` while loop — fires when `cascade_depth > 0` (every follow-on wave). A swap producing a 3-deep chain contributes 2 events. Consumable cascades (Cherry Pick / Barrel Roll / Chromatic Bomb) call `_resolve_cascade` separately so they count too.
- **Super Activation (`WIN_SUPER_ACTIVATION`):** Hooked at top of `_activate_super_candy` — fires once per activation regardless of Joker Polish or effect count. Counts all 4 shape types.
- **Long Match (`WIN_LONG_MATCH`):** Hooked in `_resolve_cascade` after `classify_match_shapes`, counts every match group with `cells.size() >= 4`. A 5-in-a-row that creates a super ALSO counts as a Long Match — both conditions fire independently.
- **Rainbow (`WIN_RAINBOW`):** `rainbow_color_counts` is a `Dictionary` (int→int, 6 keys). Bumped per color in `tiles_scored`'s `_type_counts` path in `_resolve_cascade`. Win check (`is_rainbow_complete()`) requires ALL 6 keys ≥ `rainbow_color_target`. **Excluded from `roll_alt_offer` and boss-round pool when BOSS_BLACKOUT or BOSS_MULTI_DEBUFF is active** (one color unmatchable = condition impossible).
- **Wave Score (`WIN_WAVE_SCORE`):** Tracks `best_wave_score_this_round` updated via `RunData.update_best_wave_score(gained)` right after `_score_wave`. Target scales at ~25% of the round Score target (no round-in-ante multiplier). **Gated to ante ≥ `RunData.WAVE_SCORE_MIN_ANTE` (= 4)** in both `roll_alt_offer` and the boss-round random pool — early-game players don't have enough engine to chase a single big wave.
- **Big Pop (`WIN_BIG_POP`):** Counts `pop_cells.size()` after `_pop_matches` — includes score_cells + void_destroys. Cherry Pick / Barrel Roll / Chromatic Bomb do NOT update Big Pop (they use their own `_refill` paths outside `_resolve_cascade`). Cotton Spinner spawns cotton candy (no pop). Antidote clears cotton candy but not via `_pop_matches`.
- **Cascade Score (`WIN_CASCADE_SCORE`):** Friendlier sibling of Wave Score — sums every wave's `gained` within ONE cascade chain (cascade-scoped local `cascade_score_total` in `_resolve_cascade`). Committed via `RunData.update_best_cascade_score(...)` after the cascade loop exits. Target scales at ~40% of the round Score target. Always available (no ante gate). Same Mult-Lock + Cascade-Bonus build wins it, but a 3-wave cascade contributes 3× as much as a single wave so it's reachable at ante 1.
- **Design call (5-in-a-row + super):** A match of 5 that creates a super counts BOTH as a Long Match AND triggers Super Activation when activated — both conditions accumulate independently.

**Wildcard candies (`wildcard_candy` item):** `Tile.is_wildcard` flag — count as any color in match detection. Only ever placed via the Wildcard Candy consumable (never spawn naturally, never via refill). `BoardMatcher._scan_line_runs` tracks `run_color` separately from `run_start`; wildcards extend a run without anchoring its color, first non-wildcard sets it, a different non-wildcard breaks it, pure-wildcard runs DON'T match. Square 2×2 uses `_resolve_square_color()` with the same anchor-required rule. **Scoring is run-color-aware:** `_score_wave` takes a `cell_colors: Dictionary` mapping `Vector2i -> resolved_color`; wildcards score under their resolved color (or 1.0× neutral if not in any group) and contribute to `tiles_scored` (collect-color win condition) under the resolved color. `BoardScorer.shape_multiplier` treats `tile_type < 0` as neutral (Sweet Glaze still applies, no shape boost). Wildcard placement is a 3-charge "armed click" flow consumed on first placement (mid-use cancel impossible). Wildcard anchors of super-candy groups are promoted in-place (`set_wildcard(false)` + `set_type(group.type)` before `mark_super`) so the super doesn't draw as a rainbow tile. Chromatic Bomb, Re-shuffle, Bomb spawn, and Cotton Candy spread all skip wildcards. `_is_matchable` short-circuits `true` for wildcards (bypasses blackout-color check) since their underlying `type` is meaningless.

**Sticky Candy ordering:** Must fire FIRST in `_try_swap`'s matchless branch, before Match Mulligan and before the Reckless check. It commits the swap at 0 net cost (no decrement), emits `sticky_candy_used`, clears the `RunData.sticky_candy_armed` flag. The armed state lives in RunData (not Board) so it survives a mid-round save/load.

**Compound Sweetness wave index:** `Board._compound_sweetness_wave_index` is a per-swap counter reset to 0 at the top of `_try_swap`, incremented after each wave in `_resolve_cascade`. Passed as the 3rd arg to `BoardScorer.cascade_multiplier`. Default value 0 = no bonus. Wave 0 (first wave of the first cascade in a swap) never gets a bonus; wave ≥ 1 starts accumulating.

**Echo + Joker Polish interaction:** Echo doubles the OUTSIDE (fires `_activate_super_candy` twice on the first super activation per round, guarded by `RunData.echo_used`). Joker Polish doubles the INSIDE (fires `_dispatch_super_effect` twice inside a single `_activate_super_candy` call). Combined with both: 4 dispatches total on the first super activation. This is intentional — both are bounded by round scope.

**Greed Token gold sites:** `RunData.gold_gain_multiplier()` returns `pow(1.25, copies)` (1 copy = ×1.25, 2 copies = ×1.5625, etc.). Applied at exactly 6 sites in Board.gd: gold_vein, gold_cube, interest_spike, magpie, jackpot, penny. Also applied to leftover-swap gold and Cash Cascade payouts in `Main._end_round`. When adding new gold-paying effects, multiply by `RunData.gold_gain_multiplier()` at the pay site.

**Cash Cascade tracking:** `RunData.max_cascade_depth_this_round` is updated inside `_resolve_cascade` immediately after `cascade_depth += 1`. Since Board reloads each round, it's safe to hold in RunData and reset on `start_new_run()`. Paid out at `Main._end_round(true)` as `(max_depth - 1) × copies × gold_gain_multiplier()` — the `-1` because depth 0 is the first wave (no cascade yet).

**ColorSenseOverlay:** New `scripts/ColorSenseOverlay.gd`, child of Board added in `_ready()` with `z_index = 3`. `highlighted_cells: Dictionary` (Vector2i → true) is set by `Board._use_color_sense()` which calls `BoardMatcher.find_all_matches()` to populate it. The dictionary is cleared at the start of the next successful swap in `_try_swap`. Same render pattern as BombDefuseZone: `_process()` calls `queue_redraw()` when non-empty; `_draw()` draws pulsing yellow fill + border.

**Joker Wax picker:** The standard `JokerPicker` (used for Polish) filters to polishable jokers only. Joker Wax needs on_match jokers specifically. `Main._show_joker_wax_picker(jokers: Array)` is an inline modal (CanvasLayer + Panel + VBox + buttons) that takes a pre-filtered list of on_match joker IDs passed from Board's `joker_wax_used` signal handler. Sets `RunData.wax_joker_id`. Board's `_dispatch_joker_wax_effects()` fires the selected joker's on_match effect twice on the next match, then clears `wax_joker_id`.
