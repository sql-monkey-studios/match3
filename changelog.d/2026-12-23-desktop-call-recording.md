## [Tommy] Dec 23, 2026 — Screen recording in the desktop app (#409)

- The Windows and macOS apps can now record the game screen for a recorded dev call, behind the same box, `● REC` mark and Stop button as the browser version. It is off until you tick it, records only the game (no sound), and needs macOS 11 or later, or Windows on native OpenGL. The browser version records as before.
- After a call the desktop app shows "uploading, N left" in the top-right corner; quitting loses what is left.
- The recorder is the shared add-on `call-recorder-v1.0.0`, not committed here: run `bash tools/fetch_call_recorder.sh` to have it in a desktop build made from source. The build workflow does that itself and now keeps the desktop builds of a pull request as downloads.
