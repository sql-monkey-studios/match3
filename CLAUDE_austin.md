# Claude Context — Austin
**Last updated:** April 22, 2026 — Stonks, Patience is Key jokers, debug menu.

This file is Claude's working reference for Austin's context, decisions, and game state. Keep it lean — full session logs live in CHANGELOG.md and CLAUDE_austin_archive.md.

---

## Session Protocol
- **Start of session:** Read `CLAUDE_austin.md` and `CLAUDE_tommy.md`. Summarize anything Tommy has done since Austin's last session (check CHANGELOG.md for recent Tommy entries).
- **End of session:** Append a `[Austin] Date` entry to `CHANGELOG.md`, then update this file with anything new.
- **Only ever update `CLAUDE_austin.md`** — never edit Tommy's file.

## Git Workflow — ALWAYS follow this
- **Never commit directly to `main`.** All work happens on a feature branch.
- **Branch naming:** `feature/short-description` (e.g. `feature/ante-system`, `feature/boss-rounds`)
- **At the start of every session:** work only in the branch already checked out — never create a new worktree or branch unless the user explicitly asks. Creating worktrees breaks GitHub Desktop and causes branch conflicts.
- **At the end of every session:** push the branch and open a PR into `main` via `gh pr create`. `gh` CLI is installed at `C:/Program Files/GitHub CLI/gh.exe`.
- Main is protected — direct pushes are blocked on GitHub.

## ⚠️ Token / file-size management — read this before the file grows

This file is currently small. **Keep it that way.** Tommy's context file grew to 35,000+ tokens (too large to read in one shot) because session logs and brainstorm notes accumulated in it. Here's the system to avoid that:

**Rule: this file should stay under ~5,000 tokens (roughly 20,000 characters).**

