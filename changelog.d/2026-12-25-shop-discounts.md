## [Sam] Dec 25, 2026 — One copy of the shop's voucher discounts (#473)

- No change in prices. The Shape Library and Bargain Hunter discounts were written twice in `Shop.gd`: once for offers the shop rolls, once for offers that come back from a save. Both now use `Shop._apply_voucher_discounts`, so a new discount goes in one place.
- New test: the discounted prices themselves, and that an offer costs the same rolled and restored. Nothing covered Shape Library before.
- `test-results/473/prices_dump.gd` writes down every offer the shop can make under each mix of the vouchers, so a later change can be compared exactly.
- Fifth piece of #473. The goal labels in `Main.tscn` are left.
