## [Claude Hive: tkneeland] Dec 25, 2026 — Version number set at build time (#435)

- The version on the start menu now reads `0.0.N`. N is set when the game is built (the Deploy workflow's run number), so it only goes up and is the same for the browser, Windows and macOS builds of one run. Run from source, it reads `0.0.dev`.
- Changes no longer write a version number, so open PRs stop clashing on that line. The `0.0` part (`RunData.VERSION_SERIES`) is changed by hand for a big release.
- `tools/stamp_version.sh` writes the number just before each export. `tools/game/pf-bump-version.sh` now does nothing, and `tools/ci_build_needed.sh` no longer has a special case for the version line.
- Test: `_test_version` in `tests/suite.gd`.
