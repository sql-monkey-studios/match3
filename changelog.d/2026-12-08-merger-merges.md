## [Tommy] Dec 8, 2026 — The hive's merger merges PRs (docs)

`CLAUDE.md`, `docs/agents/collaboration.md`, `/ship`, `/wrapup` and the Atlas operators' guide no longer tell anyone to merge their own PR by hand. The hive's merger merges a PR once it passes review and every check; a session never runs `gh pr merge`. The old text led to #245 being merged while it was `review-blocked` (#251).
