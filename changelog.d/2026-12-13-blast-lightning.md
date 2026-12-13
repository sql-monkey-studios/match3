## [Austin] 2026-12-13 — A blast no longer fizzles chain lightning (#312)

- Investigation: the Blast upgrade does not switch lightning off, but its 3x3 pops every neighbour of a charged candy in the middle of it, so the bolt had no target and ended before it started. A bolt with no target now steps through the blasted cells (one hop each, nothing new popped) to reach candies beyond the blast. Cells popped by anything else (matches, supers) still block a bolt as before.
