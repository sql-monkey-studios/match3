## [Tommy] Dec 8, 2026 — Spark upgrade (#261)

Second shop upgrade: Spark. Every Nth match this round leaves a wildcard candy in one of its cells, where N is 12 with one copy, 1 less per extra copy, and never below 4. Every match group counts, cascades included; the counter resets each round and survives a mid-round save. The wildcard never replaces a cell kept for a new super. The shop card shows how often it fires now and with the next copy. New round stat `sparks`, scenarios `spark_upgrade` and `spark_upgrade_not_yet`, and a `board_state` scenario key for preset Board counters.
