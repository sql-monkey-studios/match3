## [Tommy] 2026-12-11 — Colorblind candy shapes: already shipped, now guarded by a test (#168)

- Every candy type already has its own shape as well as its own colour (circle, square, triangle, diamond, cross, hexagon), so #168 needed no art change.
- New test `_test_candy_shapes_distinct` fails if two candy types ever share a shape name, glyph, HUD icon, draw call or near-identical colour, so the Frutiger Aero art overhaul (#169) cannot lose it by accident.
