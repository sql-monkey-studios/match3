## [Tommy] Dec 9, 2026 — Buffer is now a stackable item (#248)

Buffer no longer needs Reckless. It left the joker pool and is now a rare permanent item in the shop (70g, buy as many as you like): each copy gives every swap a 10% chance to cost nothing (capped at 75%). The percentages are `RunData.BUFFER_CHANCE_PER_COPY` and `BUFFER_CHANCE_CAP`, so they are easy to tune. The roll happens once per swap that would cost a move (a normal swap, or a Reckless matchless swap, which then costs 1 instead of 2), and the refund is emitted before `move_made` so the swap counter never dips.

Saves: save version 5. Each Buffer joker in an old save becomes one Buffer item (the old per-round `buffer_used` charge is dropped), so nobody loses what they bought. Joker Polish no longer lists Buffer. Jokers: 52.
