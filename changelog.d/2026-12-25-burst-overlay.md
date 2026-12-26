## [Sam] Dec 25, 2026 — One shared base for the blast, glass and lightning effects (#473)

- No visible change. The three effects each had their own copy of the code that starts, restarts and clears an animation; it now lives in `scripts/BurstOverlay.gd`.
- First piece of #473. The other pieces come in their own PRs.
