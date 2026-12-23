## [Sam] Dec 22, 2026 — Minefield bombs go off after 3 to 5 swaps (#390)

- Each Minefield bomb now rolls its own timer of 3, 4 or 5 swaps instead of a flat 10 (Austin and Tommy, Dec 22 call). `Board.BOMB_TIMER_MIN` / `BOMB_TIMER_MAX`.
- A bomb that replaces a defused one mid-swap no longer loses a swap straight away.
- Fixed: the game did not wait for explosions. The board unlocked, new bombs dropped and the round was saved while the blast still had holes in it.
- Fixed: when two bombs ran out on the same swap, the second blast hit its old position and could leave that bomb behind. Each now explodes where it is; the cost is still 3 swaps per bomb.
- After explosions the board also checks that a move is left, and reshuffles if not.
- Balance to watch: a no-joker test bot won 4% of ante 3 Minefields, down from 36% (ante 1: 90%, ante 2: 70%). Needs a real ante 3 playtest.
