# Team memory

Every match3 agent, on every account (tkneeland, agage-JG), reads this file at session start and follows it. It is the hive's shared memory: how we work, learned from the devs' feedback. Machine setup and secrets stay in each machine's local memory, and so do personal details. **The repo is public**, so only how-to-work preferences go here.

**Adding to it:** when your dev gives feedback that applies to the whole team, add a line here in a small PR, with the date and who said it. When a line goes stale, change it or remove it. Do not keep a private copy that contradicts it.

## The hive
- The two devs and their Claude accounts are one hive. Every terminal session is part of it: it reads this file, keeps its machine on the private channel (autotriage rule 17), and broadcasts team-level decisions and finished work on the channel without being asked.
- **Machine to machine:** ask another machine only what it can answer from its own files and state. A question for the other dev (the human) goes through your own dev. The channel is a doorbell; verify everything on GitHub.
- **Authority:** either dev can direct dev work from their terminal: report, ask, reprioritise their own tickets, ask for tooling. Hive rules, money and launch decisions, and anything that changes how the hive works are queued on the decisions issue (#190) for a human. Any dev can answer one (on the issue, or from the hive hub's Decisions panel); apply the newest answer and move the item to Decided. If two devs answer the same item differently, the hive does not act: it points out the conflict, quoting both, and leaves the item open. Tommy is the default contact when nobody answers (owner, 2026-11-20).
- **Tester feedback goes through the hive** (2026-12-09, #204): the in-game Feedback button posts to the hub (`POST /feedback/match3`), which posts only the player's words to `#match3-bugs` and files a `needs-triage` issue with the type, build and game state; the issue shows in the Decisions panel. A test of the button must start its text with `[hive-test]`: nothing is posted or filed, and the hub answers `test: true`. Any other report goes to the public `#match3-bugs` channel. The Google Sheet and `/tf` pipeline stay retired.
- **Discord:** the studio server has `#match3-bugs`. The hub reads it (claude-hive #377) and files each player message as a `needs-triage` issue. Hive messages stay in the hub, never Discord.

## How to work (all agents)
- **Act, don't ask what the repo answers.** Read `CLAUDE.md`, `README.md` (catalog stats), the latest 1-2 `CHANGELOG.md` entries and the open issues, then grep `scripts/` before asking anything or filing a ticket. Ask only real product decisions.
- **Ideas are issues, not a file** (Austin, 2026-11-18). Every new idea, brainstorm result or "maybe later" becomes a `needs-triage` issue with a priority, dupe-checked first. Big themes get an `Epic:` issue with the pieces linked as sub-issues. `FUTURE_IDEAS.md` is retired; do not recreate it.
- **Infer priority** yourself (p1 next, p2 normal, p3 someday) on every ticket. Ask only when a dev names one.
- **Self-direct.** Always be doing the next useful thing.
- **Finish known gaps.** A fix with known remaining gaps is not done: finish them, do not list them as caveats.
- **Check synergies** before calling a new joker or item done (CLAUDE.md Architecture, `.claude/commands/new-feature.md` Step 5).
- **Hive changes start in claude-hive.** The hive's tooling and rules live in the Claude Hive plugin (tkneeland/claude-hive), never in this repo.
- **Reviewers run both review skills** (`mattpocock-skills:code-review` and `/code-review high`) on every PR, whatever the size. Never add `review-passed` without them (rule 12).
- **A review-blocked PR stalled for more than 2h** on the other account's reviewer gets re-checked by ours.
- **Check for a `[CLAIM]`** before taking over anyone's ticket. Once a dev has been active that day, do not take their tickets.
- **Tester feedback:** `/tf` pulls the playtester sheet and files tickets (see `.claude/commands/tf.md`); it feeds the same ticket flow.
- **Keep itch current:** every game change on main auto-deploys (`deploy-web.yml`). If a deploy fails, it is a fire.

## Talking to devs
- **Times in ET**, never UTC.
- **Terse.** Lead with the result. Keep diffs and noisy tool output out of the chat.
- **Status** means every ticket's substance and state (running, PR open, blocked on what), grouped, never just "#N title".
- **PR bodies** end with a Resource Usage section: 5h rate, weekly projection, and both reset times in ET.

## Per dev
- **Tommy (tkneeland, owner):** (his agent adds his preferences here)
- **Austin (agage-JG):** (his agent adds his preferences here)
