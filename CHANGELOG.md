# Match3 Changelog

A running log of changes by session. Claude updates this at the end of every session on behalf of whoever was working. Read this after a pull to catch up on what your collaborator has been up to.

---

## [Tommy] May 6, 2026 — Vouchers cost gold + refresh per ante (Balatro-style)

Vouchers were free post-boss freebies — felt rewarding for the wrong reasons. Now they cost real gold, force a real "voucher OR strong joker" decision, and stay visible in every shop with the offer rolled once per ante.

### Pricing
- **Extra Joker Slot** — 175g (above the priciest joker; permanent slot is the strongest run-long effect)
- **Raised Interest Cap** — 150g (compounds, pays itself back)
- **Half-Price Rerolls** — 125g (situational)

At ~30-50g/round earned, the cheapest voucher is 3-4 rounds of pure saving; the top one is 4-6. Real sacrifice territory — Balatro-style.

### Per-ante refresh
- New `RunData.ante_voucher_id`. Rolled in `start_new_run()` for ante 1; rolled in `advance_round()` whenever round-in-ante wraps to 1 (i.e., player just beat a boss).
- Same voucher visible across all 3 shops in an ante. Skip it round 1, it's still there round 2 + round 3. Beat the boss, fresh roll for the next ante.
- Persisted in save with a backfill: old saves missing `ante_voucher_id` get one rolled at load time, so existing runs aren't penalized.

