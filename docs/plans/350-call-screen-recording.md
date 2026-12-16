# Record the game screen for a recorded dev call: technical plan (issue #350)

Status: see §9 for the red-team outcome and approval. Planned at `a4baad3` on `feat/issue-350-call-screen-recording`.

The stable contract is issue #350 (labels `ready-for-agent`, `needs-plan`, `medium`). Its capture, consent and upload
rules restate SD1 to SD6, TD8, TD9 and TD12 of the hub plan `sql-monkey-studios/claude-hive`
`docs/plans/536-call-telemetry.md` (Part II, §8 to §14). The hub side is merged and deployed (claude-hive PR 555,
`fcf5916`), and the game-state side it builds on (#349, `CallLink`) is merged in match3. This plan does not restate that
contract. It says how match3 builds the game's half, in what order, and how each part is proved.

## 1. Facts this plan rests on (read or run while planning)

- **F1. The deployed upload route** (`hub/src/server/call-screen.ts` `begin`/`finish`, `app.ts`, claude-hive `fcf5916`):
  - `POST /calls/screen/:code`, CORS `*`, `Access-Control-Allow-Headers: Content-Type`,
    `Access-Control-Expose-Headers: Retry-After` (checked live: `OPTIONS` answers 204 with those headers).
  - Checked before the body is read, in this order: `Content-Length` present (else 411), at most 6 MB (`MAX_SEGMENT_BYTES`,
    else 413), not 0 (400); the per-IP `screen` bucket (429 with `Retry-After`); the code (404 unknown, 410 closed); the
    query (400); a segment whose `hubTime` is at or after the close (410); 1 GB free on the volume (507); the quotas
    (507: 4 active sessions per call, 12 in all, 1,000 segments per session, 2 GB per call, 8 GB in all).
  - Query: `player` (a label; a name with no letter or digit becomes `player`), `session` `^[0-9a-f]{32}$`, `seq` 0 to 999,
    `dur` 1 to 180,000 ms, `at` and `sentAt` epoch ms, `|hubNow - sentAt| <= 12 h`, `sentAt - 10 min <= at <= sentAt`.
  - The body is typed from its bytes (WebM `1A 45 DF A3`, MP4 `ftyp` at byte 4), else 400. A retry of the same
    `(call, session, seq)` replaces the stored one. Answer `200 {ok: true}`.
  - Grace: for 3 minutes after a code closes, a segment that **started** before the close (`hubTime(at) < closedAt`) is
    still taken; one started after gets 410.
- **F2. The live hub takes a real Chrome segment end to end** (planning run, §6 candidate evidence): with a test code
  opened by a member token, a 60 s VP9 segment recorded from the match3 web build answered 200; after the close, a
  segment that started before the close answered 200 (grace) and one that started after answered 410.
- **F3. The hub volume is already 10 GB** (`fly volumes list -a hive-hub`: `hub_data` 10GB, 2026-12-15). The ticket's
  "volume grow still pending" is done, so the 1 GB free-space floor does not refuse uploads.
- **F4. Canvas capture works on the match3 web build in Chrome 159** (headless, local release export, §6): type
  `video/webm;codecs=vp9`, three 6 s segments of about 30 KB each, not black; a 60 s segment of about 300 KB. Chrome's
  own WebM now carries a Duration, a SeekHead and Cues (EBML scan), and a 60 s segment served over HTTP `Range` opened
  at `#t=40` and seeked to 50 s. Even a stripped copy (no Cues, no Duration: `ffmpeg -c copy -live 1`) seeked in
  Chrome. So the ticket's "write duration and a seek index" step is **not needed in Chrome**; whether Firefox or Safari
  need it is unknown until V-S0 (PD9).
- **F5. Godot's JS bridge returns bytes.** The exported `index.js` (`godot_js_eval`) converts a returned `Uint8Array`,
  `ArrayBuffer` or typed array into a `PackedByteArray`, and strings, numbers and booleans as such. So GDScript can pull
  a finished segment from the page with `JavaScriptBridge.eval`.
- **F6. The web export** (`export_presets.cfg`): single-threaded, `gl_compatibility` (WebGL 2),
  `canvas_resize_policy=2` (the canvas follows the window, so its pixel size varies by tester), default shell (the
  canvas is `#canvas`). Godot's main loop runs on `requestAnimationFrame`, which the browser pauses in a hidden tab, so
  GDScript does not run while the tab is hidden. `deploy-web.yml` pushes every `main` merge to itch.io and is live
  (last run 2026-12-15, success; the CLAUDE.md note that it is disabled is stale).
- **F7. What #349 left to build on.** `FeedbackOverlay` (autoload `CanvasLayer`, layer 50; the modal is layer 110) owns
  a `CallLink` child (`call_link`, swappable by `use_call_link`) with `is_joined()`, `is_confirmed()`, `code()`,
  `player_name()` and the `state_changed` / `status_changed` signals. The modal's call section is laid out by
  `call_modal_rects()` and tested by `_test_call_ui_layout` (U1). The indicator (drawn red dot, `Call ABC123`, Leave)
  sits above the Feedback button via `call_pos_for`. `PlaytestBoot` has `call=` and `name=` keys (debug builds), read
  from `OS.get_cmdline_user_args()`, which a web build does not get from its URL.
- **F8. Local tooling** (macOS, 2026-12-15): Godot `4.6.2.stable.official.71f334935` at `/opt/homebrew/bin/godot`, Web
  export templates 4.6.2 **now installed**, Google Chrome 159, `node` 26, `ffmpeg`/`ffprobe`, `fly`. No Firefox.
- **F9. No other open work touches** `FeedbackOverlay.gd`, `PlaytestBoot.gd` or `tests/suite.gd` (open PRs and issues
  checked). No hot file (`collaboration.md`) is needed.

## 2. Decisions resolved in this plan

The ticket leaves these mechanics open. PD7 and PD9 differ in detail from the hub plan's TD8 and are called out.

- **PD1. Split: a small JS shim captures, GDScript uploads.** The shim (a `const` string in `CallScreen.gd`, evaluated
  once with `JavaScriptBridge.eval(src, true)`) owns only what must be in the browser: `canvas.captureStream(15)`,
  `MediaRecorder` with the first accepted of the three types at 500,000 bit/s and no audio track, the session id
  (16 bytes from `crypto.getRandomValues`, 32 hex), the JS rotation timer, `visibilitychange`, and a buffer of finished
  segments. Everything else (the upload queue, the answer rules, retries, UI and state) is GDScript, so the headless
  suite can test it through seams, as #349 did for `CallLink`. Reason: match3's only test harness is headless Godot;
  JS in the page has no CI coverage, so it is kept to about 80 lines and proved in a real browser (V5, V-S0).
- **PD2. The shim's interface** (`window.m3rec`, all synchronous, no callbacks into Godot):
  - `supported() -> bool`: `HTMLCanvasElement.prototype.captureStream`, `window.MediaRecorder` and an accepted type exist, **and the browser is Chromium** (`navigator.userAgentData` brands include `Chromium`) until V-S0 records Firefox and Safari; widening it is the follow-up ticket (cycle 2 W5: nobody has run those browsers, and the deploy is live on every merge). Other browsers show the "isn't available in this browser" text.
  - `start(seg_ms) -> String`: new session id (new on every start), `seq` from 0, starts the first recorder; answers the
    session id, or `""` when it can't start.
  - `stop()`: stops the current recorder (its segment is finished and buffered), stops the stream's tracks, no restart.
  - `peek() -> String`: JSON `{seq, at, dur, type, bytes}` of the oldest finished segment whose bytes are ready, or `""`.
  - `take() -> Uint8Array`: removes and answers that segment's bytes (F5 turns them into a `PackedByteArray`).
  - `recording() -> bool`.
  - `discard()`: drops the buffer and marks the session dead: a segment still being read (`blob.arrayBuffer()` resolves later) is dropped on arrival. `stop()` keeps its segments (drain); a 404/410/507 calls `discard()` after `stop()` (PD5), `end_call()` does not. N7 asserts `discard` was called and a later `peek()` answers `""`.
  - Rotation: a `setTimeout(seg_ms)` (not Godot's loop) stops the recorder and starts the next at once; on stop the
    shim records `dur = Date.now() - at`, reads `blob.arrayBuffer()` and buffers the segment. A segment under 1,000 ms
    is discarded. **The ticket's "at most 3 waiting" is one bound over both places a segment can wait**: the shim buffer
    holds at most 2 finished segments (dropping the oldest) and GDScript holds at most 1 segment (the one being sent or
    retried), so 3 wait in all. `waiting() -> int` answers the shim buffer's count.
- **PD3. One new module, `scripts/CallScreen.gd`** (`class_name CallScreen extends Node`), a child of `FeedbackOverlay`
  like `CallLink`, swappable with `use_call_screen(screen)` for tests. No `RunData` reference (the code, player and
  version are passed in), so it loads in a `-s` script.
  - **Seams.** `func _js(expr: String) -> Variant` (default: `JavaScriptBridge.eval(expr, true)` only when `OS.has_feature("web")`, else `null`: the bridge class exists on native builds too), `func _send(url: String, headers: PackedStringArray, body: PackedByteArray) -> int`
    (default: `request_raw` with `HTTPClient.METHOD_POST` on its own `HTTPRequest`, timeout 90 s), and
    `func _deliver(result: int, code: int, headers: PackedStringArray, body: PackedByteArray) -> void`. A test subclass
    `tests/fake_call_screen.gd` overrides `_js` with a scripted fake page and `_send` to record calls, and drives
    `now_ms_override` and `tick()`.
  - **API.** `available() -> bool`, `start(code, player, seg_ms) -> bool`, `stop() -> void` (finish and drain),
    `end_call() -> void` (the call ended or the tester left: finish, drain, then off), `tick() -> void` (a 1 s `Timer`
    calls it), `is_recording() -> bool`, `is_draining() -> bool`, signals `recording_changed()` and
    `status_changed(text)`.
  - **Pure statics** (suite-tested): `upload_url(hub, code, player, session, seq, at, dur, sent_at) -> String`
    (`String.uri_encode` on every value), `decide(result, code, retry_after) -> Dictionary` (PD5), `backoff_seconds(n)`,
    `retry_after_seconds(headers)` (reuse `CallLink.retry_after_seconds`), `prune(queue, now_ms)`, `segment_ok(meta,
    size) -> bool` (`1 <= dur <= 180000`, `0 <= seq <= 999`, `0 < size <= 6 MB`, a 32-hex session).
- **PD4. Uploading.** One upload in flight at a time, oldest segment first. GDScript holds **one** segment (`_held`): `tick()`
  pulls the next from the shim (`peek` then `take`) only when `_held` is empty, so the shim buffer (at most 2, PD2) plus
  `_held` (at most 1) is the ticket's "at most 3 waiting", counted in total. Before each send: drop segments whose `at` is more than 9 minutes old (the hub refuses over 10)
  and any that fail `segment_ok` (logged, never sent). Headers: `Content-Type: <the segment's type without codecs>`
  (`video/webm` or `video/mp4`). `sentAt` is taken at send time; `at` is clamped to at most `sentAt`. The browser sets
  `Content-Length` itself from the body (Godot's web `HTTPRequest` passes the bytes to `fetch`); V5 proves it on the real
  hub.
- **PD5. Answers** (`CallScreen.decide`):
  - 2xx: drop the segment, clear the back-off.
  - 404 or 410: `stop()` then `discard()` the video at once (no new segment, the buffer thrown away), empty `_held`, untick the box and keep it disabled until `CallLink` leaves the call or rejoins (a re-tick must not restart into a closed call), status "screen recording stopped: the call
    ended". The game-state side is untouched (`CallLink` handles its own 404/410).
  - 413 or 400 (and 411 or any other 4xx): drop that segment, log the status (never the body), carry on.
  - 429: keep it; wait `Retry-After` seconds (10 when missing or unreadable).
  - Network error, timeout or 5xx: keep it; back off 5, 10, 20, 40, 60 s; a segment that has waited 2 minutes since its
    first try is dropped (ticket).
  - 507: stop the video, empty the queue, show "screen recording stopped: the call's limit was reached" (ticket text),
    untick the box; game state goes on.
- **PD6. When recording starts and ends.**
  - The box can be ticked before Join or while joined. Recording starts only once `call_link.is_confirmed()` (the join
    batch was taken), so no segment is sent to a code the hub has not confirmed. Ticking while confirmed starts at once.
  - Unticking, or **Stop** on the REC indicator: `stop()` (the current segment is finished and uploaded, then off).
  - The call ends (`CallLink` leaves the joined state: "call ended", not found, full, refused, or the tester's Leave):
    `end_call()`. The current segment is finished and uploaded; it started before the close, so the hub's 3-minute grace
    takes it (F1, F2). This is the ticket's "on its first 410 the game rotates once, uploads that final segment, then
    stops", driven by `CallLink`'s 410 because the game route usually learns first. A screen 410 during the drain just
    ends it.
  - A rejoin gets a new session id. The box is unticked after the call ends (consent is per call).
- **PD7. Hidden tab: pause, not a still picture** (differs from the hub plan's TD8 wording, not from the ticket). On
  `visibilitychange` to hidden the shim finishes the current segment and starts none; on visible it starts a new one
  (next `seq`). Reason: Godot stops drawing in a hidden tab (F6), so the hub plan's "still picture" would be minutes of
  one frozen frame, and GDScript could not upload them until the tab returns anyway. The transcript shows the gap as
  `[screen] … stopped` / `recording` (the hub's 90 s gap rule), which is the truth. Segments finished while hidden wait
  in the shim's buffer (at most 2, plus the one held) and upload when the tab returns (PD4's 9-minute prune applies).
- **PD8. UI.**
  - The modal's call section gains one row under the consent line: a `CheckBox` (unticked) and an autowrapped label,
    exactly the ticket's text: "Also record the game screen (only the game, no sound). Studio members can watch it for
    30 days." `MODAL_H` grows from 600 to about 650 to fit it, and `call_modal_rects()` gains `call_record` and
    `call_record_text` rects in both the idle and the joined layouts (the row stays visible while joined, so a tester can
    start or stop recording mid-call).
  - When `available()` is false (no `JavaScriptBridge`, i.e. a native build, or `m3rec.supported()` false), the box is
    disabled and the label reads "screen recording isn't available in this browser" (ticket text; native builds show the
    same text).
  - While recording: a **REC indicator** in the top-right corner (`rec_pos_for` = (1280 - width - 8, 1), 22 px high; changed from "above the call indicator" after V5's screenshot showed it covering the Shop's last Buy button; the lowest HUD box in the top 24 px is none): a drawn red dot (not the `●` glyph, which tofus on web, CLAUDE.md), the text `REC`, and a
    **Stop** button. Hidden when not recording.
  - Status texts: "screen recording stopped: the call's limit was reached", "screen recording stopped: the call ended",
    "screen recording isn't available in this browser". All ASCII.
- **PD9. The WebM duration-and-index step is not built in this PR.** (Red-team W3: it could not be proved here, since Chrome seeks even a stripped file and no Firefox is available locally.) A browser that needs it is found by V-S0 or V6 and gets its own follow-up ticket with a real-browser proof. Original reasoning kept below for that ticket. Chrome already writes Duration, SeekHead
  and Cues and seeks over `Range` (F4). If V-S0 shows a supported browser whose WebM segment has `duration` `Infinity`
  or does not seek to `#t=` over HTTP, step 6 builds `scripts/WebmIndex.gd` (below); otherwise step 6 records the V-S0
  evidence and the ticket item is met by the browser itself, which the PR states. `WebmIndex.index(bytes, dur_ms) ->
  PackedByteArray`, pure GDScript: returns the input unchanged when it already has Duration and Cues, or when anything
  fails to parse (a segment is never lost to the fixer); otherwise rewrites EBML header + Segment with a SeekHead, Info
  with Duration (`dur_ms`), Tracks, Cues (one CuePoint per Cluster: its timecode and its position relative to the
  Segment's data, computed to a fixed point because the Cues' own size moves the Clusters), then the Clusters, with
  unknown sizes made known. MP4 segments (Safari) pass through unchanged.
- **PD10. The pointer ring (TD12).** A `Control` on its own `CanvasLayer` at layer 120 (above the modal, 110), mouse
  filter `IGNORE`, visible only while recording, draws a 10 px ring at `get_viewport().get_mouse_position()` each frame
  it moves, and a filled dot while a button or touch is held. Godot's web build turns touch into mouse events by default,
  so touch is covered by the same code. It is drawn by Godot, so it is part of the canvas the video records.
- **PD11. Test hooks.**
  - `CallScreen.now_ms_override` (int, `-1` = real clock).
  - Playtest keys (debug builds only): `record=1` ticks the box after the call is confirmed; `seg=<5..60>` sets the
    segment length in seconds (default 60).
  - **Web playtest args.** In a web build, `PlaytestBoot.try_boot` also reads the page URL: a pure
    `static func web_args(search: String) -> PackedStringArray` turns `?playtest&scene=shop&call=ABC234&record=1&seg=10`
    into `["--playtest", "scene=shop", "call=ABC234", "record=1", "seg=10"]`, and `"" ` or a query without `playtest`
    into `[]`. Only debug exports boot (`claim_boot`'s `OS.is_debug_build()` guard is unchanged), so the itch.io release
    build ignores the URL. This is what lets V5 drive the real web build in headless Chrome.
  - `CallScreen` prints one line per upload answer, `[CallScreen] seq=<n> at=<ms> status=<code> action=<action>`, and never the
    code or the session id.

## 3. Repository areas and interfaces

| File | Change | Hot? |
| --- | --- | --- |
| `scripts/CallScreen.gd` | new: PD1 to PD6, the JS shim string, statics, seams | no |
| `scripts/FeedbackOverlay.gd` | `CallScreen` child and `use_call_screen`; the record row in the modal; `MODAL_H`; `call_modal_rects()` entries; REC indicator and `rec_pos_for`; the pointer ring layer; the call toast (`FeedbackOverlay.gd` ~397) moves clear of the REC row; wiring to `call_link.state_changed` (start when confirmed, `end_call` when no longer joined); status texts | no (owned by the call tickets) |
| `scripts/PlaytestBoot.gd` | `record=`, `seg=` keys; `web_args` and its use in `try_boot` on web | no |
| `scripts/WebmIndex.gd` | **not in this PR** (PD9: follow-up ticket if a browser needs it) | no |
| `tests/suite.gd` | `_test_call_screen`, `_test_call_screen_node`, `_test_call_screen_ui` (and `_test_webm_index` if built) registered in `run()` | shared, append only |
| `tests/fake_call_screen.gd` | new: the fake page and recording transport | no |
| `tests/fixtures/screen/*.webm` | not in this PR (only with the `WebmIndex` follow-up): a 6 s Chrome segment (about 30 KB, game footage only) and its stripped copy | no |
| `CLAUDE.md` | one Non-Obvious Mechanics paragraph "Call screen recording (#350)"; fix the stale "deploy disabled" note (F6) | append |
| `changelog.d/2026-12-<dd>-call-screen-recording.md` | new fragment | no |
| `test-results/350/` | committed evidence | no |

**Not touched:** `RunData.gd` (no saved state: recording is per call, in memory), `Main.gd`, `Shop.gd`, any `.tscn`,
`CallLink.gd` (read only through its public API and signals), `export_presets.cfg`, the hub.

**Domain terms:** "recording session" (one tick of the box, one session id), "segment" (one rotated recording, about a
minute), "REC indicator". They do not collide with `CLAUDE.md`'s game vocabulary.

## 4. Ordered steps

0. **V-S0 spike** (human-gated for the browsers an agent can't run; Chrome desktop is done, F4). It gates step 6 only,
   so steps 1 to 5 can start. **The PR does not wait for the human browsers**: it opens with Chrome desktop recorded (F4, V5) and the other browsers listed in `spike.md` as "not run (human)". Recording is opt-in (the box) and `supported()` gates every browser, so an untested browser is only reachable by a tester who ticks the box. The member running V6 (the owner, tkneeland) does the other browsers before the first live call; a browser that fails is filed as a follow-up ticket.
1. **`CallScreen` pure core**: constants (6 MB, 180,000 ms, 999, 3 waiting in all (2 in the shim buffer + 1 held), 9-minute prune, 2-minute retry window,
   back-off table, 10 s default `Retry-After`, 90 s timeout, the status texts), `upload_url`, `decide`, `backoff_seconds`,
   `prune`, `segment_ok`. Tests C1 to C6 written first.
2. **`CallScreen` node and shim**: the JS source string, `available`, `start`, `stop`, `end_call`, `tick`, the queue,
   one in-flight upload, waits, signals; `tests/fake_call_screen.gd`. Tests N1 to N10.
3. **`FeedbackOverlay` wiring and UI** (PD6, PD8, PD10): the record row, the REC indicator, the pointer ring, the
   `state_changed` wiring. Tests U2, S1 to S3.
4. **`PlaytestBoot`**: `record=`, `seg=`, `web_args`. Test P1.
5. **Agent verification** (§6): boot, suite, scenarios, the native layout screenshot, then the web end-to-end run (V5)
   against the real hub.
6. **PD9**: no `WebmIndex` in this PR. Record V-S0's Chrome evidence; file a follow-up ticket if V-S0/V6 finds a browser that needs it.
7. `/wrapup` (CLAUDE.md paragraph, changelog fragment), PR (`Refs #350`), version stamp after the PR exists.

## 5. Acceptance criteria and test design

Acceptance criteria (derived from the ticket; each maps to §6):

- **AC1** The Feedback modal has a separate, unticked box with the ticket's text next to the call code; ticking it is
  the only way recording starts, and only once the call is confirmed.
- **AC2** Where `captureStream` or `MediaRecorder` is missing (or in a native build), the box is disabled with "screen
  recording isn't available in this browser".
- **AC3** Only the game's canvas is recorded, at 15 frames a second and 500 kbit/s, with no audio track, as the first
  accepted of `video/webm;codecs=vp9`, `video/webm;codecs=vp8`, `video/mp4`.
- **AC4** Each tick makes a new 32-hex session id; segments rotate every 60 s on a JS timer, and on Stop, Leave and
  `visibilitychange`; each carries `session, seq, at, dur`.
- **AC5** Each segment is uploaded as `POST <hub>/calls/screen/<CODE>` with its bytes, a `Content-Length`, at most 6 MB,
  and the query `player, session, seq, at, dur, sentAt` the hub accepts.
- **AC6** The answers are handled as the ticket says: 200 drop; network/5xx retry with back-off for up to 2 minutes, at most 3 waiting in all (shim buffer and the held segment together); 404/410 stop; 413 drop; 429 wait `Retry-After`; 507 stop the video with the ticket's message and keep
  sending game state.
- **AC7** While recording, `REC` with a red dot and a Stop button is shown; Stop ends the recording.
- **AC8** While recording, a ring is drawn at the pointer or touch point on the top layer, and only then.
- **AC9** The last segment of a call is not lost when the call ends first (grace, PD6).
- **AC10** A WebM segment opens at a transcript time (`#t=`): proved in Chrome here (V5, F4) by the browser's own index; Firefox and Safari by the human V-S0/V6 steps (PD9: a follow-up ticket if one fails).
- **AC11** Not recording, the game behaves exactly as before: the #349 tests, the scenarios and the call flow pass
  unchanged.

Headless suite (`tests/suite.gd`; all pure or through the fakes, injected clock, nothing sent):

- **C1** `upload_url`: path `/calls/screen/ABC234`; query keys exactly `player session seq at dur sentAt`; a name with
  `&`, `=`, `?`, a space and `é` round-trips through `uri_decode`; integers have no `.0` or `e`.
- **C2** `segment_ok`: `dur` 0 and 180,001 refused, 1 and 180,000 taken; `seq` -1 and 1,000 refused; size 0 and
  6 MB + 1 refused, 6 MB taken; a 31-hex or uppercase session refused.
- **C3** `decide`: 200 `ok`; 404 and 410 `stop`; 507 `full`; 413, 400, 411 and 418 `drop`; 429 with `Retry-After: 7`
  waits 7, without it 10; `RESULT_CANT_CONNECT`, `RESULT_TIMEOUT` and 503 `backoff`.
- **C4** `backoff_seconds(n)` is 5, 10, 20, 40, 60, 60 for n = 0..5.
- **C5** `prune`: a segment with `at` 9 min + 1 ms old is dropped, 9 min kept; order kept.
- **C6** the shim source: a hub-rule mirror that the JS string names `captureStream(15)`, `videoBitsPerSecond: 500000`,
  the three types in order, `getRandomValues`, `visibilitychange`, a `MAX_BUFFER = 2` literal (the shim's cap, pinned here because N9 only exercises the fake), never `getUserMedia`, `getDisplayMedia` or `audio`
  (pins AC3 and the privacy rule against later edits), and is pure ASCII.
- **N1 to N10, the node through its seams** (`tests/fake_call_screen.gd`: a fake page that answers `supported`, `start`
  (a fresh 32-hex id per call), `peek`/`take` from a scripted list, and records every `_js` call; `_send` records
  `(url, headers, body size)`):
  - **N1** `start` while the fake page says unsupported answers false and sends nothing; `available()` false.
  - **N2** `start` calls the shim's `start` with `seg_ms`; two starts give two different session ids in the URLs.
  - **N3** with 2 finished segments in the page, `tick()` takes the first and sends one upload (URL, query, `Content-Type:
    video/webm`); a second `tick()` while it is in flight sends nothing; after a 200 the next `tick()` sends the second.
  - **N4** a 429 with `Retry-After: 7`: kept; nothing at +5 s, sent at +7 s.
  - **N5** 503, network error, 503: held 5, 10, 20 s; a segment first tried 2 minutes ago is dropped instead of sent
    again, and the next one goes.
  - **N6** a 413 (and separately a 400) drops just that segment; the next is sent.
  - **N7** a 410: `stop` is called on the shim, the queue is empty, `is_recording()` false, status "screen recording
    stopped: the call ended"; later `tick()`s send nothing.
  - **N8** a 507: as N7 with the limit message, and the fake `CallLink` is still joined (game state goes on).
  - **N9** with 5 finished segments offered to the fake page and uploads stalled (no answer), `fake.waiting()` plus the held
  segment is never more than 3 at any tick (the total across the shim buffer and `_held`, not the GDScript side alone); a segment older than 9 minutes is never sent; a segment failing `segment_ok` is never sent.
  - **N10** `end_call()` while recording: the shim's `stop` is called once, the final segment is still uploaded, then
    `is_draining()` goes false and nothing more is sent; a 410 on that final upload ends the drain without a retry. (After `end_call()` the shim's `stop()` is called at once, so no segment starts after it; the late-detection case is the real-hub V5 case only.)
- **S1** overlay wiring with both fakes injected: box ticked before Join, join not yet confirmed: no shim `start`; on
  confirmation: one `start`. Unticked: `stop`. `CallLink` leaves the joined state: `end_call`, and the box is unticked.
- **S2** pointer ring: hidden when not recording, visible while recording, on a layer above 110.
- **S3** not recording and not joined, `CallScreen.tick()` makes no `_js` call other than `supported`, and the #349 S2
  behaviour (`call_event` no-op) is unchanged (AC11).
- **U2** layout: in the grown modal, the idle and the joined control sets (with `call_record`, `call_record_text`) sit
  inside the panel and do not overlap; the REC indicator rect for each of `StartMenu`, `RoundIntro`, `Main`, `Shop`,
  `DebugMenu`, `SettingsScreen` is on screen, clear of the call indicator and the Feedback button, the call toast rect is clear of the REC rect, and in `Main` clear of the Debug Menu (940..1256 x 740..782) and ends above y 694; every new text is at most U+00FF. (The existing U1
  checks move to the new rects; U1 itself must still pass.)
- **P1** `web_args`: the example query gives the five args; `""`, `?x=1` and `?scene=shop` give `[]`; a value with
  `%20` is decoded.
- **W1 to W3** (follow-up ticket only, not in this PR): W1 the Chrome fixture comes back byte-identical; W2 the stripped fixture comes
  back with an Info Duration equal to `dur_ms` (to the TimecodeScale) and a Cues element whose every
  `CueClusterPosition` lands on a Cluster ID (`1F 43 B6 75`) and whose `CueTime`s match the Clusters' timecodes; W3
  truncated or garbage bytes come back unchanged.

## 6. Verification map

Run surface: **local + deployed** (local Godot, a local web export in headless Chrome, the deployed hub; after merge,
the itch.io build on a real call). Evidence root `test-results/350/`, committed on the feature branch; captured output
is sanitized: **no call code, no session id, no GitHub token, no transcript text, no video**.

**Step 0:** run `godot --headless --path . --import` once in the worktree before V1 to V3 (new `class_name`s).

| ID | Criterion | Command or action | Real dependency | Expected | Evidence | Earliest checkpoint | Invalidated by |
| --- | --- | --- | --- | --- | --- | --- | --- |
| V1 | Boot (all) | `godot --headless --path . --quit 2>&1 \| grep -E "SCRIPT ERROR\|Failed to load script"` | none | prints nothing | `test-results/350/boot.txt` | step 1 | any `.gd` change |
| V2 | AC1, AC2, AC4 to AC9, AC11 (C1 to C6, N1 to N10, S1 to S3, U2, P1) | `godot --headless --path . -s tests/run.gd` | none | `N passed, 0 failed`, no `SCRIPT ERROR` | `test-results/350/tests.txt` | steps 1 to 4 | `CallScreen.gd`, `FeedbackOverlay.gd`, `PlaytestBoot.gd`, `WebmIndex.gd`, `suite.gd` |
| V3 | AC11 (gameplay and the #349 `call_hooks` unchanged) | `godot --headless --path . -s tools/scenario_runner.gd -- --all` | none | `N passed, 0 failed`, `call_hooks` among them | `test-results/350/scenarios.txt` | step 5 | `FeedbackOverlay.gd` |
| V4 | AC2 and AC7 visually: the native build shows the box disabled with the unavailable text | `godot --path . -- --playtest scene=shop`, open Feedback, screenshot the modal | none | the disabled box and text, no overlap, no tofu | `test-results/350/modal-native.png` | step 3 | UI code |
| V5 | AC1, AC3 to AC7, AC9, AC10 (Chrome) end to end: the **real web build** in headless Chrome joins a test code, records, and uploads to the **real hub** | the fixture script below | deployed hub, a member `gh` token, local Chrome 159, Web export templates | `open=200`; game `join` confirmed; at least two `[CallScreen] seq=<n> status=200 action=ok`; the segment that was running when the code was closed (the driver notes the close time and matches by `at`) answers 200 (grace); any segment that started after the close answers 410 with `action=stop`, and nothing is uploaded after the first 410; a screenshot, **cropped with `Page.captureScreenshot` `clip` to the REC row and the shop area where the driver moves the mouse (`Input.dispatchMouseEvent`, so the ring is drawn), never the call indicator** (it shows the call code), shows `REC`, the dot, Stop and the pointer ring; the first segment downloaded from the page is `video/webm`, has no audio stream (`ffprobe`) and opens at `#t=5` over `Range` | `test-results/350/web-e2e.txt` (statuses, sizes, `ffprobe` stream list, seek result), `test-results/350/web-rec.png` | step 5 (re-run after step 6 if `WebmIndex` is built) | `CallScreen.gd`, `FeedbackOverlay.gd`, `PlaytestBoot.gd`, a Chrome major update, a hub redeploy of `call-screen.ts`/`app.ts` |
| V-S0 | AC2, AC3, AC10 per browser (human-gated, below) | the console snippet, on the itch.io game page | the live itch.io build, each browser | per browser: version, type, canvas size, bytes per 20 s, frame rate drop yes/no, not black, `duration` finite, seeks to 10 s | `test-results/350/spike.md` | before the first live call (V6); Chrome recorded before the PR | a Godot or export-setting change; a browser major update |
| V6 | AC1 to AC10 on a real call (human-gated, H1) | below | real Discord recorder, deployed hub, the itch.io build, real GitHub | below | `test-results/350/live.md` (stamps and offsets only) | after merge and the itch deploy | `CallScreen.gd`, `FeedbackOverlay.gd`, a hub redeploy |
| V7 | Playtest (testing.md, any UI change) | `godot --path . -- --playtest scene=shop`, open Feedback, check the record row in both layouts, close; play one round | none | as described, no overlap, no tofu | described in the PR | step 5 | UI code |
| DoD | CI green; `/wrapup` done; version stamped after the PR exists; V5 recorded and V-S0 recorded for Chrome (other browsers "not run (human)"); the PR body says `Refs #350` (never `Closes`), because V6 runs only after merge and a human closes the issue | `.github/workflows/ci.yml`; `tools/game/pf-bump-version.sh <pr>` | GitHub Actions | green | the PR checks | PR | any later commit |

**Fixture for V5 (agent-run, real dependency).** One bash invocation, kept outside the repo (e.g.
`$TMPDIR/call350-e2e/run.sh`, with its Node CDP driver beside it, both uncommitted), shaped as:

```bash
set -euo pipefail
fail() { echo "FAIL: $*"; exit 1; }
expect() { grep -q -- "$2" "$1" || fail "missing: $2"; }   # every expected line is asserted, none is only printed
cd "$REPO_ROOT" || exit 2
OUT="$TMPDIR/call350-e2e"; WEB="$OUT/web"; mkdir -p "$WEB"
godot --headless --path . --export-debug "Web" "$WEB/index.html" >/dev/null 2>&1 || exit 4   # debug: PlaytestBoot boots
HUB=https://hive-hub.fly.dev; ID="match3-350-e2e-$(date +%s)"
auth() { printf 'Authorization: GitHub %s\n' "$(gh auth token)"; }                       # token via stdin, never argv
close() { auth | curl -s -o /dev/null -w 'close=%{http_code}\n' -X POST "$HUB/calls/live/$ID/close" -H @-; }
cleanup() { close; kill ${SRV:-} ${CHR:-} 2>/dev/null || true; }
trap cleanup EXIT
OPEN=$(auth | curl -s -w '\n%{http_code}' -X POST "$HUB/calls/live" -H @- -H 'Content-Type: application/json' \
  -d "{\"id\":\"$ID\",\"clientNow\":$(($(date +%s)*1000))}")
STATUS=$(printf '%s' "$OPEN" | tail -n1); echo "open=$STATUS"; [ "$STATUS" = 200 ] || exit 3   # 401/403 -> BLOCKED
CODE=$(printf '%s' "$OPEN" | head -n1 | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["code"])')
(cd "$WEB" && exec python3 -m http.server 8765 >/dev/null 2>&1) & SRV=$!
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --remote-debugging-port=9333 \
  --user-data-dir="$OUT/chrome" --ignore-gpu-blocklist about:blank >/dev/null 2>&1 & CHR=$!
sleep 4
# The driver: opens http://127.0.0.1:8765/index.html?playtest&scene=shop&call=$CODE&name=agent&record=1&seg=10,
# collects console lines matching ^\[CallScreen\]|^\[Playtest\] (prints them, never the URL), waits until two `status=200` lines appear (cap 90 s, instead of a fixed sleep),
# screenshots to test-results/350/web-rec.png (Page.captureScreenshot), saves the first segment's bytes from
# the page (m3rec test copy, debug builds only) to $OUT/seg.webm, then exits; run.sh closes the code and the
# driver re-attaches for 45 s to collect the post-close uploads. CallLink learns of the close from its next batch or
# its 30 s liveness poll, while the JS timer keeps rotating every 10 s, so one segment that started after the
# close may be sent and answered 410 (the first 410 stops and discards the video, PD5). The log line gains `at=<epoch ms>`:
# `[CallScreen] seq=<n> at=<ms> status=<code> action=<action>`; `run.sh` passes the close time (epoch ms) to phase2, which
# asserts the segment with the largest `at` before it answered 200 and nothing follows a 410.
CALL_CODE="$CODE" node "$OUT/driver.mjs" phase1   # code via env, never argv > "$OUT/p1.txt" || fail "driver phase1"
expect "$OUT/p1.txt" 'seq=0 status=200 action=ok'; expect "$OUT/p1.txt" 'seq=1 status=200 action=ok'
close; trap 'kill $SRV $CHR 2>/dev/null' EXIT
node "$OUT/driver.mjs" phase2 "$(date +%s)000" > "$OUT/p2.txt" || fail "driver phase2"   # asserts: at-close segment 200, nothing after a 410
ffprobe -v error -show_entries stream=codec_type,codec_name -of compact "$OUT/seg.webm" > "$OUT/probe.txt" || fail ffprobe
expect "$OUT/probe.txt" 'codec_type=video'; ! grep -q 'codec_type=audio' "$OUT/probe.txt" || fail "audio stream present"
node "$OUT/driver.mjs" seek "$OUT/seg.webm" 5 > "$OUT/seek.txt" || fail seek; expect "$OUT/seek.txt" 'seek=ok'
echo PASS
```

- The planning run's drivers (`/tmp/m3spike-scripts/spike.mjs`, `seek.mjs`, `range.mjs`, `hubcheck.sh`) are the
  working starting point for `driver.mjs`: CDP over Node's global `WebSocket`, `Runtime.evaluate` with `awaitPromise`,
  and a small `Range` server. To read console lines, enable `Runtime` and listen for `Runtime.consoleAPICalled`.
- Keeping a copy of the first segment's bytes for the check: in debug builds only, the shim keeps the first finished segment's bytes in `m3rec._debugFirst` as well; the driver reads it with `Runtime.evaluate`. The gate: the shim string has a `__DEBUG__` token that GDScript replaces with `true` or `false` from `OS.is_debug_build()` before the one `eval`; the release substitution leaves the line out of the evaluated text (the shim source is built from two parts and the debug part is only appended when true); C6 pins that the release source contains no `_debugFirst`.
- Only the script's stdout (statuses, `ffprobe` stream list, seek result) is saved to `web-e2e.txt`. The code is only in
  the script's variables and the page URL; neither is saved.
- **Cleanup:** the `close` (or the `EXIT` trap on any abort) answers 200. The call never files, so no notes issue is
  made; the hub sweeps the `call_live` row and the stored test segments (start-menu and shop footage only, no person)
  7 days after the code opened. The hub log records the open and close under the member's login, as expected.
- **If the token is refused** (open answers 401/403): V5 is **BLOCKED** with the raw status; AC5, AC6 and AC9 are then
  claimed only as far as V2 proves them, never `PASS` against the real hub, and the PR says so.
- **If headless Chrome can't run WebGL 2** (a black canvas, `litPixels` 0): V5 is BLOCKED with that output, and the
  same steps run in a windowed Chrome instead (`--headless` dropped), which an agent can still drive over CDP.

**V-S0, the canvas spike (human-gated; the ticket's "before building").**
- **Prerequisite:** the match3 build on itch.io loads in the browser under test. Chrome desktop is already covered by
  F4 (local build); this check is for **Firefox and Safari on desktop, Android Chrome and iOS Safari, and Chrome inside
  itch.io's frame**.
- **Human action:** start the game and play until the board shows. Open the browser's console, choose the game's frame
  (`html5.itch.zone` or similar) in the console's context list, and paste the hub plan's V-S0 snippet
  (`docs/plans/536-call-telemetry.md` §13, three 20 s segments with stop-and-restart rotation, each shown in a `<video>`
  and seeked to 10 s). Play during the minute. On a phone without a console, use remote debugging (Chrome
  `chrome://inspect`, Safari's Develop menu).
- **Expected:** a type and canvas size are logged; each of the three videos shows the game (not black) and logs a
  `duration` near 20 and `seeked to` near 10.
- **Post-check:** in `spike.md` record per browser (and flag any 60 s segment over about 4 MB: 500 kbit/s is a target, not a cap, and a large or HiDPI canvas could push a segment past the hub's 6 MB, so every one would 413): version, type, canvas size, bytes per 20 s (times 3 for a minute,
  under 6 MB), whether the game's frame rate visibly dropped, not black yes/no, `duration` finite yes/no, seeks yes/no.
  A browser where capture fails is fine: the box is disabled there by `supported()` (AC2). A browser whose WebM has an
  infinite duration or does not seek gets a follow-up ticket for `WebmIndex` (PD9). An MP4 browser that does not seek is recorded,
  and the PR asks the owner whether to keep recording on in that browser. Nothing is downloaded; close the tab.

**H1 (V6), live call in a browser, human-gated.**
- **Prerequisites:** the PR is merged and `deploy-web.yml` pushed the build to itch.io; a member runs the claude-hive
  recorder (`npm run record`) on a voice call with a tester who agreed to a test recording.
- **Human actions:**
  1. The start notice shows a call code and says the screen can be recorded. The tester opens the game in Chrome, opens
     Feedback, types the code and a name, ticks the record box, and presses Join: the call indicator, then `REC` with
     Stop, appear, and a ring follows the pointer.
  2. About a minute in, silent for 2 s first, the tester says a marker aloud while doing something visible (opening the
     shop), and later presses Stop on `REC`: `REC` and the ring go, the call indicator stays.
  3. The tester ticks the box again (a new recording), plays on, then the member stops the recorder while the tester is
     still recording: the game shows "call ended", `REC` goes away.
  4. The member opens the call-notes issue's Screen recordings link for the tester at the marker's `[mm:ss]` (`t=`), in
     Chrome, Safari and Firefox, and checks the manage page lists two recordings.
- **Expected:** the transcript has `[screen] <name>·xxxx: recording` and `stopped` lines for both recordings; the video
  opens within 2 s of the marker's action in all three browsers, shows only the game and the ring, and has no sound;
  the second recording's last minute (recorded while the member stopped) is present (AC9).
- **Post-check and cleanup:** record only stamps, the offset seen and any oddity in `live.md`. Delete the footage from
  the manage page and check the link then answers 404. Decline any summary-ask suggestions from the test call.

**Candidate evidence from planning** (a baseline only, not criterion evidence):
- **Chrome capture** (F4): local release export of `a4baad3`, headless Chrome 159.0.8154.60 on macOS, driven over CDP
  (`/tmp/m3spike-scripts/spike.mjs`, `spike60.mjs`, `seek.mjs`, `range.mjs`): `video/webm;codecs=vp9`, canvas 756x469
  (the headless window), three 6 s segments of 31,958 / 28,141 / 29,980 bytes, each with a finite duration (about 5.9 s),
  seeked to 3 s, every sampled pixel lit; a 60 s segment of 308,386 bytes, duration 59.72 s (`ffprobe` agrees), with
  SeekHead and Cues in its EBML, served over `Range`, opened at `#t=40` and seeked to 50. A stripped copy (`ffmpeg -c
  copy -live 1`: no Cues, `ffprobe` duration `N/A`) also opened at 40 and seeked to 50 in Chrome. Invalidated by a
  Chrome major update or a change to the web export settings.
- **Hub end to end** (F2): `/tmp/m3spike-scripts/hubcheck.sh` with the 60 s segment: `open=200`,
  `upload_before_close=200`, `close=200`, `upload_started_before_close_in_grace=200`, `upload_started_after_close=410`
  (2026-12-15, deployed hub at claude-hive `fcf5916`). The two stored test segments (start-menu footage) are swept by the
  hub 7 days after that code opened. Invalidated by a hub redeploy touching `call-screen.ts` or `app.ts`.
- **Deployed smoke:** `OPTIONS /calls/screen/ZZZZZZ` 204 with `Access-Control-Expose-Headers: Retry-After`; `POST` with
  a never-issued code 404 `{"error":"call code not found"}`.
- **Volume** (F3): 10 GB. **Tools** (F8): Web export templates 4.6.2 installed; a local `--export-release "Web"` took
  about a minute.

## 7. Coverage of the contract

| Ticket item | Plan | Proof |
| --- | --- | --- |
| V-S0 spike before building, in Chrome, Safari, Firefox, inside itch's frame | §4 step 0, F4 | candidate evidence (Chrome), V-S0 |
| A browser where capture fails is "not supported" in the UI | PD8 (`supported()`) | N1, V4, V-S0 |
| Separate unticked box with the ticket's text, next to the call code | PD8 | U2, S1, V7, V6 |
| `● REC` with Stop while recording | PD8 (drawn dot, CLAUDE.md glyph rule) | U2, V5 screenshot, V6 |
| Disabled box with "screen recording isn't available in this browser" | PD8 | N1, V4 |
| `captureStream(15)`, `MediaRecorder` 500 kbit/s, type order, no audio | PD1, PD2 | C6, V5 (`ffprobe`), V-S0 |
| Session id: 32 hex from `crypto.getRandomValues`, new on every tick | PD2 | C6, N2 |
| JS timer rotates every 60 s, on Stop, Leave, `visibilitychange` | PD2, PD6, PD7 | N10, V5, V6 |
| Each segment carries `session, seq, at, dur` | PD2, PD4 | C1, N3, V5 |
| WebM duration and seek index before upload | PD9 (by the browser in Chrome; a follow-up ticket if another browser needs `WebmIndex`) | F4, V-S0, V5, V6 |
| Pointer ring while recording | PD10 | S2, V5 screenshot, V6 |
| Upload `POST /calls/screen/<CODE>`, `Content-Length`, at most 6 MB, the query | PD3, PD4 | C1, C2, N3, V5 |
| 200 drop; network/5xx back-off up to 2 minutes, at most 3 waiting in all (shim buffer and the held segment together); 404/410 stop; 413 drop; 429 `Retry-After`; 507 stop video with the message, keep game state | PD5 | C3, N3 to N9, V5 |
| The hub's `screen-clock.html` is the reference for the capture | PD2 mirrors it (rotation, types, query) | C6, V5 |
| Depends on claude-hive#555 and #349 | merged (F1, F7); the volume is grown (F3) | candidate evidence, V5 |
| Touches `scripts/FeedbackOverlay.gd`, plus a new recorder script and its JS bridge | §3: `CallScreen.gd` (with the shim), `FeedbackOverlay.gd`, `PlaytestBoot.gd`, maybe `WebmIndex.gd` | §3 |

## 8. Explicit exclusions

- Recording the screen, a window or the camera (S1, S4), or still frames (S3): the canvas only (SD1).
- Any audio.
- Native builds: no recording (the box is disabled there).
- Persisting a recording across a reload or tab close, and uploading from a hidden tab (PD7).
- Any hub, recorder or claude-hive change; any change to the hub's limits.
- Changing `CallLink` or the game-state contract.
- Masking the Feedback modal: the game's own canvas includes it when open, so a tester's typed name and feedback text appear in the video if they type while recording. The PR states this to the owner (the owner-approved consent text says "only the game"; the modal is part of the game).
- Downscaling the canvas before encoding (V-S0 reports canvas size and frame rate; a follow-up ticket if it matters).

## 9. Red-team

Required by `docs/agents/planning.md` (the ticket adds a network upload of video from the game, and the V5 fixture uses a
member's token).

**Cycle 1** (`/atlas-red-team`, 2026-12-15): `ATLAS_RED_TEAM_BLOCKED`, 2 blocking, 4 warnings, 6 minor. Resolved above:
B1 (V5's expected post-close result: the at-close segment 200, later ones 410 then stop), B2 ("3 waiting" is one bound over the
shim buffer (2) and the held segment (1); N9 counts the total), W1 (screenshot cropped away from the call code), W2 (the PR does not
wait for the human browsers), W3 (`WebmIndex` out of this PR), W4 (V5 asserts every expected line, `set -euo pipefail`), M1 to M6
(size flag in V-S0, toast moves, debug-gate token, 404/410 disables the box, modal-in-video stated, `OS.has_feature("web")`).
**Cycle 2** (2026-12-15): `ATLAS_RED_TEAM_PASSED`, 5 warnings and 7 minor, all folded in above: W1 (`at=` in the log line, close time passed to phase2), W2 (wait for two 200 lines, cap 90 s), W3 (`MAX_BUFFER = 2` pinned in C6), W4 (`discard()` on 404/410/507, asserted in N7), W5 (`supported()` is Chromium-only until V-S0 widens it), M1 to M7 (stale text, contradictions, crop area, debug gate, fixture env).
