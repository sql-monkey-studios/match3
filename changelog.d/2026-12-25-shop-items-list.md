## [Austin] Dec 25, 2026 — The Shop lists every item you own (#470)

- The Items list in the Shop now names every consumable you hold, with its count and a hover text. Before, it showed only Score Burst, Cherry Pick and Super Cherry Pick.
- The list of permanent items is built in one place, `GameUI.owned_item_lines`, for the round screen and the Shop. Two unused copies are gone (`GameUI.format_shape_multiplier_lines`, `RunData.owned_permanents_summary`).
- Test: `shop_look` owns one of every consumable and looks for each name in the list.
