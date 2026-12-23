## [Austin] Dec 23, 2026 — Downloadable app for Windows and macOS (#398)

- Every push to `main` now also publishes a Windows and a macOS download to the itch.io page, next to the browser version. The apps are not signed; `README.md` says how to open them the first time.
- The desktop app hides "Also record the game screen" in the Feedback window, because recording only works in a browser. Joining a call still works.
- A PR that changes the export settings builds all three versions without publishing them.
