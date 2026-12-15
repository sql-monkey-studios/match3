# Send game state to a recorded dev call: technical plan (issue #349)

Status: see §9 for the red-team outcome and approval. Planned at `d2b5e56` on `feat/issue-349-call-game-state`.

The stable contract is issue #349 (labels `ready-for-agent`, `needs-plan`, `conflict-risk`, `medium`). Its wire format,
event list and answer rules restate TD2, TD3 and TD4 of the hub plan
`sql-monkey-studios/claude-hive` `docs/plans/536-call-telemetry.md`; the hub side is merged and deployed
(claude-hive PR 554, plus PR 555 for screen recording). This plan does not restate that contract. It says how match3
builds it, in what order, and how each part is proved. Screen recording (hub plan Part II, ticket D7) is **not** part
of this ticket.

## 1. Facts this plan rests on (read while planning)

- **F1. The deployed hub route** (`hub/src/server/call-game.ts`, `app.ts`, claude-hive `fcf5916`):
  - `POST /calls/game/:code`, CORS `*`, `Access-Control-Allow-Headers: Content-Type`, and
    `Access-Control-Expose-Headers: Retry-After`, so a web build can read `Retry-After` on a 429.
  - Body limit 16 KB (`MAX_GAME_BODY_BYTES = 16 * 1024`) measured in **bytes**; over it answers 413.
  - The code is checked first, case-insensitively (`code.toUpperCase()`), against `^[23456789ABCDEFGHJKMNPQRSTUVWXYZ]{6}$`.
    A code that fails the pattern is a 404 and counts as a miss: 20 misses in 10 minutes from one IP block it for
    10 minutes (429).
  - Per IP: 1 batch every 2 s, burst 5, else 429 with `Retry-After`.
  - `game` must be a hive project id; `version` at most 40 characters; `sentAt` a finite number within 12 h of the
    hub's clock (else 400); `events` a list of at most 50 (else 400).
  - An event is **silently dropped** (the batch still answers 200) when `at > sentAt`, `at < sentAt - 10 min`, `kind`
    fails `^[a-z_]{1,24}$`, or `state` is not an object.
  - `cleanState` keeps at most 16 keys matching `^[a-z][a-z0-9_]{0,23}$`. It **drops a whole value** (not truncates)
    when a string is over 80 characters, or a list is over 10 entries or holds anything but strings of at most 80.
  - Within 3 minutes after a code closes, events whose `at` is before the close are still taken; a batch with none
    answers 410.
  - The same player, kind and state twice in a row is stored once.
  - 404 also answers when the hub has calls turned off (`!deps.calls?.enabled`).
  - Answer `200 {ok, accepted}`; `accepted` may be 0 when the call's player or event caps are full.
- **F2. Opening a test code needs a member's GitHub token.** `POST /calls/live` behind `recorder`
  (`Authorization: GitHub <token>`, as `recorder/src/hub.mjs` sends), body `{id, clientNow}` with
  `id` matching `^[A-Za-z0-9_-]{1,64}$`; `POST /calls/live/:id/close` closes it (same login). Used only by the
  verification fixture (§6, R2), never by the game.
- **F3. `FeedbackOverlay` is an autoload `CanvasLayer`** (`project.godot`), so it lives across scene changes. Its
  `_process` already detects a scene change (`_placed_for`) to move the Feedback button. It owns a single
  `HTTPRequest` for feedback, and `_build_context()` reads every field the call state needs from `RunData` plus the
  current scene. The modal is a fixed 520x500 panel built in code (no `.tscn`).
- **F4. Score lives on the Board, not `RunData`:** `Main.board.score` (`Board.score: int`), and Main's
  `target_score = RunData.compute_target_for(RunData.WIN_SCORE)`. Win progress for alt conditions is in
  `RunData.win_target/win_progress`.
- **F5. Hook sites.**
  - Round start: `Main._ready`, the fresh-entry branch (`saved_round.is_empty()`); a mid-round reload is not a new
    round.
  - Boss: same branch, `if RunData.is_boss_round():` after `_apply_boss_modifiers()`.
  - Round end: `Main._end_round(won)` after the Saving Grace early return (which keeps the round going), next to
    `RunData.stat_finish_round(won)`.
  - Buys: `Shop._on_buy_pressed` (joker or item), `Shop._on_voucher_buy_pressed`, `Shop._on_upgrade_buy_pressed`,
    each after its success branch.
  - Scene changes come from at least 8 scripts (`Main`, `Shop`, `StartMenu`, `RoundIntro`, `DebugMenu`,
    `SettingsScreen`, `PlaytestBoot`, ...). Detecting them in the autoload avoids touching any of them.
