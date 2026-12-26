## [Austin] Dec 22, 2026 — Aero theme foundation: palette, project theme, Nunito (#364)

- First piece of the visual overhaul (epic #298, now active; plan `docs/plans/frutiger-aero-overhaul.md`, tickets #364 to #369). The only change players see so far is the new font, Nunito.
- `AeroStyle` holds every colour with a day and a night value and builds the glass panels and gel buttons. `AeroTheme` (autoload) writes the current mood into the project theme as type variations. Screens opt in one at a time.
- The day / night choice is saved in `Settings`; the toggle appears with #366.
- Playtests can open and screenshot the menu, settings and round intro (`scene=menu|settings|intro`) in either look (`mood=day|night`).
- Relay's and Joker Polish's card texts are shorter: both ran past the bottom of the shop card. A new check (`text_fit`) measures every joker, item and voucher card in the real shop.
