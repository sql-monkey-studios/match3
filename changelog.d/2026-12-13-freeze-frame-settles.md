## [Austin] 2026-12-13 — Freeze Frame no longer leaves holes in the board (#321)

- Review of Freeze Frame: it held gravity for the rest of the cascade, but nothing ever released it, so the popped cells stayed empty when the chain ran out. Now, once no match is left, gravity thaws: everything falls and refills (`Board._settle_board`), and the cascade loop runs once more in case the settled board holds fresh matches. The iteration-cap settle also covers a frozen cascade.
- New scenario `freeze_frame_settles` (with `expect_no_holes` in `Scenarios` / `tools/scenario_suite.gd`) fails with 3 empty cells without the fix. Freeze Frame stays out of Joker Polish (Q16).
