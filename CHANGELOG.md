# Match3 Changelog

A running log of changes by session. Claude updates this at the end of every session on behalf of whoever was working. Read this after a pull to catch up on what your collaborator has been up to.

---

## [Austin] May 15, 2026 — Balance plans reconciled (doc-only)

Doc-only session reconciling `BALANCE_PASS_AUSTIN.md` and `BALANCE_PROPOSAL_TOMMY.md` (PRs #52 and #53) into two parallel implementation plans so Tommy and I can work without stepping on each other.

- Added `BALANCE_PLAN_TOMMY.md` — code fixes (F-001 through F-008) and balance bugs (B1–B12), plus 5 structural reworks: Free Lookahead → POLISH_EXCLUDED, Compound Sweetness wave-index cap, Patience is Key idle-super income, Transmute +1 swap on activation, Sugar Rush 1.5× → 1.4×. Lands first.
- Added `BALANCE_PLAN_AUSTIN.md` — pure cost tuning (jokers, items, vouchers), boss formula scaling (Tight Deadline, Minefield initial bombs, Drought threshold per-ante), win-condition target adjustments (Rainbow `4 + 0.5/ante`, Cascade Score 50% of Score target). Lands second after rebase.
- Resolved ~30 contradictions between the two source docs. Decisions captured in `BALANCE_PLAN_AUSTIN.md` "Decided forks" table: M1 (starting moves) stays at 20, no cap on cascade mult, Mult Lock $135, Free Lookahead $135 + POLISH_EXCLUDED, Greed Token $15 cost / keep −2 swaps, First Strike formula rework not cost bump, Patience is Key mechanical rework not pure nerf, Rainbow base 4 not 2. Smaller contradictions defaulted to Tommy's recommendation where the reasoning was deeper.
- No code changes.

## [Austin] May 15, 2026 — Balance pass proposal (doc-only)

Doc-only session preparing for an upcoming balance pass. Tommy will write his own in parallel; we'll compare and merge tomorrow.

- Added `BALANCE_PASS_AUSTIN.md` — opinionated proposed changes to every item, joker, consumable, voucher, boss, and win condition.
- **Pass 1** (price/value table): macro changes — STARTING_MOVES 20→16, cascade-mult cap, endless ramp 1.75×→1.6×, negative chance 8%→12%. Per-entry dollar/value tweaks.
- **Pass 2** (deep dive): code-level traces with EV math. Documented 12 bugs and code-level oddities — polished Magpie quadruples, polished Sniper no-ops, Grizzled cap leaks past pow(), First Strike stacks multiplicatively per copy, Score Mirror compounds across activations, Trickle counter resets per round (description implies rolling), Quick Hands consumed by Sticky/Mulligan free swaps, Connoisseur per-copy stacking exceeds documented cap, Lone Wolf at full loadout = 0 baseline, Big Pop credits cascade-of-consumable but not initial blast.
- Five named exploit chains worked out with full math: "Stash + Polish + Lock" (cascade mult ceiling), "Free Lookahead Wormhole" (infinite swaps), "Greed Spiral" (runaway gold), "First Strike Nuke" (one-wave wins), "Reckless Long-Distance Fishing" (matchless economy).
- Complete tunable-constants reference table — every numerical knob with file:line and proposed-change tags.
- Merged via PR [#53](https://github.com/tkneeland/match3/pull/53). No code changes.

---

## [Tommy] May 14, 2026 — Pre-EA balance proposal + code review

Docs-only session. No code changes. Kicked off the pre-Early-Access balance/health pass — Austin did his own parallel pass in `BALANCE_PASS_AUSTIN.md` ([#53](https://github.com/tkneeland/match3/pull/53), no code review file). Two deep Opus background agents on branch `feature/balance-pass-tommy`:

### `BALANCE_PROPOSAL_TOMMY.md` (1057 lines)
Verdict for every joker / item / voucher / boss / win condition (~140+ catalog entries), plus economy and scoring-formula recommendations. Top-level themes:
- The score formula has 7 multiplicative stages (`shape_mult × sweet_spot × first_strike × spice_up × sugar_rush × cascade_mult × score_mirror`) that combine to 50–200× the base chip total in a single dream wave at ante 5+. Proposed three small structural nerfs that flatten the peak without killing any single identity: (1) cap `compound_sweetness_wave_index` at 5, (2) drop First Strike from 2× to 1.75×, (3) move Sweet Spot into the same additive bucket as Shape Boost.
- Rare-tier jokers are mispriced. Free Lookahead at $115 is the strongest joker in the game; Mult Lock / Patience is Key / Apprentice should each drop ~$20.
- Boss fairness varies a lot at ante 1–2; Tight Deadline, Minefield, and Drought need ante-scaled buffs/nerfs.
- Joker slot count, voucher cadence, starting gold, interest cap, reroll cost — all evaluated; some keep-as-is, some tweaks proposed.

### `CODE_REVIEW_TOMMY.md` (318 lines)
Severity-ranked findings with `file:line` references. Real bugs in shipped content surfaced:
- **High:** `BoardScorer.cascade_multiplier` early-returns at `stacks == 0` — Compound Sweetness silently does nothing unless the player also owns a Cascade Bonus stack or Cascade Boost voucher.
- **High:** `echo_used`, `first_strike_used`, `apprentice_used`, `max_cascade_depth_this_round` are reset only in `start_new_run`, never at fresh round entry in `Main._ready` — so Echo / First Strike / Apprentice are effectively once-per-run, and Cash Cascade pays based on the run's all-time deepest cascade.
- **High:** Apprentice fires `joker_slots[0]`, but `_sort_joker_slots` puts passive jokers first — owning any passive (Reckless, Buffer, Shiny, Patience, Last Stand, Diagonal Hop, Long Reach, Connoisseur) silently no-ops Apprentice and still burns the round-use flag.
- **High:** `BombDefuseZone._ready` calls `set_process(false)` because Board's `_ready` runs before `Main._ready` sets `RunData.current_boss_id` — defuse-zone strip never renders on a fresh Minefield boss-round entry.
- **High:** Polished Magpie pays 4× instead of 2× (`count_joker_copies` inside the polish double-loop). Separately, RoundIntro's Branching Path pool is missing `WIN_CASCADE_SCORE` entirely and skips the ante-4 gate for `WIN_WAVE_SCORE`.

Overall codebase health verdict: **EA-ready with caveats** — none of the findings are crashes or save corruption; they're all "silent wrong number" or "feature does less than it claims." The painful CLAUDE.md invariants (Reckless `move_refunded` ordering, Sticky Candy ordering, Free Lookahead two-flag, current_boss_id split, current_round_chosen_type decoupling, wildcard run-color resolution, Drought wave persistence) were all verified upheld.

### Process notes
- Two agents launched in parallel as background Opus runs with 4-hour cron backups. The cron backups didn't end up needed but the safety net was right — the first deep balance pass died mid-write at the token quota limit; the file landed on disk before the death and was complete on inspection. Code review agent died with zero output and was re-run after the quota window reset.
- Merged via PR [#52](https://github.com/tkneeland/match3/pull/52). No `/simplify` run (no code).

---

## [Tommy] May 14, 2026 — Web deploy pipeline actually works

PR #45 set up the GitHub Actions → itch.io deploy but it had never run green. Four follow-up PRs to get it working end-to-end:

- **#47** — removed `curl` from the workflow (not in the `barichello/godot-ci` container); replaced with `wget`.
- **#48** — re-added the export-templates install step, downloading into `/github/home/.local/share/godot/export_templates/4.6.2.stable/`. The barichello image bundles templates under `/root`, but GitHub Actions runs the container with `HOME=/github/home`, so Godot couldn't find them.
- **#49** — pointed the Butler download at `broth.itch.zone` instead of the old `broth.itch.ovh` (DNS no longer resolves).
- **#50** — replaced the `<<<` here-string passing the commit SHA to Butler with `--userversion "$SHA"`. The container shell is POSIX `sh`, not bash.
- **One-time manual step on itch.io** — Butler's first push created a new `web` channel; on the itch.io project's Uploads page I had to mark the new file as the "play in browser" one. Subsequent pushes overwrite the same file slot, no further intervention needed.

---

## [Tommy] May 14, 2026 — Hide Quit button on web

Tiny polish pass on the start menu for the browser build.

- `scripts/StartMenu.gd` — wrapped the Quit button (and its leading `HSeparator`) in `if not OS.has_feature("web")`. On web the player closes the tab; `get_tree().quit()` is a no-op in browsers anyway.
- The in-game `Save & Quit to Menu` and shop `Quit to Menu` buttons are unchanged — they return to the start menu, which is still useful on web.

---

## [Tommy] May 14, 2026 — Web export + candy icon refactor

Got the game running in browsers as a step toward public playtest on itch.io. CI/CD auto-deploys every push to main.

### Web export
- Added single-threaded Web export preset in `export_presets.cfg` (outputs to `build/web/`). Single-threaded chosen over threaded for broader hosting/device compatibility — perf cost is negligible for a match3.
- Installed Godot 4.6.2 web export templates locally.
- GitHub Actions workflow at `.github/workflows/deploy-web.yml` runs on push to main, exports headless via `barichello/godot-ci:4.6.2`, pushes to itch.io via Butler. Requires `BUTLER_API_KEY` repo secret.
- Added `/build/` to `.gitignore`.

### Candy icon refactor
- First web-build test showed candy shape glyphs (●■▲◆✚⬢) rendering as tofu boxes — Godot's bundled web font doesn't include Unicode geometric shapes (U+25A0–U+25FF).
- Replaced Unicode symbols with SVG image files at `assets/icons/candies/` (circle, square, triangle, diamond, cross, hexagon).
- New helpers in `GameUI.gd`: `shape_icon_path(tile_type)`, `shape_icon_bbcode(tile_type, size)`, `shape_name(tile_type)`.
- Updated 7 call sites across Shop.gd, Main.gd, RoundIntro.gd, GameUI.gd. RichTextLabel sites use `[img=N]` BBCode; the one plain Label (round-result overlay) uses `shape_name` for plain text.
- Foundation for replacing all art with image assets later.

### Lessons learned
- A win-condition bug appeared mid-test where alt picks always defaulted to Score; resolved after rebuild — most likely a browser cache issue.
- Unicode glyphs that work on native (macOS supplies system font fallbacks) silently fail on web. Use images for anything non-ASCII that needs visual identity.

---

## [Austin] May 14, 2026 — FUTURE_IDEAS brainstorm

Documentation-only session. Pulled Tommy's two May 14 packs (items + win conditions), then added four ideas to `FUTURE_IDEAS.md`.

- **Pre-loaded Super** (item idea, Power-ups section) — Permanent item that places a specific super candy on the board at the start of each round. One item variant per match type (4-in-a-row, 5-in-a-row, T-shape, 2×2 square); multiple copies place multiple starting supers. Synergies: Patience is Key, Mult Lock, Echo, Sniper.
- **Candy Crush joker** (legendary, ~$200, Jokers section) — Swapping any candy adjacent to a super activates it; costs 1 swap, NOT treated as matchless (no Reckless penalty, no Buffer trigger). Adjacent tile returns to its cell. Implementation hook at the TOP of `_try_swap`'s matchless branch. Dream combo: Sniper chain.
- **Design Philosophy section** — Two notes: (1) Jokers = gameplay-changing / rule-bending (limited slots, build-defining), items = incremental upgrades (stackable stat boosts). (2) Consider reducing base swap count and letting Loose Pockets serve as the swap-budget tool — creates meaningful shop decisions between scoring jokers and survival.
- **Drag-to-Swap input mode** (Systems section) — Settings toggle: hold-drag-release swap as alternative to click→click. Overlay highlights candidate target cell while dragging. Consumable armed-click flows (`_armed_consumable != ""`) are exempt from drag mode.

---

_Older entries archived in [CHANGELOG_ARCHIVE.md](CHANGELOG_ARCHIVE.md)._
