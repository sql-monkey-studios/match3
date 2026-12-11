# Frutiger Aero presentation overhaul (draft plan)

Status: **draft, not approved; on hold (see #298).** Written 2026-12-09 at Austin's request. Answers the
open art-direction question in #169 and would sit under the presentation epic #210.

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

## Phases

Each phase is one ticket under #210, shippable on its own, verified with
`PlaytestBoot` `shot=` screenshots (before/after PNGs in the PR) plus the
usual boot check, headless tests and scenarios.

| # | Phase | Scope | Touches | Size |
|---|---|---|---|---|
| 0 | **Look-dev prototype** | A static mockup of the in-round screen and the shop in the Aero style (HTML or a throwaway Godot scene) for Tommy and Austin to react to. Settles D1-D5. No game code. | nothing in `scripts/` | S |
| 1 | **Theme foundation** | Add `aero_theme.tres`, palette module, font. Replace inline overrides in all scenes and scripts with theme variations. The game may look only slightly different afterwards; the point is that every colour has one home. | every `.tscn`, `GameUI`, `StartMenu`, `Shop`, `Main`, `DebugMenu`, `JokerHud`, ... | L, **conflict-risk** |
| 2 | **Backdrop + glass** | `AeroBackdrop` scene in every screen; frosted glass panels for HUD columns, tooltips, result overlay; tinted glass board well with soft inner shadow behind the 576×576 board. | scenes, `GameUI`, new `scripts/AeroBackdrop.gd` + shader | M |
| 3 | **Glossy candies** | Gloss pass in `Tile._draw` for all 6 shapes and every special; candy palette retune; regenerate HUD SVGs; selection ring and idle hint restyled to match. | `Tile.gd`, `GameUI.shape_color_hex`, `assets/icons/candies/*` , `ColorSenseOverlay.gd` | M |
| 4 | **Widgets** | Gel buttons (primary lime, secondary aqua/silver), shop cards as glass with rarity glow rim, joker slots as glass bubbles, RoundIntro cards, Settings screen. | `Shop`, `JokerHud`, `RoundIntro`, `SettingsScreen`, theme | M |
| 5 | **Juice** | Pop bubbles, super sparkle, gold shine, score popups, button/card hover tweens. Respect a "reduce motion" toggle in `Settings`. | `Board.gd` (pop sites only), new FX scene, `Settings` | M |
| 6 | **Title screen** | A proper hero StartMenu: logo, glossy title, backdrop at its showiest. | `StartMenu` | S |
| - | **SFX (separate)** | Bubble/glass/chime sound set + bus + volume in Settings. | new `Audio` autoload | M |

Order: 0 → 1 → (2, 3 in parallel) → 4 → 5 → 6. Phase 1 is the only one
that touches nearly every UI file, so it should land in one go while Tommy
isn't mid-edit on scenes.

## Decisions needed (Tommy + Austin)

- **D1. Light or dark Aero?** Leaning **both** (Austin, 2026-12-09): bright
  daytime Aero by default plus a dark mode that becomes "Aero night" (deep
  navy-to-teal sky, stars, aurora ribbons, moon glow, glowing bubbles and
  fireflies, cyan rim on the board well). A Day / Night (maybe "follow the
  clock") toggle in `Settings`. Costs: every palette token needs a night
  value, so Phase 1's palette module must be mood-keyed from the start, and
  the backdrop (Phase 2) gets a night layer. Mockup: both moods side by side.
- **D2. Procedural or painted candies?** Gloss pass in code now (no art
  dependency) vs Tommy paints sprite candies. Recommendation: code first,
  sprites can replace it later behind the same API.
- **D3. Hexagon colour.** Grey → lime green? (Needs a colorblind check
  against cyan and yellow; the shapes still carry it.)
- **D4. Font.** Selawik vs Nunito vs Varela Round.
- **D5. Timing.** The #210 decision was to wait until the build waves are
  done. Do we still wait, or pull Phase 0 (and maybe 1) forward now?

## Risks

- **Readability on a bright background.** Mitigated by the dark board
  well and navy text on glass; verify every screen with `shot=` PNGs.
- **Web performance.** No screen-reading shaders; particles capped; test
  the web export after Phase 2 and Phase 5.
- **Merge conflicts.** Phase 1 rewrites most scenes; flag `conflict-risk`
  and coordinate per `docs/agents/collaboration.md`.
- **Glyphs.** New decorative text must stay inside Latin-1 (web tofu).
- **Scope creep.** Keep each phase to its row; art polish beyond it goes
  to new issues.
