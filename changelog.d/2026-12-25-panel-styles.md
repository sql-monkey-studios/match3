## [Sam] Dec 25, 2026 — One shared recipe for the panels and button text (#473)

- No visible change. `AeroStyle.gd` built its five gradient panels (glass, sheet, HUD, well, shop card) from five copies of the same code, and listed the button text colours five times. Each now exists once: `_panel_box` and `_set_text_color`.
- `test-results/473/theme_dump.gd` writes down every value the theme sets, in both moods, so a later change to the look code can be compared exactly.
- Second piece of #473. The other pieces come in their own PRs.
