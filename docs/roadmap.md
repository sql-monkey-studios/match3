# Roadmap

Rewritten 2026-12-31 from the open issues, the grill log (`docs/grill-decisions.md`) and the merge history. It orders the work and settles nothing new: where this file and a grill round disagree, the grill round wins.

The live version is the Roadmap panel on the hive hub. It draws one hex for every issue labelled `epic`, fills it as the sub-issues close, and draws a line for every `Depends on:` in an epic's text. This file explains that chart.

## The flowchart

An arrow means "comes before". Done epics are marked.

```
#205 Playtest and stabilize (done)
 ├─> #206 Economy and pacing
 │    ├─> #129 Board geography (done) ─────────────┐
 │    ├─> #126 Jelly build (done) ──────┐          │
 │    └─> #115 Stone (done)             │          │
 │         ├─> #121 Glass (done) ───────┤          │
 │         ├─> #110 Seeds (done) ───────┤          │
 │         └─> #184 Chain lightning (done) ────────┤
 ├─> #138 Neighbour jokers              │          │
 │    └─> #134 Color builds (done) ─────┤          │
 │                                      v          │
 │                        #549 Upgrade builds ─────┤
 ├─> #298 Frutiger Aero (done)                     │
 │    └─> #210 Presentation and accessibility ─────┤
 ├─> #551 Desktop app, feedback, test calls ───────┤
 └─> #550 Bug fixes and code health                v
                                         #211 Release decision
#212 Idea pool (on its own: nothing waits on it)
```

#206 also leads straight to #211.

## What is left

Almost everything that could be built without a decision or a playtest has shipped.

| Epic | Left | Waits on |
|---|---|---|
| #549 Upgrade builds | #486 boosters for the jelly, color and super builds | a design session with Austin |
| | #289 upgrades unlocked by a specific joker | parked |
| #206 Economy and pacing | #164 buying extra swaps, #145 making swap increases easier to find, #418 the Tight Deadline boss | parked until there is more play data |
| #138 Neighbour jokers | nothing filed; Austin kept it open for more jokers (2026-12-21) | names for the new jokers |
| #210 Presentation and accessibility | #169 art direction, #171 the original soundtrack, #163 the mobile layout, #530 a tutorial | parked; the mobile layout waits for a store launch |
| #550 Bug fixes and code health | #345 the web version losing its graphics context | a repro |
| #551 Desktop app, feedback and recorded test calls | #409 desktop screen recording | seeing it play back from a real test call |
| #211 Release decision | #162 challenge modes | parked until the gameplay is more fleshed out |
| #212 Idea pool | #150 alternate board shapes, #154 a bigger board, #278 active abilities | parked |

## Release

Austin decided on 2026-12-11 to plan a store launch now, rather than stay on itch and the web (on #211). There is no launch plan yet. The old target, June 2027, was set before that decision.

## Dates

The November version of this file spread the build epics from January to May 2027. All of them shipped in December 2026, so those dates are gone and no new ones are set.

## Keeping it current

- **A new ticket** goes under the epic it belongs to as a sub-issue: a bug under #550, an idea nobody has scheduled under #212.
- **A new epic** needs the `epic` label and a `Depends on:` line, or the hub leaves it out of the flowchart.
- **Never put an epic inside another epic:** the hub draws both, so the same work shows twice. That is why the three "Build identity, wave" epics (#207 to #209) were closed on 2026-12-31. Use `Depends on:` instead.
- **Close an epic** when its last sub-issue closes, unless a dev has said to keep it open. Close it before you take its `epic` label off: an open `ready-for-agent` issue without that label is handed to a worker.
- When the chart changes, update this file too.
