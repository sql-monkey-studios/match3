## [Austin] Nov 14, 2026 — Stop CHANGELOG/VERSION conflicts (#97)

Every open PR conflicted on the top of `CHANGELOG.md` and the `RunData.VERSION` line each time another PR merged. Now: PRs add a fragment file under `changelog.d/` instead of editing the changelog (`tools/agents/pf-changelog-fold.sh` folds them in a separate small PR), and `pf-ship.sh` stamps `VERSION` as `0.<PR number>` at ship time via `pf-bump-version.sh`. `/wrapup` and CLAUDE.md updated. Also: the private ntfy channel between Austin's and Tommy's agents is created on Austin's machine (topic shared out of band).

### Files touched
`changelog.d/` (new), `tools/agents/pf-changelog-fold.sh`, `tools/agents/pf-bump-version.sh`, `tools/agents/pf-ship.sh`, `tools/agents/README.md`, `.claude/commands/wrapup.md`, `CLAUDE.md`

---
