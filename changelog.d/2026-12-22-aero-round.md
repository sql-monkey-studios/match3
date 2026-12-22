## [Austin] Dec 22, 2026 — Round and round intro in the new look (#367)

- The round and round intro screens use the Frutiger Aero look, day and night: sky backdrop, HUD panels, a dark well behind the board, gel buttons, solid pop-ups. The Shop is unchanged (#368).
- Win-condition, item and status colours come from `AeroStyle` tokens; every one is tested at 4.5:1 contrast or better on the HUD panels in both looks.
- Fixed on the way (all older than the redesign): the "You beat the game" text ran out of its panel and under the buttons; long boss descriptions were cut off; owning a Re-shuffle printed a raw `[hint=...]` tag in the Consumables list; the Joker Polish button covered the hint line; the Gold challenge button hung off its card.
- New check `round_look` in `tools/scenario_suite.gd` covers all of these in both looks.
