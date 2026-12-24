## [Austin] Dec 24, 2026 — A super candy from a seed is never lost (#423)

- Fixed: a seed could turn a candy into a super candy on the very spot where the same match was making its own super, which then overwrote it. The seed now picks another candy.
- Fixed with it: when two seeds hatched together, one's explosion could destroy the super candy the other had just given.
- Tests: `_test_seeds` covers both.
