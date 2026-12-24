# Roadmap

Written 2026-11-25 from the grill log (`docs/grill-decisions.md`, rounds 1-4), the open issues and the merge history. It orders the work and settles nothing new: where this file and a grill round disagree, the grill round wins. Each milestone below is an `epic` issue whose sub-issues are its tickets, chained with `Depends on:` lines, so the hive hub draws the same tree. Open questions are on the decisions issue #190.

## Where match3 stands (2026-11-25)

- **Content:** 52 jokers, 43 items, 23 vouchers, 10 bosses, 12 win conditions (README content stats).
- **Shipping:** every merge to `main` deploys to itch.io (`deploy-web.yml`, green since #81 was fixed).
- **Untested:** the Nov 14 batch (11 PRs, including the save system, the win-condition table and the balance pass) has never been played. `docs/playtest-2026-11-14.md` has 0 of 45 boxes ticked.
- **Feedback loop:** live since 2026-12-09 (#204). The in-game Feedback button posts to the hive hub, which posts to `#match3-bugs` and files a `needs-triage` issue.
- **Stalled:** no game-code PR has merged since Nov 16; the work since then was hive tooling. 70 of the 72 open issues sit in `needs-triage`, so the hive has nothing approved to work on.
- **Priority:** match3 is third in the studio's project order (derelict, pickfight, match3), so it gets hive time after the other two.

## How the dates were set

When match3 has the hive's attention, work lands fast: 13 PRs merged on Nov 14 alone, from tickets that were already planned and approved. Most weeks it gets little of that attention. The targets assume roughly one focused hive day a week on match3, about 3 to 6 game PRs, plus a playtest after each epic. A build-identity epic is 3 to 5 tickets plus tuning, so about two to three weeks each. If match3 gets more time, the dates move up; if pickfight's Steam work takes the hive, they slide.

## Milestones

### 1. Playtest and stabilize the November merges: #205

**Target:** Dec 1-12 2026. **Blocked by:** nothing.

Play the build that is already on itch before adding anything. Work through the Nov 14 checklist and the full-catalog pass (#165), fix what breaks, fix #173, add the Settings page (#159) and restore tester feedback (#204). Triage this roadmap's tickets to `ready-for-agent` so the hive has work.

### 2. Economy and pacing: #206

**Target:** Dec 14 2026 - Jan 9 2027. **Blocked by:** milestone 1.

Gold piles up and joker slots fill by ante 2 (Austin's May note). Run the economy grill (#84) and split it into tickets, with #164 and #145. Calibrate the alt win-condition targets from round stats (#99; grill round 2, Q19 "STATS FIRST"). This comes before the build epics because several of their jokers pay gold (#114, #119, #128).

### 3. Build identity, wave 1, no new tile types: #207

**Target:** Jan 12 - Feb 13 2027. **Blocked by:** milestone 2.

Neighbour jokers (#138), board geography (#129) and the jelly build (#126). They reuse the board as it is, so they are the cheapest way to test the build-identity rules from grill round 3 (Q24-Q29).

### 4. Build identity, wave 2, new tile types: #208

**Target:** Feb 16 - Apr 10 2027. **Blocked by:** milestone 3.

Stone (#115), then glass (#121), then seeds (#110). They share one special-tile and cell-layer foundation that the matcher, gravity, the idle hint, the deadlock resolver and the save must all respect, so it is built once with stone. Glass comes after stone because its shards crack stone and water seeds (Q32).

### 5. Build identity, wave 3, color and chain lightning: #209

**Target:** Apr 13 - May 22 2027. **Blocked by:** milestone 4.

Color builds (#134) need per-instance joker data and a save migration, plus Mirror from wave 1. Chain lightning (#184) needs the pops-per-swap cap from #190 and wave 2's rule that bolts skip special tiles (Q41).

### 6. Presentation and accessibility: #210

**Target:** Jan - May 2027, alongside milestones 3-5. **Blocked by:** milestone 1.

Art direction (#169), the soundtrack (#171, #170), colorblind shapes (#168), the mobile layout (#163), drag-to-swap (#160), the hint underline (#166) and the stats overlay (#167). Art and music are human work; the UI tickets fill gaps between build epics.

### 7. Release decision: #211

**Target:** June 2027. **Blocked by:** milestones 5 and 6.

Who match3 is for (itch testers or a store launch), monetization (#172) and replayability (#162 challenge modes). It waits until after pickfight's Steam Next Fest demo in June 2027.

### Idea pool: #212

No target. The remaining ideas from `FUTURE_IDEAS.md` (#142-#158, #161). Pull one into a milestone when it fits. Closed "Scrapped idea" issues (#174-#182) stay closed.

## Open decisions that gate milestones

All on #190:
- Economy direction (#84) gates milestone 2.
- The alt win-condition target table (#83, #99) gates milestone 2.
- The shared mult cap for Glassblower and the geography jokers (#124, #129) gates milestones 3 and 4.
- What a seed's joker hatch does when the slots are full (#111) gates milestone 4.
- The chain-lightning pops-per-swap cap (#185) gates milestone 5.
- A name for the legendary super-swap joker (#149, idea pool).

## Keeping it current

When a milestone closes, or its target moves by more than two weeks, update its epic and this file in the same PR. New tickets go under the milestone they belong to (or the idea pool) as sub-issues, so the hub's tree stays complete.
