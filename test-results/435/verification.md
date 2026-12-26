# Version number set at build time: evidence

| Criterion | Evidence | Verdict |
|---|---|---|
| A change writes no version number | `_test_version` in the headless tests; `bash tools/game/pf-bump-version.sh 1` leaves the tree unchanged | PASS |
| The build sets `0.0.N` | The pull request's Deploy run (number 236): the stamp step printed `VERSION_BUILD = 236` in the web, Windows and macOS jobs. The game pack inside the built macOS app, loaded headless, reported `RunData.VERSION` = `0.0.236` | PASS |
| From source it reads `0.0.dev` | `menu.png` (bottom left) | PASS |
| `0.0` is one hand-changed constant and a change to it builds | `RunData.VERSION_SERIES`; `tools/ci_build_needed.sh` builds anything that is not docs | PASS |
| Tests | `tests/run.gd`: 2484 passed, 0 failed; scenarios: 123 passed, 0 failed; fresh-clone boot clean; CI green | PASS |
