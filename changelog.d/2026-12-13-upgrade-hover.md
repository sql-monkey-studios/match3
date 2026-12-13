## [Austin] 2026-12-13 — Shop upgrade panels highlight on hover like jokers (#315)

- Hovering an Upgrades-row panel in the shop now draws the same white rounded outline a hovered joker slot gets, and shows a tooltip with the upgrade's full description and status (the card shrinks long descriptions). The outline is polled each frame (`Shop._update_upgrade_hover`) so the Buy button on the panel never flickers it. New test `_test_upgrade_hover_frame`.
