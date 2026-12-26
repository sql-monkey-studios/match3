## [Tommy] Dec 24, 2026 — CI fails on the test runners' exit codes (#469)

- A check now fails when its command exits with an error, as well as on a script error or a missing summary line. The log search is written once, in `tools/ci_check.sh`.
- The export template and itch.io publish steps are shared actions under `.github/actions/`.
- A push to main that changes only docs builds and publishes nothing.
