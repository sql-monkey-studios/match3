## [Austin] Dec 25, 2026 — The Shop lists every item you own (#470)

- The Items list in the Shop now names every consumable you hold, with its count and a hover text. Before, it showed only Score Burst, Cherry Pick and Super Cherry Pick.
- The Items panel is a little wider, and a full bag still fits it: the text gets smaller, and items share lines when there are many. It makes room when bonus slots widen the joker row.
- The list of permanent items is built in one place, `GameUI.owned_item_lines`, for the round screen and the Shop. Two unused copies are gone (`GameUI.format_shape_multiplier_lines`, `RunData.owned_permanents_summary`).
- Test: `shop_look` owns one of every consumable and looks for each name in the list. It also measures the list with two items, every consumable, and two of every consumable plus permanent items and upgrades, and keeps the panel off the joker row with 5 to 20 slots.
