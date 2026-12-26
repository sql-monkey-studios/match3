# #466 verification (agage-JG, Windows, headless, fresh clone of commit b030c1a)

Boot check (`godot --headless --path . --quit`, grep for SCRIPT ERROR, Failed to load script, Parse Error): nothing matched.

`godot --headless --path . -s tests/run.gd`: `2325 passed, 0 failed` (2309 on main at bff2779)
`godot --headless --path . -s tools/scenario_runner.gd -- --all`: `107 passed, 0 failed, 107 total`

The new isolation checks fail when the per-test restore is wrong:

- restore disabled: `FAIL  isolation: what one test does to RunData is gone before the next`
- shallow snapshot: `FAIL  isolation: what a test changes inside a list or a dictionary is put back`

Shuffle rolls: boards and the next `randi()` were compared before and after for 13 cases x 100 seeds (identical);
six of them are pinned in `_test_shuffle_same_rolls`.

Not done: no windowed manual playtest (no behaviour change intended; the scenarios play the real Main scene).
