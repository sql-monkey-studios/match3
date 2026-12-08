## [Austin] Dec 8, 2026 — Feedback overlay can send reports to the hive (#204, game side)

Groundwork for grill round 5: the in-game Feedback overlay can now post a JSON report (game, type, text, name, version and the run-context block) to a hive-hub endpoint (`FeedbackOverlay.HIVE_FEEDBACK_URL`) instead of the Google Form. The URL is empty and the Feedback button stays off until the hub endpoint exists in claude-hive, so players see no change yet. Then the URL gets set, the button turned on, and the Sheet route and `/tf` retired.
