## [Austin] Dec 9, 2026 — Feedback button back on (#204)

The in-game Feedback button is on again. Reports go to the hive hub (`POST /feedback/match3`, claude-hive #442, live), which posts them to #match3-bugs and files a needs-triage issue. The name field is capped at the hub's 40 characters. The button moves per scene: in the round it sits above Save & Quit (bottom-right is the Debug Menu button there), and elsewhere it stays bottom-right, 4px narrower so it clears the shop's Start Round button. The toast follows the button. team-memory.md now says feedback goes through the hive.
