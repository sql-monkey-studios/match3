## [Sam] 2026-12-13 — Lightning build upgrades cost more (#323)

- Lightning, Long Bolt and Overcharge now start at 45g (was 30g); Forked Bolt starts at 90g because it doubles chain-lightning output. Each extra copy still costs 50% more. Blast, Spark and the Hot Cells upgrades are unchanged.
- New optional `base_cost` on an `Upgrades` catalog entry and `Upgrades.cost_of(id, owned)`; `RunData.upgrade_cost` uses it, so the shop shows the new prices.