### Shop UI
- Voucher card always shown (not boss-only). Renamed `_apply_boss_layout` → `_apply_voucher_layout`, always applied.
- Cost label shows `Xg`, buy button disables when broke. Charges gold via `spend_gold()` with refund-on-failure (mirrors item buy).
- Empty-state distinguishes "this ante's voucher already taken — wait for next ante." vs. "All vouchers purchased."
- Dropped the now-unused `voucher_offer_id` param from `RunData.set_shop_state` — voucher lives in RunData itself.
- Subtitle no longer mentions "choose a voucher" (since they're not free anymore).

PR [#31](https://github.com/tkneeland/match3/pull/31). +75 / −38 lines.

---

## [Tommy] May 6, 2026 — RunData.moves_remaining + string discriminator constants

Two cleanup wins from the original review bundled into one PR.

### moves_remaining moved to RunData
- The `Main.moves_remaining` setter that mirrored to `RunData.current_moves_remaining` (added in the May 6 jokers PR) was the kind of code smell CLAUDE.md flags — Main owned the canonical state but Board needed it for Last Stand scoring, so we kept a mirror. Now `RunData.moves_remaining` is the single source of truth. Main reads/writes `RunData.moves_remaining` directly. `current_moves_remaining` is gone.
- Save/load unchanged — `moves_remaining` still lives in `round_state` (Main's `_save_mid_round` writes it; `_ready` restores it). RunData itself doesn't persist it across runs (per-round value).

### String discriminator constants
Three categories of stringly-typed discriminators became named constants. Typos now fail at parse time, and Find Usages on the constant tells you every consumer.

- **Win conditions** (`RunData.WIN_*`): `"score"`, `"collect_color"`, `"cotton_candy"`, `"jelly"`, `"defuse_bombs"`. Hit Main, Board, RunData, DebugMenu.
- **Boss IDs** (`Bosses.BOSS_*`): `"gold_drain"`, `"tight_deadline"`, `"blackout"`, `"bomb_tiles"`. Hit Main, BombDefuseZone, Bosses catalog.
- **Voucher IDs** (`Vouchers.VOUCHER_*`): `"extra_joker_slot"`, `"half_price_rerolls"`, `"raised_interest_cap"`. Hit Main, Shop, RunData, Vouchers catalog.

Catalogs themselves use the constants for `id` and `effect` fields, so adding a new boss/voucher means adding one constant and using it everywhere — no more remembering exactly which spelling was used in which spot.

### Skipped
Joker categories (`"on_match"`, `"shape_4"`, etc.) were also flagged but they're more pervasive and tangled with display/dispatch logic. Deferred to a future PR.

### Numbers
`+27` lines net (mostly the constant definitions themselves), zero behavior change.

---

## [Tommy] May 6, 2026 — JokerHud extraction (Tier C refactor)

The biggest leftover from the four-agent code review: ~250 lines of joker slot HUD + tooltip + sell logic existed in near-verbatim copies between Main and Shop. They were already drifting (Shop's tooltip never got the live Patience-is-Key / Last-Stand math that Main had) and adding any feature meant editing two places.

### What landed
- New `scripts/JokerHud.gd` (extends `RefCounted`). Each scene constructs one in `_ready` and passes it the slot row container, tooltip panel, and labels.
- `JokerHud` owns: slot rendering (read-through to `RunData.joker_slots`), hover tracking with the sticky-bridge zone, tooltip show/hide/positioning, and the Sell button click → `RunData.sell_joker_at` + caller callback.

### Per-scene differences live as constructor params
- **Layout:** `LAYOUT_GRID` (Main wraps every `JOKER_SLOT_LIMIT` columns) vs `LAYOUT_ROW_CENTERED` (Shop centers a single row).
- **Tooltip preference:** `PREFER_ABOVE` (Main) vs `PREFER_BELOW` (Shop). Both flip if the preferred side would clip the viewport.
- **Description suffix provider:** an optional `Callable(jid, joker)` returning extra description text. Main supplies the live Patience/Last-Stand math; Shop leaves it unset.
- **Sold callback:** an optional `Callable(refund, joker)` fired after a sale. Main updates the round's hint + gold labels; Shop refreshes the whole shop (so freed slots re-enable joker buy buttons).

### Round-over guard
Main toggles `_joker_hud.set_enabled(not round_over)` from `_process`. When disabled, `update_tooltip()` no-ops and the tooltip auto-hides.

### Numbers
- `Main.gd`: −219 lines
- `Shop.gd`: −197 lines
- New `JokerHud.gd`: +315 lines
- Net: −101 lines, but the bigger win is single source of truth — adding a future joker with live tooltip math is now one edit, not two.

---

## [Tommy] May 6, 2026 — Shared UI helpers + Sweet Glaze shop bug fix

Extracted small Main↔Shop UI duplicates into `GameUI` and `Jokers` static helpers. Net −52 lines, plus one visible-bug fix.

### Bug fixed
- **Shop's items label was wrong for any Sweet Glaze owner.** Main folds Sweet Glaze's +0.05× per copy into every shape multiplier line and shows all 6 candy types when owned; Shop just rendered "Sweet Glaze" as a flat text line and never folded the +0.05× anywhere. After unifying both label-builders through `GameUI.format_shape_multiplier_lines(counts, font_size)`, Shop now matches Main — same fold-in, same all-6-types display.

### Helpers extracted
- `GameUI.format_shape_multiplier_lines(counts, font_size)` — sorted-descending shape-multiplier BBCode lines with Sweet Glaze fold-in.
- `GameUI.apply_rarity_border(panel, rarity, border_width=2)` — duplicates the panel's stylebox and stamps a rarity-colored border. Falls back to a freshly-built StyleBoxFlat if the inherited stylebox isn't one (Main previously silently no-oped in that case; now it draws correctly).
- `GameUI.paint_negative_border(panel)` — magenta override for negative-modifier jokers; replaces byte-identical helpers in Main and Shop.
- `GameUI.rarity_hex(rarity)` — hex form of `rarity_color()` for inline BBCode; replaces `Shop._rarity_hex`.
- `GameUI.NEGATIVE_HEX` — single source for `#c87df0`, was hardcoded in 3 places.
- `Jokers.slot_tint(category)` — pastel tint per joker category; replaces byte-identical `_joker_slot_tint` in Main and Shop.

### Visual consistency tweak
- Shop's joker SLOTS (the small 60px panels in the HUD strip) used to get a 3px rarity border because Shop reused `_apply_card_border` for both shop cards AND slots. They now use the default 2px slot border, matching Main. Shop CARDS still use 3px (passed explicitly).

### Notes
- `format_shape_multiplier_lines` benefits doubly from PR #27's catalog memoization: it iterates `counts.keys()` calling `Items.by_id`, which is now O(1).

---

## [Tommy] May 6, 2026 — Catalog memoization (Tier B perf)

Static catalogs (`Items.gd`, `Jokers.gd`, `Bosses.gd`, `Vouchers.gd`) used to rebuild their full dict array every `catalog()` / `by_id()` call. `BoardScorer.shape_multiplier()` hit `Items.shape_multiplier_id_for_type()` once per scored tile per cascade wave — and Joker dispatch hit `Jokers.by_id()` repeatedly per match group per wave. So a deep cascade with a few jokers triggered hundreds of catalog rebuilds.

### Changes
- Added `static var _cached_catalog` + `static var _cached_by_id` to all four catalog scripts. Lazy-initialized on first call. Subsequent calls return the cached array / dict by reference. `by_id()` is now an O(1) hashmap lookup.
- Documented the contract: **catalog returns are SHARED REFERENCES — DO NOT MUTATE**. Callers that need to mutate (sort, append, set fields) must call `.duplicate(true)` themselves.
- Fixed the three pre-existing mutators that would have corrupted the cache:
  - `Shop._combined_pool()` was `pool = Items.catalog()` then `pool.append(...)` — appended to cache. Now builds a fresh array of dict duplicates.
  - `Shop._offer_from_id()` returned cached dict directly; downstream `_apply_negative_modifier()` mutates it. Now returns `.duplicate(true)`.
  - `DebugMenu` sort sites `var x = Items.catalog(); x.sort_custom(...)` — sort was in-place on cache. Now `.duplicate()` first.
- Catalog-build code moved into private `_build_catalog()` helpers so `catalog()` itself stays small and obvious.

### Why this matters
Hot-path savings scale with cascade depth × joker count. On a deep cascade with 5 jokers and 4 waves, this avoids ~100 full-array rebuilds per swap. Behavior is unchanged — catalogs are immutable static data.

---

_Older entries archived in [CHANGELOG_ARCHIVE.md](CHANGELOG_ARCHIVE.md)._
