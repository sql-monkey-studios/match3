# Match3 — Claude Context

**Stack:** Godot 4.6.2 · GDScript · VS Code · 1280×800 viewport · board 576×576 at (352, 112)
**Team:** Tommy Kneeland (Mac, Cowork) + Austin Gage (Windows, Cowork). Both first game projects.
**Repo:** https://github.com/tkneeland/match3. Godot MCP unavailable on Jahnel accounts.

## Identity
Each developer has a gitignored `.claude/me.md` on their own machine that tells Claude who they are.
**Austin:** when you first pull this repo, create `.claude/me.md` with one line:
`You are talking to Austin. His collaborator is Tommy.`

## Session Protocol
- **Start:** Check `CHANGELOG.md` for what your partner did since your last session.
- **End:** Append a `[Name] Date` entry to `CHANGELOG.md`.

## Git Workflow
- **Never commit to `main`.** Feature branches only: `feature/short-description`.
- **End of session:** push branch + open PR via `gh pr create`.
- Main is protected — direct pushes blocked on GitHub.
- Austin's gh CLI: `C:/Program Files/GitHub CLI/gh.exe`
- Lock files in `.git/`: remove with `find ... -name "*.lock" | xargs rm`

## Current State

**Complete:**
- Round structure: target score (500 + 200×round), 20 starting swaps, win/lose, board lock
- Gold: 10g/leftover swap, interest (+10g per 50g banked, capped 50g/round)
- RunData singleton: single source of truth across all scenes
- Shop: 3 weighted-random offers, escalating reroll (5g→7g→9g...), jokers + items pooled
- Save/load: mid-round save after every swap; Continue / New Game on Start Menu
- Item catalog: Extra Turns, Cascade Bonus, Score Burst, 6 Shape Multipliers, Sweet Glaze, Banked Swap
- Joker system: 35 jokers fully wired (see `Jokers.gd`)
- Rarity: common/uncommon/rare (weights 100/30/10), rarity-colored outlines
- Win conditions: 25% each per round — score goal, collect_color (18 tiles of random type), cotton_candy (destroy all candy tiles), jelly (clear 12 jelly cells)
- Debug menu: gated by `RunData.DEBUG_MENU_ENABLED`
- Deadlock detection, Barrel Roll arc animation, BoardMatcher/BoardScorer extracted

**Pending:**
- Playtest + balance pass (all jokers, Barrel Roll feel/price)
- Unnamed rare item: click candy → convert to supercandy from rightmost joker (needs shop gate logic)
- Ante system + vouchers — **do not build until joker system is stable**
- Boss rounds / special blind modifiers
- More win condition types (obstacles, multi-goal choice)
- See `FUTURE_IDEAS.md` for full brainstorm backlog

## Non-Obvious Mechanics

Full reference in `.claude/rules/gdscript.md`. Key gotchas:

**Reckless joker:** `move_refunded(+1)` must emit BEFORE `move_made` when a banked swap absorbs matchless cost — wrong order causes a brief incorrect `moves_remaining`.

**Free Lookahead:** Two-flag system — `_free_move_armed_this_swap` accumulates during a swap, promotes to `_free_move_armed` at END of `_try_swap`. Do not collapse — a swap would consume the bank it just created.

**HUD terminology:** Display says "Swaps". Internal vars still say "moves" — only display strings use "Swaps".

**Model guidance:** Sonnet 4.6 for most tasks; Opus for large multi-file architecture.
