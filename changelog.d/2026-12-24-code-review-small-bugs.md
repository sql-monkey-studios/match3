## [Tommy] Dec 24, 2026 — Small bugs from the code review (#468)

- Items (Cherry Pick, Barrel Roll, Chromatic Bomb, Detonator and the rest) now defuse bombs and clear Blackout candies that reach the zone right away, not at the next cascade.
- A bomb that another bomb's blast drops into the defuse zone is defused right after the blasts.
- Refills keep the Blackout color out of the whole zone, two rows in antes 1 to 4.
- Swaps banked by a super candy that an item set off are in the bank at once, and survive quitting.
- The round result names the gold from Cash Cascade. The ante 8 result box grows to hold its text.
- "No polishable jokers owned" now shows when you only own jokers that can't be polished.
- Long joker lists (Joker Polish, Joker Wax) stay on screen and scroll.
- Loading a save that still has a Negative Buffer joker no longer keeps its extra joker slot.
- `.wav` music stems loop.
- Quitting on the challenge screen no longer draws a new challenge: already fixed by #142.