At the end of every session, before saving, Claude should ask: "Is anything in this file stale, redundant with CHANGELOG.md, or no longer actionable?" If yes, move it to `CLAUDE_austin_archive.md` (append, don't overwrite). Things to archive:
- Detailed session logs older than 2 sessions (CHANGELOG.md already has these)
- Testing checklists for features that are fully wired and tested
- Brainstorm notes for features that have been implemented
- "Next steps" sections that have been completed

Things to KEEP in the main file:
- Who Austin is + session protocol
- Current game state (what's built, what's in progress)
- Non-obvious mechanics that aren't clear from reading the code
- Future plans Austin might need to act on
- Active design decisions and open questions

If the file ever exceeds ~20,000 characters, Claude should proactively restructure it without being asked.

---

## Who Austin Is
- Austin Gage (agage@jahnelgroup.com)
- Background: 5 years software engineering, 1.5 years at Jahnel Group — currently working in Microsoft SSMS SQL databases
- First game project — no prior game dev or frontend experience
- Using Claude via Cowork (desktop app), Godot 4, VS Code

## Collaborator
- **Tommy** — also a Jahnel Group employee with his own Claude Cowork instance
- His context file: `CLAUDE_tommy.md`
- Shared repo: https://github.com/tkneeland/match3

---

## Tech Stack
- **Engine:** Godot 4.6.2, GDScript, VS Code with godot-tools
- **Viewport:** 1280×800 landscape — board (576×576) centered at (352, 112), left/right HUD panels ~352px each
- **Save file:** `user://save_data.json` (outside repo, no .gitignore needed)
- **Git:** GitHub Desktop + `gh` CLI (installed, authenticated as `agage-JG`). Claude can now create PRs directly. Lock files can appear in `.git/`; remove manually with `find ... -name "*.lock" | xargs rm`.
- **Claude config:** `.claude/settings.json` (permissions allowlist), `.claude/rules/gdscript.md` (auto-loads on .gd edits), `.claude/commands/new-feature.md` (use `/new-feature` to add jokers/items/mechanics).
- **Godot MCP:** Not available on the Jahnel business Claude account (company policy blocks custom MCPs). For log-based debugging, paste Godot's Output panel into the chat.

---

## What's Built (complete features)

Everything below was built by Tommy. Austin is joining with the game already fully playable.

- **Core match-3:** 8×8 grid, 6 candy types (circle, square, triangle, diamond, cross, hexagon), click-to-swap, match detection, gravity, refill, cascade scoring
- **Round structure:** target score (500 + 200×round), 20 starting swaps, win/lose state, board lock
- **Gold system:** 10g per leftover swap on win; interest (+10g per 50g banked, capped 50g/round)
- **RunData singleton:** persists gold, items, jokers, round number across scene changes
- **Shop:** 3 weighted-random offers per visit, reroll escalates (5g, 7g, 9g...), jokers + items in one pool
- **Save/load:** full mid-round save after every swap. Start Menu has Continue (Round N) / New Game (with confirmation dialog at round ≥ 2)
- **Item catalog:** Extra Turns, Cascade Bonus, Score Burst, 6 Shape Multipliers, Sweet Glaze, Banked Swap
- **Joker system:** 34 original jokers + Stonks fully wired (see CLAUDE_tommy.md for catalog)
- **Stonks joker** (Austin, PR #7): common, 30g, on_match. Gains +1g sell value per match group; carries over between rounds. Dynamic sell price via `RunData.get_joker_sell_price()`.
- **Patience is Key joker** (Austin, PR #9): rare, 130g, passive. Each idle super candy on the board adds +0.25× to cascade multiplier at score time. Hover tooltip shows live count + bonus mid-round.
- **Rarity system:** common/uncommon/rare with weights (100/30/10); rarity-colored outlines on shop cards + joker slots
- **HUD:** left panel (Round, Score, Swaps, Items + banked swap button), right panel (Match Stats, chips formula, Gold, joker slots)
- **Shop joker HUD:** joker slots visible in shop for selling without re-entering a round
- **Deadlock detection:** auto-shuffles board if no valid swaps exist
- **Alternate win conditions:** each round 50/50 rolls score-based or collect_color (match 18 tiles of a random candy type); progress label replaces score label in collect_color rounds; full save/load support

## In Progress / Pending
- Playtest + balance pass on full system
- Ante system + vouchers (Tommy has a plan — see CLAUDE_tommy.md Future Plans)
- Boss rounds
- Goal variety — collect_color wired (PR #4); more condition types TBD
- **Debug menu** (Austin, PR #8): accessible from Start Menu, Shop, and mid-game. Gold/round/joker/item editor. `RunData.DEBUG_MENU_ENABLED` const gates all entry points.

---

## Key Things to Know Before Coding

Read `CLAUDE_tommy.md` for the full mechanics reference. Short version of the non-obvious things:

**Terminology:** The HUD says "Swaps" not "Moves". All display text uses this. Internal variable names (`moves_remaining`, `pending_bonus_moves`, etc.) still say "moves" — don't rename those, only display strings matter.

**Reckless joker** (id: `"reckless"`, passive): matchless swaps commit at 2-swap cost. If a banked swap is armed (`_free_swap_queued`), it absorbs the full cost for 0 net swaps. Signal ordering matters: `move_refunded(+1)` must emit BEFORE `move_made` in the 0-cost case.

**Free Lookahead two-flag system**: `_free_move_armed_this_swap` accumulates during a swap's activations, then promotes to `_free_move_armed` at the END of `_try_swap`. This prevents a swap from consuming a bank it just created. Don't collapse these into one variable.

**RunData is the single source of truth**: Board, Main, Shop never hold their own gold/item/round state. Always read/write RunData.

**Square matches don't exist without a Square joker**: `_find_all_matches()` gates 2×2 detection on `RunData.has_joker_for_shape("shape_square")`. This is intentional — owning a square joker unlocks a whole pattern type.

**Model guidance:** Sonnet 4.6 for most tasks. Reach for Opus for large multi-file architecture or complex design work.
