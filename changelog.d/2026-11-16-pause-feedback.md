## [Austin] Nov 16, 2026 — Pause the Google Sheet feedback pipeline

Feedback is moving to Discord (pickfight-style), so the sheet pipeline is switched off. `FeedbackOverlay.FEEDBACK_ENABLED = false` hides the in-game Feedback button and stops the Google Form POST; the autoload stays registered, so setting the flag back to `true` restores everything. `/tf`, `tools/feedback_sheet/README.md`, `team-memory.md` and `autotriage.md` now say the pipeline is paused. Nothing is deleted, and old sheet rows are untouched.

### Files touched
`scripts/FeedbackOverlay.gd`, `.claude/commands/tf.md`, `tools/feedback_sheet/README.md`, `docs/agents/team-memory.md`, `docs/agents/autotriage.md`, `changelog.d/2026-11-16-pause-feedback.md` (new)
