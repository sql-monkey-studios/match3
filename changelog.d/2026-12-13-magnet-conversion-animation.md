## [Austin] 2026-12-13 — Conversion animation for the Magnet joker (#320)

- When Magnet recolors a tile, the old shape now fades out over the new one while a ring in the new color (plus a white pulse) expands and fades, over `CONVERT_TIME` (0.45 s, scaled by the animation-speed setting). Visual only: `Tile.play_convert(from_type, duration)`, called from `Board._apply_magnet`; it never delays the cascade and is a no-op outside the scene tree.
