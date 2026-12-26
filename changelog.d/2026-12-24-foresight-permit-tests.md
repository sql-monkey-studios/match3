## [Sam] Dec 24, 2026 — Round intro: test the saved challenge cards (#142 follow-up)

- Tests now open the real round intro, quit and continue from the save file, before and after a reroll. Removing either save in `RoundIntro.gd` fails them. No change in play.
- `RoundIntro` fills its one or two challenge cards in a loop over `RunData.challenge_offers` (`_alt_cards`) instead of two copies of the same steps.
