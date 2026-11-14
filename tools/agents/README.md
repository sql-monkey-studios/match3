# tools/agents

Account-agnostic helpers for AT mode (rules: `docs/agents/autotriage.md`). Every script sources `pf-env.sh`, which
picks the account from env `PF_ACCOUNT` or `gh api user -q .login` and loads `accounts/<handle>.conf`. Works on macOS,
Linux and Windows (Git Bash). Ported from pickfight's `tools/agents/` (the "pf-" prefix is kept so both hives read the
same); the Discord bridge, reserve accounts and #hive failover were left out. Local state lives in `~/.claude/m3/<handle>/`.

- `accounts/<handle>.conf`: per-account settings (role, timezone, night hours, succession rank); `accounts/_shared.conf` holds shared thresholds and `REPO`.
- `pf-env.sh`: sourced by all; resolves the account, conf, `PF_STATE` dir and helpers (`pf_budget_ok`, `pf_daynight`, `pf_is_triagemaster`, `pf_worker_target`, `pf_beacon`).
- `pf-at-mode.sh`: prints `AT·day`, `AT·night` or `MT`, plus `·TM off` while the ticket-maker is off.
- `pf-ticketmaker.sh [on|off]`: prints or sets the ticket-maker switch (rule 11).
- `pf-triage-watch.sh`: zero-token poller; exits with one line (UNTRIAGED, MYTICKET, PEER_BEACON, IDLE_SLOTS, PEER_QUEUE_LOW, MSG, TM_CHECK_FAIL) when Claude must act.
- `pf-tm-check.sh [--quiet]`: triagemaster self-check (rule 19): PASS / WARN / FAIL per duty, each FAIL with its fix; exit 1 on any FAIL.
- `pf-automerge.sh`: merges green mergeable PRs labelled `review-passed` (rule 12), comments on conflicting ones; leaves conflict-risk PRs to the triagemaster.
- `pf-ship.sh <issue> "<title>" "<body>" [--refs]`: merges main into the worktree branch (CHANGELOG.md / FUTURE_IDEAS.md conflicts keep both sides, anything else needs a human), boot-checks, opens the PR with a Resource Usage section, waits for CI, merges once `review-passed`. `--refs` writes `Refs #N.` instead of `Closes #N.`.
- `pf-atlas.sh`: Atlas bookkeeping (`accept`, `closeout`).
- `pf-rate.sh`: source it to set `PF_RATE` / `PF_WEEK` for PR bodies.
- `pf-watch-peers.sh`: triagemaster watcher for peer activity, stale peers and unowned tickets.
- `statusline-usage.sh`: Claude Code statusLine command (wired in `.claude/settings.json`); also saves the usage snapshot and sends the `USAGE` beacon. Line 3 shows the peer's usage from the inbox.
- `pf-status-refresh.sh`: background cache for status-line lines 2+; run by `statusline-usage.sh`.
- `pf-succession.sh`: computes the current triagemaster from the `USAGE` beacons and writes `$PF_STATE/pf-triagemaster`; `--post` sends `TM <handle> until <reset>` when this account takes over.
- `pf-dupe-check.sh "<keywords>"`: run before filing a ticket; exit 1 means something plausible already exists.
- `pf-changelog-fold.sh`: folds `changelog.d/*.md` fragments into `CHANGELOG.md` (newest first) and deletes them; run in its own small PR. PRs add a fragment instead of editing the changelog, so open PRs never conflict on it.
- `pf-bump-version.sh <pr>`: stamps `RunData.VERSION` as `0.<pr>`; `pf-ship.sh` runs it once the PR exists, so open PRs never conflict on the version line.
- `pf-msg.sh init|send <TYPE> <text>|claim <n>|release <n>|listen|backfill|claimed <n>|heartbeat`: private ntfy channel between the two accounts, a doorbell only (verify on GitHub). **Setup:** run `pf-msg.sh init` on one machine, share the printed topic out of band (never commit it), and on the other machine write the same `PF_MSG_TOPIC=<topic>` line into `~/.claude/m3/<handle>/pf-msg.conf` (optional `PF_MSG_SERVER`, default `https://ntfy.sh`). Use a topic that is NOT pickfight's. Keep the listener alive with `windows/pf-supervise.sh msg` (Windows: `windows/pf-install-task.ps1`).
- `pf-msg-leakcheck.sh [dir]`: exit 1 (`TOPIC LEAK: <files>`) when the channel topic is in tracked files, the staged diff or commits not yet on main; `pf-ship.sh` runs it before every push.
- `pf-usage.sh`: zero-token usage refresh for sessions with no status line (reads 5h/7d utilization with the local Claude login, updates `usage-snapshot.json`, sends the beacon).
- `pf-beacon.sh`: sends this account's usage beacon once (a `USAGE` message on the private channel).
- `pf-hive-join.sh`: the SessionStart hook (`.claude/settings.json`) that joins every Claude session to the hive: reminds the agent to read `docs/agents/team-memory.md`, restarts this machine's dead private-channel supervisor (and on Windows the triage/automerge/beacon supervisors via `windows/pf-start.ps1`), prints a one-line status. Silent on success, always exits 0, runs under a 4 s watchdog. Test: `bash tools/agents/tests/hive-join.sh` (one `stale msg (unix): screen restart` case fails on Windows Git Bash, identically in pickfight).
- `tests/triage-watch-in-progress.sh`: offline test of the triage watcher's ticket-in-progress helpers.
- `windows/`: Task Scheduler install, start/stop/status scripts and the supervisor (see `windows/README.md`).

## Not ported (add later if wanted)

Discord (`pf-discord*.sh`, `pf-hive-failover.sh`, `#hive`/`#change-requests`), reserve accounts (`pf-reserve.sh`), scenario-runner merge helpers (`pf-scenario-merge.sh`), CJK font refresh and the squash helper: pickfight-specific or needing bot tokens the owner has to create. Template: `pickfight/tools/agents/`.
