## [Tommy] Nov 29, 2026 — highlight the only available match (#147)

When exactly one swap on the board makes a match, it is highlighted immediately through the existing ColorSenseOverlay, with no 10s idle wait. New `BoardMatcher.find_only_swap` returns that swap, or `{}` for zero or 2+ swaps. Board recomputes once per settled board. It follows the same Settings idle-hint toggle, survives clicks and keys, and clears when the board changes.
