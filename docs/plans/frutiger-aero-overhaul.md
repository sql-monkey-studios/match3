# Frutiger Aero presentation overhaul (draft plan)

Status: **active (epic #298).** Written 2026-12-09 at Austin's request, taken off hold by Austin on
2026-12-22 (this replaces the 2026-12-09 "wait until the build waves are done" answer on #210 for this
epic only). Answers the art-direction question in #169. "Execution" below is the current plan; where it
differs from the older sections, it wins.

## Why

The game plays well but looks like a debug build: flat shapes on a flat
navy background, default Godot font, grey rectangle buttons, no sound.
Tommy and Austin always meant it to feel **Frutiger Aero**: the mid-2000s
look of glossy gel buttons, frosted glass, sky and water, bubbles, lens
flares, chrome and lime-green, everything clean, bright and a little
optimistic. Candy fits that look well: glossy candy is already a
wet, shiny, translucent object.

## Where we are today (2026-12-09)

Measured from the code and from `--playtest ... shot=` screenshots of Main
and Shop:

| Area | Today |
|---|---|
| Theme | No global `Theme` resource. About 200 `theme_override_*` lines in `Main.tscn` / `Shop.tscn` / `RoundIntro.tscn` / `StartMenu.tscn` and about 150 `add_theme_*` calls in scripts (`DebugMenu`, `StartMenu`, `Shop`, `GameUI`, ...). Every colour is a hand-typed literal. |
| Background | One flat `ColorRect` (`0.12, 0.13, 0.18`). No board frame. |
| Candies | `Tile._draw` draws flat filled primitives (circle, square, triangle, diamond, cross, hexagon). Specials (super glow, wildcard wedges, stone, bomb, cotton candy, charged spark) are also flat `draw_*` calls. HUD icons are 6 flat SVGs in `assets/icons/candies/`. |
| Panels / cards | `StyleBoxFlat`, dark fill, 2px rarity border (`GameUI.apply_rarity_border`, `make_panel_opaque`). |
| Font | Godot's bundled default. |
| Motion / FX | Tile tweens, pulsing glows, the lightning overlay. No particles, no score popups. |
| Audio | None at all. |
| Renderer | `gl_compatibility` (required for the web build). |

Good news: the shapes are already distinct per colour, so #168 (colorblind
shapes) is mostly satisfied and the overhaul must keep it that way.

## Design pillars

1. **Sky, water, glass.** A bright sky-to-aqua gradient world with soft
   bokeh, bubbles and a hint of grass/water horizon behind everything.
2. **Glossy everything.** Every interactive thing has a top specular
   highlight, a soft gradient body and a gentle drop shadow: candies,
   buttons, joker slots, cards.
3. **Frosted glass containers.** Panels are translucent white/aqua glass
   with a bright 1px rim and rounded corners, not dark boxes.
4. **Readable first.** The board sits in a darker, tinted glass "well" so
   candies keep their contrast; text on glass is dark navy, text on the
   sky has a soft shadow. Gameplay legibility beats mood.
5. **Calm motion.** Slow drifting bubbles, ease-out-back pops, sparkles on
   big moments. Nothing that competes with the cascade itself.

### Starting palette (to be tuned in the prototype)

| Role | Colour |
|---|---|
| Sky top / bottom | `#5ec8f2` → `#d9f4ff` |
| Aqua accent | `#1fb5d6` |
| Lime accent (primary CTA) | `#7ed321` → `#3fa013` |
| Glass fill | white at 35-55% |
| Glass rim | white at 85% |
| Text on glass | `#0d2b45` |
| Text on sky | white + `#0d2b45` shadow |
| Gold | `#f5b81c` (keep, add gloss) |
| Rarity | common silver, uncommon aqua, rare gold, negative `#c87df0` (keep) |

Candy colours need a retune for a bright background: the light-grey
hexagon and the pale yellow cross disappear against `#d9f4ff`. Inside the
dark board well they still read, but icons in the HUD and shop sit on
glass. Proposal: hexagon becomes **lime green** (very Aero), and every
candy gets a darker same-hue outline. Decision D3 below.

## Technical approach (Godot 4.6, web-safe)

- **One global theme.** `assets/theme/aero_theme.tres`, set as
  `gui/theme/custom` in `project.godot`, with type variations
  (`PrimaryButton`, `GhostButton`, `GlassPanel`, `CardPanel`, `HudTitle`,
  `HudValue`, ...). Scenes use variations instead of per-node overrides.
