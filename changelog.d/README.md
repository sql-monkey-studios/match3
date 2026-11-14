# Changelog fragments

Each PR adds ONE file here instead of editing `CHANGELOG.md`, so two open PRs never conflict on the changelog.

- File name: `<YYYY-MM-DD>-<short-slug>.md` (unique per PR; e.g. `2026-11-14-idle-hint.md`).
- Content: exactly the entry you would have put at the top of `CHANGELOG.md`, starting with `## [Name] Mon D, YYYY — Title`.
- Folding: `bash tools/agents/pf-changelog-fold.sh` prepends every fragment (newest first) to `CHANGELOG.md` and deletes the fragment files. Run it in its own small PR now and then (or as `/wrapup` suggests); never inside a feature PR.
- Reading: after a pull, read `changelog.d/*` as well as the top of `CHANGELOG.md` to catch up.
