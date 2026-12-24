# Austin's Balance Implementation Plan

Reconciliation of `BALANCE_PASS_AUSTIN.md` and `BALANCE_PROPOSAL_TOMMY.md` after picking through contradictions. **Lands second**, after Tommy's PR (`BALANCE_PLAN_TOMMY.md`) is merged.

## Branch / merge order
- Wait for Tommy's structural PR to land, then rebase
- Branch: `feature/balance-pass-austin-impl` (or continue on `feature/balance-pass-austin`)
- Run `/wrapup` before opening PR. `/simplify` optional (mostly constant changes, no new modules)

## Decided forks (from this session)

| Topic | Decision | Rationale |
|---|---|---|
| M1: STARTING_MOVES 20→16 | **KEEP at 20** | Tommy's call. Swap-budget gameplay stays additive (Loose Pockets, Extra Turns), not baseline-restrictive. **Superseded by #388** (2026-12-23): base swaps are now 16. |
| M2: Cascade mult ×10 cap | **NO cap** | Tommy's call. No hard ceiling on cascade output. |
| M3: Endless ramp 1.75→1.6 | **DEFER** | Post-EA pass. Endless is its own balancing problem. |
| M4: Negative chance 8→12% | **KEEP at 8%** | Tommy's call. Negative offer rate is fine. |
| Mult Lock | **$135** | Endgame capstone shouldn't be priciest; setup cost justifies the lower price. |
| Free Lookahead | **$135** (and Tommy adds to POLISH_EXCLUDED) | Cost + Polish exclusion combo fixes the exploit at the source. |
| Rainbow win base | **4 + 0.5/ante per color** | Tommy's tuning. Base of 3 was easier than Score target on ante 1. |
| Greed Token | **$15 cost, keep −2 swaps** | Your call. Fixes the "free $30 at round start" acquisition without touching the swap budget. |
| First Strike | **Tommy's formula rework, keep $55** | B4 formula fix is the real lever, not cost. |
| Patience is Key | **$100 + Tommy's idle-super income** | Mechanical rework solves the design conflict. |
| Win pick scaling | **Keep 1 + 0.5 × picks** | Tommy's keep. Superseded by #342. |

---

## 1. Joker cost changes (`scripts/Jokers.gd`)

Cost-only edits. Descriptions stay as-is unless noted.

