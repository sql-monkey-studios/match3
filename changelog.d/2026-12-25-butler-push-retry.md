## [Austin] Dec 25, 2026 — Publishing retries while itch.io is busy (#527)

- The itch.io publish step now waits and tries again when itch.io says the channel's latest build is still processing: up to 10 tries, 60 seconds apart. Any other error still fails at once.
- Publishing from main queues per channel, one job at a time, so a waiting older build does not overtake a newer one.
- `tools/butler_push_test.sh` checks the retry against a fake butler, and CI runs it.
