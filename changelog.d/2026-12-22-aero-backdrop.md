## [Austin] Dec 22, 2026 — Sky backdrop, new title and Settings screens, Night look (#366)

- The title screen and Settings are the first two screens in the new look: an animated sky with hills and bubbles, glossy buttons, glass panels and candies beside the title.
- Settings has a **Night look** switch: stars, aurora and fireflies. It changes at once and is remembered. The other screens keep the old look until their own tickets.
- How to Play, and the Glossary opened from the title screen, use the new look. The Shop's Glossary is unchanged for now.
- "Start New Game?" is in the new look too, and "No, Go Back" is preselected, so pressing Enter no longer wipes a run.
- For devs: add an `AeroBackdrop` child to a screen to give it the sky; `GameUI.open_confirm` asks a yes / no question.
