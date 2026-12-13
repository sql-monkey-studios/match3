## [Austin] 2026-12-13 — Explosion animation when a Blast upgrade fires (#313)

- New `BlastOverlay` (child of Board): a flash over the blasted 3x3, a growing shock ring and sparks, fading out over `BLAST_TIME` (0.4 s, scaled by the animation-speed setting). It plays over the pop and does not delay the cascade. `_apply_blast_upgrade` records each blast centre in `wave.blast_centers`.
