## [Sam] Dec 25, 2026 - One goal label instead of eleven (#473)

- No visible change. `Main.tscn` had eleven copies of the goal line on top of each other, one per win condition, with ten always hidden. There is now one, `UI/GoalLabel`, and `Main._refresh_goal_label` fills it for the round's goal.
- A new win condition no longer needs a label in the scene: `hud_node` is gone from `RunData.WIN_CONDITIONS`. An entry can set `hud_font_size` when its text must be smaller, as Rainbow does.
- The `objective_tooltips` check now also makes sure that exactly one goal line shows, for every goal.
- `test-results/473/goals_dump.gd` writes down (and pictures) the goal panel for every goal, so a later change can be compared.
- Last piece of #473.