- **One palette module.** Grow `GameUI` (or a sibling `AeroStyle.gd`,
  `class_name`, static) to hold the palette constants and stylebox
  factories, so `rarity_color`, `apply_rarity_border` and
  `make_panel_opaque` keep their call sites and just return the new look.
- **Gloss via 9-slice textures, not shaders.** `StyleBoxFlat` cannot do a
  gradient. Gel buttons and glass panels become `StyleBoxTexture` with
  small 9-slice SVG/PNGs (gradient body + highlight band + rim). Cheap,
  web-safe, and easy for Tommy to repaint later.
- **Fake frosted glass.** Real backdrop blur needs a screen-texture shader
  (costly on web). The backdrop is mostly static, so ship a pre-blurred
  copy of it and let glass panels sample that (or just use translucent
  fill over soft bokeh). Revisit real blur only if it looks wrong.
- **Animated backdrop.** One shared `AeroBackdrop` scene (sky gradient
  shader + a few drifting bubble/bokeh sprites + optional slow light
  rays), instanced by StartMenu, Main, Shop, RoundIntro, SettingsScreen.
  One `CanvasItem` shader, no screen reads.
- **Glossy candies, procedurally first.** Keep `Tile._draw` per shape but
  add a gloss pass: vertex-coloured gradient body (`draw_polygon` with
  per-vertex colours), a white specular ellipse clipped to the upper
  third, a darker rim, a soft shadow offset down-right. Specials get the
  same treatment (super = halo + lens-flare star, wildcard = iridescent
  soap bubble, stone = polished marble, bomb = glossy black orb with
  chrome fuse cap, cotton candy = frosted cloud). Regenerate the 6 HUD
  SVGs to match. If Tommy later paints sprites, `Tile` switches to
  textures behind the same API.
