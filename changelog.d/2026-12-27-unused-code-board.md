## [Sam] Dec 27, 2026 - Unused code in Board.gd removed, part 2 (#467)

- No change in play or on screen. Gone from `Board.gd`: functions, a constant and a wave field nothing read, and a second build of the boss jelly grid.
- Connoisseur's colors are now the keys of `_color_match_count`; the `conn_colors` key is no longer written to a mid-round save. Older saves load as before.
- Comments that described old behavior are corrected.
