## [Austin] Dec 24, 2026 — One table for the item buttons (#462)

- Every item button in the round now comes from one table in `Main.gd` (`_make_item_rows`), with one refresh and one "can this be used now" check. It replaces about thirty near-identical functions and three hand-kept lists. A new item button is one row.
- Fixed: selling the polished joker left "Polish: active" and a blocked button.
- Fixed: an item from a Mystery Box did not show in Match Stats until something else redrew it.
- Fixed: swaps banked by Free Lookahead were missing from the Consumables list.
- Labels and armed texts are unchanged. An armed Sticky Candy, Joker Wax or Gravity Wedge no longer keeps its button on the result screen.
- The buttons are built in code, so they are gone from `Main.tscn`, with two that nothing used (Tile Freeze, Foresight).
- New check: `item_buttons` (run with `--call-hooks` or `--all`).