- **Font.** Frutiger and Segoe UI can't be shipped. Candidates under the
  OFL: **Selawik** (Microsoft's open Segoe-metric font), **Nunito**,
  **Varela Round**. Must cover Latin-1 (web glyph rule in `CLAUDE.md`).
- **FX.** `CPUParticles2D` (safest on Compatibility/web) for bubble bursts
  on pops, sparkle on supers, coin shine on gold gain. A floating score
  popup per wave. Tweens with `TRANS_BACK` on buttons and cards.
- **Audio.** Out of this plan's core, but Aero without sound feels half
  done: a small SFX set (bubble pop, glass clink, chime on cascade, soft
  whoosh) is its own ticket next to #171 / #170.

## Execution (2026-12-22)

One rule drives the order: **a screen changes its backdrop and its text colours in the same PR.** Today's
light text is unreadable on a bright sky, and dark text is unreadable on today's navy. So the shared
pieces land first without changing any screen, then screens convert one at a time. Main is playable and
deployable after every PR; a mix of old and new screens in between is accepted.

| # | Ticket | Scope | Touches | Needs |
|---|---|---|---|---|
| 1 | **Theme foundation** | `AeroStyle` palette (day and night value for every token), stylebox factories, project theme with opt-in type variations, Nunito, saved mood preference (no toggle shown yet). Playtest screenshots of every screen in either mood. Only the font changes on existing screens. | new `scripts/AeroStyle.gd`, `scripts/AeroTheme.gd`, `assets/theme/`, `assets/fonts/`; `project.godot`, `Settings.gd`, `PlaytestBoot.gd` and its hooks, tests | - |
| 2 | **Glossy candies** | Gloss pass for the 6 shapes and every special, palette retune, HUD SVGs, `shape_color_hex` | `Tile.gd`, `GameUI.gd`, `assets/icons/candies/`, `tests/suite.gd` (pins the hex values) | 1 |
| 3 | **Backdrop, Settings and title screen** | `AeroBackdrop` (sky, hills, bubbles, night layer); first two screens converted; Day / Night toggle shown; glossary modal, opt-in per caller | new `AeroBackdrop`, `SettingsScreen.gd`, `StartMenu.gd`, `GameUI.gd` | 1 |
| 4 | **Round screen** | `Main` and `RoundIntro`: backdrop, glass HUD, board well, joker slots, tooltips, result overlay, joker / colour / Joker Wax pickers, inline HUD text colours | `Main.tscn`, `Main.gd`, `RoundIntro.*`, `JokerHud.gd`, `JokerPicker.gd`, `ShapeColorPicker.gd`, `FeedbackOverlay.gd`, `GameUI.gd`, `RunData.gd` (HUD text), `tests/suite.gd`: conflict-risk | 2, 3 |
| 5 | **Shop** | Backdrop, glass cards with rarity rim, gel buttons, upgrade row | `Shop.tscn`, `Shop.gd`, `GameUI.gd`: conflict-risk | 4, and #143 merged |
| 6 | **Juice** | Bubble pops, super sparkle, gold shine, score popups, hover tweens, reduce-motion setting | `Board.gd` pop sites, new FX scene, `Settings.gd`: conflict-risk | 4, 5 |

SFX stays separate, next to #171 / #170. `DebugMenu` was out of scope here (dev only) and came later in #378. Each PR carries before/after `shot=` PNGs in day and night.

### How the theme works

- `assets/theme/aero_theme.tres` is the project theme (`gui/theme/custom`). It is the only theme that
  reaches controls under a `CanvasLayer`: a theme set on the root window does not pass through a
  non-Control parent.
- `AeroStyle` (static, `class_name`) owns the tokens and the stylebox factories. `AeroTheme` (autoload)
  writes the current mood's values into the project theme's **type variations** (`GlassPanel`,
  `PrimaryButton`, `SecondaryButton`, `QuietButton`, `HudTitle`, `HudValue`, ...) at boot and when the
  mood changes. The base `Label` / `Button` / `Panel` types are left alone, so a screen changes only when
  it opts in with `theme_type_variation`.
- A variation must not use a built-in class name (`MenuButton` is refused with only an `ERROR`, which CI
  does not grep for); a test checks that every variation registered.
- Gel gradients come from small images generated in code and used as 9-slice `StyleBoxTexture`. They are
  for buttons and plain panels only. Rarity and Negative rims stay `StyleBoxFlat`, because
  `GameUI.apply_rarity_border` / `paint_negative_border` need one. Tooltips, the boss popup and the
  result overlay stay fully opaque (Austin's playtests, 2026-12-08).
- Fonts: the variable Nunito file is pinned to a normal and a bold weight with `FontVariation`, and
  `RichTextLabel` gets its bold and italics fonts explicitly; with only a default font, `[b]` stops being
  bold. Text drawn with `ThemeDB.fallback_font` (bomb timer, jelly and seed badges) keeps the engine
  font until ticket 2 or 4 redraws it.
- Inline BBCode colours do not follow the theme; a converted screen takes them from `AeroStyle` tokens.

### Rules for the screen tickets

- **Shared helpers are opt-in per caller.** `GameUI` and `JokerHud` styling is used by several screens;
  the new look is a separate function or argument, so an unconverted screen keeps its old look. Ticket 4
  includes a Shop check with a joker tooltip open.
- **Draw order.** The backdrop is a `CanvasLayer` with a negative layer. Board overlays (jelly, seeds,
  hot cells, line marks) use `z_index = -1`, so the board well sits at `z_index <= -2`. Ticket 4 checks a
  jelly scenario and `hot_cells_pile_up` by screenshot.
- **Screenshots.** `--playtest scene=menu|settings|intro|shop|main shot=<png> mood=day|night`; the mood
  key never writes the player's settings.

## Decisions

- **D1. Mood:** day by default, plain Day / Night toggle in Settings. No clock-following.
- **D2. Candies:** drawn in code now; painted sprites can replace them later behind the same `Tile` API.
- **D3. Hexagon:** lime green `#56b52a`, with orange moved to `#ee7410` (#365). The mockup's `#7ed321` reads as orange under deuteranopia. The test suite checks every pair.
- **D4. Font:** Nunito (OFL, Latin-1 covered).
- **D5. Timing:** started 2026-12-22.

## Risks

- **Readability on a bright background.** Mitigated by the dark board
  well and navy text on glass; verify every screen with `shot=` PNGs.
- **Web performance.** No screen-reading shaders; particles capped; test
  the web export after tickets 3 and 6.
- **Merge conflicts.** Tickets 4 to 6 edit hot files; flag `conflict-risk`
  and coordinate per `docs/agents/collaboration.md`.
- **Glyphs.** New decorative text must stay inside Latin-1 (web tofu).
- **Scope creep.** Keep each phase to its row; art polish beyond it goes
  to new issues.

**Added later (#378):** the Feedback window, its call and recording strips, the playtest note and the Debug Menu. #367 had left them in the old dark look.
