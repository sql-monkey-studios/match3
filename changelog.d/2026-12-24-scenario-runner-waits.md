## [agage-JG] Dec 24, 2026 — The scenario runner reports waits that give up (#465)

- A scenario check now fails when a wait reaches its frame limit, or when `expect` holds a misspelt or unknown key.
- The full run is about 7 seconds shorter: the joker tooltips share one round screen, and a hover check stops as soon as its tooltip opens.
