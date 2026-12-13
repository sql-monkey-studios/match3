## [Austin] 2026-12-13 — Hover the "Ante N" header to see the ante's boss (#326)

- In the shop (the subtitle line) and during a level (the top-left "Ante N · Round x/3" label), hovering shows a tooltip with this ante's boss name and what it does. In the post-boss shop it is marked defeated. New `Bosses.ante_tooltip()` builds the text; the scenes are untouched (the label mouse filter is set in code).