| Joker | Old | New | Notes |
|---|---|---|---|
| Mult Lock | $160 | **$135** | Decided |
| Free Lookahead | $115 | **$135** | Decided. Tommy's PR adds to POLISH_EXCLUDED. |
| Patience is Key | $130 | **$100** | Tommy's PR adds idle-super income mechanic |
| Magpie | $75 | (Tommy's PR sets $90) | Skip — Tommy owns |
| Apprentice | $130 | (Tommy's PR sets $90) | Skip — Tommy owns |
| Buffer | $130 | (Tommy's PR sets $95) | Skip — Tommy owns |
| Connoisseur | $90 | **keep $90** | Tommy fixes description in his PR |
| Portfolio | $90 | **$75** | Tommy's number; mid-range rare |
| Risk Taker | $110 | **$80** | Tommy's call; effect doesn't trigger often |
| Gravity Flip | $105 | **$130** | Tommy's call; catalog-consistency + Gravity Shift boss counter |
| Magnet | $45 | **$55** | Tommy's call; cascade-fuel chains too cheap at $45 |
| Stonks | $30 | **$50 + sell floor $5** | Your call. Sell value never below $5 so resell isn't pure profit. |
| Lone Wolf | $80 (+20/-5) | **keep $80, formula +25/-3** | Your formula fix; +25 per missing slot, -3 per owned. Floor at 0. |
| Score Spike | $65 | **$45** | Your call. Item is fine at $45. |
| Gold Vein | $80 | **$95** | Your call. Heavily front-loads gold income. |
| Freeze Frame | $105 | **$80** | Your call. Niche utility. |
| Trickle | $38 | **keep $38** | Tommy's call. B9 fix means counter persists across rounds; no tuning change. |
| Sniper | $60 | **keep $60** | Tommy's PR adds POLISH_EXCLUDED |
| Jackpot | $110 | **keep $110** | Tommy's call |
| Combo Seed | $135 | **keep $135** | Tommy's call |
| Streak | $28 | **keep $28** | Tommy's call. B8 fixes the per-wave cap scaling — no cost change needed. |

## 2. Item cost changes (`scripts/Items.gd`)

| Item | Old | New | Notes |
|---|---|---|---|
| Greed Token | free | **$15** | Decided. Keep −2 swap penalty. |
| Sugar Rush | $22 | **keep $22** | Tommy's PR drops bonus to 1.4× |
| Cherry Pick | $13 | **$16** | Tommy's call; Banked Swap parity |
| Jelly Solvent | $30 | **$50** | Tommy's call; per-layer cost math |
| Antidote | $35 | **keep $35** | Tommy's call |
| Blackout Buster | $30 | **keep $30** | Tommy's call |
| Gravity Wedge | $25 | **keep $25** | Tommy's call |
| Mystery Box | $50 | **$40** | Your call |
| Color Convert | $25 | **$15** | Your call |
| Match Mulligan | $25 | **$18** | Your call |
| Extra Turns | $70 | **$50** | Your call |
| Sweet Glaze | $32 | **$40** | Your call. Tier bump. |
| Spawn Tilt items (×6) | $25 | **$15 each** | Your call |
| First Strike | $55 | **keep $55** | Tommy's PR reworks the formula (B4) |
| Loose Pockets | $80 | **keep $80** | M1 didn't ship — no tier shift needed |
| Joker Polish (consumable) | $60 | **keep $60** | Tommy's call |
| Bomb Diffuser | $18 | **$30** | Tommy's call; boss counter pricing |

## 3. Voucher changes (`scripts/Vouchers.gd`)

| Voucher | Old | New | Notes |
|---|---|---|---|
| Modest Goals | $200 | **$300** | Tommy's call. −10% × 24 rounds is huge. |
| Endowment | $200 | **$325** | Tommy's call. $20/round × 24 = $480 of value. |
| Negative Mirror | $125 | **$175** | Tommy's call. Stacks aggressively with Bargain Hunter. |
| Compound Interest | $150 | **keep $150** | Tommy's call |
| Raised Interest Cap | $150 | **keep $150** | Tommy's call |
| Cascade Boost | $150 | **keep $150** | Tommy's call. Voucher pricing philosophy: vouchers > items. |
| Crystal Ball | $150 | **keep $150** | Tommy's call |
| All other vouchers | — | **keep current** | Both authors agree |

## 4. Boss formula changes (`scripts/Bosses.gd`)

| Boss | Change | Reason |
|---|---|---|
| Tight Deadline | Scale: `swaps = max(8, 13 - ante)` | Tommy's per-ante formula |
| Minefield | Initial bombs: `max(1, ante)` (1 at ante 1, 2 at ante 2, 3+ at ante 3+) | Tommy's fairness fix. Existing target formula `3 + 2(ante-1)` stays. |
| Drought | Threshold: `max(4, 6 - max(0, 3 - ante))` (4 at ante 1, 5 at ante 2, 6 at ante 3+) | Tommy's per-ante scaling |
| Gold Drain | Cap drain at 50g/round, 5g/swap | Both agree |
| Layered Jelly | Keep `JELLY_LAYERS_BOSS = 3` | Both agree |

## 5. Win condition target changes (`scripts/RunData.gd`)

| Condition | Old | New | Notes |
|---|---|---|---|
| Rainbow | `3 / color` flat | **`4 + 0.5 * (ante - 1)` per color** | Decided |
| Cascade Score | 40% of Score target | **50% of Score target** | Tommy's call |
| Collect Color | 18 + 3/ante | **keep 18 + 3/ante** | Tommy's call |
| Super Activation | 4 + 1/ante | **keep 4 + 1/ante** | Tommy's call |
| Win pick repeat scaling | `1 + 0.5 * picks` | **keep `1 + 0.5 * picks`** | Decided; superseded by #342 |
| All other conditions | — | **keep current** | Both agree |

## 6. Files touched

- `scripts/Jokers.gd` — Joker cost edits (Section 1). Avoid lines Tommy touches: descriptions for Magpie/Apprentice/Buffer/Connoisseur/Patience-is-Key/Transmute/Sniper/Rainbow joker (if applicable). Tommy also adds POLISH_EXCLUDED entries — no overlap with cost lines.
- `scripts/Items.gd` — Item cost edits (Section 2). Sugar Rush description stays Tommy's territory (1.4× change).
- `scripts/Vouchers.gd` — Voucher cost edits (Section 3).
- `scripts/Bosses.gd` — Boss formula edits (Section 4).
- `scripts/RunData.gd` — Win-condition target formulas (Section 5). Avoid lines Tommy touches: POLISH_EXCLUDED additions, Trickle counter persistence, Streak cap formula, F-002 round-reset clears.

## 7. Test plan
- Open shop on a fresh run, confirm new prices on every changed entry
- Buy Greed Token; confirm $15 cost, −2 swap penalty
- Ante 1 Minefield: confirm only 1 bomb spawns initially (Tommy's scaling)
- Ante 1 Tight Deadline: confirm swap budget = 12 (`max(8, 13-1)`)
- Ante 1 Drought: confirm threshold starts at 4
- Rainbow win condition at ante 1: confirm target = 4 per color
- Rainbow at ante 5: confirm target = 6 per color
- Cascade Score win at any ante: confirm target = 50% of that round's Score target
- Modest Goals voucher offer shows $300
- Run through ante 1–3 with new pricing to spot-check economy feels right

## 8. Documentation
- Update `BALANCE_PASS_AUSTIN.md` with final reconciled numbers (mark decisions made, contradictions resolved)
- Update `CHANGELOG.md` per session protocol
- `CLAUDE.md` updates likely needed for: Rainbow per-color formula (currently documents flat 3), boss formula notes (Tight Deadline / Minefield initial / Drought threshold)

---

**Out of scope** (Tommy's PR territory): all B-series and F-series bug fixes, structural formula changes (First Strike additive, Compound Sweetness cap, Patience is Key income mechanic, Transmute +1 swap), POLISH_EXCLUDED additions, round-scoped flag resets.

**Open questions to revisit post-EA playtest**:
- M3 endless ramp 1.75 → 1.6 (deferred)
- M4 negative chance 8 → 12% (rejected for now)
- Whether the Mult Lock × no-cap combo actually breaks the run (revisit if dream-wave OHKOs become common)
