## [Sam] Dec 25, 2026 — One set of retry rules for calls and screen recording (#473)

- No change in behaviour. `CallScreen.gd` had its own copy of the rules `CallLink.gd` uses when the hive hub answers: when to try again, how long to wait, when to give up. They now live once in `CallLink.decide_common`, and each script adds only its own special cases.
- `test-results/473/answers_dump.gd` writes down both scripts' decision for every possible answer, so a later change can be compared exactly.
- Third piece of #473. The other pieces come in their own PRs.
