# #464 test and tool scripts left out of the exports

Commit 14c7c33 against base 64f1d1a, Godot 4.6.2 on Windows. The desktop builds here lack the call recorder add-on.

## Sizes in bytes

| Preset | Measured | Before | After | Smaller by |
|---|---|---|---|---|
| Web | index.pck | 1,167,316 | 769,280 | 398,036 (34.1%) |
| Web | whole folder | 39,223,918 | 38,825,881 | 398,037 (1.0%) |
| Windows | Match 3.exe | 105,700,832 | 105,302,800 | 398,032 (0.38%) |
| macOS | Match 3.zip | 63,731,222 | 63,338,676 | 392,546 (0.62%) |

## Files in each pack (PCK file table)

    before  web / windows / mac: 170 files, 26 under tests/ or tools/, 396102 bytes
    after   web / windows / mac: 144 files,  0 under tests/ or tools/
    non-test entries removed or added: 0

## The builds start

- Web: served locally, headless Chrome; start menu drawn (web-export-starts/start-menu.png), no script errors or load failures.
- Windows: `Match 3.exe --headless --quit-after 120`, exit 0, no errors. The first launch was refused by this machine's
  Windows Code Integrity policy (unsigned exe); the same command then ran.
- macOS app: BLOCKED, this machine cannot run a Mac app. In its place its pck was started with the Windows Godot (`--main-pack`), exit 0, no errors.