- **F6. Web safety.** `●` (U+25CF, in the ticket's `● Call ABC123`) is above U+00FF and risks tofu on the web build
  (CLAUDE.md, candy icons note).
- **F7. Hot files** (`docs/agents/collaboration.md`): `Main.gd`, `Shop.gd`, `RunData.gd`. Only one conflict-risk ticket
  is in flight in match3 (TM comment on #349).
- **F8. Local tooling:** Godot `4.6.2.stable` at `/opt/homebrew/bin/godot`. **No Web export templates are installed
  locally**, so a local web export needs them installed first (§6, H1). `deploy-web.yml` exports and pushes to itch.io
  on every push to `main`.

## 2. Decisions resolved in this plan

The ticket leaves these mechanics open. None changes the contract.

- **PD1. No `RunData` change.** The call session (code, name, queue) is a per-browser-session, in-memory state of the
  autoload. It is not saved: a reload or a new tab leaves the call, and the tester rejoins (consent is per entry). So
  `RunData.gd` is not touched, no `SAVED_FIELDS` change, and no save version bump.
- **PD2. One new module, `scripts/CallLink.gd`** (`class_name CallLink extends Node`): the queue, batching, timers, its
  own `HTTPRequest` (never the feedback one), the answer rules and a `status_changed(text: String)` /
  `state_changed()` signal pair. The pure parts are `static func`s so the headless suite tests them with an injected
  clock. `FeedbackOverlay` owns one `CallLink` child plus the UI, the scene watch and the state builder.
  - **Transport seam (red-team cycle 1 B1, cycle 2 W1).** The exact signatures:
    - `func _send(url: String, headers: PackedStringArray, body: String, oneshot: bool) -> int`: the default sends on
      `_request` (or, when `oneshot`, on a fresh `HTTPRequest` freed on completion) and returns the Godot error.
    - `func _deliver(result: int, code: int, headers: PackedStringArray, body: PackedByteArray) -> void`: connected to
      the main `_request.request_completed` (all four signal arguments). It parses `accepted` from the JSON body
      (missing or unparsable = -1) and calls `decide`.
    - `static func decide(result: int, code: int, retry_after: int, accepted: int, confirmed: bool, is_join: bool) -> Dictionary`
      returns `{action: "ok"|"wait"|"backoff"|"drop"|"not_found"|"ended"|"full"|"refused", wait_s: int, text: String}`.
    - `func queue_event(kind: String, state: Dictionary, flush: bool) -> void`, `func join(code: String, name: String, version: String, state: Dictionary) -> void`,
      `func leave(state: Dictionary) -> void`, `func tick() -> void` (the `Timer` calls it), `func now_ms() -> int`
      (honours `now_ms_override`), `func is_joined() -> bool`, `func is_confirmed() -> bool`.
    - A test subclass overrides `_send` to record `(url, body, oneshot)` and return `OK`, calls `_deliver` by hand
      with a JSON body, and drives `now_ms_override` and `tick()` without a network or a running `Timer`.
    - `leave()` and every stop (`not_found`, `ended`, `full`, `refused`) call `_request.cancel_request()` first, so a
      rejoin never gets `ERR_BUSY` (cycle 2 M-a). A `_send` that returns non-`OK` is handled like a network error.
  - **Fake injection into the overlay (cycle 2 W2).** `FeedbackOverlay.call_link` is a public var; `use_call_link(link:
    CallLink)` replaces the child (frees the old one) and is used only by tests. The suite never lets a real
    `CallLink` send: S-tests either use the pure statics or inject the recording fake first.
  - **No `RunData` reference inside `CallLink`** (red-team W5): `version` is passed in (`join(code, name, version,
    state)`), so `tools/call_probe.gd` and the suite can load it without an autoload at compile time.
- **PD3. Public hook API on the autoload:** `FeedbackOverlay.call_event(kind: String, extra: Dictionary = {})`. It is
  a no-op (one `if` and return) when `call_link` is null (as when `FEEDBACK_ENABLED` is false and `_ready` returned
  early, cycle 2 M-h) or not joined, so the hooks are safe in the scenario runner, the debug menu and
  playtests. Each Main/Shop hook is **one appended line**, nothing moved or reformatted.
- **PD4. The state** (`FeedbackOverlay.call_state() -> Dictionary`), keys exactly
  `build scene ante round gold moves score target win boss jokers`:
  - `build` `RunData.VERSION`; `scene` the current scene file's basename (as `_build_context`); `ante`
    `RunData.get_ante()`; `round` `RunData.round_number`; `gold`; `moves` `RunData.moves_remaining`;
  - `score` the current scene's `board.score` when the scene has a `board` with a `score` (Main), else 0;
  - `target` `RunData.compute_target_for(WIN_SCORE)` when `win` is Score, else `RunData.win_target(win)`;
  - `win` `RunData.win_condition_type`; `boss` `RunData.current_boss_id` (empty string outside a boss round);
  - `jokers` `RunData.joker_slots` in slot order, each id cut to 80 characters; more than 10 sends the first 9 and
    `"+N more"`, because the hub drops a list over 10 whole (F1).
  - Event-specific keys are added beside them: `round_end` `result` (`won`/`lost`); `buy` `item` (the offer id, or
    voucher or upgrade id). At most 13 keys, under the hub's 16.
  - Every string value is cut to 80 characters; never a nested dictionary.
- **PD5. Event kinds and when they are queued** (contract list, no others):
  - `join` when Join is pressed with a valid code; `leave` on Leave;
  - `scene` when the autoload's scene watch sees a new current scene, only while joined (the first frame after Join
    does not emit one, since `join` carries the scene);
  - `round_start` at the end of Main's fresh-entry branch; `boss` right after `_apply_boss_modifiers()`;
  - `round_end` in `_end_round` after the Saving Grace return, with `result` and the final `score`;
  - `buy` after each of the three successful Shop buys. In `_on_voucher_buy_pressed` the success branch clears
    `current_voucher_offer = {}`, so the hook line goes **immediately before** that line (still one added line,
    reading `current_voucher_offer.get("id", "")`) (red-team W1). `_on_buy_pressed` uses its local `offer`,
    `_on_upgrade_buy_pressed` its local `id`, both appended after `status_label.text = ...`;
  - `snapshot` on a 30 s timer, queued only when the 11-key base `call_state()` differs from the **base state** of the
    last queued event (stored without event-specific keys like `result` and `item`, red-team M2). The test is a pure
    `static func snapshot_due(last_base: Dictionary, base: Dictionary) -> bool`.
  - The scene watch ignores a frame where `current_scene` is `null` (Godot leaves it null for a frame during
    `change_scene_to_file`, red-team W3), and emits `scene` only when the non-null scene's name differs from the last
    emitted one.
- **PD6. Sending.**
  - A 5 s `Timer` sends one batch when the queue is non-empty, no request is in flight and no wait is pending.
  - **Liveness poll (cycle 2 W3).** While joined, when nothing has been sent for 30 s, `tick()` sends an **empty**
    batch (`events: []`). It adds no event kind and stores nothing (the hub's `store` takes 0 events), but a closed
    code answers it 410 (the hub's grace path answers 410 when no event starts before the close), so an idle tester
    sees "call ended" within about 30 s. It costs one request per 30 s against the hub's 1 per 2 s IP bucket. Its
    `accepted: 0` answer is not a "full" signal (only the join batch's is).
    `scene`, `round_end`, `join` and `leave` ask for an immediate send (the hub's burst of 5 absorbs them).
  - Before each send, events older than 9 minutes are dropped. The queue holds at most 200 events, dropping the oldest.
  - A batch is the oldest events, at most 50, and at most **15,000 bytes** of UTF-8 JSON for the whole body (a margin
    under the 16 KB limit; a full-state event is about 300 to 400 bytes, so 50 of them can exceed 16 KB).
  - Body `{game: "match3", version, player, sentAt, events: [{at, kind, state}]}` (`version` is `RunData.VERSION`,
    passed in), `sentAt` and `at` from `Time.get_unix_time_from_system() * 1000` as integers. `build_body` clamps each
    `at` to at most `sentAt`, so a clock that steps back never makes the hub drop an event (red-team M9).
  - URL `HIVE_HUB_URL + "/calls/game/" + code`, with `HIVE_HUB_URL = "https://hive-hub.fly.dev"` (the host of the
    existing `HIVE_FEEDBACK_URL`). Header `Content-Type: application/json`. Request timeout 15 s.
- **PD7. Answers** (a static `CallLink.decide(result, code, retry_after, confirmed) -> Dictionary` returns the action):
  - 2xx: drop the sent events; the call is now **confirmed**; clear the backoff. If the **join** batch answers 200
    with `accepted: 0` (the call's 10-player or event cap is full), stop and show "this call is full" instead
    (red-team M4); a later `accepted: 0` is ignored.
  - 404 while not confirmed: stop, empty the queue, status "call code not found, check it" shown in the modal; the
    tester stays out.
  - 404 or 410 when confirmed, and 410 at any time: stop, empty the queue, show "call ended" (toast, and in the modal
    if open).
  - 429: keep the queue; wait `Retry-After` seconds (read case-insensitively from the response headers), or 10 s when
    the header is missing or unreadable.
  - Network error, timeout or 5xx: keep the queue; back off 5, 10, 20, 40, 60, 60 ... seconds.
  - 400 or 413: drop that batch, log a warning with the status (never the body), carry on. Except on the **join**
    batch: a 400 there (e.g. the device clock is over 12 h off) stops with "couldn't join the call (check your device
    clock)" (`refused`, cycle 2 M-e).
  - Any other status: treat as 400.
  - **Leave (red-team W2).** The session ends at once on Leave (indicator gone, queue emptied), whatever the answer.
    The `leave` event goes out best effort on a **second, one-shot `HTTPRequest`** that `CallLink` creates for it and
    frees on completion (through the same `_send` seam, with a `oneshot` flag), so it never waits on an in-flight batch,
    a 429 wait or a backoff. Its answer is ignored. The one-shot batch carries the still-queued events (newest kept,
    within the 50-event and 15,000-byte limits) followed by `leave`, so a pending `round_end` is not lost (cycle 2
    M-g). If Leave comes during a 429 wait or after a `not_found`/`ended`,
    no `leave` is sent. An in-flight batch's late answer after Leave is ignored (a session counter is bumped on every
    join and leave, and `_deliver` drops answers from an older session). A rejoin starts a new session at once.
  - **Join display (red-team M3).** Pressing Join shows "Joining..." in the modal only. The indicator appears after the
    first 2xx with `accepted >= 1`; a 404, 410 or full call never shows it.
- **PD8. UI.**
  - The modal grows (`MODAL_H` 500 to about 600) and gains a **"Join a call"** section under the existing fields: a
    code `LineEdit` (6 characters, upper-cased as typed), a name `LineEdit` (max 40, prefilled from the feedback name
    field when that is filled, placeholder "player"), a **Join** button and one line of consent text: "Shares your game
    state (not your voice or screen) with a recorded studio call." Send/Cancel stay as they are.
  - Join validates locally: after trimming and upper-casing, exactly 6 characters from the hub's alphabet, else
    "call codes are 6 letters and digits (no 0, 1, O, I or L)" and no request (saves the tester an IP miss).
  - While joined the section shows "In call ABC123 as Sam" with **Leave**, and the Join fields are hidden.
  - Outside the modal, while joined, a small always-visible indicator: a red dot drawn with `draw_circle` (not the
    `●` glyph, F6; deviation from the ticket's literal text, same look) and the label `Call ABC123`, with a **Leave**
    button, placed by a `call_pos_for(scene_name)` helper like `button_pos_for`, directly above the Feedback button.
    The existing toast moves above the indicator while joined.
  - Status texts are ASCII only.
- **PD9. Test hooks.**
  - `CallLink.now_ms_override` (int, `-1` = real clock) for the suite.
  - `CallLink.decide`, `build_body`, `next_batch`, `prune`, `normalize_code`, `clean_name`, `backoff_seconds`,
    `retry_after_seconds` are static and pure.
  - A playtest key `call=<CODE>` (and `name=<NAME>`) in `PlaytestBoot.parse`/`apply`: debug builds only, joins that
    code right after boot. Used by the screenshot check (§6). It never joins anything in a release build, and
    `PlaytestBoot`'s `[Playtest]` print says `call=<set>`, never the code (red-team M6). With `shot=` set and `call=`
    given, the screenshot waits until the call is **confirmed** (indicator shown), up to 20 s, before it is taken; if
    it never confirms it prints the last call status and still takes the shot, so V6 shows the failure (red-team M7,
    cycle 2 M-b).
  - `tools/call_probe.gd` is a thin `-s` entry that `load()`s its body at runtime, the same split as
    `tests/run.gd`/`suite.gd` and `scenario_runner.gd`/`scenario_suite.gd` (red-team W5). It joins `--code=` (read
    from the environment variable `CALL_PROBE_CODE` when `--code=env`, so the code is never on a command line), waits
    for the join answer, queues a `scene` event, waits again, prints one line per batch
    (`kind=<first kind> status=<code> action=<action> accepted=<n>`, never the code), then leaves, and exits 0 when
    the first answer matches `--expect=` (`ok`, `not_found` or `ended`). It drives the real `CallLink` and Godot's real
    `HTTPRequest`.

## 3. Repository areas and interfaces

| File | Change | Hot? |
| --- | --- | --- |
| `scripts/CallLink.gd` | new: PD2, PD6, PD7, PD9 statics | no |
| `scripts/FeedbackOverlay.gd` | `HIVE_HUB_URL`; `CallLink` child; `call_event`, `call_state`, `is_in_call`; the modal's call section; the indicator; scene emit inside the existing `_process` watch; 30 s snapshot timer; toast offset | no (owned by this ticket) |
| `scripts/Main.gd` | 3 appended lines: `round_start`, `boss`, `round_end` | **yes** |
| `scripts/Shop.gd` | 3 appended lines: `buy` after each success | **yes** |
| `scripts/PlaytestBoot.gd` | `call=` / `name=` keys | no |
| `tools/call_probe.gd`, `tools/call_probe_body.gd` | new: real-hub probe (thin `-s` entry plus runtime-loaded body) | no |
| `tests/suite.gd`, `tests/fake_call_link.gd` | new `_test_call_link`, `_test_call_state`, `_test_call_ui_layout` registered in `run()`; the recording fake (new) | shared, append only |
| `tools/scenario_suite.gd` | new `call_hooks` check (H1 to H3), run by `--all` | append only |
| `CLAUDE.md` | one Non-Obvious Mechanics paragraph "Call game state (#349)" | append |
| `changelog.d/2026-12-15-call-game-state.md` | new fragment | no |
| `test-results/349/` | committed evidence | no |

**Not touched:** `scripts/RunData.gd` (PD1), any `.tscn`, `Board.gd`, the scenario suite, the hub.

**Domain terms:** "call code", "join"/"leave", "call state" (the dictionary) and "event" are new UI/telemetry terms;
they do not collide with `CLAUDE.md`'s game vocabulary. HUD text says "Swaps", but the wire key stays `moves` because
the hub contract names it.

## 4. Ordered steps

1. **`CallLink.gd` pure core** (PD6, PD7, PD9): constants (alphabet, 50, 15,000 bytes, 200, 9 min, 5 s, 30 s,
   backoff table, 10 s Retry-After default), `normalize_code`, `clean_name`, `prune`, `next_batch`, `build_body`,
   `decide`, `backoff_seconds`, `retry_after_seconds`. Tests C1 to C9 (§5) written first.
2. **`CallLink` node**: `join(code, name, state)`, `leave(state)`, `queue_event(kind, state, flush)`, the 5 s timer,
   one in-flight request, waits, the signals. `_on_request_completed` routes through `decide`.
3. **`FeedbackOverlay` state and hooks API** (PD3, PD4): `call_state()`, `call_event()`, `is_in_call()`, scene emit in
   `_process`, snapshot timer. Tests S1 to S4.
4. **UI** (PD8): modal section, indicator, `call_pos_for`, toast offset. Test U1.
5. **Hooks** in `Main.gd` (3 lines) and `Shop.gd` (3 lines), appended only. Post `Touching scripts/Main.gd, scripts/Shop.gd:
   one-line call_event hooks` on #349 (collaboration rule).
6. **`PlaytestBoot` `call=` key and `tools/call_probe.gd`.**
7. **Verification** (§6): boot check, suite, scenarios, R1, R2, screenshots, then `/wrapup` (CLAUDE.md paragraph,
   changelog fragment), PR, version stamp after the PR exists.

Steps 1 to 4 live in files this ticket owns; step 5 is the only hot-file edit and is last so a rebase onto `main`
touches 6 lines.

## 5. Acceptance criteria and test design

Acceptance criteria (derived from the ticket; each maps to §6):

- **AC1** The Feedback modal has a "Join a call" code field and a name field; entering a valid code and Join starts
  sending; a code that is not 6 alphabet characters is refused locally.
- **AC2** While joined, a `Call ABC123` indicator with a red dot and a Leave button is visible in every scene; Leave
  stops sending and removes it.
- **AC3** The wire body matches the contract: keys `game version player sentAt events`, `game == "match3"`, epoch-ms
  integers, at most 50 events, under 16 KB, each `kind` and state key and value accepted whole by the hub's rules.
- **AC4** The eight event kinds fire at the moments in PD5, `state` holds the 11 fields, `round_end` carries
  `result` and the final score, `buy` carries `item`, `snapshot` only on change.
- **AC5** Sending every 5 s and at once on `scene` and `round_end`.
- **AC6** Each answer is handled as PD7 (200, 404 on join, 404/410 later, 429 with Retry-After, network/5xx backoff up
  to 60 s, 400/413 drop), queue cap 200 and 9-minute prune.
- **AC7** No personal data: only the state fields, the typed name and timestamps are sent.
- **AC8** Not joined, the game behaves exactly as before (hooks are no-ops; suite and scenarios pass).

Headless suite (`tests/suite.gd`, all pure, injected clock):

- **C1** `normalize_code(" abc234 ") == "ABC234"`; `"ABC12O"`, `"ABCDE"`, `"ABCDEFG"` and `""` are invalid.
- **C2** `clean_name("")` and `clean_name("   ")` are `"player"`; a 60-character name is cut to 40.
- **C3** `prune`: events older than 9 min are dropped, newer kept; queue over 200 drops the oldest.
- **C4** `next_batch` on 200 full-state events with 10 long joker ids: at most 50 events and
  `build_body(...).to_utf8_buffer().size() <= 15000`; on 3 events returns all 3; order is oldest first.
- **C5** `build_body`: exact key set, `game == "match3"`, `version` as passed, `sentAt` and every `at` are `TYPE_INT`
  **on the dictionary before stringifying** (Godot's `JSON.parse` returns floats, red-team M1), and the JSON text
  contains no `.0` or `e` in those fields; an event queued at a later clock than `sentAt` is clamped to `sentAt`
  (M9); the body parses back as a `Dictionary`.
- **C6** `decide`: 200 drops and confirms; 404 unconfirmed is `not_found`; 404 confirmed and 410 (either) are `ended`;
  429 with `Retry-After: 7` waits 7 and keeps, 429 without it waits 10; result `RESULT_CANT_CONNECT`, `RESULT_TIMEOUT`
  and 503 keep and back off; 400 and 413 drop the batch and continue.
- **C7** `backoff_seconds(n)` is 5, 10, 20, 40, 60, 60 for n = 0..5.
- **C8** `retry_after_seconds` reads `retry-after: 12` case-insensitively and returns 10 for none or garbage.
- **C9** a hub-rule mirror: every key of a built event's state matches `^[a-z][a-z0-9_]{0,23}$`, at most 16 keys, every
  string at most 80, every list at most 10 strings, every kind matches `^[a-z_]{1,24}$`. (Pins the contract so a
  later state key or longer joker id can't be dropped silently by the hub.)
- **N1 to N10, the `CallLink` node through its transport seam (red-team B1).** A test subclass of `CallLink`
  (`tests/fake_call_link.gd`, `extends CallLink`, loaded at runtime) overrides `_send` to record
  `(url, body, oneshot)` and return `OK`; the test sets `now_ms_override`, calls `tick()` and
  `_deliver(result, code, headers, body)` by hand with JSON bodies.
  - **N1** `join` sends the join batch at once (one recorded send, URL ends `/calls/game/ABC234`).
  - **N2** while that request is in flight, `tick()` and a flushing `queue_event("scene", s, true)` send nothing more.
  - **N3** after a 200 `{accepted: 1}`: the queue is empty, `is_confirmed()`, the indicator signal fired; a queued
    `snapshot` (non-flushing) waits for the next `tick()` 5 s later; a `scene` or `round_end` sends at once when idle.
  - **N4** a 429 with `Retry-After: 7`: the queue is kept; `tick()` at +5 s sends nothing; at +7 s it sends.
  - **N5** a 503, then a network error, then a 503: the next send is held 5, 10, then 20 s; a 200 resets it to 5.
  - **N6** a 400 drops just that batch (the events queued after it are still sent); a 413 likewise.
  - **N7** 404 on the join batch: queue empty, not joined, status "call code not found, check it", no indicator; a
    later `call_event` queues nothing.
  - **N8** after confirmation, a 410 (and separately a 404): queue empty, not joined, status "call ended".
  - **N9** Leave while a batch is in flight with a `round_end` still queued: one `oneshot` send whose events end with
    `round_end` then `leave`, not joined at once; the in-flight batch's late 200 is ignored (no state change); a join
    batch answered `200 {accepted: 0}` gives "this call is full" and not joined; a join batch answered 400 gives
    `refused` and not joined.
  - **N10** liveness: confirmed, queue empty, 30 s pass with no send: `tick()` sends a body with `events: []`; a 410
    to it ends the call; a 200 `{accepted: 0}` to it keeps the call.
- **H1 to H3, the hot-file hooks fire (cycle 2 B1).** A `call_hooks` check in `tools/scenario_suite.gd`, run by
  `--all` (so CI runs it), injects the recording fake into the `FeedbackOverlay` autoload with `use_call_link`, marks
  it joined and confirmed, and restores the overlay afterwards:
  - **H1** plays scenario `leftover_taper` (it has a `target`) in the real Main scene: the recorded kinds contain
    `round_start` before `round_end`, and `round_end`'s state has `result == "won"` and `score >= 20`.
  - **H2** opens Main on a boss round (`Scenarios.set_round` to round 3 of ante 1): `boss` is recorded with a non-empty
    `boss` value, before `round_start`.
  - **H3** instantiates `Shop.tscn` with gold 999 and calls `_on_buy_pressed(i)` on a filled offer,
    `_on_voucher_buy_pressed()` with a voucher offer, and `_on_upgrade_buy_pressed(0)`: three `buy` events, each with
    `item` equal to the bought offer's, voucher's and upgrade's id (none empty).
  - Removing or misplacing any of the six hook lines fails one of H1 to H3.
- **S1** `call_state()` on a set-up `RunData` (12 jokers, a boss id, gold 123): exactly the 11 keys, `jokers` has 10
  entries ending `"+3 more"`, values typed as PD4.
- **S2** with the recording fake injected and not joined, `call_event` records nothing; with `call_link` set to null
  it does not error (AC8, M-h).
- **S3** `snapshot_due`: an equal base state is false; a gold change is true; a last event with `item` added but an
  equal base state is false (M2). Pure, no link needed.
- **S5** scene watch: a `null` current scene queues nothing; the same scene name twice queues one `scene`; a new name
  queues one `scene` with that name (W3). The watch logic is a static `scene_event_for(last_name, scene) -> String`
  so it is testable without a scene change.
- **S4** `round_end` extra keys: `result` and `score` present; `buy` has `item`; key count at most 16.
- **U1** layout: in the grown modal no two call-section controls overlap and all sit inside the panel; the indicator
  rect for each of `StartMenu`, `RoundIntro`, `Main`, `Shop`, `DebugMenu`, `SettingsScreen` (M8; the last two and any
  other scene use the default position) lies inside 1280x800, does not overlap the Feedback
  button, and in `Main` stays clear of the Debug Menu (940..1256 x 740..782) and Save & Quit (top 694) as the existing
  feedback test does; all call texts are at most U+00FF.

## 6. Verification map

Run surface: **local + deployed** (local Godot, the deployed hub, and the itch.io web build after merge). Evidence
root `test-results/349/`, committed on the feature branch; captured output is sanitized: **no call code from a live
call, no GitHub token, no transcript text**.

**Step 0 (red-team W4):** this worktree has no `.godot/` import cache and the plan adds a `class_name`, so run
`godot --headless --path . --import` once before V1 to V3 (and again after adding `CallLink.gd` if V1 reports it
missing). CI imports on its own.

| ID | Criterion | Command or action | Real dependency | Expected | Evidence | Earliest checkpoint | Invalidated by |
| --- | --- | --- | --- | --- | --- | --- | --- |
| V1 | Boot (all) | `godot --headless --path . --quit 2>&1 \| grep -E "SCRIPT ERROR\|Failed to load script"` | none | prints nothing | `test-results/349/boot.txt` | step 1 | any `.gd` change |
| V2 | AC1 (validation), AC3, AC4 (state and keys), AC5, AC6, AC7, AC8 (C1 to C9, N1 to N10, S1 to S5, U1) | `godot --headless --path . -s tests/run.gd` | none | `N passed, 0 failed`, no `SCRIPT ERROR` | `test-results/349/tests.txt` | steps 1 to 4 | `CallLink.gd`, `FeedbackOverlay.gd`, `suite.gd` |
| V3 | AC4 (the six hooks fire at the right moments, H1 to H3) and AC8 (gameplay unchanged when not joined) | `godot --headless --path . -s tools/scenario_runner.gd -- --all` | none (fake link, real Main and Shop scenes) | `N passed, 0 failed`, `call_hooks` among them | `test-results/349/scenarios.txt` | step 5 | `Main.gd`, `Shop.gd`, `FeedbackOverlay.gd`, `scenario_suite.gd` |
| V4 (R1) | Native HTTP reaches the **real hub** and a never-issued code is handled as "not found" (a smoke only: the hub answers this 404 before it reads the body, so it proves nothing about the body) | `godot --headless --path . -s tools/call_probe.gd -- --code=ZZZZZZ --expect=not_found` | deployed hub `hive-hub.fly.dev` | `status=404 action=not_found`, exit 0 | `test-results/349/probe-404.txt` | step 6 | `CallLink.gd`, a hub redeploy of `call-game.ts`/`app.ts` |
| V5 (R2) | AC3 (the body passes the hub's parse: `game`, `version`, `sentAt`, event `at` window and kinds; whole-value survival of state keys is proved by C9, not here, since the hub drops bad values silently), AC6 (200 and 410) end to end on the real hub | the fixture script below (probe `--expect=ok`, then close, then probe `--expect=ended`) | deployed hub, a member GitHub token | first probe `kind=join status=200 action=ok accepted=1` and `kind=scene status=200 accepted=1`; after close `status=410 action=ended` | `test-results/349/probe-live.txt` (statuses only) | step 6 | as V4, plus `call_state()` |
| V6 | AC2 visual: the indicator in the Shop and in Main while joined | inside the same fixture script, before the close: `godot --path . -- --playtest scene=shop call=env name=agent shot=test-results/349/shop-call.png`, and `--playtest scenario=leftover_taper autoplay=1 call=env name=agent shot=test-results/349/main-call.png` (windowed; `call=env` reads `CALL_PROBE_CODE`) | deployed hub, fixture code | PNGs show the red dot, `Call XXXXXX` and Leave, clear of other buttons | the two PNGs (they show the fixture code, which is closed by the end of the script and never belonged to a real call) | step 6 | `FeedbackOverlay.gd` UI code |
| V7 | AC1 to AC7 in a real browser on a real call (human-gated, H1) | below | real Discord recorder, deployed hub, itch.io web build, real GitHub | below | `test-results/349/live.md` (stamps, statuses and offsets only) | after merge and itch deploy | `CallLink.gd`, `FeedbackOverlay.gd`, a hub redeploy |
| V8 | Playtest (testing.md, any UI change) | `godot --path . -- --playtest scene=shop`, open Feedback, check the call section layout, type a bad code (local error), type `ZZZZZZ` (hub 404 "call code not found, check it"), close; play one round | deployed hub | as described, no overlap, no tofu | described in the PR; modal screenshot `test-results/349/modal.png` if taken | step 7 | UI code |
| DoD | CI green; `/wrapup` done (CLAUDE.md paragraph, changelog fragment); version stamped after the PR exists; `Touching` comment posted; the PR body says `Refs #349` (never `Closes`), because V7 runs only after merge and the tracker guide leaves closing to a human, who closes #349 once V7 passes | `.github/workflows/ci.yml`; `tools/game/pf-bump-version.sh <pr>` | GitHub Actions | green | the PR checks | PR | any later commit |

**Fixture for V5 and V6 (agent-run, real dependency).** It runs as **one** bash script invocation (the agent's shell
state does not carry between calls, red-team W6), kept outside the repo (e.g. `$TMPDIR/call349-fixture.sh`, not
committed), shaped as:

```bash
set -u
cd "$REPO_ROOT" || exit 2        # the worktree root, passed in; every godot call uses --path .
HUB=https://hive-hub.fly.dev
ID="match3-349-probe-$(date +%s)"
auth() { printf 'Authorization: GitHub %s\n' "$(gh auth token)"; }   # header via stdin, never argv (M5)
close() { auth | curl -s -o /dev/null -w 'close=%{http_code}\n' -X POST "$HUB/calls/live/$ID/close" -H @-; }
trap close EXIT                                                     # an aborted run still closes the code
OPEN=$(auth | curl -s -w '\n%{http_code}' -X POST "$HUB/calls/live" -H @- -H 'Content-Type: application/json' \
  -d "{\"id\":\"$ID\",\"clientNow\":$(($(date +%s)*1000))}")
STATUS=$(printf '%s' "$OPEN" | tail -n1); echo "open=$STATUS"
[ "$STATUS" = 200 ] || exit 3                                       # 401/403: not a hub member -> BLOCKED
export CALL_PROBE_CODE=$(printf '%s' "$OPEN" | head -n1 | python3 -c 'import json,sys; print(json.load(sys.stdin)["code"])')
godot --headless --path . -s tools/call_probe.gd -- --code=env --expect=ok
godot --path . -- --playtest scene=shop call=env name=agent shot=test-results/349/shop-call.png
godot --path . -- --playtest scenario=leftover_taper autoplay=1 call=env name=agent shot=test-results/349/main-call.png
close; trap - EXIT
godot --headless --path . -s tools/call_probe.gd -- --code=env --expect=ended
```

- The token is read from `gh` into a pipe for each request; it is never echoed, written to a file or put on a command
  line. The code lives only in the script's environment and is never printed (the probe and `PlaytestBoot` print
  `<set>`). Only the script's stdout (statuses) is saved to `probe-live.txt`.
- **Cleanup:** the `close` (or the `EXIT` trap on any abort) answers 200; the last probe then proves 410: its `scene`
  and `join` events start after the close, so the hub answers 410 even within its 3-minute grace. The call never files,
  so no notes issue is created; the hub sweeps the `call_live` row and the probe's events 7 days after opening. The hub
  log records the open and close under the member's login, which is expected.
- **If the token is refused** (open answers 401/403: the `gh` login is not a hub member), V5 and V6 are **BLOCKED**
  with the raw status (red-team W7). Then the PR body says so (it uses `Refs #349` in every case, see DoD), and #349
  stays open until V7 passes; AC3, AC4 and AC6 are claimed only as far as V2 proves them, never as `PASS` against the
  real hub.

**H1 (V7), live call in a browser, human-gated.**
- **Prerequisites:** the PR is merged and `deploy-web.yml` pushed the build to itch.io (or Web export templates
  4.6.2 are installed and the build is exported locally:
  `godot --headless --path . --export-release "Web" build/web/index.html` and served with
  `python3 -m http.server 8080` from `build/web/`); a member runs the claude-hive recorder (`npm run record`) on a
  voice call with a tester who agreed to a test recording.
- **Human actions:**
  1. The start notice shows a call code. The tester opens the game in Chrome, opens Feedback, types a wrong code
     `ZZZZZZ`: expect "call code not found, check it" and no indicator.
  2. Types the real code and a name, Join: the modal shows "In call XXXXXX as <name>", the indicator appears.
  3. Plays a round to its end, buys one thing in the Shop, goes back to the menu (Save & Quit), then presses Leave:
     the indicator goes away.
  4. Joins again, sits idle, and the member stops the recorder: within about 30 s (the liveness poll, PD6) the game
     shows "call ended" and the indicator goes away.
- **Expected:** the private call-notes issue has `[game] <name>:` lines for `join`, `scene` (Shop, StartMenu),
  `round_start`, `round_end result=won|lost score=...`, `buy item=...` and `leave`, at times that match the speech
  around them; the dot and text render (no tofu) in Chrome and Firefox.
- **Post-check and cleanup:** record only the kinds seen, their `[mm:ss]` stamps and any oddity in `live.md`. Decline
  any summary-ask suggestions from the test call in the Decisions panel.

**Candidate evidence from planning** (baseline only, not criterion evidence):
- Godot `4.6.2.stable.official.71f334935` at `/opt/homebrew/bin/godot` (macOS, 2026-12-15). Web export templates not
  installed (`~/Library/Application Support/Godot/export_templates` empty). Invalidated by a Godot or template install.
- Hub contract read at claude-hive `fcf5916` (`call-game.ts`, `app.ts`): the constants and rules in F1. Invalidated by
  a hub change to `call-game.ts` or the game route in `app.ts`.

## 7. Coverage of the contract

| Ticket item | Plan | Proof |
| --- | --- | --- |
| Join field (6-character code) and name field in the Feedback modal; entering the code is consent | PD8 | U1, V8, V7 |
| `● Call ABC123` label with Leave while joined | PD8 (dot drawn, F6) | U1, V6, V7 |
| Stop on 404/410, show "call ended" | PD7 | C6, V5, V7 step 4 |
| Wire format, CORS, 16 KB, 50 events, kind and state rules | PD4, PD6 | C4, C5, C9, V4, V5 |
| Events `join scene round_start round_end boss buy snapshot leave` and state fields | PD4, PD5 | S1 to S5, H1 to H3 (V3), V7 |
| Send every 5 s, at once on `scene` and `round_end` | PD6 | N1 to N3, V7 |
| Answer handling, 200-event queue, 9-minute prune | PD7, PD6 | C3, C6 to C8, N4 to N9, V5 |
| No personal data | PD4, AC7 | C5, C9, S1 |
| `Depends on` claude-hive#554 | deployed (F1) | V4 |
| Touches `FeedbackOverlay.gd`, `Main.gd`, `Shop.gd`, `RunData.gd` | `RunData.gd` not needed (PD1); `CallLink.gd`, `PlaytestBoot.gd`, `tools/call_probe.gd` added | §3 |

## 8. Explicit exclusions

- Screen recording (hub plan Part II, `POST /calls/screen/:code`, the "record the game screen" box, `● REC`): the
  separate D7 ticket.
- Persisting a call across a reload or tab close, and a `leave` on tab close (`sendBeacon`).
- Any hub, recorder or claude-hive change.
- New gameplay scenarios: this adds no gameplay mechanic (the scenario suite is run to prove no change, V3).
- Sending free text, device, browser or IP data.

## 9. Red-team

Required by `docs/agents/planning.md` (the ticket adds networking from the game, and the V5 fixture uses a member's
token).

- **Cycle 1** (fresh reviewer): FAIL, one blocking finding.
  - **B1:** AC5 (send timing) and the stateful handling of AC6's answers had no executable proof, because `CallLink`
    had no fake-transport seam. Revised: PD2's transport seam (`_send`, `_deliver`, `tick()`, `now_ms()`) and suite
    tests N1 to N9.
  - **Warnings folded in:** W1 voucher hook placed before the offer is cleared (PD5); W2 Leave on a one-shot request
    and session counter (PD7); W3 null-scene frames skipped (PD5, S5); W4 import step 0 (§6); W5 no `RunData` in
    `CallLink`, probe split into entry and body (PD2, PD9); W6 the fixture as one script with an `EXIT` trap (§6);
    W7 V4 reworded as a smoke, and the BLOCKED path uses `Refs #349` and keeps the issue open (§6); W8 approval wording
    moved here.
  - **Minor folded in:** M1 int types checked before stringify (C5); M2 snapshot compares base state (PD5, S3); M3
    "Joining..." and indicator only after a 2xx (PD7); M4 "this call is full" on a join with `accepted: 0` (PD7,
    N9); M5 token header via stdin (§6); M6 the code never printed (PD9); M7 the screenshot waits for the first answer
    (PD9); M8 DebugMenu and SettingsScreen in U1; M9 `at` clamped to `sentAt` (PD6, C5).
- **Cycle 2** (a second fresh reviewer): cycle 1's W1, W3 to W7, M1 to M3, M5, M6, M8 and M9 RESOLVED; B1, M4, M7,
  W2 and W8 partly. FAIL on one new blocking finding.
  - **B1:** the six Main/Shop hook lines (AC4) had no pre-merge test. Revised: H1 to H3, a `call_hooks` check in the
    scenario suite (CI) with the fake link injected into the autoload, and the PR uses `Refs #349` so the issue is not
    closed before V7.
  - **Warnings folded in:** W1 the exact `_send`/`_deliver`/`decide` signatures, with the body and `accepted` (PD2);
    W2 `use_call_link` injection and pure `snapshot_due`, so the suite never sends (PD2, PD5, S2, S3); W3 a 30 s empty
    liveness batch so an idle tester learns the call ended (PD6, N10, V7 step 4).
  - **Minor folded in:** M-a `cancel_request()` on leave and stop; M-b the screenshot waits for confirmation; M-c V5
    reworded (state survival is C9's); M-d `leftover_taper` named and the fixture `cd`s to the repo root; M-e a join
    400 stops with a clock message; M-f approval scope stated below; M-g the leave batch carries queued events; M-h
    `call_event` guards a null link.
- **Two-cycle limit reached.** The skill's rule is to stop after two unsuccessful cycles and ask for direction. This
  run is headless and unattended, and its dispatcher asked for the plan to be self-approved and persisted, so the
  cycle-2 revisions above are **not independently reviewed**.

**Approval.** Self-approved for implementation by the unattended `/atlas-plan` run on 2026-12-15, at the dispatcher's
instruction, with the cycle-2 revisions unreviewed. The approval covers the agent running the §6 fixture, which uses
the member's own `gh auth token` to open and close one test call code on the hub under that member's login (the same
credential and route the member's recorder uses). A human may instead ask for a third review cycle before
`/atlas-implement`; nothing in this plan has been written to the tracker.
