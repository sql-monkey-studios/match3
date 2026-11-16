## [Austin] Nov 16, 2026 — Remove idle hint toggle from the main menu

The idle hint CheckButton no longer appears on the StartMenu; it did not belong there. The hint itself still works and `Settings.idle_hint_enabled()` still defaults to ON, so for now players cannot turn it off. A Settings page to hold it is pinned in `FUTURE_IDEAS.md` (Systems to Build Later).

### Files touched
`scripts/StartMenu.gd`, `FUTURE_IDEAS.md`, `changelog.d/2026-11-16-remove-idle-hint-toggle.md` (new)
