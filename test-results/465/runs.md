# #465 scenario runner: waits and expect keys

Commit 75f1dff against base 64f1d1a, Windows, Godot 4.6.2.

## Full run (`godot --headless --path . -s tools/scenario_runner.gd -- --all`), after import, one at a time

| | Run 1 | Run 2 | Checks |
|---|---|---|---|
| Before (64f1d1a) | 51.9 s | 52.4 s | 105 |
| After | 44.7 s | 44.3 s | 105 |

Same check names and results on both sides.

## Final checks

    tests/run.gd        exit 0   2257 passed, 0 failed
    --all               exit 0   105 passed, 0 failed, 105 total
    --all --call-hooks  exit 0   105 passed, 0 failed, 105 total
    --quit | grep -E "SCRIPT ERROR|Failed to load script|Parse Error"   no output

## Deliberate mistakes (reverted afterwards)

Three waits broken, `--call-hooks`, exit 1:

    FAIL  call_hooks  - gave up after 2000 frames waiting for the round_start call event on a boss round
    FAIL  play_on     - gave up after 2000 frames waiting for the board to settle
    FAIL  round_flow  - gave up after 2000 frames waiting for a press on Shop.tscn to open another screen
    20 passed, 3 failed, 23 total

Board-start wait that cannot finish, exit 1:

    FAIL  mirror_row_clearer
          - gave up after 2000 frames waiting for the board to be idle for 5 frames as the round opens
    0 passed, 1 failed, 1 total

Misspelt keys added to `charge_rate_start`, exit 1 (the same edit on the base passes):

    FAIL  charge_rate_start
          - unknown key 'chraged_start_max' in expect: want <stat>_min or <stat>_max, ...
          - unknown key 'big_pop' in expect: ...
    0 passed, 1 failed, 1 total

## The 13.8 s wait

It was already gone on the base (#415, 4f184d1, added the `board.closed` exit). The Color Convert wait in
`play_on` takes 3 frames on base and branch. Putting the old condition back makes `play_on` fail.
