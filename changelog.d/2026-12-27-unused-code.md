## [Sam] Dec 27, 2026 — Unused code and hidden nodes removed, part 1 (#467)

- No change in play. Gone: joker Slot2 to Slot5 in `Main.tscn` and `Shop.tscn` (`JokerHud` builds them from Slot1), RoundIntro's hidden Choose button, 16 font sizes a RichTextLabel never reads, and the functions, constants and catalog fields (`sell_price`, `modifier_type`, `is_voucher`) that nothing read.
- Comments that described old behavior are corrected.
- A joker slot that empties during a run shows its dash at the normal size again (it kept the size of the joker's name).
- `Board.gd` is left for part 2, after the glass build (#484).
