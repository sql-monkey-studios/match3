## [Sam] Dec 22, 2026 — Godot skips `test-results/`

- Added an empty `test-results/.gdignore`, so Godot no longer imports the evidence screenshots. Before this, every import on a fresh clone left untracked `.png.import` files there: `.gitignore` hides `*.import`, but its `!test-results/**` rule brings them back.
- No game change: nothing loads files from `test-results/`, and the web export already excluded it.
- The 81 `.png.import` files already committed under `test-results/` are now unused. They are left in place here.
