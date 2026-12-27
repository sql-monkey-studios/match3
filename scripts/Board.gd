extends Node2D
class_name Board

# Emitted every time tiles resolve into a match and score increases.
signal score_changed(new_score: int)
# Emitted once per valid swap (after cascade fully resolves). Reverted swaps do NOT emit this.
signal move_made
# A swap was accepted and is about to resolve; reverted swaps emit it too.
signal swap_started
# Emitted when the board is shuffled due to no valid moves existing.
signal board_shuffled
# Emitted whenever a joker effect changes the player's remaining moves.
# Positive count = bonus moves refunded (Move Refund, Move Surge, Lucky Refund,
# High Roller, Trickle, Free Lookahead). Negative count = extra moves charged
# (Free Swap armed + matchless swap → charges 1 extra). Main listens and adds
# the count to moves_remaining.
signal move_refunded(count: int)
# Emitted when the mouse enters / leaves a super candy tile, for tooltip UI.
# Main listens and positions a floating tooltip near the tile, clamped to screen.
signal super_candy_hovered(tile: Tile, tile_global_position: Vector2)
signal super_candy_unhovered
# Emitted once per cascade wave with the count of scored tiles per type.
# Main uses this to track color-collection win condition progress.
signal tiles_scored(type_counts: Dictionary)
# Emitted after a Cherry Pick action fully resolves (pop + gravity + cascade).
# Main listens to save mid-round and refresh the HUD.
signal cherry_pick_used
# Same purpose as cherry_pick_used but for the Super Cherry Pick item.
signal super_cherry_pick_used
# Emitted after a Barrel Roll action fully resolves.
signal barrel_roll_used
# Chromatic Bomb / Re-shuffle: emitted after each consumable's
# effect fully resolves. Main listens to refresh the HUD and persist mid-round.
signal chromatic_bomb_used
signal reshuffle_used
# Wildcard Candy: emitted once after all 3 placements are made and the item is
# fully consumed. Main saves mid-round and refreshes the HUD on this signal.
signal wildcard_candy_used
# Wildcard Candy: emitted on every successful placement (including the last)
# so the HUD can refresh its remaining-charges counter mid-use.
signal wildcard_candy_placement(charges_remaining: int)
# Emitted once per cotton candy tile as it leaves the grid, however it leaves
# (_credit_cotton). Main listens to track "cotton_candy" win condition progress.
signal cotton_candy_destroyed(count: int)
# A match left a Virus on the board (#153). Once per wave.
signal virus_appeared
# Emitted once per cascade wave with the count of jelly layers cleared (one per
# jelly cell that had a tile scored on it). Main tracks "jelly" win condition.
signal jelly_layer_destroyed(count: int)
# Stones that broke (hit points ran out) in one resolution step (#116).
signal stone_broken(count: int)
# A seed hatched (#111). `result` is the final hatch dict (kind, ids, gold).
signal seed_hatched(cell: Vector2i, result: Dictionary)
# Emitted when a bomb timer hits 0 and detonates. Carries how many moves the
# player loses as a penalty. Main listens to subtract from moves_remaining.
signal bomb_detonated(moves_lost: int)
signal bombs_settled   # every blast of this swap is over and the board is whole again
# Emitted when a bomb reaches the bottom row and is safely defused.
signal bomb_defused
# Emitted when the Spreading Cotton Candy boss converts a tile to cotton candy
# AND bumps RunData.cotton_candy_target. Main listens to refresh the progress
# label so the new target is visible immediately.
signal cotton_candy_target_changed
# Drought boss (BOSS_WAVE): emitted at the end of every swap-initiated cascade
# with the current wave state. `cleared` = tiles still banked toward the next
# refill (0 to threshold-1 after refills resolve). `threshold` = the next
# threshold to beat. `refilled_this_cascade` = whether at least one refill
# fired during this cascade (used by the HUD to flash a notice).
signal wave_state_changed(cleared: int, threshold: int, refilled_this_cascade: bool)
# Gravity Shift boss: emitted whenever pending_gravity_direction changes (round
# init + end of each swap). Main listens to update a HUD arrow so players can
# see which way the next swap's cascade will fall before they commit.
signal gravity_direction_changed(direction: String)
# --- Austin content-pack signals ---
# Detonator: click to destroy a 5-tile + shape; emitted after the cascade resolves.
signal detonator_used
# Color Convert: emitted after a successful conversion + any cascade resolution.
signal color_convert_used
# --- Tommy's items pack signals ---
signal sticky_candy_used
signal swap_anywhere_used
signal sugar_crusher_used
signal joker_wax_used
signal gravity_wedge_used
signal seed_packet_used
signal super_converter_used
signal tile_freeze_used

const GRID_WIDTH: int = 8
const GRID_HEIGHT: int = 8
const TILE_SIZE: int = 72          # pixel stride between cell centers
const NUM_TYPES: int = 6           # must be <= Tile.COLORS.size()

const SWAP_TIME: float = 0.15
const POP_TIME: float = 0.15
const FALL_TIME: float = 0.20
const REFILL_TIME: float = 0.25
const BOLT_TIME: float = 0.25      # chain lightning bolt animation (#185), scaled by _anim
const BLAST_TIME: float = 0.4       # Blast upgrade explosion burst (#313), scaled by _anim
const SHARD_TIME: float = 0.3       # glass shard flight (#122), scaled by _anim
const CONVERT_TIME: float = 0.45    # Magnet recolor flash (#320), scaled by _anim
const SLAM_TIME: float = 0.3        # stone slam, wind-up included (#482), scaled by _anim


# Scales a base tween duration by RunData.animation_speed_multiplier. Lets the
# DebugMenu slow down cascades for inspecting match correctness.
func _anim(d: float) -> float:
	return d * RunData.animation_speed_multiplier

# Swaps before a bomb detonates: each bomb rolls its own (#390, was a flat 10). @balance
const BOMB_TIMER_MIN: int = 3
const BOMB_TIMER_MAX: int = 5
const BOMB_DETONATE_MOVES_LOST: int = 3
const BOMB_SPAWN_INTERVAL: int = 4    # a new bomb drops every N moves
const BOMB_SPAWN_TOP_ROWS: int = 4    # bombs only land in the top N rows

# Safety cap on the _resolve_cascade `while true:` loop. Normal play with the
# Jory feedback loadout (50 jokers, super-wild + chain destroyers) can hit
# dozens of iterations from a single swap; 200 leaves ample headroom for legit
# chains while preventing a freeze if a defer-gravity edge case ever loops.
const MAX_CASCADE_ITERATIONS: int = 200
# Stone slams per move (#482): one swap, or one consumable use, cascades included.
const IMPACTS_PER_MOVE: int = 6
const SHUFFLE_ATTEMPTS: int = 100       # tries before a shuffle falls back to a seeded move

const TileScene: PackedScene = preload("res://scenes/Tile.tscn")

# Shape category constants live in BoardMatcher (SHAPE_3, SHAPE_4, SHAPE_5,
# SHAPE_INTERSECTION, SHAPE_SQUARE) — this file references them as
# BoardMatcher.SHAPE_* when needed.
# Scoring formulas live in BoardScorer (BASE_SCORE_PER_TILE, tile_base_points, shape_multiplier,
# cascade_multiplier).

# --- Phase 2 effect tuning --------------------------------------------------
# On-match joker numbers.
const PENNY_PER_MATCH: int = 1                 # penny
const TRICKLE_THRESHOLD: int = 10              # trickle: +1 move per 10 matches
const PLUMB_LINE_REFUND: int = 1            # plumb_line: swaps restored per copy (#131)
const CORNER_POCKET_REFUND: int = 1           # corner_pocket: swaps restored per copy (#130)
const OVERSIZE_PER_TILE_CHIPS: int = 15        # oversize: +15 per tile beyond 3
const STREAK_PER_SWAP: int = 2                 # streak: +2 bonus chips per consecutive swap
const STREAK_MAX_BASE: int = 2                 # streak: cap = STREAK_MAX_BASE * ante (B8 — was flat 10)
const MOVE_REFUND_LUCKY: float = 0.10          # lucky refund: probability per match group
const MOVE_REFUND_HIGH_ROLLER: float = 0.20    # high roller: probability per match group
# Super candy effect numbers.
const SCATTER_COUNT: int = 3                   # scatter: 3 extra random tiles destroyed
const SCORE_SPIKE_BONUS: int = 75              # score spike: +75 base chips
const GOLD_VEIN_AMOUNT: int = 50               # gold vein: +50 gold
const JACKPOT_GOLD_PER_TILE: int = 20          # jackpot: gold per matching tile on board
const GOLD_CUBE_PER_ROUND: int = 10            # gold cube: round_number × 10 gold
const SCORE_MIRROR_FACTOR: float = 1.25        # score mirror: multiply accumulated score
const COMBO_SEED_DEPTH: int = 3                # combo seed: virtual depth bonus

# --- Phase 3 effect tuning --------------------------------------------------
# Intersection super candy.
const AREA_BOMB_RADIUS: int = 1                # area bomb: 3×3 (radius 1)
const COLOR_SWEEP_RADIUS: int = 2              # color sweep: 5×5 (radius 2) filtered by color
const GILDED_GOLD_FRACTION: float = 0.25       # gilded: +25% of current gold as chips
const MULT_SURGE_DEPTH: int = 1                # mult surge: +1 virtual depth (smaller combo seed)
# 5-in-a-row super candy.
const MOVE_SURGE_COUNT: int = 3                # move surge: +3 moves
const SCORE_NUKE_MULT: float = 1.0             # score nuke: +1.0 to the wave mult_bonus bucket (wave x2.0)
const DEMOLISHER_RADIUS: int = 2               # demolisher: 5×5 (radius 2)
# Passive jokers.
const SHINY_SPAWN_CHANCE: float = 0.12         # shiny candy: probability newly spawned tile is shiny
const SHINY_GOLD_PER_TILE: int = 5             # shiny candy: gold per matched shiny tile
const VIRUS_CHANCE: float = 0.05                # virus (#153): chance per match group that a candy turns into one. @balance
const GARDENER_SEED_CHANCE: float = 0.10       # gardener: chance a refilled cell plants a seed
const GARDENER_SEED_CAP: int = 3               # gardener and the Sow upgrade: max seeds on the board at once, before Bigger Garden (_seed_room)
const FREE_SWAP_EXTRA_COST: int = 1            # free swap: extra moves spent on an armed matchless swap
const PATIENCE_MULT_PER_SUPER: float = 0.25   # patience is key: multiplier bonus per idle super candy
const PORTFOLIO_CHIPS_DIVISOR: int = 10        # portfolio: chips = other joker sell total / this
const LAST_STAND_THRESHOLD: int = 5            # last stand: bonus kicks in at <= this many swaps remaining
const LAST_STAND_PER_MOVE: float = 0.10        # last stand: cascade mult bonus per swap below threshold
# Dual Match (on_match): triggers when a single swap creates 2+ separate match groups directly.
const DUAL_MATCH_MULT: float = 1.5               # dual match: +1.5 to the wave mult_bonus bucket (wave x2.5)
const COLOR_HOARDER_MULT: float = 0.35           # color hoarder: +0.35 to mult_bonus per qualifying group
const DUAL_MATCH_REFUND_MOVES: int = 1

# 2D array: grid[x][y] -> Tile or null.
var grid: Array = []
# Parallel int grid: jelly_grid[x][y] -> layer count (0 = no jelly).
var jelly_grid: Array = []
# Jelly Farmer (#127): jelly_boss_grid[x][y] -> how many of the cell's layers the
# Jelly boss put down (always <= jelly_grid). They are the bottom layers, so they
# peel last and pay less. May be empty (tests build boards without _init_grid):
# read it through _boss_layers_at(), write through _jelly_set().
var jelly_boss_grid: Array = []
# Chance per copy per match group that Jelly Farmer lays a layer. Instance var so
# tests and scenarios can force a roll; never saved.
var jelly_farmer_chance: float = RunData.JELLY_FARMER_LAY_CHANCE
# Test hook (#186): >= 0 replaces the Charger chance. Read from board_state
# "charger_chance" in deserialize, never saved.
var charger_chance_override: float = -1.0
# Test hooks (#117): >= 0 replaces the Stonemason chance / forces the new stone's hit
# points (1-3). Read from board_state "stone_chance" and "stone_hp", never saved.
var stone_chance_override: float = -1.0
var stone_hp_override: int = 0
# Test hooks (#120): >= 0 replaces the Geode drop chance (only while a Geode is
# owned) / "glass" or "seed" picks the drop. Read from board_state "geode_chance"
# and "geode_kind", never saved.
var geode_chance_override: float = -1.0
var geode_kind_override: String = ""
# Test hook (#391): a SeedData kind that replaces every hatch roll. Read from
# board_state "seed_hatch", never saved.
var seed_hatch_override: String = ""
# Gold Seam (#119): -1 = real chance; 0..1 forces each roll's chance. Read from
# board_state "stone_gold_chance" (only with a Gold Seam owned), never saved.
var stone_gold_chance_override: float = -1.0
# Test hook (#123): >= 0 replaces the Glassblower chance. Read from board_state
# "glass_chance" in deserialize, never saved.
var glass_chance_override: float = -1.0
# Paint (#136) test hooks. paint_color_override >= 0 replaces every copy's printed color (#135);
# a non-empty paint_cells_override lists the exact cells to repaint (still only eligible ones).
# Read from board_state "paint_color" and "paint_cells", never saved. board_state "pending_gravity"
# presets pending_gravity_direction the same way.
var paint_color_override: int = -1
var paint_cells_override: Array = []
# Test hook (#302): >= 0 replaces Upgrades.chance for the Blast and Lightning
# upgrade rolls. Read from board_state "upgrade_chance" in deserialize, never saved.
var upgrade_chance_override: float = -1.0
# Virus (#153). `viruses_on` false stops new ones: the off switch, and what both test
# runners set so no other check meets a stray one. The override (>= 0) replaces
# VIRUS_CHANCE and wins over the switch; read from board_state "virus_chance", never saved.
static var viruses_on: bool = true
var virus_chance_override: float = -1.0
# Its own generator: a Virus is in every game, so a draw from the global one would move
# every seeded refill.
var _virus_rng := RandomNumberGenerator.new()
# Seed layer (#111): Vector2i cell -> {"rarity", "timer"} (see SeedData).
var seeds: Dictionary = {}
# Minefield (#390): blasts are playing out (see tick_bomb_timers).
var _bombs_detonating: bool = false
# Instance ids of bombs placed since the last swap began. One that replaces a
# defused bomb mid-swap does not lose a swap to the swap that placed it.
var _fresh_bombs: Dictionary = {}
var selected: Vector2i = Vector2i(-1, -1)
# The round is over (disable()): the board stays busy, whatever was still playing out (#415).
var closed: bool = false
var busy: bool = false:
	set(value):
		busy = value or closed
		# A check asked for mid-action runs as soon as the action ends, before
		# anything saves.
		if not busy and _deadlock_recheck_pending:
			recheck_deadlock()
var _deadlock_recheck_pending: bool = false
var score: int = 0

# Gravity Shift boss: direction that the NEXT swap's cascade will use. Rolled
# once per round at init and once after every swap resolves. Read by
# _resolve_cascade to seed `gravity_direction`. "down" for all non-gravity
# bosses. Surface to the HUD via the gravity_direction_changed signal.
var pending_gravity_direction: String = "down"

# --- Phase 2 cross-cascade state --------------------------------------------
# Streak bonus (Streak joker): bumped on every successful swap, reset on failed
# swap. Added to every wave's bonus_chips during that cascade.
var _streak_bonus: int = 0
# Trickle's match counter is RunData.trickle_match_counter (run-scoped — the
# joker's rolling-count framing requires persistence across rounds).
# Multiplier Lock (5+): once a Mult Lock super activates, the cascade multiplier
# is frozen at this value for the rest of the round (Board instance). 0.0 means
# "not locked" — cascade multiplier computes normally.
var _round_mult_lock: float = 0.0
# Free Lookahead (intersection joker): when owned, every super candy that
# activates in a move (including chains) banks one free swap regardless of
# which effects are attached to the candy. The player manually arms a swap
# via a HUD button; the next successful swap is then free.
#   _free_move_armed_this_swap — counts activations this swap; promoted into
#                                _free_move_armed at end of _try_swap (or of an
#                                item's cascade) so they don't pay for themselves.
#   _free_move_armed           — total banked swaps ready to use.
#   _free_swap_queued          — player has armed one; next successful swap is free.
var _free_move_armed: int = 0
var _free_move_armed_this_swap: int = 0
var _free_swap_queued: bool = false
# True from the moment a player swap commits to a cascade until move_made fires.
# Last Stand reads moves_remaining DURING this cascade — but the swap that
# triggered it hasn't been deducted yet, so we subtract 1 to reflect the real
# post-swap count. False during consumable cascades (Cherry Pick, Barrel Roll),
# which don't consume a swap and so should read moves_remaining as-is.
var _swap_in_progress: bool = false
# Tile Freeze (#156): true while a swap has not counted the freezes down yet.
var _freeze_tick_due: bool = false
# Which consumable (if any) is waiting for a board click. Mutually exclusive
# by design — arming one clears any other. Cleared only by _disarm (#459).
# Values: "" or the item's id.
var _armed_consumable: String = ""
# Wildcard Candy: counts down from 3 → 0 across the 3 placements that make up
# a single use of the item. Decremented per click. The first placement consumes
# the item; on reaching 0, _armed_consumable clears.
const WILDCARD_PLACEMENTS_PER_USE: int = 3
var _wildcard_charges_remaining: int = 0
# Consumable handlers (issue #90): bodies live in BoardConsumables.gd; the
# Board methods of the same name are thin delegating stubs.
var _consumables: BoardConsumables = BoardConsumables.new(self)

# --- Austin content-pack joker state (per-round, resets on Board reload) ---
# Matches of each color this round. Color Hoarder: from a color's 5th match on, each
# match of it adds COLOR_HOARDER_MULT to the wave's mult_bonus. Connoisseur: each color
# in here adds +0.05× to the cascade multiplier (cap +0.30× at all 6 colors).
var _color_match_count: Dictionary = {}
var _gravity_flip_carry: int = 0   # Polished Gravity Flip: flips the NEXT cascade too

# --- Tommy's items pack state (per-round, resets on Board reload) ---
# Compound Sweetness: wave index within the current swap's cascade. Reset to 0
# at the top of each _try_swap; incremented after each wave in _resolve_cascade.
var _compound_sweetness_wave_index: int = 0
# Swap Anywhere: first click cell (-1,-1 = unset). Cleared after use or disarm.
var _swap_anywhere_first_cell: Vector2i = Vector2i(-1, -1)
# Set by _try_swap when the swap was reverted (no match, no commit). Swap
# Anywhere reads it so the charge is only spent on a swap that actually stuck.
var _last_swap_reverted: bool = false
# Idle hint: set of highlighted cells (best available swap) + seconds idle.
var _color_sense_cells: Dictionary = {}
const IDLE_HINT_SECONDS: float = 10.0
var _idle_seconds: float = 0.0
var _single_hint_checked: bool = false  # #147: matcher already run for this settled board
var _single_hint_active: bool = false   # #147: highlight is the only-available-match, persists through input
# Hint overlay: a child CanvasItem that draws the highlights.
var _color_sense_overlay: ColorSenseOverlay = null
# Chain lightning (#185): bolt overlay child, and the per-swap budget of lightning
# pops (reset to Lightning.POPS_PER_SWAP_CAP at the top of every _resolve_cascade).
var _lightning_overlay: LightningOverlay = null
var _blast_overlay: BlastOverlay = null
var _fx: AeroFx = null
var _lightning_budget: int = Lightning.POPS_PER_SWAP_CAP
var _glass_overlay: GlassOverlay = null
# Glass shatters left in this move (#122): restored when the move's cascade ends
# (and when a consumable use starts), never saved.
var _glass_budget: int = _shatter_limit()   # the round's first move uses this value
# Refraction (#484): cells whose candy turns into glass once this wave's pops are done.
var _refracted: Dictionary = {}
var _slam_overlay: SlamOverlay = null
# Stone slams (#482), both empty / full between moves and never saved: how many cells each
# stone fell so far in this move (tile instance id -> cells), and the slams left.
var _stone_falls: Dictionary = {}
var _impact_budget: int = IMPACTS_PER_MOVE
var _stone_ways: Dictionary = {}   # the way each of them last fell (Vector2i), for the animation
var _stones_crushed: Dictionary = {}   # tile instance id -> true: it crushed this move
var _geode_rolls: Dictionary = {}   # broken stone's cell -> what its Geode leaves, see _geode_roll
# Paint (#136): true from a match swap's first cascade until _paint_after_swap ends, while Paint
# owes the swap a repaint. It holds what the swap's end would settle for good (the glass shatter
# cap above, the deadlock shuffle, the Gravity Shift arrow roll) until Paint has run, so the
# repaint cascade continues the swap's chain instead of starting a new one.
var _paint_pending: bool = false
# Paint (#136): the swap cascade's chain state, left for the repaint cascade ("direction",
# "spin", "score_total", "combo_seed", "mult_surge", "depth"). Written at the end of a
# start_depth 0 cascade while _paint_pending, read and cleared by the start_depth > 0 cascade,
# cleared again by _paint_after_swap. Never saved.
var _paint_chain: Dictionary = {}

# Tracks which super candy tile the mouse is currently over, so we only emit
# hover signals on entry/exit rather than every frame.
var _hovered_super_cell: Vector2i = Vector2i(-1, -1)
const HUD_LAYER: int = 1   # Main's UI layer, which lies over the board all round; a pop-up is above it

# Boss state — round-scoped, reset on scene reload (Board reloads each round).
# Spreading Cotton Candy: every SPREAD_CC_THRESHOLD match groups, convert one
# tile to cotton candy and bump RunData.cotton_candy_target by 1. The base
# boss only counts swap-initiated matches (cascade_depth == 0); the endless
# variant counts all cascade waves for a much harsher pace.
const SPREAD_CC_THRESHOLD: int = 3
var _spread_cc_match_count: int = 0
# Spark upgrade (#261): match groups counted this round toward the next
# wildcard. Round-scoped (Board reloads each round), saved mid-round.
var _spark_match_count: int = 0
# Boulder upgrade (#482): match groups counted toward the next stone, the same way.
var _stone_match_count: int = 0
# Upgrade id -> {cell: base points} of the stones that broke (Dense Ore, #482), the seeds
# that hatched (Harvest, #483) and the shells that shattered (Shatterstorm, #484) and have
# not scored yet. See _score_late.
var _late_points: Dictionary = {}
const LATE_STATS: Dictionary = {Upgrades.UPGRADE_DENSE_ORE: "ore_points", Upgrades.UPGRADE_HARVEST: "harvest_points",
	Upgrades.UPGRADE_SHATTERSTORM: "shatter_points"}
# Hot Cells joker (#132): cells that glow (Vector2i), kept for the round, and the
# committed swaps counted toward the next spawn. Round-scoped, saved mid-round.
var hot_cells: Array = []
var last_trace: ScoreTrace = null   # how the last wave or item scored (#167), for Main's Last wave view
# Worn Path (#355): Vector2i -> level 1..RunData.WORN_PATH_CELL_CAP. Round-scoped, saved as "worn".
var cell_levels: Dictionary = {}
var _worn_layer: WornPathLayer = null
var _hot_swap_count: int = 0
# All four cardinal directions used by Gravity Shift boss. _resolve_cascade
# rolls one of these at the start of each cascade for that boss.
const GRAVITY_DIRECTIONS: Array = ["down", "up", "left", "right"]
# Gravity Flip spin order: down -> right -> up -> left -> down. The first step
# (down -> right) is the old single flip, so existing behavior is preserved.
const GRAVITY_SPIN_NEXT: Dictionary = {"down": "right", "right": "up", "up": "left", "left": "down"}


static func next_spin_direction(direction: String) -> String:
	return GRAVITY_SPIN_NEXT.get(direction, "down")
# Drought boss (BOSS_WAVE): in-cascade refills are suppressed. The player banks
# every tile they clear (across cascades AND across swaps) until they reach the
# current threshold — at that point a refill fires, the threshold bumps for
# the next one, and the bank deducts the threshold amount (overflow carries).
# Both threshold and bank are round-scoped: Board reloads per round so they
# reset naturally, and both are persisted in serialize/deserialize so mid-
# round saves preserve progress.
const WAVE_BASE_THRESHOLD: int = 6
const WAVE_THRESHOLD_INCREMENT: int = 2
var _wave_threshold: int = WAVE_BASE_THRESHOLD
var _wave_cleared: int = 0


func _ready() -> void:
	randomize()
	_virus_rng.randomize()
	_init_grid()
	var jelly_layer := JellyLayer.new()
	jelly_layer.name = "JellyLayer"
	jelly_layer.board = self
	jelly_layer.z_index = -1
	add_child(jelly_layer)
	# JellyBadgeLayer draws the layer-count number ON TOP of tiles — the colored
	# tint sits behind (so candies stay visible), but a square candy would
	# otherwise fully obstruct the number. Two siblings, two z indices.
	var jelly_badges := JellyBadgeLayer.new()
	jelly_badges.name = "JellyBadgeLayer"
	jelly_badges.board = self
	jelly_badges.z_index = 2
	add_child(jelly_badges)
	# Seed layer (#111): soil under the candies, rarity frame + growth icon above (#391).
	var seed_under := SeedLayer.new()
	seed_under.name = "SeedLayer"
	seed_under.board = self
	seed_under.z_index = -1
	add_child(seed_under)
	var seed_badges := SeedLayer.new()
	seed_badges.name = "SeedBadgeLayer"
	seed_badges.board = self
	seed_badges.overlay = true
	seed_badges.z_index = 2
	add_child(seed_badges)
	var defuse_zone := BombDefuseZone.new()
	defuse_zone.name = "BombDefuseZone"
	defuse_zone.z_index = 1
	add_child(defuse_zone)
	var hot_overlay := HotCellOverlay.new()
	hot_overlay.name = "HotCellOverlay"
	hot_overlay.board = self
	hot_overlay.z_index = -1
	add_child(hot_overlay)
	_worn_layer = WornPathLayer.new()
	_worn_layer.name = "WornPathLayer"
	_worn_layer.board = self
	_worn_layer.z_index = 2
	add_child(_worn_layer)
	var line_marks := LineMarkOverlay.new()
	line_marks.name = "LineMarkOverlay"
	line_marks.board = self
	line_marks.z_index = -1
	add_child(line_marks)
	_color_sense_overlay = ColorSenseOverlay.new()
	_color_sense_overlay.name = "ColorSenseOverlay"
	_color_sense_overlay.z_index = 3
	add_child(_color_sense_overlay)
	_lightning_overlay = LightningOverlay.new()
	_lightning_overlay.name = "LightningOverlay"
	_lightning_overlay.z_index = 4
	add_child(_lightning_overlay)
	_blast_overlay = BlastOverlay.new()
	_blast_overlay.name = "BlastOverlay"
	_blast_overlay.z_index = 4
	add_child(_blast_overlay)
	_glass_overlay = GlassOverlay.new()
	_glass_overlay.name = "GlassOverlay"
	_glass_overlay.z_index = 4
	add_child(_glass_overlay)
	_slam_overlay = SlamOverlay.new()
	_slam_overlay.name = "SlamOverlay"
	_slam_overlay.z_index = 4
	add_child(_slam_overlay)
	_fx = AeroFx.new()
	_fx.name = "AeroFx"
	_fx.z_index = 5
	add_child(_fx)


# --- Grid setup -------------------------------------------------------------

func _init_grid() -> void:
	grid.clear()
	jelly_grid.clear()
	jelly_boss_grid.clear()
	seeds.clear()
	for x in range(GRID_WIDTH):
		var col: Array = []
		var jelly_col: Array = []
		var boss_col: Array = []
		for y in range(GRID_HEIGHT):
			col.append(null)
			jelly_col.append(0)
			boss_col.append(0)
		grid.append(col)
		jelly_grid.append(jelly_col)
		jelly_boss_grid.append(boss_col)
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			_spawn_tile_at(x, y, _random_type_avoid_match(x, y))


func _random_type_avoid_match(x: int, y: int) -> int:
	# Avoid creating an initial 3-in-a-row by checking the two cells to the
	# left and the two cells above.
	var forbidden: Dictionary = {}
	if x >= 2 and grid[x - 1][y] != null and grid[x - 2][y] != null \
			and grid[x - 1][y].type == grid[x - 2][y].type:
		forbidden[grid[x - 1][y].type] = true
	if y >= 2 and grid[x][y - 1] != null and grid[x][y - 2] != null \
			and grid[x][y - 1].type == grid[x][y - 2].type:
		forbidden[grid[x][y - 1].type] = true
	# A 2×2 is a match (#161), so the starting board must not contain any either.
	# Fill order is column-major (x outer, y inner), so at (x, y) the three
	# cells that could close a 2×2 with us are (x-1, y-1), (x, y-1), (x-1, y)
	# — all already placed.
	if x >= 1 and y >= 1 \
			and grid[x - 1][y - 1] != null \
			and grid[x][y - 1] != null \
			and grid[x - 1][y] != null \
			and grid[x - 1][y - 1].type == grid[x][y - 1].type \
			and grid[x - 1][y - 1].type == grid[x - 1][y].type:
		forbidden[grid[x - 1][y - 1].type] = true
	if y >= blackout_defuse_top_row() and RunData.blackout_color >= 0:
		forbidden[RunData.blackout_color] = true
	var t: int = _weighted_random_type()
	# At most 4 of the 6 types are forbidden (3-in-a-row horiz, 3-in-a-row vert,
	# 2×2 square, Blackout in its zone), so there is always room. The while
	# is safe.
	while forbidden.has(t):
		t = _weighted_random_type()
	return t


# Each color's relative spawn weight: 1.0, plus 0.05 per Spawn Tilt copy on it.
# Stacks unlimited. Counting the copies is slow with many items, so a shuffle
# does it once and hands the result down as `weights` (#466).
func _spawn_weights() -> Array:
	var weights: Array = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
	for i in range(NUM_TYPES):
		weights[i] += 0.05 * float(RunData.spawn_tilt_copies(i))
	return weights


# Spawn-Tilt-aware tile-type picker. With no Spawn Tilt items owned, falls back
# to uniform `randi() % NUM_TYPES`.
# Used by initial board fill (_random_type_avoid_match) and post-cascade refill.
func _weighted_random_type(weights: Array = []) -> int:
	if weights.is_empty():
		weights = _spawn_weights()
	if weights.max() == 1.0:
		return randi() % NUM_TYPES
	var total: float = 0.0
	for w in weights:
		total += w
	var roll: float = randf() * total
	var acc: float = 0.0
	for i in range(NUM_TYPES):
		acc += weights[i]
		if roll < acc:
			return i
	return NUM_TYPES - 1


# A random color that is never the Blackout color (#385): respects Spawn Tilt. For shuffles,
# Spark wildcards, Geode glass and refills into the Blackout zone.
func _shuffle_type(weights: Array = []) -> int:
	if weights.is_empty():
		weights = _spawn_weights()
	var t: int = _weighted_random_type(weights)
	while t == RunData.blackout_color:
		t = _weighted_random_type(weights)
	return t


func _spawn_tile_at(x: int, y: int, type: int) -> Node2D:
	var tile: Node2D = TileScene.instantiate()
	add_child(tile)
	tile.set_type(type)
	# Shiny Candy (passive): the starting board also rolls shiny chance per tile
	# when the joker is owned, so entering a round with shiny_candy equipped gives
	# you some shiny tiles right away, not just after refills.
	if not _is_blackout_tile(tile as Tile) and (_player_has_joker("shiny_candy") or RunData.purchased_vouchers.has(Vouchers.VOUCHER_LUCKY_SPAWN)) and randf() < SHINY_SPAWN_CHANCE:
		(tile as Tile).set_shiny(true)
	tile.position = _grid_to_pos(x, y)
	grid[x][y] = tile
	return tile


# --- Coordinate helpers -----------------------------------------------------

func _grid_to_pos(x: int, y: int) -> Vector2:
	# Tiles are centered inside their cell.
	return Vector2(x * TILE_SIZE + TILE_SIZE * 0.5, y * TILE_SIZE + TILE_SIZE * 0.5)


func _pos_to_grid(local_pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(local_pos.x / TILE_SIZE)), int(floor(local_pos.y / TILE_SIZE)))


func _in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < GRID_WIDTH and c.y < GRID_HEIGHT


# --- Input ------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	# Only the press: _input follows the drag and the release from there (#429).
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_on_board_press((make_input_local(event) as InputEventMouse).position)


# Test seams (#160): when valid, replace the real swap / armed-click dispatch.
var _swap_hook: Callable = Callable()
var _armed_click_hook: Callable = Callable()

# Drag-to-swap (#160, #429): cell the button went down on, (-1, -1) when not
# dragging, and the exact spot, which the swipe is measured from.
var _drag_origin: Vector2i = Vector2i(-1, -1)
var _drag_start: Vector2 = Vector2.ZERO
const SWIPE_MIN: float = TILE_SIZE * 0.35   # a shorter drag is a click that slipped, not a swipe
const SWIPE_LONG: float = TILE_SIZE * 1.5   # Long Reach: from here the swipe means two cells


# `at` is in board coordinates here and in the two functions below.
func _on_board_press(at: Vector2) -> void:
	if busy:
		return
	var cell: Vector2i = _pos_to_grid(at)
	if _armed_consumable != "":
		# Armed consumables always resolve on click, in either input mode.
		if _in_bounds(cell):
			_dispatch_armed_click(cell)
		return
	if not _in_bounds(cell):
		return
	if Settings.drag_swap_enabled():
		_cancel_drag()
		_drag_origin = cell
		_drag_start = at
		_set_highlight(cell, true)
		return
	_handle_click(cell)


# The swap happens as soon as the drag is a swipe. Long Reach and Diagonal Hop wait
# for the release, since more than one cell lies that way and the player picks one.
func _on_board_drag(at: Vector2) -> void:
	if _drag_origin == Vector2i(-1, -1):
		return
	var target: Vector2i = _swipe_target(at)
	if target != Vector2i(-1, -1) and not _drag_picks_cell():
		_on_board_release(at)
		return
	_update_drag_target(target)


func _on_board_release(at: Vector2) -> void:
	if _drag_origin == Vector2i(-1, -1):
		return
	var from: Vector2i = _drag_origin
	var target: Vector2i = _swipe_target(at)
	_cancel_drag()
	if busy or _armed_consumable != "" or target == Vector2i(-1, -1):
		return
	_commit_swap(from, target)


func _drag_picks_cell() -> bool:
	return RunData.joker_slots.has("long_reach") or RunData.joker_slots.has("diagonal_hop")


# The cell a drag from _drag_start to `at` swaps with, or (-1, -1). Only the direction
# counts, not the cell under the mouse, except with Long Reach or Diagonal Hop: there a
# cell the player may swap with is taken as it is.
func _swipe_target(at: Vector2) -> Vector2i:
	var under: Vector2i = _pos_to_grid(at)
	if _drag_picks_cell() and _in_bounds(under) and _is_legal_swap_distance(under - _drag_origin):
		return under
	var moved: Vector2 = at - _drag_start
	if moved.length() < SWIPE_MIN:
		return Vector2i(-1, -1)
	var step: float = PI / 4.0 if RunData.joker_slots.has("diagonal_hop") else PI / 2.0
	var dir := Vector2i(Vector2.from_angle(snappedf(moved.angle(), step)).round())
	var far: bool = maxf(absf(moved.x), absf(moved.y)) >= SWIPE_LONG
	for cells in ([2, 1] if far else [1]):
		var cell: Vector2i = _drag_origin + dir * cells
		if _in_bounds(cell) and _is_legal_swap_distance(dir * cells):
			return cell
	return Vector2i(-1, -1)


func _cancel_drag() -> void:
	if _drag_origin != Vector2i(-1, -1):
		_set_highlight(_drag_origin, false)
	_drag_origin = Vector2i(-1, -1)
	_update_drag_target(Vector2i(-1, -1))


func _update_drag_target(target: Vector2i) -> void:
	if _color_sense_overlay != null and _color_sense_overlay.drag_target != target:
		_color_sense_overlay.drag_target = target
		_color_sense_overlay.queue_redraw()


func _dispatch_armed_click(cell: Vector2i) -> void:
	if _armed_click_hook.is_valid():
		_armed_click_hook.call(cell)
		return
	match _armed_consumable:
		"cherry_pick":       _handle_cherry_pick_click(cell)
		"super_cherry_pick": _handle_super_cherry_pick_click(cell)
		"barrel_roll":       _handle_barrel_roll_click(cell)
		"wildcard_candy":    _handle_wildcard_candy_click(cell)
		"detonator":         _handle_detonator_click(cell)
		"color_convert":     _handle_color_convert_click(cell)
		"sugar_crusher":     _handle_sugar_crusher_click(cell)
		"super_converter":   _handle_super_converter_click(cell)
		"swap_anywhere":     _handle_swap_anywhere_click(cell)
		"seed_packet_common", "seed_packet_uncommon", "seed_packet_rare": _handle_seed_packet_click(cell)
		"tile_freeze":       _handle_tile_freeze_click(cell)


# Cotton candy, stones (#116) and frozen candies (#156) never swap. Takes a raw
# grid slot (may be null).
static func _is_unswappable(tile) -> bool:
	return tile != null and ((tile as Tile).is_cotton_candy or (tile as Tile).is_stone or (tile as Tile).is_frozen())


static func _is_frozen_slot(tile) -> bool:
	return tile != null and (tile as Tile).is_frozen()


# A bomb, cotton candy or stone: Detonator, Chromatic Bomb, Sugar Crusher, Tile Freeze
# and seeded matches leave these alone.
static func _is_obstacle(t: Tile) -> bool:
	return t.is_bomb or t.is_cotton_candy or t.is_stone


# A plain candy: no super, wildcard, bomb, cotton candy or stone. Glass, charge, shine,
# a freeze and the Blackout color don't count here: a caller that minds one says so.
static func _is_plain(t: Tile) -> bool:
	return not (_is_obstacle(t) or t.is_super or t.is_wildcard)


# Shared tail of a click->click or drag swap: an unswappable tile never moves.
func _commit_swap(from: Vector2i, to: Vector2i) -> void:
	var _ta = grid[from.x][from.y]
	var _tb = grid[to.x][to.y]
	if _is_unswappable(_ta) or _is_unswappable(_tb):
		return
	if _swap_hook.is_valid():
		_swap_hook.call(from, to)
		return
	_try_swap(from, to)


# Per-frame hover tracking for super candy tooltips. Cheap (one mouse->cell
# conversion + a grid lookup) but only useful while the round is live, so
# we stop processing when the board is disabled.
func _process(delta: float) -> void:
	_tick_idle_hint(delta)
	_update_super_candy_hover(get_local_mouse_position())


func _update_super_candy_hover(local: Vector2) -> void:
	var cell: Vector2i = _pos_to_grid(local)
	var tile: Node2D = null
	if _in_bounds(cell):
		tile = grid[cell.x][cell.y]
	var is_over_super: bool = tile != null and (tile as Tile).is_super \
			and not GameUI.is_layer_covered(get_viewport(), HUD_LAYER)   # a pop-up is open over the board (#434)
	if is_over_super:
		if _hovered_super_cell != cell:
			_hovered_super_cell = cell
			super_candy_hovered.emit(tile, tile.global_position)
	else:
		if _hovered_super_cell != Vector2i(-1, -1):
			_hovered_super_cell = Vector2i(-1, -1)
			super_candy_unhovered.emit()


func _handle_click(cell: Vector2i) -> void:
	if selected == Vector2i(-1, -1):
		selected = cell
		_set_highlight(selected, true)
		return
	if selected == cell:
		_set_highlight(selected, false)
		selected = Vector2i(-1, -1)
		return
	var delta: Vector2i = cell - selected
	var legal_swap: bool = _is_legal_swap_distance(delta)
	_set_highlight(selected, false)
	if not legal_swap:
		# Treat the new click as a fresh selection.
		selected = cell
		_set_highlight(selected, true)
		return
	var from: Vector2i = selected
	selected = Vector2i(-1, -1)
	_commit_swap(from, cell)


# Returns true if the player is allowed to attempt a swap covering this delta
# given their owned passive jokers. Standard adjacency is always legal; jokers
# unlock additional patterns. The "must result in a match" rule is enforced by
# _try_swap's existing matchless-revert path, which Reckless overrides — so the
# Reckless synergy with these new jokers comes for free.
func _is_legal_swap_distance(delta: Vector2i) -> bool:
	var dx: int = abs(delta.x)
	var dy: int = abs(delta.y)
	# Normal cardinal adjacency.
	if dx + dy == 1:
		return true
	# Diagonal Hop: 1-step diagonal.
	if dx == 1 and dy == 1 and RunData.joker_slots.has("diagonal_hop"):
		return true
	var has_long: bool = RunData.joker_slots.has("long_reach")
	var has_diag: bool = RunData.joker_slots.has("diagonal_hop")
	# Long Reach: 2-step straight line.
	if has_long and ((dx == 2 and dy == 0) or (dx == 0 and dy == 2)):
		return true
	# Synergy: owning BOTH unlocks 2-step diagonal swaps.
	if has_long and has_diag and dx == 2 and dy == 2:
		return true
	return false


func _set_highlight(cell: Vector2i, on: bool) -> void:
	var tile: Node2D = grid[cell.x][cell.y]
	if tile == null:
		return
	tile.scale = Vector2(1.18, 1.18) if on else Vector2.ONE
	(tile as Tile).set_selected(on)


# --- Swap & resolution ------------------------------------------------------

func _try_swap(a: Vector2i, b: Vector2i) -> void:
	# Stones and frozen candies never swap, whichever path got here (click, drag, Swap Anywhere).
	if _is_unswappable(grid[a.x][a.y]) or _is_unswappable(grid[b.x][b.y]):
		_last_swap_reverted = true
		return
	busy = true
	swap_started.emit()
	_last_swap_reverted = false
	_freeze_tick_due = true
	_fresh_bombs.clear()
	# Reset per-swap compound sweetness wave index.
	_compound_sweetness_wave_index = 0
	# Spark Touch (#149): read the supers from their own cells, before the swap.
	var touched: Array = _spark_touch_cells(a, b)
	Sfx.plip()   # once per swap, not again on a revert (#426)
	await _swap_tiles(a, b)
	var matchless: bool = BoardMatcher.find_all_matches(grid).is_empty()
	if not matchless:
		touched = []   # a match resolves as always
	elif not touched.is_empty():
		# Its own case, ahead of bomb defuse, Sticky Candy and Reckless: both tiles
		# go back, then it counts as a successful swap below.
		await _swap_tiles(a, b)
	if matchless and touched.is_empty():
		# If either swapped cell is a bomb now sitting in the defuse zone,
		# defuse it and commit the move — don't revert. This lets the player
		# deliberately push a bomb into the zone even without creating a
		# match. Zone widens at early antes (see minefield_defuse_top_row()).
		var _defuse_top: int = minefield_defuse_top_row()
		var _swapped_bottom_bomb: bool = false
		for _sc in [a, b]:
			if _sc.y >= _defuse_top:
				var _st = grid[_sc.x][_sc.y]
				if _st != null and (_st as Tile).is_bomb:
					_swapped_bottom_bomb = true
					break
		if _swapped_bottom_bomb:
			await _settle_board("down", false, false)
			await _settle_unscored()   # before the move is spent: Main saves the board then
			# Matchless commit — break the streak (consistent with Reckless and
			# the revert path). A banked swap, if armed, absorbs the cost so the
			# defuse is free; emit refund BEFORE move_made so moves_remaining
			# never briefly dips below the true value (same invariant as
			# Reckless's banked-swap branch).
			_streak_bonus = 0
			if _free_swap_queued:
				_free_swap_queued = false
				move_refunded.emit(1)
			await _commit_move()
		# Sticky Candy: player-armed "free matchless swap". Fires FIRST (before
		# Reckless) — commit the swap at 0 cost, no match needed.
		# Does not consume a swap (move_refunded(+1) / move_made pair for 0 net).
		# Deadlock check follows like the Reckless commit path.
		elif RunData.sticky_candy_armed:
			RunData.sticky_candy_armed = false
			_streak_bonus = 0
			move_refunded.emit(1)   # +1 pre-cancel
			await _commit_move()        # −1 base → net 0
			await _resolve_deadlock()
			sticky_candy_used.emit()
		# Reckless (passive joker): if owned, commit the matchless swap instead
		# of reverting. Normally costs 2 total swaps (-1 extra via move_refunded
		# + -1 from move_made). If a banked swap is armed, it absorbs the entire
		# cost (0 net swaps): emit move_refunded(+1) BEFORE move_made so
		# moves_remaining never briefly dips below the true value.
		elif RunData.joker_slots.has("reckless"):
			_streak_bonus = 0
			if _free_swap_queued:
				_free_swap_queued = false
				move_refunded.emit(1)   # +1 pre-cancel; net 0 after move_made
				await _commit_move()
			else:
				if _buffer_saves_swap():
					move_refunded.emit(1)   # Buffer: +1 pre-cancel, net -1 after move_made
				move_refunded.emit(-FREE_SWAP_EXTRA_COST)  # -1 extra
				await _commit_move()        # -1 base → net -2 (net -1 with Buffer)
			# No cascade to resolve, but run deadlock check in case the board is
			# now stuck. (The swap only changed positions, not types, so normally
			# this is fine — but a shuffled board adjacent to an edge case might
			# benefit.)
			await _resolve_deadlock()
		else:
			# Invalid swap — revert, no move consumed.
			_last_swap_reverted = true
			await _swap_tiles(a, b)
			# Streak joker: a failed swap wipes the accumulated bonus regardless
			# of whether the joker is currently equipped (cheap to reset anyway).
			_streak_bonus = 0
	else:
		# Streak joker: consecutive successful swaps pile on +2 bonus chips each,
		# capped at STREAK_MAX_BASE * ante (B8 — scales with ante so the joker
		# keeps pace in late game). Only increments while the joker is owned;
		# selling the joker mid-run effectively pauses accumulation.
		if _player_has_joker("streak"):
			var streak_cap: int = STREAK_MAX_BASE * RunData.get_ante()
			_streak_bonus = mini(_streak_bonus + STREAK_PER_SWAP * RunData.count_joker_copies("streak"), streak_cap)
		# Idle hint: clear on any successful swap.
		_clear_idle_hint()
		_swap_in_progress = true
		_paint_pending = touched.is_empty() and RunData.count_joker_copies("paint") > 0
		await _resolve_cascade(0, touched)
		_swap_in_progress = false
		# Paint (#136): only after a swap that matched, before the move is spent.
		if touched.is_empty():
			await _paint_after_swap()
		# Sugar Rush: consume one charge on each successful swap.
		if RunData.sugar_rush_charges > 0:
			RunData.sugar_rush_charges -= 1   # the HUD follows in Main._on_move_made
		# Free Lookahead: if the player manually armed a free swap, refund the move.
		var swap_refunded: bool = false
		if _free_swap_queued:
			_free_swap_queued = false
			swap_refunded = true
			move_refunded.emit(1)
		# Promote: activations from this cascade bank free swaps for FUTURE swaps.
		# Done after the consume-check so fresh banks don't self-consume.
		_promote_free_moves()
		# Quick Hands: only fires on the actual-cost branch (this one). Matchless
		# commits already pay 0 via their own refund(+1)/move_made(-1) pair, so
		# QH would be wasted there. Refund pre-emits so moves_remaining doesn't
		# briefly dip (same invariant as Reckless's banked-swap branch).
		if RunData.quick_hands_available:
			RunData.quick_hands_available = false
			swap_refunded = true
			move_refunded.emit(1)
		# Buffer items (#248): each copy gives a chance that this swap costs
		# nothing. Skipped when Free Lookahead / Quick Hands already refunded
		# this swap (it is net 0 already; Buffer never pays a swap).
		# Refund BEFORE move_made so moves_remaining never dips.
		if _buffer_saves_swap(swap_refunded):
			move_refunded.emit(1)
		await _commit_move()
	_freeze_tick_due = false   # a reverted swap never counted
	busy = false


# Swaps banked by supers become spendable. A swap does this after its own
# banked-swap check, so it never pays itself; an item, once its cascade is done.
func _promote_free_moves() -> void:
	_free_move_armed += _free_move_armed_this_swap
	_free_move_armed_this_swap = 0


# Tell Main the swap is spent, then wait for any Minefield blasts it set off
# (#390): the board stays busy until they are over. Every spent swap comes through
# here, so the freezes count down here (#156), before Main saves the board.
func _commit_move() -> void:
	_freeze_tick_due = false
	_tick_freezes()
	move_made.emit()
	if _bombs_detonating:
		await bombs_settled


# Tile Freeze (#156): one spent swap less on every frozen candy.
func _tick_freezes() -> void:
	for col in grid:
		for tile in col:
			if _is_frozen_slot(tile):
				(tile as Tile).set_freeze((tile as Tile).freeze_left - 1)


# Spark Touch (#149): the super cells a matchless swap of a and b would fire,
# or [] when it fires none. Neighbours only: orthogonal, or diagonal when
# Diagonal Hop allows it, so Long Reach and far Swap Anywhere swaps don't count.
func _spark_touch_cells(a: Vector2i, b: Vector2i) -> Array:
	var d: Vector2i = (b - a).abs()
	if maxi(d.x, d.y) != 1 or not _is_legal_swap_distance(d) or not _player_has_joker("spark_touch"):
		return []
	var ta = grid[a.x][a.y]
	var tb = grid[b.x][b.y]
	if ta == null or tb == null or _is_unswappable(ta) or _is_unswappable(tb):
		return []
	return [a, b].filter(func(c: Vector2i) -> bool: return (grid[c.x][c.y] as Tile).is_super)


# The first Spark Touch move on the board as [a, b], or []. A board with one is
# not deadlocked.
func _spark_touch_move() -> Array:
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var a: Vector2i = Vector2i(x, y)
			for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
				if _in_bounds(a + d) and not _spark_touch_cells(a, a + d).is_empty():
					return [a, a + d]
	return []


# Buffer (permanent item, #248): one roll per swap that would cost a move.
# True means the swap should be refunded (net cost 0). `already_refunded` is
# true when another refund fired on this swap: Buffer then never rolls.
func _buffer_saves_swap(already_refunded: bool = false) -> bool:
	if already_refunded:
		return false
	var chance: float = RunData.buffer_chance()
	return chance > 0.0 and randf() < chance


# True if the player currently owns a joker with the given id (any slot).
func _player_has_joker(joker_id: String) -> bool:
	return RunData.has_active_joker(joker_id)   # Mirror copies count (#140)


# Current streak bonus in chips. Main polls this each frame to keep the HUD
# streak label live without wiring an extra signal through the cascade.
func get_streak_bonus() -> int:
	return _streak_bonus


# Drought boss: tiles needed for the next refill (the threshold). Bumped by
# WAVE_THRESHOLD_INCREMENT every time a refill fires. Persisted across mid-
# round saves so resuming preserves the current ramp.
func get_wave_threshold() -> int:
	return _wave_threshold


# Drought boss: set the starting threshold for this round based on the ante.
# Called by Main._apply_boss_modifiers when the Drought boss activates. Scales
# the ramp's STARTING value (not the increment) — early antes get a friendlier
# first refill cadence. max(4, 6 - max(0, 3 - ante)) = 4 at ante 1, 5 at ante 2,
# 6 at ante 3+. Idempotent if called multiple times within a single round.
func set_wave_threshold_for_ante(ante: int) -> void:
	_wave_threshold = max(4, 6 - max(0, 3 - ante))


# Drought boss: tiles currently banked toward the next refill. Cumulative
# across cascades and swaps within a round; deducted by the current threshold
# each time a refill fires.
func get_wave_cleared() -> int:
	return _wave_cleared


# Redraw both jelly visual layers — the colored tint (below tiles) and the
# numeric badges (above tiles). Called after any change to jelly_grid.
func _refresh_jelly_overlay() -> void:
	if has_node("JellyLayer"):
		$JellyLayer.queue_redraw()
	if has_node("JellyBadgeLayer"):
		$JellyBadgeLayer.queue_redraw()


func _refresh_seed_overlay() -> void:
	RunData._stats_cur()["seeds_left"] = seeds.size()
	if has_node("SeedLayer"):
		$SeedLayer.queue_redraw()
	if has_node("SeedBadgeLayer"):
		$SeedBadgeLayer.queue_redraw()


# Free Lookahead helpers — polled by Main each frame to drive the HUD button.
func get_free_moves_armed() -> int:
	return _free_move_armed

func is_free_swap_queued() -> bool:
	return _free_swap_queued

# Called by Main when the player presses "Use Banked Swap". Decrements the bank
# and sets the queued flag so the next successful swap costs 0 moves.
# Returns false (and does nothing) if the bank is empty or one is already queued.
func arm_free_swap() -> bool:
	if _free_move_armed <= 0 or _free_swap_queued:
		return false
	_free_move_armed -= 1
	_free_swap_queued = true
	return true


# Deposit shop-bought banked swaps into the bank. Called by Main at round start
# when the player purchased one or more Banked Swap items in the shop.
func add_banked_swaps(n: int) -> void:
	if n <= 0:
		return
	_free_move_armed += n


# Place cotton candy tiles for the "cotton_candy" win condition. Called by Main
# at round start ONLY on the fresh-grid path — NOT when restoring a mid-round save
# (deserialize handles that case in item 10). Cotton candy positions are chosen
# randomly from filled cells; a deadlock-safe reshuffle of non-cotton tiles follows.
func spawn_cotton_candy_tiles() -> void:
	_clear_idle_hint()
	if not RunData.tracks_win(RunData.WIN_COTTON_CANDY):
		return
	var count: int = RunData.win_target(RunData.WIN_COTTON_CANDY)
	var all_cells: Array = []
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			if grid[x][y] != null and not (grid[x][y] as Tile).is_stone:
				all_cells.append(Vector2i(x, y))
	all_cells.shuffle()
	for i in range(mini(count, all_cells.size())):
		(grid[all_cells[i].x][all_cells[i].y] as Tile).set_cotton_candy(true)
	# Deadlock check: reshuffle only non-cotton tiles to preserve candy positions.
	if BoardMatcher.has_valid_move(grid):
		return
	var normal_tiles: Array = []
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile != null and not (tile as Tile).is_cotton_candy and not (tile as Tile).is_stone:
				normal_tiles.append(tile)
	var weights: Array = _spawn_weights()
	if not _shuffle_types(normal_tiles, weights):
		_seed_or_crumble(weights)
	_strip_blackout_glass()


# Spreading Cotton Candy boss helper: pick a random eligible tile and convert
# it to cotton candy, then bump RunData.cotton_candy_target by 1. Skips tiles
# inside the active match set (they're about to pop anyway) and any tile that
# is already cotton candy / a bomb / a super candy.
func _spread_one_cotton_candy(active_match_cells: Array) -> void:
	var matched: Dictionary = {}
	for c in active_match_cells:
		matched[c] = true
	var candidates: Array = []
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile == null:
				continue
			var t: Tile = tile as Tile
			if not _is_plain(t):
				continue
			if matched.has(Vector2i(x, y)):
				continue
			candidates.append(Vector2i(x, y))
	if candidates.is_empty():
		return
	candidates.shuffle()
	var cell: Vector2i = candidates[0]
	(grid[cell.x][cell.y] as Tile).set_cotton_candy(true)
	RunData.add_win_target(RunData.WIN_COTTON_CANDY, 1)
	cotton_candy_target_changed.emit()


# Initial gravity direction for a new cascade. Default "down"; Gravity Shift
# boss rolls one of the four cardinal directions fresh per cascade so the
# player can't predict where the board will settle next.
func _initial_gravity_direction() -> String:
	if RunData.current_boss_id == Bosses.BOSS_GRAVITY_SHIFT:
		return GRAVITY_DIRECTIONS[randi() % GRAVITY_DIRECTIONS.size()]
	return "down"


# Refresh pending_gravity_direction and notify the HUD. Called at round init
# (after the boss is applied) and at the end of every swap so the player sees
# the upcoming direction before they commit their next swap. No-op for non-
# gravity-shift rounds (the direction stays "down" and the signal still fires
# so any listener resets to "down" when leaving the boss).
func roll_pending_gravity_direction() -> void:
	pending_gravity_direction = _initial_gravity_direction()
	gravity_direction_changed.emit(pending_gravity_direction)


# Place jelly under cells for the "jelly" win condition. Called by Main at round
# start on the fresh-grid path only — deserialize restores jelly_grid on reload.
# Layered Jelly boss concentrates the layer budget into fewer cells (3 layers
# each) — same total layers to peel, but the player must steer matches at the
# same cells repeatedly. JellyLayer renders darker shading for deeper stacks.
func spawn_jelly_tiles() -> void:
	if not RunData.tracks_win(RunData.WIN_JELLY):
		return
	var layers_per_cell: int = RunData.JELLY_LAYERS_DEFAULT
	var cell_count: int = RunData.win_target(RunData.WIN_JELLY)
	if RunData.current_boss_id == Bosses.BOSS_JELLY:
		layers_per_cell = RunData.jelly_boss_layers_for_ante(RunData.get_ante())
		cell_count = RunData.win_target(RunData.WIN_JELLY) / layers_per_cell
	var all_cells: Array = []
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			all_cells.append(Vector2i(x, y))
	all_cells.shuffle()
	for i in range(mini(cell_count, all_cells.size())):
		var cell: Vector2i = all_cells[i]
		var is_boss: bool = RunData.current_boss_id == Bosses.BOSS_JELLY
		_jelly_set(cell, layers_per_cell, layers_per_cell if is_boss else 0)
	_refresh_jelly_overlay()


# Seeds (#111). Place one seed of `rarity` in `cell` (round-scoped). A cell
# that already holds a seed is left alone. Returns true when placed.
func place_seed(cell: Vector2i, rarity: String) -> bool:
	if not _in_bounds(cell) or seeds.has(cell):
		return false
	seeds[cell] = SeedData.make_seed(rarity)
	_refresh_seed_overlay()
	return true


# Is there room for another planted seed? Bigger Garden (#483) raises the limit.
func _seed_room() -> bool:
	return seeds.size() < Upgrades.seed_cap(RunData.upgrade_count(Upgrades.UPGRADE_BIGGER_GARDEN))


# The rarity of a seed the board plants itself: common, unless Rich Soil (#483) is
# owned. No copy, no random number.
func _planted_rarity() -> String:
	var copies: int = RunData.upgrade_count(Upgrades.UPGRADE_RICH_SOIL)
	if copies <= 0:
		return SeedData.COMMON
	var odds: Array = Upgrades.rich_odds(copies)
	var roll: float = randf()
	if roll >= odds[0] + odds[1]:
		return SeedData.COMMON
	RunData.stat_add("rich_seeds", 1)
	return SeedData.RARE if roll < odds[1] else SeedData.UNCOMMON


# Gardener (passive): a refilled cell may plant a seed while there is room.
# Returns true when a seed was planted.
func _gardener_roll(cell: Vector2i) -> bool:
	if not _player_has_joker("gardener"):
		return false
	if not _seed_room() or randf() >= GARDENER_SEED_CHANCE or seeds.has(cell):
		return false
	return place_seed(cell, _planted_rarity())


# Round start (fresh-grid path, next to spawn_jelly_tiles), #483: Perennials puts the last
# round's seeds back where they were, then Seedbed plants new ones while there is room.
func spawn_seed_tiles() -> void:
	if RunData.upgrade_count(Upgrades.UPGRADE_PERENNIALS) > 0:
		for row in RunData.garden:
			if not (row is Array and row.size() == 4 and SeedData.TIMERS.has(str(row[2]))):
				continue
			var cell := Vector2i(int(row[0]), int(row[1]))
			if place_seed(cell, str(row[2])):   # false off the board or on another seed
				seeds[cell].timer = maxi(1, int(seeds[cell].timer) - maxi(0, int(row[3])))
				RunData.stat_add("garden_kept")
		_refresh_seed_overlay()
	var fresh: int = mini(RunData.upgrade_count(Upgrades.UPGRADE_SEEDBED), Upgrades.SEEDBED_MAX_COPIES)
	if fresh <= 0:
		return
	var free: Array = []
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			if not seeds.has(Vector2i(x, y)):
				free.append(Vector2i(x, y))
	free.shuffle()
	for i in range(mini(fresh, free.size())):
		if not _seed_room():
			return
		place_seed(free[i], _planted_rarity())
		RunData.stat_add("seedbed_seeds")


# The seeds on the board as RunData.garden keeps them. Growth is counted in waterings
# received, so a Rainfall bought before the next round helps these too.
func garden_snapshot() -> Array:
	var cells: Array = seeds.keys()
	cells.sort()
	return cells.map(func(c: Vector2i) -> Array:
		var rarity: String = str(seeds[c].rarity)
		return [c.x, c.y, rarity, maxi(0, SeedData.timer_for(rarity) - int(seeds[c].timer))])


# Seed Packets (#112): delegates to BoardConsumables.
func is_seed_packet_armed(rarity: String) -> bool:
	return _armed_consumable == "seed_packet_" + rarity


func arm_seed_packet(rarity: String) -> bool:
	return _consumables.arm_seed_packet(rarity)


func _handle_seed_packet_click(cell: Vector2i) -> void:
	_consumables._handle_seed_packet_click(cell)


# Cherry Pick helpers — polled by Main to drive the HUD button.
func is_cherry_pick_armed() -> bool:
	return _armed_consumable == "cherry_pick"


# Called by Main when the player presses the Cherry Pick button. Arms the next
# board click to destroy a non-super candy. Clears any pending tile selection
# so the armed click isn't accidentally treated as a swap start. Returns false
# if no charges remain or one is already armed.
func arm_cherry_pick() -> bool:
	return _arm_consumable("cherry_pick")


# Shared helper for arm_cherry_pick / arm_super_cherry_pick / arm_barrel_roll.
# Returns false if the player has no charges of that consumable or if it's
# already armed. Puts away any other armed consumable first (they're mutually
# exclusive).
func _arm_consumable(kind: String) -> bool:
	if RunData.count_consumable(kind) <= 0 or _armed_consumable == kind:
		return false
	_disarm()
	_armed_consumable = kind
	return true


# Puts the armed consumable away; every arm, use and cancel goes through here.
# A Wildcard Candy with placements left is already spent, so it is armed again.
func _disarm() -> void:
	_drop_picks()
	if _wildcard_charges_remaining >= WILDCARD_PLACEMENTS_PER_USE:
		_wildcard_charges_remaining = 0   # not placed yet, so not spent
	_armed_consumable = "wildcard_candy" if _wildcard_charges_remaining > 0 else ""


# Lets go of a candy picked for a swap or for Swap Anywhere.
func _drop_picks() -> void:
	for cell in [selected, _swap_anywhere_first_cell]:
		if cell != Vector2i(-1, -1):
			_set_highlight(cell, false)
	selected = Vector2i(-1, -1)
	_swap_anywhere_first_cell = Vector2i(-1, -1)


# Tile Freeze (#156).
func is_tile_freeze_armed() -> bool:
	return _armed_consumable == "tile_freeze"


func arm_tile_freeze() -> bool:
	return _arm_consumable("tile_freeze")


# Delegates to BoardConsumables._handle_tile_freeze_click.
func _handle_tile_freeze_click(cell: Vector2i) -> void:
	_consumables._handle_tile_freeze_click(cell)


# Delegates to BoardConsumables._handle_cherry_pick_click.
func _handle_cherry_pick_click(cell: Vector2i) -> void:
	await _consumables._handle_cherry_pick_click(cell)


# Super Cherry Pick helpers.
func is_super_cherry_pick_armed() -> bool:
	return _armed_consumable == "super_cherry_pick"


func arm_super_cherry_pick() -> bool:
	return _arm_consumable("super_cherry_pick")


# Delegates to BoardConsumables._handle_super_cherry_pick_click.
func _handle_super_cherry_pick_click(cell: Vector2i) -> void:
	await _consumables._handle_super_cherry_pick_click(cell)


# Wildcard Candy helpers.
# The item is consumed on the FIRST placement (matches Chromatic Bomb's
# "modal closes = commit" pattern). Pressing the button again BEFORE the first
# placement disarms with no consumption; pressing it AFTER is a no-op since
# the player is mid-use, or goes back to the placements left when another item
# was armed in between.
func is_wildcard_candy_armed() -> bool:
	return _armed_consumable == "wildcard_candy"


func wildcard_charges_remaining() -> int:
	return _wildcard_charges_remaining


# Delegates to BoardConsumables.arm_wildcard_candy.
func arm_wildcard_candy() -> bool:
	return _consumables.arm_wildcard_candy()


# Delegates to BoardConsumables._handle_wildcard_candy_click.
func _handle_wildcard_candy_click(cell: Vector2i) -> void:
	_consumables._handle_wildcard_candy_click(cell)


# Barrel Roll helpers.
func is_barrel_roll_armed() -> bool:
	return _armed_consumable == "barrel_roll"


# A second press puts it away, unspent: frozen candies can leave it no legal target (#156).
func arm_barrel_roll() -> bool:
	if _armed_consumable == "barrel_roll":
		_disarm()
		return false
	return _arm_consumable("barrel_roll")


# Delegates to BoardConsumables._handle_barrel_roll_click.
func _handle_barrel_roll_click(cell: Vector2i) -> void:
	await _consumables._handle_barrel_roll_click(cell)


# Delegates to BoardConsumables.use_chromatic_bomb.
func use_chromatic_bomb(color: int) -> void:
	await _consumables.use_chromatic_bomb(color)


# Delegates to BoardConsumables.use_reshuffle.
func use_reshuffle() -> void:
	await _consumables.use_reshuffle()


# --- Detonator --------------------------------------------------------------
# Click any tile → destroy the 5-tile "+" shape (center + 4 cardinals) and score
# normally. Bombs and cotton candy inside the + are skipped (no defuse, no spread).
# Supers in the + pop like any candy; their effects do not fire.

func is_detonator_armed() -> bool:
	return _armed_consumable == "detonator"


func arm_detonator() -> bool:
	return _arm_consumable("detonator")


# Delegates to BoardConsumables._handle_detonator_click.
func _handle_detonator_click(cell: Vector2i) -> void:
	await _consumables._handle_detonator_click(cell)


# --- Color Convert ----------------------------------------------------------
# Two-color picker (Main shows ShapeColorPicker twice). Converts one random
# tile of from_color into to_color, then runs a cascade (the converted tile
# may join a match). Skips bombs, supers, cotton candy, and wildcards.

func is_color_convert_armed() -> bool:
	return _armed_consumable == "color_convert"


# Player picks the TO color first (via ShapeColorPicker in Main), then clicks
# the specific tile they want to convert. Board click dispatches to _handle_color_convert_click.
var _color_convert_target: int = -1

# Delegates to BoardConsumables.arm_color_convert.
func arm_color_convert(to_color: int) -> void:
	_consumables.arm_color_convert(to_color)


# Delegates to BoardConsumables._handle_color_convert_click.
func _handle_color_convert_click(cell: Vector2i) -> void:
	await _consumables._handle_color_convert_click(cell)


# --- Tommy's items pack — May 14 2026 ----------------------------------------

func is_super_converter_armed() -> bool:
	return _armed_consumable == "super_converter"


# Delegates to BoardConsumables (#152).
func arm_super_converter() -> bool:
	return _consumables.arm_super_converter()


func _handle_super_converter_click(cell: Vector2i) -> void:
	await _consumables._handle_super_converter_click(cell)


# --- Sugar Crusher ------------------------------------------------------------
# Click a tile: if click is in the left half of the board (x <= 3) destroy the
# entire row; if click is in the right half (x >= 4) destroy the entire column.
# Tiles score normally. Supers in the row/col do NOT activate (just pop).

func is_sugar_crusher_armed() -> bool:
	return _armed_consumable == "sugar_crusher"


func arm_sugar_crusher() -> bool:
	return _arm_consumable("sugar_crusher")


# Delegates to BoardConsumables._handle_sugar_crusher_click.
func _handle_sugar_crusher_click(cell: Vector2i) -> void:
	await _consumables._handle_sugar_crusher_click(cell)


# --- Sticky Candy -------------------------------------------------------------
# Arm it; next swap is committed regardless of match requirement.
# Resolution: sticky_candy check in _try_swap fires BEFORE the Reckless check.

func arm_sticky_candy() -> bool:
	if RunData.count_consumable("sticky_candy") <= 0:
		return false
	if RunData.sticky_candy_armed:
		return false
	RunData.consume("sticky_candy")
	RunData.sticky_candy_armed = true
	return true


func is_sticky_candy_armed() -> bool:
	return RunData.sticky_candy_armed


# --- Swap Anywhere ------------------------------------------------------------
# Two-click consumable. First click marks a tile; second swaps it with any
# other tile. Resulting swap still needs a match or it follows Reckless logic.

func is_swap_anywhere_armed() -> bool:
	return _armed_consumable == "swap_anywhere"


# Delegates to BoardConsumables.arm_swap_anywhere.
func arm_swap_anywhere() -> bool:
	return _consumables.arm_swap_anywhere()


# Delegates to BoardConsumables._handle_swap_anywhere_click.
func _handle_swap_anywhere_click(cell: Vector2i) -> void:
	await _consumables._handle_swap_anywhere_click(cell)


# --- Joker Wax ----------------------------------------------------------------
# Main picks the joker (JokerPicker), so no board click is needed: Board only has the
# arm / is-armed helpers. The doubling fires in _dispatch_joker_wax_effects.

func arm_joker_wax(joker_id: String) -> bool:
	if RunData.count_consumable("joker_wax") <= 0:
		return false
	RunData.consume("joker_wax")
	RunData.wax_joker_id = joker_id
	return true


func is_joker_wax_armed() -> bool:
	return RunData.wax_joker_id != ""


# --- Idle hint ----------------------------------------------------------------
# Passive replacement for the removed Color Sense consumable (#92). After
# IDLE_HINT_SECONDS with no player input on a settled board, the best available
# swap is highlighted through ColorSenseOverlay. Any click or key press clears
# it and restarts the timer. Gated by the Settings.idle_hint_enabled() toggle.
# #147: when exactly one swap is available (BoardMatcher.find_only_swap) it is
# highlighted immediately once the board settles, with no idle timer, governed
# by the same toggle. That highlight survives input and clears when the board
# changes (busy again / successful swap). A click or key press only takes the
# highlight away; the board is not searched again until it may have changed (#461).

func _tick_idle_hint(delta: float) -> void:
	if busy or _armed_consumable != "" or not Settings.idle_hint_enabled():
		_clear_idle_hint()
		return
	if not _single_hint_checked:
		_single_hint_checked = true
		var only: Dictionary = BoardMatcher.find_only_swap(grid)
		# A Spark Touch move is also legal, so the lone matching swap is not the only move.
		if not only.is_empty() and _spark_touch_move().is_empty():
			_single_hint_active = true
			_apply_hint_cells(only["cells"])
	if not _color_sense_cells.is_empty():
		return
	_idle_seconds += delta
	if _idle_seconds >= IDLE_HINT_SECONDS:
		_show_idle_hint()


func _show_idle_hint() -> void:
	var best: Dictionary = BoardMatcher.find_best_swap(grid)
	if best.is_empty():
		var touch: Array = _spark_touch_move()   # no match left: point at a Spark Touch move
		if touch.is_empty():
			_idle_seconds = 0.0
		else:
			_apply_hint_cells({touch[0]: true, touch[1]: true})
		return
	_apply_hint_cells(best["cells"])


func _apply_hint_cells(cells: Dictionary) -> void:
	_color_sense_cells = cells
	if _color_sense_overlay != null:
		_color_sense_overlay.highlighted_cells = _color_sense_cells
		_color_sense_overlay.queue_redraw()


# Anything that changes candies on a still board calls this, so the hint looks again.
func _clear_idle_hint() -> void:
	_single_hint_checked = false
	_hide_idle_hint()


func _hide_idle_hint() -> void:
	_idle_seconds = 0.0
	_single_hint_active = false
	if _color_sense_cells.is_empty():
		return
	_color_sense_cells = {}
	if _color_sense_overlay != null:
		_color_sense_overlay.highlighted_cells = {}
		_color_sense_overlay.queue_redraw()


func _input(event: InputEvent) -> void:
	# A drag is followed here, not in _unhandled_input: a swipe may end over a panel
	# beside the board, which would swallow the release (#429).
	if _drag_origin != Vector2i(-1, -1) and event is InputEventMouse:
		var at: Vector2 = (make_input_local(event) as InputEventMouse).position
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_on_board_release(at)
		elif event is InputEventMouseMotion:
			if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
				_on_board_drag(at)
			else:
				_cancel_drag()   # let go outside the window
	if _single_hint_active:
		return  # only-available-match highlight stays until the board changes (#147)
	if (event is InputEventMouseButton or event is InputEventKey) and event.is_pressed():
		_hide_idle_hint()


# --- Gravity Wedge ------------------------------------------------------------
# Arm flag in RunData; consumed at the start of the next _resolve_cascade call.

func arm_gravity_wedge() -> bool:
	if RunData.count_consumable("gravity_wedge") <= 0:
		return false
	RunData.consume("gravity_wedge")
	RunData.gravity_wedge_armed = true
	return true


# Called by Main to freeze the board at round end.
func disable() -> void:
	closed = true
	busy = true
	_wildcard_charges_remaining = 0
	_disarm()   # End round (#387) can come while one waits for its click
	set_process(false)
	_clear_idle_hint()
	if _hovered_super_cell != Vector2i(-1, -1):
		_hovered_super_cell = Vector2i(-1, -1)
		super_candy_unhovered.emit()


# Awards an arbitrary amount of score without triggering any match logic.
# Used by consumables like Score Burst.
# `popup` shows it over the board.
func add_score(amount: int, popup: bool = false) -> void:
	score += amount
	score_changed.emit(score)
	if popup and _fx != null:
		_fx.score_popup(Vector2.ONE * AeroFx.AREA * 0.5, amount)


func _swap_tiles(a: Vector2i, b: Vector2i) -> void:
	var ta: Node2D = grid[a.x][a.y]
	var tb: Node2D = grid[b.x][b.y]
	grid[a.x][a.y] = tb
	grid[b.x][b.y] = ta
	var tween: Tween = create_tween().set_parallel(true)
	if ta != null:
		tween.tween_property(ta, "position", _grid_to_pos(b.x, b.y), _anim(SWAP_TIME))
	if tb != null:
		tween.tween_property(tb, "position", _grid_to_pos(a.x, a.y), _anim(SWAP_TIME))
	await tween.finished


# --- Cascade resolution -----------------------------------------------------

# `touched` (Spark Touch, #149): super cells that fire in the first wave with no match.
func _resolve_cascade(start_depth: int = 0, touched: Array = []) -> void:
	# cascade_depth is 0-based: depth 0 is the first match resolution after
	# the player's swap, depth 1 is the first cascading follow-up, etc.
	# Cascade Bonus (if owned) scales only depth >= 1 — the initial match
	# always scores at base rate so a non-chaining swap isn't penalised.
	#
	# Each wave builds a `wave` context dict that collects bonuses and
	# side-effects from on-match jokers and super candy activations. The
	# context is consumed by scoring and popping at the end of the wave.
	# Cascade-scoped state — carried across waves within one cascade:
	#   combo_seed_bonus   (+3/activation, persists) — from Combo Seed (square)
	#   mult_surge_bonus   (+1/activation, persists) — from Mult Surge (intersection)
	#   gravity_frozen     — latches once Freeze Frame (square) fires; pauses
	#                        gravity + refill for the remainder of the cascade
	#                        (the chain usually dies soon after since no new
	#                        tiles arrive to match). When no match is left it
	#                        thaws: gravity and refill run once and the loop goes
	#                        on, so the board never ends with holes (#321).
	#   gravity_direction  — "down" by default; Gravity Flip
	#                        (intersection) starts a spin (gravity_spin) that
	#                        rotates it one step after every wave; resets when
	#                        the cascade ends (local var).
	# start_depth > 0 continues a swap's chain (Paint's repaint cascade, #136): the matches it
	# pops are follow-ups, not the swap's own match, and the per-swap lightning budget carries on.
	# The repaint cascade also continues the swap cascade's chain state (_paint_chain): depth
	# (so it stays a follow-up), Combo Seed / Mult Surge bonuses, the Cascade Score total, and
	# the gravity direction and spin the swap cascade ended with.
	var carried: Dictionary = {}
	if start_depth > 0:
		carried = _paint_chain
		_paint_chain = {}
	var cascade_depth: int = maxi(start_depth, int(carried.get("depth", 0)))
	if start_depth == 0:
		_lightning_budget = Lightning.POPS_PER_SWAP_CAP   # chain lightning cap is per swap (#185)
	var combo_seed_bonus: int = int(carried.get("combo_seed", 0))
	var mult_surge_bonus: int = int(carried.get("mult_surge", 0))
	var gravity_frozen: bool = false
	# Cascade Score win condition — sum of every wave's score within this
	# single cascade chain. Updated per-wave; we call update_best_cascade_score()
	# once the loop exits so RunData tracks the round's best chain total.
	var cascade_score_total: int = int(carried.get("score_total", 0))
	# Gravity Wedge: if armed, flip gravity for this cascade only.
	# Consumed here (cleared immediately) so only the first cascade of the swap benefits;
	# a repaint cascade never consumes it (it keeps the direction carried from the swap).
	var wedge_active: bool = RunData.gravity_wedge_armed and start_depth == 0
	if wedge_active:
		RunData.gravity_wedge_armed = false
		gravity_wedge_used.emit()
	# Gravity Shift boss seeds the cascade with the pre-rolled pending direction
	# (visible on the HUD before the swap). Other paths leave it at "down".
	# Once the cascade is running, Gravity Flip super still flips it via
	# wave.gravity_flipped as before.
	var gravity_direction: String = pending_gravity_direction
	if wedge_active and gravity_direction == "down":
		gravity_direction = "right"
	# Gravity Flip spin (cascade-local): once a Gravity Flip fires, gravity rotates
	# one step after EVERY wave for the rest of this cascade. Consumable waves
	# (Cherry Pick etc.) never set it, so they do not spin.
	var gravity_spin: bool = false
	if not carried.is_empty():
		gravity_direction = str(carried.get("direction", gravity_direction))
		gravity_spin = bool(carried.get("spin", false))
	if _gravity_flip_carry > 0 and start_depth == 0:   # the next swap's, not the repaint cascade's
		# Carried over from a polished Gravity Flip: the spin starts this cascade.
		gravity_spin = true
		gravity_direction = next_spin_direction(gravity_direction)
		_gravity_flip_carry -= 1
	# Drought boss: refills are suppressed inside the cascade. The cleared
	# count is cumulative across the whole round — every match adds to it,
	# every refill earned deducts the current threshold. Refills fire at the
	# end of each cascade (and loop while bank still ≥ threshold so a single
	# big swap can chain multiple refills).
	var wave_boss_active: bool = RunData.current_boss_id == Bosses.BOSS_WAVE
	var wave_refilled_this_cascade: bool = false
	# Cascade safety: track whether the last iteration deferred gravity (so the
	# board may have null cells at loop exit) and cap total iterations so a
	# pathological chain can't freeze the game. See Jory 2026-05-21 feedback.
	var last_iter_deferred: bool = false
	var cascade_iterations: int = 0
	while true:
		cascade_iterations += 1
		if cascade_iterations > MAX_CASCADE_ITERATIONS:
			push_error("Cascade resolver exceeded %d iterations — breaking. Board state will be settled by the final-settle pass." % MAX_CASCADE_ITERATIONS)
			break
		# Spark Touch (#149): in its first wave the touched supers stand in for the
		# matches, with no groups, so nothing that needs a match fires or is spent.
		var touch_wave: bool = not touched.is_empty()
		var matches: Array = touched if touch_wave else BoardMatcher.find_all_matches(grid)
		touched = []
		# Stone slams (#482): once no match is left and the board has settled, stones that
		# fell this move first crush the candies under them and fall on, then slam. Each is a
		# wave of its own with no match groups.
		var crushes: Array = _crush_sources(gravity_direction) if matches.is_empty() and not gravity_frozen else []
		var impacts: Array = _impact_sources() if matches.is_empty() and crushes.is_empty() and not gravity_frozen else []
		if matches.is_empty() and crushes.is_empty() and impacts.is_empty():
			# Drought boss: if the cumulative bank has reached the threshold,
			# fire a refill, deduct the threshold, bump it for next time, and
			# loop so newly spawned tiles can form fresh matches.
			if wave_boss_active and _wave_cleared >= _wave_threshold:
				await _refill(gravity_direction)
				_wave_cleared -= _wave_threshold
				_wave_threshold += WAVE_THRESHOLD_INCREMENT
				wave_refilled_this_cascade = true
				continue
			# Freeze Frame (#321): the chain has run out of matches while gravity was
			# held, so the board still has the popped holes. Thaw, let everything
			# fall and refill, then loop once more: the settled board may hold fresh
			# matches, and the cascade must not stop with holes on the board.
			if gravity_frozen:
				gravity_frozen = false
				await _settle_board(gravity_direction, wave_boss_active)
				continue
			break
		var matchless_wave: bool = touch_wave or matches.is_empty()
		if matches.is_empty():
			cascade_depth = maxi(cascade_depth, 1)   # a follow-up, also after a consumable (#482)
		# Win conditions pack — May 14 2026: Cascade Chain counts each wave that
		# fires as a follow-on cascade (cascade_depth > 0). depth 0 is the
		# direct player-swap match; depth 1+ are the cascade events.
		# A swap with a 3-deep chain contributes 2 events (depths 1 and 2).
		# Consumable cascades that call _resolve_cascade separately also count
		# (spec says Cherry Pick / Barrel Roll / Chromatic Bomb DO count).
		if cascade_depth > 0:
			RunData.stat_add("cascades")  # round stats (#99), always on
		if cascade_depth > 0 and RunData.tracks_win(RunData.WIN_CASCADE_CHAIN):
			RunData.bump_cascade_events()
		# Classify shapes BEFORE popping so super candy anchors can survive.
		var groups: Array = [] if matchless_wave else BoardMatcher.classify_match_shapes(grid)
		# Spreading Cotton Candy boss: every SPREAD_CC_THRESHOLD match groups,
		# convert one tile to cotton candy and bump the win target proportionally.
		# Base variant only counts swap-initiated matches (cascade_depth == 0)
		# so cascades aren't punishing. Endless variant counts every wave.
		var spread_active: bool = (
			RunData.current_boss_id == Bosses.BOSS_SPREADING_CC_ENDLESS
			or (RunData.current_boss_id == Bosses.BOSS_SPREADING_CC and cascade_depth == 0)
		)
		if spread_active:
			_spread_cc_match_count += groups.size()
			# Spread accumulator drained AFTER cotton_candy_destroyed.emit so a
			# wave that destroys the final cotton candy isn't robbed by a queued
			# spread on the same swap. See drain loop below.
		# Win conditions pack — May 14 2026: count long match groups (size >= 4).
		# Square 2×2 is 4 tiles and counts. Super Activation owns the "supers"
		# axis — we do NOT exclude groups that will produce a super here.
		for _grp in groups:
			if int(_grp.cells.size()) >= 4:
				RunData.stat_add("long")  # round stats (#99), always on
		if RunData.tracks_win(RunData.WIN_LONG_MATCH):
			for _grp in groups:
				if int(_grp.cells.size()) >= 4:
					RunData.bump_long_matches()
		# Per-wave context. Dispatchers write bonuses/refunds/destroys here;
		# scoring + popping consume it at the end of the wave.
		var wave: Dictionary = _new_wave(cascade_depth, cascade_depth + combo_seed_bonus + mult_surge_bonus)
		wave.merge({
			"from_cascade": true,              # not an item pop: Devotion applies (#137)
			"gravity_direction": gravity_direction,   # the fall direction this wave scores under (#131)
			"skip_gravity": gravity_frozen,    # carries forward once armed
			"lightning_cells": {},             # Vector2i -> true, cells popped by chain lightning (#185)
			"touch": matchless_wave,           # no match: a Spark Touch (#149), stone crush or slam (#482) wave
		}, true)
		# Apprentice: on the first match of the round, fire the FIRST on_match
		# joker's effect again, once per Apprentice copy. Scans slots left to
		# right for the first on_match joker that would fire; the player sets
		# that order by dragging slots (#139).
		var apprentice_copies: int = RunData.count_permanent("apprentice")
		var run_apprentice: bool = apprentice_copies > 0 and not RunData.apprentice_used and not groups.is_empty()
		# On-match effects first — fires per group, BEFORE super candy
		# activations so Score Mirror / Combo Seed don't clobber their flat
		# bonus additions.
		_dispatch_on_match_effects(groups, wave)
		# Joker Wax: double a chosen joker's effect on next match, then clear.
		_dispatch_joker_wax_effects(groups, wave)
		if run_apprentice:
			# First on_match joker (in slot order) whose replay would really do
			# something. The use is only spent when one fires (#82).
			var first_on_match_id: String = ""
			for jid in RunData.active_jokers():
				if Jokers.by_id(jid).get("category", "") == "on_match" and _on_match_would_fire(jid, groups, wave):
					first_on_match_id = jid
					break
			if first_on_match_id != "":
				RunData.apprentice_used = true
				for _ac in range(apprentice_copies):
					_dispatch_on_match_effects_for_joker(first_on_match_id, groups, wave)
		# Activate every super candy currently in a match. Each activation
		# dispatches its joker-effect list into `wave`.
		var activated_cells: Dictionary = {}
		for c in matches:
			var tile = grid[c.x][c.y]
			if tile != null and tile.is_super and not activated_cells.has(c):
				activated_cells[c] = true
				_activate_super_candy(tile, c, wave)
				# Echo: first super activation each round fires twice.
				# Joker Polish on a super-creating joker already doubles inside
				# _activate_super_candy. Echo doubles on the OUTSIDE.
				# Combined (Joker Polish + Echo): 4 dispatches total — intended.
				# A super without effects (#157) has nothing to echo and leaves it unused.
				if RunData.count_permanent("echo") > 0 and not RunData.echo_used and not tile.effects.is_empty():
					RunData.echo_used = true
					_activate_super_candy(tile, c, wave)
		# Relay (#141): after the wave's on-match jokers and super activations,
		# fire each Relay's right neighbour if its left one fired. Before the
		# chain below, so supers a relayed effect destroys still activate.
		_dispatch_relays(groups, wave)
		# Hot Cells (#132): the last place a replay can run in this wave, so the
		# paid cells are used up now, after Wax / Apprentice / Relay paid on them.
		_consume_hot_cells(wave)
		# Blast upgrade (#260): before the chain too, so supers a blast hits activate.
		_apply_blast_upgrade(groups, wave)
		# Stone slams (#482): before the chain too, so supers and glass they hit go off.
		_resolve_crushes(crushes, wave)
		_resolve_impacts(impacts, wave)
		# Chain: effects like Row/Column Clearer can destroy other super candies
		# via extra_destroys. Keep scanning until no new super candies are found.
		# dict.keys() captures the current key set, so new destroys added during
		# _activate_super_candy are picked up on the next iteration of the while.
		var keep_chaining: bool = true
		while keep_chaining:
			keep_chaining = false
			for c in wave.extra_destroys.keys():
				if activated_cells.has(c):
					continue
				var ct = grid[c.x][c.y]
				if ct != null and (ct as Tile).is_super:
					activated_cells[c] = true
					_activate_super_candy(ct, c, wave)
					keep_chaining = true  # new destroys may have been added
			# Glass (#122): shells among the popping cells shatter. Their shards may
			# hit supers or be followed by blasts over more glass, so go round again.
			if not _shatter_glass(matches, wave).is_empty():
				keep_chaining = true
		# Merge activation carry-forward state into cascade-scoped vars.
		if wave.combo_seed_added > 0:
			combo_seed_bonus += wave.combo_seed_added
		if wave.mult_surge_added > 0:
			mult_surge_bonus += wave.mult_surge_added
		if wave.combo_seed_added > 0 or wave.mult_surge_added > 0:
			wave.virtual_depth = cascade_depth + combo_seed_bonus + mult_surge_bonus
		if wave.freeze_frame_armed and not gravity_frozen:
			gravity_frozen = true
			wave.skip_gravity = true
		if wave.gravity_flipped and not gravity_spin:
			gravity_spin = true
			gravity_direction = next_spin_direction(gravity_direction)
		# Transmutes run on tile types before popping/scoring so affected tiles
		# score under their new color in this wave.
		for tm in wave.transmutes:
			_apply_transmute_now(int(tm.from_type), int(tm.to_type))
		# Plan super candy spawns — only one per group, and only for shapes
		# the player owns a joker for.
		var spawn_plan: Dictionary = _plan_super_candy_spawns(groups)
		# Spark upgrade (#261): pick the cells that get a wildcard after the pop.
		var spark_cells: Array = _plan_spark_wildcards(groups, spawn_plan)
		# Chain lightning (#185): charged candies popping this wave fire bolts. The
		# hit cells join extra_destroys, so the score/pop code below picks them up.
		var bolt_blocked: Dictionary = {}
		for bm in matches:
			bolt_blocked[bm] = true
		for bs in spawn_plan.keys():
			bolt_blocked[bs] = true
		# Lightning upgrade (#262): matched groups that roll the chance add one origin each.
		var bolt_origins: Array = _lightning_origins(matches, wave, spawn_plan)
		for uo in _lightning_upgrade_origins(groups, spawn_plan):
			if not bolt_origins.has(uo):
				bolt_origins.append(uo)
		var lightning_paths: Array = _fire_lightning(bolt_origins, wave, bolt_blocked)
		# Build the scoring set (matches ∪ extra_destroys, deduped) and the
		# full pop set (scoring set ∪ void_destroys).
		var score_cells: Array = []
		var seen: Dictionary = {}
		for m in matches:
			if not seen.has(m):
				seen[m] = true
				score_cells.append(m)
		for e in wave.extra_destroys.keys():
			if not seen.has(e):
				seen[e] = true
				score_cells.append(e)
		var pop_cells: Array = score_cells.duplicate()
		for v in wave.void_destroys.keys():
			if not seen.has(v):
				seen[v] = true
				pop_cells.append(v)
		# Stones (#116) are never scored or popped: a blast that covers one counts as one
		# hit on it (below), same as an adjacent match.
		var stone_direct: Array = _extract_stones(score_cells)
		_extract_stones(pop_cells)
		# Map each cell in any match group to its resolved color. Used by
		# _score_wave + tiles_scored emit so wildcards score and count under
		# the run color they joined, not their meaningless underlying type.
		var cell_colors: Dictionary = {}
		for g in groups:
			for gc in g.cells:
				cell_colors[gc] = g.type
		# Count tile types in score_cells (post-transmute) and emit for
		# color-collection win condition tracking in Main.
		var _type_counts: Dictionary = _count_colors(score_cells, cell_colors)
		# Bolt cells that reach tiles_scored (#185).
		var bolt_scored: Array = score_cells.filter(func(c: Vector2i) -> bool: return wave.lightning_cells.has(c))
		for n in _count_colors(bolt_scored, cell_colors).values():
			RunData.stat_add("lightning_credited", n)
		if not _type_counts.is_empty():
			tiles_scored.emit(_type_counts)
			# Win conditions pack — May 14 2026: track per-color matches for Rainbow.
			if RunData.tracks_win(RunData.WIN_RAINBOW):
				for _rc in _type_counts.keys():
					RunData.bump_rainbow_color(int(_rc))
		# Jelly Farmer (#127) and Jelly Starter (#485): pay for the layers this wave is
		# about to peel (scored cells only), before scoring; the peel itself happens below.
		if not matchless_wave:
			_apply_jelly_farmer_pay(_layer_cells(score_cells, wave), wave)
			_apply_jelly_starter_pay(_layer_cells(score_cells, wave), wave)
		# Score the wave (shape mults × cascade mult on virtual depth).
		var gained: int = _score_wave(score_cells, wave, cell_colors)
		score += gained
		score_changed.emit(score)
		_show_score(score_cells, gained, cascade_depth > 0)
		# Patience is Key (pre-EA rework): at the end of every wave that scored,
		# pay +$1 per super candy still sitting on the board × copies. The
		# joker also boosts cascade mult inside _score_wave; the gold trickle
		# gives "hold supers" a passive income engine independent of Mult Lock
		# combos. count_super_candies() counts SURVIVING supers — supers that
		# just activated this wave are already popped, so they don't double-count.
		if gained > 0 and _player_has_joker("patience_is_key"):
			var patience_copies: int = RunData.count_joker_copies("patience_is_key")
			var idle_supers: int = count_super_candies()
			if patience_copies > 0 and idle_supers > 0:
				RunData.add_gold(int(float(patience_copies * idle_supers) * RunData.gold_gain_multiplier()))
		# Win conditions pack — May 14 2026: track best single-wave score.
		RunData.stat_max("best_wave", gained)  # round stats (#99)
		if RunData.tracks_win(RunData.WIN_WAVE_SCORE):
			RunData.update_best_wave_score(gained)
		# Cascade Score post-PR: sum across all waves in this cascade chain.
		cascade_score_total += gained
		# Forward any refunded moves to Main so the HUD updates.
		if wave.moves_refunded > 0:
			move_refunded.emit(wave.moves_refunded)
		# Stones hit the ground first (#482): whatever they break or set off follows.
		await _play_slams(wave.get("impact_paths", []))
		# Pop everything except super candy anchors (those are promoted below).
		if not lightning_paths.is_empty() and is_inside_tree() and _lightning_overlay != null:
			await _lightning_overlay.play(lightning_paths, func(lc: Vector2i) -> Vector2: return _grid_to_pos(lc.x, lc.y), _anim(BOLT_TIME))
		# Blast explosion (#313): starts as the blasted cells pop and plays over the pop.
		if wave.has("blast_centers") and is_inside_tree() and _blast_overlay != null:
			_blast_overlay.play(wave.blast_centers, func(bc: Vector2i) -> Vector2: return _grid_to_pos(bc.x, bc.y), float(TILE_SIZE), _anim(BLAST_TIME))
		_play_shards(wave.get("shard_paths", []))
		if cascade_depth > 0:
			Sfx.chime(cascade_depth)   # climbs with each follow-on wave (#426)
		await _pop_matches(pop_cells, spawn_plan)
		_place_spark_wildcards(spark_cells)
		_place_refracted()
		# Win conditions pack — May 14 2026: track best single resolution destroy count.
		# pop_cells includes score_cells + void_destroys (super clears, etc.) — the
		# full count for this resolution, matching the Big Pop design spec.
		RunData.stat_max("big_pop", pop_cells.size())  # round stats (#99)
		if not wave.lightning_cells.is_empty():
			RunData.stat_max("lightning_wave_pop", pop_cells.size())
		if RunData.tracks_win(RunData.WIN_BIG_POP):
			RunData.update_best_pop_size(pop_cells.size())
		# Cotton candy: destroy obstacle tiles adjacent to any cleared cell this wave.
		await _destroy_adjacent_cotton_candy(_layer_cells(pop_cells, wave))
		# Jelly: decrement layers under each popped cell this wave.
		var _jelly_count: int = _damage_jelly_at(_layer_cells(pop_cells, wave))
		if _jelly_count > 0:
			jelly_layer_destroyed.emit(_jelly_count)
			_refresh_jelly_overlay()
		# Jelly Farmer (#127): lay after the peel so a fresh layer survives this wave.
		_jelly_farmer_lay(wave)
		# Seeds: one watering for this wave (#111); a hatch explosion pops here. It
		# spares what this match leaves behind: its super candies and Spark wildcards (#476).
		var _seed_blast: Array = _water_seeds(_layer_cells(pop_cells, wave), spawn_plan)
		stone_direct.append_array(_extract_stones(_seed_blast))   # a hatch blast is one hit on a stone (#116)
		if not _seed_blast.is_empty():
			var _blast_keep: Dictionary = spawn_plan.duplicate()
			for sc in spark_cells:
				_blast_keep[sc] = true
			await _pop_matches(_seed_blast, _blast_keep)
		# Spreading Cotton Candy boss: drain queued spreads now, after every removal
		# of this wave (a hatch blast included). Gated on
		# `cotton_candy_destroyed < cotton_candy_target` so a wave that just
		# cleared the final cotton candy doesn't re-bump the target and rob
		# the player of the win. The signal handler runs synchronously, so the
		# win progress already reflects this wave's destroys.
		if spread_active:
			while _spread_cc_match_count >= SPREAD_CC_THRESHOLD:
				_spread_cc_match_count -= SPREAD_CC_THRESHOLD
				if RunData.win_progress(RunData.WIN_COTTON_CANDY) >= RunData.win_target(RunData.WIN_COTTON_CANDY):
					break
				_spread_one_cotton_candy(pop_cells)
		# Stones: one hit per stone per wave (adjacent to a cleared cell, or blasted).
		# gravity_direction, not the wave's: a Gravity Flip in this wave already turned it (#482).
		await _hit_stones(_layer_cells(pop_cells, wave), stone_direct, wave.get("impact_owner", {}), gravity_direction)
		var late: int = _score_late(wave)   # Dense Ore, Harvest, Shatterstorm: part of this wave and this chain (#482)
		if late > 0:
			cascade_score_total += late
			RunData.stat_max("best_wave", gained + late)
			if RunData.tracks_win(RunData.WIN_WAVE_SCORE):
				RunData.update_best_wave_score(gained + late)
		if not spawn_plan.is_empty():
			Sfx.clink()   # a super candy forms (#426)
		for cell in spawn_plan.keys():
			var tile = grid[cell.x][cell.y]
			if tile != null:
				var info: Dictionary = spawn_plan[cell]
				var st: Tile = tile as Tile
				# Pin the underlying type to the run's resolved color. For a
				# non-wildcard anchor this is a no-op (anchor already matched
				# that color); for a wildcard anchor it gives the new super a
				# stable color identity for rendering. mark_super() then flips
				# is_wildcard back to true so the super is wild in detection.
				st.set_type(int(info.type))
				st.mark_super(info.shape, info.effect_ids)
				st.set_freeze(0)   # the match used up the frozen candy (#156)
		_apply_growth_upgrades(groups, gravity_direction)   # Crystallize and Sow (#430), Boulder (#482), Jelly Starter (#485)
		_roll_viruses(groups)
		# Drought boss: every scored tile counts toward the wave threshold.
		# Accumulated cumulatively (across cascades and swaps) — bank carries
		# until enough is banked to cross the current threshold. A refill is
		# checked when the loop next sees an empty match list (see top of while).
		if wave_boss_active:
			_wave_cleared += score_cells.size()
		# Spawn-cascade chain: if a freshly-spawned super is already aligned
		# with same-color neighbors (treating itself as a wildcard), defer
		# gravity for this iteration so the next `find_all_matches` at the top
		# of the while loop sees the super in place and chains the new match.
		# Without this, gravity would pull the super out of alignment to fill
		# the just-popped holes and the natural cascade would be missed.
		var defer_gravity_for_spawn: bool = false
		if not spawn_plan.is_empty():
			var post_spawn_matches: Array = BoardMatcher.find_all_matches(grid)
			if not post_spawn_matches.is_empty():
				var post_spawn_set: Dictionary = {}
				for pc in post_spawn_matches:
					post_spawn_set[pc] = true
				for spawn_cell in spawn_plan.keys():
					if post_spawn_set.has(spawn_cell):
						defer_gravity_for_spawn = true
						break
		# Gravity + refill, unless Freeze Frame has paused them for the rest
		# of this cascade. Gravity direction may have been flipped by Gravity
		# Flip (intersection); resets to "down" once the cascade ends.
		# Drought boss suppresses the in-cascade refill — tiles still fall to
		# fill gaps, but no new tiles spawn from above until the threshold is hit.
		if not wave.skip_gravity and not defer_gravity_for_spawn:
			await _settle_board(gravity_direction, wave_boss_active)
			last_iter_deferred = false
		else:
			last_iter_deferred = defer_gravity_for_spawn
		cascade_depth += 1
		# Gravity Flip: rotate before the next wave (the activation wave already
		# rotated once above). Skipped while Freeze Frame holds gravity.
		if gravity_spin and not gravity_frozen:
			gravity_direction = next_spin_direction(gravity_direction)
		# Compound Sweetness: track wave index within this swap's cascade.
		_compound_sweetness_wave_index += 1
		# Cash Cascade: track the deepest cascade depth reached this round.
		if cascade_depth > RunData.max_cascade_depth_this_round:
			RunData.max_cascade_depth_this_round = cascade_depth
	# Cascade safety final-settle: if the last iteration deferred gravity (or
	# the iteration cap fired), the grid may have null cells. Run one gravity
	# + refill pass so the cascade always exits with a fully populated board.
	# Without this, _resolve_deadlock can hit null grid[0][0] in
	# _seed_guaranteed_match and freeze. Jory 2026-05-21 feedback.
	# A cascade that ends while Freeze Frame still holds gravity (iteration cap)
	# settles too (#321).
	if last_iter_deferred or cascade_iterations > MAX_CASCADE_ITERATIONS or gravity_frozen:
		await _settle_board(gravity_direction, wave_boss_active)
	if not _paint_pending:
		_reset_move_limits()
	_strip_blackout_glass()
	# Drought boss: emit the final wave state so the HUD reflects how close the
	# player is to the next refill. Fires even on no-match swaps (cleared
	# unchanged from previous emit but threshold may have moved).
	if wave_boss_active:
		wave_state_changed.emit(_wave_cleared, _wave_threshold, wave_refilled_this_cascade)
	# Cascade Score win condition — commit this cascade's running total. We emit
	# score_changed below via Main's _on_score_changed-driven refresh, so the
	# HUD will pick up the new best if it bumped.
	RunData.stat_max("best_cascade", cascade_score_total)  # round stats (#99)
	if RunData.tracks_win(RunData.WIN_CASCADE_SCORE) and cascade_score_total > 0:
		RunData.update_best_cascade_score(cascade_score_total)
		score_changed.emit(score)
	# A swap cascade that owes Paint a repaint hands its chain on and leaves the deadlock check
	# and the arrow roll to _paint_after_swap (#136).
	if _paint_pending and start_depth == 0:
		_paint_chain = {
			"direction": gravity_direction, "spin": gravity_spin, "score_total": cascade_score_total,
			"combo_seed": combo_seed_bonus, "mult_surge": mult_surge_bonus, "depth": cascade_depth,
		}
		return
	# After cascade settles, check for deadlock and shuffle if needed.
	await _resolve_deadlock()
	# Re-roll the pending gravity direction so the HUD arrow updates before
	# the player's next swap. No-op for non-gravity-shift rounds. A repaint cascade (Paint,
	# #136) leaves the roll to _paint_after_swap, which rolls once when Paint is done.
	if start_depth == 0:
		roll_pending_gravity_direction()


# A fresh wave: what the dispatchers write into and scoring and popping read back.
static func _new_wave(cascade_depth: int = 0, virtual_depth: int = 0) -> Dictionary:
	return {
		"cascade_depth": cascade_depth,
		"virtual_depth": virtual_depth,    # the depth the cascade multiplier reads
		"bonus_chips": 0,                  # flat chips added to wave base
		"extra_destroys": {},              # Vector2i -> true (scored like matches)
		"void_destroys": {},               # Vector2i -> true (popped, NOT scored)
		"moves_refunded": 0,               # forwarded to move_refunded signal
		"combo_seed_added": 0,             # accumulates across activations
		"mult_surge_added": 0,             # accumulates across activations (P3)
		"freeze_frame_armed": false,       # true once any freeze_frame fired
		"skip_gravity": false,
		"gravity_flipped": false,          # set by Gravity Flip super (P3)
		"transmutes": [],                  # queued [{from_type, to_type}] transmutations
		"score_mirror_mult": 1.0,          # ×1.25 per Score Mirror activation this wave
	}


# The move is over: glass shatters (#122) and stone slams (#482) start fresh.
func _reset_move_limits() -> void:
	_glass_budget = _shatter_limit()
	_impact_budget = IMPACTS_PER_MOVE
	_stone_falls.clear()
	_stone_ways.clear()
	_stones_crushed.clear()


# Gravity, blackout and bomb passes, then refill: the full settle that leaves the
# board with no holes. Refill is skipped while the Drought boss suppresses it. `slam` is
# false when no cascade follows (see _apply_gravity, #482).
func _settle_board(direction: String, wave_boss_active: bool, slam: bool = true) -> void:
	await _apply_gravity(direction, slam)
	while await _pop_blackout_bottom_row():
		await _apply_gravity(direction, slam)
	while await _check_bomb_defuses():
		await _apply_gravity(direction, slam)
	if not wave_boss_active:
		await _refill(direction)


# Returns a dict of {anchor_cell: Vector2i -> {shape: String, effect_ids: Array}}
# representing which cells in the current match wave should survive popping
# and become super candies. Only shape categories the player owns a joker
# for produce spawns; the rest of the wave pops normally.
func _plan_super_candy_spawns(groups: Array) -> Dictionary:
	var plan: Dictionary = {}
	for g in groups:
		var category: String = BoardMatcher.shape_to_joker_category(g.shape)
		if category == "":
			continue
		if not RunData.has_joker_for_shape(category):
			continue
		var anchor: Vector2i = g.anchor
		if not _in_bounds(anchor):
			continue
		if plan.has(anchor):
			# Already claimed by an earlier group this wave — skip to avoid
			# overwriting. Edge case: two shape groups sharing an anchor.
			continue
		var jokers: Array = RunData.get_jokers_for_shape(category)
		var ids: Array = []
		for j in jokers:
			ids.append(j.id)
		# Stash the resolved color so the spawn loop can promote a wildcard
		# anchor into a normal super candy of the run's color.
		plan[anchor] = {"shape": g.shape, "effect_ids": ids, "type": g.type}
	return plan


# Relay (#141): once per wave, each Relay whose left neighbour fired this wave
# fires its right neighbour. "Fired" for an on-match joker is the same test
# Apprentice uses (_on_match_would_fire); for a super joker, that a super
# carrying it activated this wave (wave.super_fired). A relayed on-match joker
# replays like Joker Wax; a relayed super joker fires at the cell of the super
# that fired (or the first match's anchor when the trigger was on-match).
# RunData.relay_pair already rules out passive, Relay and POLISH_EXCLUDED
# neighbours, so a relayed effect can never set off another Relay.
func _dispatch_relays(groups: Array, wave: Dictionary) -> void:
	if not RunData.joker_slots.has("relay"):
		return
	var fired_supers: Dictionary = wave.get("super_fired", {})
	for i in range(RunData.joker_slots.size()):
		if RunData.joker_slots[i] != "relay":
			continue
		var pair: Array = RunData.relay_pair(i)
		if pair.is_empty():
			continue
		var left: String = pair[0]
		var right: String = pair[1]
		# No match (Spark Touch): on-match jokers neither fire a Relay nor get fired.
		if groups.is_empty() and "on_match" in [Jokers.by_id(left).get("category", ""), Jokers.by_id(right).get("category", "")]:
			continue
		var anchor: Vector2i = Vector2i(-1, -1)
		if Jokers.by_id(left).get("category", "") == "on_match":
			if not _on_match_would_fire(left, groups, wave):
				continue
			if not groups.is_empty():
				anchor = groups[0].get("anchor", Vector2i(-1, -1))
		else:
			if not fired_supers.has(left):
				continue
			anchor = fired_supers[left]
		if Jokers.by_id(right).get("category", "") == "on_match":
			_dispatch_on_match_effects_for_joker(right, groups, wave)
		elif anchor.x >= 0 and anchor.x < GRID_WIDTH and anchor.y >= 0 and anchor.y < GRID_HEIGHT:
			var t = grid[anchor.x][anchor.y]
			if t != null:
				_dispatch_super_effect(right, t as Tile, anchor, wave)


# Dispatch every attached joker effect on a super candy being activated. The
# tile is still at grid[cell.x][cell.y] and is about to be popped as part of
# the match wave. Effects mutate `wave` (chip bonuses, extra_destroys, gold,
# move refunds) and `score`/`RunData` for effects that apply immediately.
func _activate_super_candy(tile: Tile, cell: Vector2i, wave: Dictionary) -> void:
	# Win conditions pack — May 14 2026: Super Activation — single chokepoint.
	# Increments once per activation regardless of Joker Polish doubling or how
	# many effects the candy carries.
	RunData.stat_add("supers")  # round stats (#99)
	if RunData.tracks_win(RunData.WIN_SUPER_ACTIVATION):
		RunData.bump_supers_activated()
	# Free Lookahead: bank two free swaps for EVERY super candy activation while
	# the joker is owned, regardless of what effects this candy carries.
	# Joker Polish doubles the bank rate when Free Lookahead is the polished joker.
	if _player_has_joker("free_lookahead"):
		_free_move_armed_this_swap += 2 * RunData.count_joker_copies("free_lookahead")
	var seen_effects: Dictionary = {}
	for eid in tile.effects:
		# A repeated id is another copy of the joker: a second owned copy or a
		# Mirror's copy (#140). It dispatches like Polish's second pass, so
		# footprint effects add their extra cells instead of re-adding the same
		# ones, and quantitative effects just fire again.
		_dispatch_super_effect(eid, tile, cell, wave, seen_effects.has(eid))
		seen_effects[eid] = true
		# Relay (#141) reads which super jokers fired this wave, and where.
		var fired: Dictionary = wave.get_or_add("super_fired", {})
		if not fired.has(eid):
			fired[eid] = cell
		# Joker Polish: fire the polished super-effect a second time with
		# polish_pass = true. Quantitative branches (Score Spike, Gold Vein, ...)
		# just double; footprint branches (Row/Col Clearer, Area Bomb, ...) add
		# their extra cells instead of repeating the same ones.
		if RunData.polished_joker_id == eid:
			_dispatch_super_effect(eid, tile, cell, wave, true)


# Single super effect dispatch. Kept as a match block so each effect's
# contract is legible at a glance; the numeric tuning lives as module-level
# constants (SCORE_SPIKE_BONUS, GOLD_VEIN_AMOUNT, etc.).
# polish_pass is true only for the SECOND call Joker Polish makes: the base pass
# already ran, so idempotent (footprint) effects add just their extra cells there,
# while quantitative effects ignore the flag and simply fire again.
func _dispatch_super_effect(eid: String, tile: Tile, cell: Vector2i, wave: Dictionary, polish_pass: bool = false) -> void:
	match eid:
		# --- 4-in-a-row (Phase 2) ---
		"scatter":
			_collect_scatter_destroys(wave)
		"row_clearer":
			if polish_pass:
				_collect_row_destroys(EffectShapes.adjacent_index(cell.y, GRID_HEIGHT), wave)
			else:
				_collect_row_destroys(cell.y, wave)
		"column_clearer":
			if polish_pass:
				_collect_column_destroys(EffectShapes.adjacent_index(cell.x, GRID_WIDTH), wave)
			else:
				_collect_column_destroys(cell.x, wave)
		"score_spike":
			_add_chips(wave, SCORE_SPIKE_BONUS, "score_spike")
		"move_refund_j":
			wave.moves_refunded += 1
		"gold_vein":
			RunData.add_trigger_gold(GOLD_VEIN_AMOUNT)
		"sniper":
			# Sniper: detonate the nearest other super on the board by queueing
			# its cell into extra_destroys. The cascade chain logic at the call
			# site picks it up and activates it (if unactivated) or just pops it.
			var sniper_target: Vector2i = _find_nearest_other_super(cell)
			if sniper_target != Vector2i(-1, -1):
				wave.extra_destroys[sniper_target] = true
		"magpie":
			# Magpie: +2 gold per on-board tile matching the super's color, scaled
			# by joker copies. Easy Money adds +1 per copy to the trigger.
			var magpie_copies: int = RunData.count_joker_copies("magpie")
			RunData.add_trigger_gold(_count_tiles_of_type(tile.type) * 2 * magpie_copies)
		# --- Square (Phase 2) ---
		"gold_cube":
			RunData.add_trigger_gold(RunData.round_number * GOLD_CUBE_PER_ROUND)
		"interest_spike":
			# The round-end interest on the gold held now. Per design this double-dips:
			# round-end interest still pays too. Easy Money adds +1 per copy
			# regardless of interest amount.
			RunData.add_trigger_gold(RunData.interest_for(RunData.gold))
		"score_mirror":
			# Wave-bound: multiple Score Mirrors in the same wave compound, but
			# each wave starts at 1.0 — so cross-wave activations don't compound
			# the accumulated round score exponentially. Applied in _score_wave.
			wave.score_mirror_mult *= SCORE_MIRROR_FACTOR
		"combo_seed":
			wave.combo_seed_added += COMBO_SEED_DEPTH
		"freeze_frame":
			wave.freeze_frame_armed = true
		"void":
			_collect_void_destroys(wave, 2 if polish_pass else 1)
		# --- Intersection (Phase 3) ---
		"transmute":
			# Queue a from→to recolor of every tile of a random present color.
			# Applied just before scoring so converted tiles score under their
			# new color (can become part of the match wave this turn).
			# Pre-EA rework: also grants +1 swap per activation so the joker
			# isn't pure RNG-on-board — players have a baseline reason to want
			# the trigger even when the recolor whiffs.
			var tm: Dictionary = _roll_transmute_pair()
			if not tm.is_empty():
				wave.transmutes.append(tm)
			wave.moves_refunded += 1
		"area_bomb":
			if polish_pass:
				_destroy_cells(EffectShapes.diamond_arms(cell, AREA_BOMB_RADIUS + 1), wave)
			else:
				_collect_area_destroys(cell, AREA_BOMB_RADIUS, wave)
		"gravity_flip":
			wave.gravity_flipped = true
			if polish_pass:
				_gravity_flip_carry = 1   # the flip also applies to the next swap's cascade
		"color_sweep":
			# Polished: a superset (radius +1), so the base pass stays idempotent.
			_collect_color_sweep_destroys(cell, tile.type, COLOR_SWEEP_RADIUS + (1 if polish_pass else 0), wave)
		"gilded":
			_add_chips(wave, int(float(RunData.gold) * GILDED_GOLD_FRACTION), "gilded")
		"free_lookahead":
			pass  # counting is handled in _activate_super_candy() so all candy
				  # types contribute, not just the one carrying this effect.
		"mult_surge":
			wave.mult_surge_added += MULT_SURGE_DEPTH
		"barnstormer":
			RunData.consumables.append("barrel_roll")
		# --- 5-in-a-row (Phase 3) ---
		"move_surge":
			wave.moves_refunded += MOVE_SURGE_COUNT
		"jackpot":
			RunData.add_trigger_gold(_count_tiles_of_type(tile.type) * JACKPOT_GOLD_PER_TILE)
		"full_cross":
			if polish_pass:
				_collect_row_destroys(EffectShapes.adjacent_index(cell.y, GRID_HEIGHT), wave)
				_collect_column_destroys(EffectShapes.adjacent_index(cell.x, GRID_WIDTH), wave)
			else:
				_collect_row_destroys(cell.y, wave)
				_collect_column_destroys(cell.x, wave)
		"score_nuke":
			_add_mult_bonus(wave, SCORE_NUKE_MULT, "score_nuke")
		"demolisher":
			if polish_pass:
				_destroy_cells(EffectShapes.clipped_manhattan(cell, DEMOLISHER_RADIUS + 1, 2 * DEMOLISHER_RADIUS), wave)
			else:
				_collect_area_destroys(cell, DEMOLISHER_RADIUS, wave)
		"color_bomb":
			_collect_color_bomb_destroys(tile.type, wave)
			if polish_pass:
				var other_color: int = _random_present_color_except(tile.type)
				if other_color >= 0:
					_collect_color_bomb_destroys(other_color, wave)
		"mult_lock":
			# Lock a multiplier FLOOR for the rest of the round (#82): the value is
			# BoardScorer.mult_lock_value (never below 1.5x + 0.25x per depth, never
			# below the live multiplier). Later waves score at max(lock, live), so a
			# deeper cascade can still beat the lock.
			if _round_mult_lock <= 0.0:
				_round_mult_lock = BoardScorer.mult_lock_value(int(wave.virtual_depth), _compound_sweetness_wave_index)
		"pinata":
			var common_item: Dictionary = Items.get_random_common()
			if not common_item.is_empty():
				if common_item.id == "banked_swap":
					add_banked_swaps(1)
				else:
					RunData.apply_purchase(common_item)
		_:
			# Reckless / Shiny Candy are passives (no super effect dispatch);
			# anything else hitting this branch is a catalog typo.
			push_error("[Board] super effect '%s' not yet implemented — check Jokers.catalog() for a typo." % eid)


# Joker Wax: fire a single joker's on_match effect twice for one match, then clear.
# Called from _resolve_cascade after _dispatch_on_match_effects; does nothing unless
# wax_joker_id is set. Consumes the wax after the first wave that uses it.
func _dispatch_joker_wax_effects(groups: Array, wave: Dictionary) -> void:
	if RunData.wax_joker_id == "" or groups.is_empty():
		return
	var wax_id: String = RunData.wax_joker_id
	RunData.wax_joker_id = ""
	# Only fire if the joker is still owned.
	if not RunData.has_active_joker(wax_id):
		return
	# Fire the joker's on_match effect twice (it already fired once in normal dispatch).
	_dispatch_on_match_effects_for_joker(wax_id, groups, wave)
	joker_wax_used.emit()


# Fire one specific on_match joker's per-group effect for every group in this wave.
# Used by Joker Wax and Apprentice.
func _dispatch_on_match_effects_for_joker(joker_id: String, groups: Array, wave: Dictionary) -> void:
	var owned_single: Dictionary = {joker_id: true}
	_apply_on_match_per_wave(owned_single, groups, wave)
	for group in groups:
		_apply_on_match_per_group(owned_single, group, wave)


# Apply every on-match joker the player owns. Per-wave effects fire once for
# the whole cascade wave; per-group effects fire once for each matched group.
# New on-match jokers belong in one of the two helpers below (so Joker Wax and
# Apprentice can replay them). Color tracking runs exactly once per group here,
# never inside the replayable helpers (#82).
func _dispatch_on_match_effects(groups: Array, wave: Dictionary) -> void:
	if RunData.joker_slots.is_empty() or groups.is_empty():
		return
	var owned: Dictionary = {}
	for j in RunData.get_jokers_for_category("on_match"):
		owned[j.id] = true
	if not owned.is_empty():
		_apply_on_match_per_wave(owned, groups, wave)
	for group in groups:
		# Tracked even with no on_match joker owned: Connoisseur (passive) reads it.
		_track_match_colors(group)
		if not owned.is_empty():
			_apply_on_match_per_group(owned, group, wave)


# Color Hoarder / Connoisseur bookkeeping. Called once per matched group.
# Stamps the group with its running count so replays read it without mutating.
func _track_match_colors(group: Dictionary) -> void:
	var group_color: int = int(group.type)
	if group_color < 0:
		return
	var count: int = int(_color_match_count.get(group_color, 0)) + 1
	_color_match_count[group_color] = count
	group["color_count_after"] = count


# Swaps left once this swap is paid for. moves_remaining hasn't been decremented
# yet for the swap that triggered this cascade, so subtract 1. Consumable
# cascades don't consume a swap, so they read the unadjusted value.
func _swaps_left_after_swap() -> int:
	return RunData.moves_remaining - (1 if _swap_in_progress else 0)


# Would replaying this on_match joker (Apprentice) change anything this wave?
# Only the conditional jokers can no-op; everything else always does something.
func _on_match_would_fire(jid: String, groups: Array, wave: Dictionary) -> bool:
	match jid:
		"dual_match":
			return BoardScorer.dual_match_active(int(wave.cascade_depth), groups.size())
		"risk_taker":
			return BoardScorer.risk_taker_active(_swaps_left_after_swap())
		"streak":
			return _streak_bonus > 0
		"grizzled":
			return float(wave.get("grizzled_mult", 1.0)) < BoardScorer.GRIZZLED_MULT_CAP
		"color_hoarder":
			for g in groups:
				if int(g.get("color_count_after", 0)) >= 5:
					return true
			return false
		"edge_case":
			return _groups_touch_edge(groups)
		"corner_pocket":
			return int(wave.cascade_depth) == 0 and _groups_touch_corner(groups)
		"ground_floor":
			return _groups_touch_bottom(groups, _wave_direction(wave))
		"plumb_line":
			return int(wave.cascade_depth) == 0 and _groups_have_lane_run(groups, _wave_direction(wave))
		"magnet":
			return int(wave.cascade_depth) == 0
		"hot_cells":
			for g in groups:
				for c in g.cells:
					if hot_cells.has(c):
						return true
			return false
		"jelly_farmer":
			for g in groups:
				for c in g.cells:
					if jelly_grid[c.x][c.y] < RunData.JELLY_MAX_LAYERS:
						return true
			return false
		"oversize":
			for g in groups:
				if int(g.cells.size()) > 3:
					return true
			return false
		"lone_wolf":
			return BoardScorer.lone_wolf_bonus(RunData.joker_slots.size() - 1) > 0.0
		"deep_pockets":
			return RunData.gold > 0
		"portfolio":
			return RunData.portfolio_sell_total() / PORTFOLIO_CHIPS_DIVISOR > 0
	return true


# Edge / corner geometry for the geography jokers (#130). Only match-group
# cells count (not extra_destroys).
func _groups_touch_edge(groups: Array) -> bool:
	for g in groups:
		for c in g.cells:
			if EffectShapes.is_edge_cell(c):
				return true
	return false


func _groups_touch_corner(groups: Array) -> bool:
	for g in groups:
		for c in g.cells:
			if EffectShapes.is_corner_cell(c):
				return true
	return false


# --- Hot Cells (#132) ---------------------------------------------------------

# Called by Main once per committed swap (every move_made). Counts toward the
# next spawn only while Hot Cells is active, so selling it freezes the set.
func on_swap_committed() -> void:
	if not RunData.has_active_joker("hot_cells"):
		return
	_hot_swap_count += 1
	if _hot_swap_count >= Upgrades.hot_interval(RunData.upgrade_count(Upgrades.UPGRADE_QUICKER)):
		_hot_swap_count = 0
		_spawn_hot_cells(Upgrades.hot_spawn_room(hot_cells.size(), RunData.upgrade_count(Upgrades.UPGRADE_HOTTER)))


# Fresh round start: the first batch of hot cells (not on a mid-round reload,
# which restores the saved ones).
func start_hot_cells() -> void:
	if not RunData.has_active_joker("hot_cells"):
		return
	_spawn_hot_cells(Upgrades.hot_spawn_room(hot_cells.size(), RunData.upgrade_count(Upgrades.UPGRADE_HOTTER)))


# Blackout candy (#310): a tile of the active Blackout color is a plain obstacle.
# It never spawns shiny, charged or as a stone, and never takes a hatched super
# or a round-start charge.
func _is_blackout_tile(t: Tile) -> bool:
	return RunData.blackout_color >= 0 and t != null and t.type == RunData.blackout_color


# Blackout candy (#311): a Blackout tile above the clearance zone is immune to the
# Blast upgrade and to chain lightning; inside the zone it can be hit like any
# tile (the zone sweep pops it anyway).
func _is_blackout_shielded(cell: Vector2i) -> bool:
	if RunData.blackout_color < 0 or not _in_bounds(cell):
		return false
	var tile = grid[cell.x][cell.y]
	return tile != null and _is_blackout_tile(tile as Tile) and cell.y < blackout_defuse_top_row()


# Blackout candy (#310), fresh round start: Board._ready built the grid before
# Main set the Blackout color, so tiles of that color may already be shiny or
# charged. Strip those effects.
func strip_blackout_effects() -> void:
	if RunData.blackout_color < 0:
		return
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var t = grid[x][y]
			if t != null and _is_blackout_tile(t as Tile):
				(t as Tile).set_shiny(false)
				(t as Tile).set_charged(false)
				(t as Tile).set_glass(false)


# Charge Rate (#189), fresh round start: charge one random plain candy per copy.
func charge_round_start() -> void:
	if not RunData.has_active_joker(Upgrades.CHARGER_JOKER):
		return
	var cells: Array = _round_start_charge_cells(RunData.upgrade_count(Upgrades.UPGRADE_CHARGE_RATE))
	for c in cells:
		(grid[c.x][c.y] as Tile).set_charged(true)
	if cells.size() > 0:
		RunData.stat_add("charged_start", cells.size())


# Bedrock (#482), fresh round start: one stone per copy. The stones may take the last move.
func bedrock_round_start() -> void:
	var copies: int = mini(RunData.upgrade_count(Upgrades.UPGRADE_BEDROCK), Upgrades.BEDROCK_MAX_COPIES)
	for _i in range(copies):
		if _place_upgrade_stone(pending_gravity_direction):
			RunData.stat_add("bedrock_stones", 1)
	if copies > 0:
		_resolve_deadlock()


# Up to min(n, CHARGE_RATE_MAX_COPIES) distinct random cells holding a plain,
# not yet charged candy (no super, wildcard, bomb, cotton candy or stone).
func _round_start_charge_cells(n: int) -> Array:
	var free: Array = []
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var t = grid[x][y]
			if t == null:
				continue
			var tile: Tile = t as Tile
			if not _is_plain(tile) or tile.is_charged or _is_blackout_tile(tile):
				continue
			free.append(Vector2i(x, y))
	free.shuffle()
	return free.slice(0, mini(maxi(n, 0), mini(Upgrades.CHARGE_RATE_MAX_COPIES, free.size())))


# Light `n` distinct random cells that are not hot yet (any in-bounds cell).
func _spawn_hot_cells(n: int) -> void:
	var free: Array = []
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var c := Vector2i(x, y)
			if not hot_cells.has(c):
				free.append(c)
	free.shuffle()
	var count: int = mini(n, free.size())
	for i in range(count):
		hot_cells.append(free[i])
	if count > 0:
		RunData.stat_add("hot_spawned", count)


# Use up the glow on every cell that paid this wave.
func _consume_hot_cells(wave: Dictionary) -> void:
	var hh: Dictionary = wave.get("hot_hits", {})
	if hh.is_empty():
		return
	var used: int = 0
	for c in hh.keys():
		if hot_cells.has(c):
			hot_cells.erase(c)
			used += 1
	wave["hot_hits"] = {}
	if used > 0:
		RunData.stat_add("hot_consumed", used)


# Row and column geometry for #131: the wave's fall direction ("down" when unset).
func _wave_direction(wave: Dictionary) -> String:
	return String(wave.get("gravity_direction", "down"))


func _groups_touch_bottom(groups: Array, direction: String) -> bool:
	for g in groups:
		for c in g.cells:
			if EffectShapes.is_bottom_line(c, direction):
				return true
	return false


func _groups_have_lane_run(groups: Array, direction: String) -> bool:
	for g in groups:
		if EffectShapes.is_lane_run(g.cells, direction):
			return true
	return false


# Additive per-wave multiplier bucket shared by Score Nuke, Dual Match, Lone Wolf,
# Color Hoarder and (run-long, added in _score_wave) Glassblower. Capped at BoardScorer.JOKER_MULT_BONUS_CAP in _score_wave.
func _add_mult_bonus(wave: Dictionary, amount: float, joker_id: String) -> void:
	wave["mult_bonus"] = float(wave.get("mult_bonus", 0.0)) + amount
	var parts: Dictionary = wave.get_or_add("mult_parts", {})
	var label: String = ScoreTrace.joker_name(joker_id)
	parts[label] = float(parts.get(label, 0.0)) + amount


# Flat points for the wave, noted under the joker that gave them (#167).
func _add_chips(wave: Dictionary, amount: int, joker_id: String) -> void:
	if amount == 0:
		return
	wave.bonus_chips += amount
	var parts: Dictionary = wave.get_or_add("chip_parts", {})
	parts[joker_id] = int(parts.get(joker_id, 0)) + amount


# Effects that fire once per cascade wave regardless of group count.
func _apply_on_match_per_wave(owned: Dictionary, groups: Array, wave: Dictionary) -> void:
	# Streak: flat chips from the running bonus. Growth (already copy-aware)
	# happens in _try_swap, so a replay adds one more _streak_bonus, not copies x.
	if owned.has("streak"):
		_add_chips(wave, _streak_bonus, "streak")
	# Grizzled: multiplies cascade mult by (1 + sqrt(round)/8), capped at x2 on
	# the TOTAL. A replay (Wax / Apprentice) compounds again below the cap.
	if owned.has("grizzled"):
		wave["grizzled_mult"] = BoardScorer.grizzled_factor(RunData.round_number, RunData.count_joker_copies("grizzled"), float(wave.get("grizzled_mult", 1.0)))
	# Risk Taker: +50% per copy at <= 3 swaps left; additive across replays so a
	# Wax of one copy reads as x2.0. Applied in _score_wave after Sugar Rush.
	if owned.has("risk_taker"):
		if BoardScorer.risk_taker_active(_swaps_left_after_swap()):
			wave["risk_taker_bonus"] = float(wave.get("risk_taker_bonus", 0.0)) + 0.5 * RunData.count_joker_copies("risk_taker")
	# Lone Wolf: once per wave, +0.5 mult_bonus minus 0.1 per other joker (min 0),
	# per copy. Capped with the rest of the bucket in _score_wave.
	if owned.has("lone_wolf"):
		var lw: float = BoardScorer.lone_wolf_bonus(RunData.joker_slots.size() - 1)
		if lw > 0.0:
			_add_mult_bonus(wave, lw * float(RunData.count_joker_copies("lone_wolf")), "lone_wolf")
	# Dual Match: only the wave directly caused by the player's swap
	# (cascade_depth == 0) with 2+ separate match groups.
	if owned.has("dual_match") and BoardScorer.dual_match_active(int(wave.cascade_depth), groups.size()):
		var dm_copies: int = RunData.count_joker_copies("dual_match")
		_add_mult_bonus(wave, DUAL_MATCH_MULT * float(dm_copies), "dual_match")
		wave.moves_refunded += DUAL_MATCH_REFUND_MOVES * dm_copies
	# Corner Pocket (#130): the swap's own wave only, once per wave, per copy.
	if owned.has("corner_pocket") and int(wave.cascade_depth) == 0 and _groups_touch_corner(groups):
		var cp: int = CORNER_POCKET_REFUND * RunData.count_joker_copies("corner_pocket")
		wave.moves_refunded += cp
		RunData.stat_add("corner_refunds", cp)
	# Plumb Line (#131): swap's own wave only, once per wave, per copy.
	if owned.has("plumb_line") and int(wave.cascade_depth) == 0 and _groups_have_lane_run(groups, _wave_direction(wave)):
		var pl: int = PLUMB_LINE_REFUND * RunData.count_joker_copies("plumb_line")
		wave.moves_refunded += pl
		RunData.stat_add("lane_refunds", pl)
	# Magnet (#451): swap's own wave only, one recolor per copy however many groups.
	# On cascade waves its own recolors kept the chain, and so itself, going.
	if owned.has("magnet") and int(wave.cascade_depth) == 0:
		for _i in range(RunData.count_joker_copies("magnet")):
			_apply_magnet()
	# Hot Cells (#132): +75 (+25 per Searing) base points per matched candy on a
	# hot cell, per copy. Once per wave over the deduped cells of every group;
	# paid cells are used up by _consume_hot_cells at the end of the wave's
	# dispatch, so replays (Wax / Apprentice / Relay) pay on them again.
	if owned.has("hot_cells") and not hot_cells.is_empty():
		var seen: Dictionary = {}
		var hits: Array = []
		for g in groups:
			for c in g.cells:
				if not seen.has(c):
					seen[c] = true
					if hot_cells.has(c):
						hits.append(c)
		var hot_pts: int = BoardScorer.hot_points(hits.size(), RunData.count_joker_copies("hot_cells"),
				Upgrades.hot_payout(RunData.upgrade_count(Upgrades.UPGRADE_SEARING)))
		if hot_pts > 0:
			_add_chips(wave, hot_pts, "hot_cells")
			RunData.stat_add("hot_points", hot_pts)
			var hh: Dictionary = wave.get("hot_hits", {})
			for c in hits:
				hh[c] = true
			wave["hot_hits"] = hh


# Effects that fire once per matched group within the wave.
# Joker Polish doubles each copy-aware effect by polling RunData.count_joker_copies(id).
func _apply_on_match_per_group(owned: Dictionary, group: Dictionary, wave: Dictionary) -> void:
	# Penny — +1 gold per match group. Easy Money adds +1 per copy on top.
	if owned.has("penny"):
		RunData.add_trigger_gold(PENNY_PER_MATCH * RunData.count_joker_copies("penny"))
	# Oversize — +15 chips per tile beyond the base 3.
	if owned.has("oversize"):
		var extra_tiles: int = max(0, int(group.cells.size()) - 3)
		if extra_tiles > 0:
			_add_chips(wave, extra_tiles * OVERSIZE_PER_TILE_CHIPS * RunData.count_joker_copies("oversize"), "oversize")
	# Deep Pockets (#148) — base points scale with sqrt(current gold). Penny, which
	# runs higher up, pays first, so its gold from this match already counts.
	if owned.has("deep_pockets"):
		var pocket_chips: int = BoardScorer.deep_pockets_chips(RunData.gold, RunData.count_joker_copies("deep_pockets"))
		if pocket_chips > 0:
			_add_chips(wave, pocket_chips, "deep_pockets")
			RunData.stat_add("pocket_points", pocket_chips)
	# Edge Case (#130) — +10 base points per matched edge candy, +30 per corner.
	if owned.has("edge_case"):
		var edge_pts: int = BoardScorer.edge_points(group.cells, RunData.count_joker_copies("edge_case"))
		if edge_pts > 0:
			_add_chips(wave, edge_pts, "edge_case")
			RunData.stat_add("edge_points", edge_pts)
	# Ground Floor (#131) — +15 base points per matched candy on the bottom line.
	if owned.has("ground_floor"):
		var floor_pts: int = BoardScorer.floor_points(group.cells, RunData.count_joker_copies("ground_floor"), _wave_direction(wave))
		if floor_pts > 0:
			_add_chips(wave, floor_pts, "ground_floor")
			RunData.stat_add("floor_points", floor_pts)
	# Jelly Farmer (#127): one roll per copy; a hit lays 1 layer under every cell of
	# the group. Queued on the wave and applied after its peel (_jelly_farmer_lay).
	# The peel payoff is NOT here (per-wave, _apply_jelly_farmer_pay), so a replay
	# only rolls again and never re-pays.
	if owned.has("jelly_farmer"):
		var lay: Dictionary = wave.get("farmer_lay", {})
		for _r in range(RunData.count_joker_copies("jelly_farmer")):
			if randf() < jelly_farmer_chance:
				for lc in group.cells:
					lay[lc] = int(lay.get(lc, 0)) + 1
		wave["farmer_lay"] = lay
	# Lucky Refund (10%) + High Roller (20%) — combined into one roll so the
	# probabilities add (30% total) rather than compounding as two events.
	var refund_chance: float = 0.0
	if owned.has("lucky_refund"):
		refund_chance += MOVE_REFUND_LUCKY * RunData.count_joker_copies("lucky_refund")
	if owned.has("high_roller"):
		refund_chance += MOVE_REFUND_HIGH_ROLLER * RunData.count_joker_copies("high_roller")
	if refund_chance > 0.0 and randf() < refund_chance:
		wave.moves_refunded += 1
	# Trickle — rolling counter on RunData. +1 swap per TRICKLE_THRESHOLD groups.
	if owned.has("trickle"):
		wave.moves_refunded += RunData.bump_trickle(RunData.count_joker_copies("trickle"), TRICKLE_THRESHOLD)
	# Stonks — +1 sell value per match group (carries over between rounds).
	# Excluded from Polish (POLISH_EXCLUDED) — left as a flat +1 to preserve
	# stable mid-round sell-value accounting.
	if owned.has("stonks"):
		RunData.stonks_value += 1
	# Portfolio — chips = 1/10th of total sell value of other jokers.
	if owned.has("portfolio"):
		_add_chips(wave, (RunData.portfolio_sell_total() / PORTFOLIO_CHIPS_DIVISOR) * RunData.count_joker_copies("portfolio"), "portfolio")
	# --- Austin content-pack on-match jokers ---
	# Color Hoarder: after 5+ matches of a color this round, every additional
	# match of that color adds +20 base chips. The 5th match itself counts.
	# Reads the count stamped by _track_match_colors (read-only here, so
	# replays from Wax / Apprentice never bump the counters).
	if owned.has("color_hoarder") and int(group.get("color_count_after", 0)) >= 5:
		_add_mult_bonus(wave, COLOR_HOARDER_MULT * float(RunData.count_joker_copies("color_hoarder")), "color_hoarder")


# --- Super candy helpers (effect tile selection) ---------------------------

# Scatter: pick SCATTER_COUNT random tiles not already queued for destruction
# (includes the active match cells implicitly, since we only add from cells
# not yet in wave.extra_destroys and the caller will union these with
# matches later — so we filter by extra_destroys only).
func _collect_scatter_destroys(wave: Dictionary) -> void:
	var pool: Array = []
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			if grid[x][y] == null:
				continue
			var c := Vector2i(x, y)
			if wave.extra_destroys.has(c) or (grid[x][y] as Tile).is_stone:
				continue   # a stone would only take a hit, wasting one of the picks (#116)
			pool.append(c)
	pool.shuffle()
	var added: int = 0
	for c in pool:
		if added >= SCATTER_COUNT:
			break
		wave.extra_destroys[c] = true
		added += 1


# Row Clearer: mark every non-null cell in the row for destruction (scored).
func _collect_row_destroys(row: int, wave: Dictionary) -> void:
	_destroy_cells(EffectShapes.row(row), wave)


# Blast upgrade (#260): each match group rolls Upgrades.chance(copies) (a quarter of it on cascade waves, #314) and on a
# hit also explodes a 3x3 around one of its tiles. The blast goes into
# extra_destroys, so it scores and counts toward Big Pop, Collect Color and
# Rainbow like matched tiles (grill Q61/Q42). Not a joker: Polish, Mirror and
# Relay never double it.
func _apply_blast_upgrade(groups: Array, wave: Dictionary) -> void:
	var copies: int = RunData.upgrade_count(Upgrades.UPGRADE_BLAST)
	if copies <= 0:
		return
	# Cascade waves (depth > 0, which includes the ones chain lightning sets off) roll
	# only a fraction of the chance (#314); the swap's own match keeps the full one.
	# A longer match rolls a better chance (#325).
	var cascade: bool = int(wave.get("cascade_depth", 0)) > 0 and upgrade_chance_override < 0.0
	for g in groups:
		var cells: Array = g.cells
		var p: float = _upgrade_chance(copies, cells.size())
		if cascade:
			p = Upgrades.blast_cascade_chance(copies, cells.size())
		if cells.is_empty() or randf() >= p:
			continue
		var center: Vector2i = cells[randi() % cells.size()]
		var blast_cells: Array = []
		for bc in EffectShapes.area(center, 1):
			if not _is_blackout_shielded(bc):   # Blackout candy is immune until the zone (#311)
				blast_cells.append(bc)
		_destroy_cells(blast_cells, wave)
		# Remember the blasted cells: a bolt may route through them (#312).
		if not wave.has("blast_cells"):
			wave["blast_cells"] = {}
		for bcell in blast_cells:
			wave.blast_cells[bcell] = true
		# Centre for the explosion animation (#313).
		if not wave.has("blast_centers"):
			wave["blast_centers"] = []
		wave.blast_centers.append(center)


# Spark upgrade (#261): every match group in every wave (cascades included)
# bumps the round's counter; each time it reaches Upgrades.spark_interval
# the group that reached it leaves a wildcard in one of its cells. Returns
# those cells; _place_spark_wildcards fills them after the pop. Cells kept
# for a super spawn are skipped. Not a joker: Polish, Mirror and Relay never
# touch it.
func _plan_spark_wildcards(groups: Array, spawn_plan: Dictionary) -> Array:
	var n: int = Upgrades.spark_interval(RunData.upgrade_count(Upgrades.UPGRADE_SPARK))
	var picked: Array = []
	if n <= 0:
		return picked
	for g in groups:
		_spark_match_count += 1
		if _spark_match_count < n:
			continue
		var options: Array = []
		for c in g.cells:
			if not spawn_plan.has(c) and not picked.has(c):
				options.append(c)
		# No free cell (all kept for supers or already picked): the spark
		# stays banked and fires on the next group instead of being lost.
		if options.is_empty():
			continue
		_spark_match_count -= n
		picked.append(options[randi() % options.size()])
	return picked


# Put a fresh wildcard candy in each (now empty) Spark cell. Its underlying
# type is never the Blackout color, so the defuse-zone sweep can't take it.
# Under Drought it stays like a super spawn does: it is the match leaving a
# tile behind, not a refill from above.
func _place_spark_wildcards(cells: Array) -> void:
	var tween: Tween = null
	for c in cells:
		if grid[c.x][c.y] != null:
			continue
		var t: Tile = _ensure_tile_at(c)
		t.set_type(_shuffle_type())
		t.set_wildcard(true)
		RunData.stat_add("sparks")  # round stats (#99)
		if not is_inside_tree():
			continue
		t.scale = Vector2.ZERO
		if tween == null:
			tween = create_tween().set_parallel(true)
		tween.tween_property(t, "scale", Vector2.ONE, _anim(POP_TIME))


# --- Chain lightning (#185) -------------------------------------------------

# A bolt may pop this cell: a plain candy that is not a super, wildcard, bomb, cotton
# candy, stone or glass (grill Q41), and not in `blocked` (cells already popping this
# wave, super spawn cells). Future obstacles (seeds) extend this one predicate.
func _is_bolt_target(cell: Vector2i, blocked: Dictionary) -> bool:
	if not _in_bounds(cell) or blocked.has(cell):
		return false
	var tile = grid[cell.x][cell.y]
	if tile == null:
		return false
	var t: Tile = tile as Tile
	if _is_blackout_shielded(cell):   # immune to bolts until it reaches the zone (#311)
		return false
	return _is_plain(t) and not t.is_glass


# Charged candies popping in this wave's cascade (matched, in extra_destroys or in
# void_destroys), minus super-spawn cells (those survive, so they don't pop).
# Pops outside _resolve_cascade (consumable destroys, bomb detonation) never fire.
func _lightning_origins(matches: Array, wave: Dictionary, spawn_plan: Dictionary) -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for pool in [matches, wave.extra_destroys.keys(), wave.void_destroys.keys()]:
		for c in pool:
			if seen.has(c) or spawn_plan.has(c):
				continue
			seen[c] = true
			var tile = grid[c.x][c.y]
			if tile != null and (tile as Tile).is_charged:
				out.append(c)
	return out


# Chance a chance upgrade fires for a match of `size` candies with `copies` owned (#325); the test hook overrides it.
func _upgrade_chance(copies: int, size: int = 3) -> float:
	if upgrade_chance_override >= 0.0:
		return upgrade_chance_override
	return Upgrades.chance_for_match(copies, size)


# One roll of a flat-chance upgrade (#430). Draws no random number without a copy.
func _flat_upgrade_hits(id: String) -> bool:
	var copies: int = RunData.upgrade_count(id)
	if copies <= 0:
		return false
	return _rolls(Upgrades.flat_chance(id, copies))


# One roll at `chance`, or at the forced one (scenarios).
func _rolls(chance: float) -> bool:
	return randf() < (upgrade_chance_override if upgrade_chance_override >= 0.0 else chance)


# Crystallize, Sow (#430), Jelly Starter and Color Starter (#485): each match group of the
# wave rolls once for each (the Color Starter once per color owned). Runs after the wave's
# pops, shatters, watering and super spawns, so new glass cannot shatter, a new seed is not
# watered and new jelly is not peeled in the wave that made it. Not jokers: Polish, Mirror
# and Relay never touch them. Boulder (#482) counts the groups instead of rolling;
# `direction` is the way the wave falls.
func _apply_growth_upgrades(groups: Array, direction: String = "down") -> void:
	var stone_every: int = Upgrades.stone_interval(RunData.upgrade_count(Upgrades.UPGRADE_STONE_STARTER), RunData.upgrade_count(Upgrades.UPGRADE_ROCKSLIDE))
	var jelly_laid: int = 0
	var repainted: Dictionary = {}   # Color Starter: a candy is repainted once a wave
	for g in groups:
		if stone_every > 0:
			_stone_match_count += 1
			if _stone_match_count >= stone_every:
				if _place_upgrade_stone(direction):
					_stone_match_count -= stone_every
					RunData.stat_add("upgrade_stones", 1)
				else:
					_stone_match_count = stone_every   # no room: this one stone is owed
		if _flat_upgrade_hits(Upgrades.UPGRADE_CRYSTALLIZE):
			var c: Vector2i = _glass_on_random_candy()
			if c.x >= 0:
				RunData.stat_add("upgrade_glass", 1)
				if _fx != null:
					_fx.sparkle(_grid_to_pos(c.x, c.y))
		if _seed_room() and _flat_upgrade_hits(Upgrades.UPGRADE_SOW):
			var free: Array = g.cells.filter(func(c: Vector2i) -> bool: return not seeds.has(c))
			if not free.is_empty() and place_seed(free[randi() % free.size()], _planted_rarity()):
				RunData.stat_add("upgrade_seeds", 1)
		if _flat_upgrade_hits(Upgrades.UPGRADE_JELLY_STARTER):
			jelly_laid += _lay_starter_jelly(g.cells)
		_color_starter_repaint(g.cells, repainted)
	if jelly_laid > 0:
		RunData.stat_add("starter_jelly", jelly_laid)
		_refresh_jelly_overlay()


# Virus (#153): each match group of the wave has a small chance to turn a random plain
# candy into one. Part of the game itself: no item, joker or upgrade. A wave without
# match groups (a slam, Spark Touch) rolls nothing.
func _roll_viruses(groups: Array) -> void:
	var chance: float = virus_chance_override
	if chance < 0.0:
		if not viruses_on:
			return
		chance = VIRUS_CHANCE
	var added: int = 0
	for _g in groups:
		if chance < 1.0 and _virus_rng.randf() >= chance:
			continue
		var free: Array = _free_candy_cells()
		if free.is_empty():
			continue
		var cell: Vector2i = free[_virus_rng.randi() % free.size()]
		(grid[cell.x][cell.y] as Tile).set_virus(true)
		added += 1
		if _fx != null:
			_fx.sparkle(_grid_to_pos(cell.x, cell.y))
	if added > 0:
		RunData.stat_add("viruses", added)
		virus_appeared.emit()


# Color Starter (#485): each color owned rolls its own chance to repaint one candy up, down,
# left or right of the match, among what Paint may repaint (_paint_eligible_cells) on the board
# the pop left. No random number is drawn for a color without a copy, or for the Blackout
# color. `repainted`: the cells of this wave so far.
func _color_starter_repaint(cells: Array, repainted: Dictionary) -> void:
	for color in range(NUM_TYPES):
		var copies: int = RunData.color_starter_copies[color]
		if copies <= 0 or color == RunData.blackout_color:
			continue
		if not _rolls(Upgrades.color_chance(copies)):
			continue
		var near: Array = _paint_eligible_cells(color).filter(func(c: Vector2i) -> bool:
			return not repainted.has(c) and cells.any(func(m: Vector2i) -> bool: return absi(c.x - m.x) + absi(c.y - m.y) == 1))
		if near.is_empty():
			continue
		var cell: Vector2i = near[randi() % near.size()]
		var t: Tile = grid[cell.x][cell.y]
		var old_type: int = t.type
		t.set_type(color)
		t.play_convert(old_type, _anim(CONVERT_TIME))   # recolor flash, like Paint's
		repainted[cell] = true
		RunData.stat_add("color_repaints", 1)


# Jelly Starter (#485): 1 layer under every cell of a match, up to the limit. Returns the
# layers laid; a boss layer stays the boss's, under the new one.
func _lay_starter_jelly(cells: Array) -> int:
	var laid: int = 0
	for c in cells:
		var layers: int = jelly_grid[c.x][c.y]
		if layers < RunData.JELLY_MAX_LAYERS:
			_jelly_set(c, layers + 1, _boss_layers_at(c))
			laid += 1
	return laid


# Wrap one random candy that can take a shell in glass. Returns its cell, or (-1, -1)
# when there is none.
func _glass_on_random_candy() -> Vector2i:
	var cells: Array = []
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			cells.append(Vector2i(x, y))
	cells.shuffle()
	for c in cells:
		if spawn_glass(c):   # refuses anything but a plain candy
			return c
	return Vector2i(-1, -1)


# Glassworks (#484), the last step of a fresh round's start: nothing after it replaces the glass.
func glassworks_round_start() -> void:
	for _i in range(Upgrades.glassworks_glass(RunData.upgrade_count(Upgrades.UPGRADE_GLASSWORKS))):
		if _glass_on_random_candy().x < 0:
			return
		RunData.stat_add("glassworks_glass")


# Lightning upgrade (#262): each match group rolls Upgrades.chance(copies) and on
# a hit one of its cells (never a super-spawn cell, which survives) becomes a
# bolt origin even though the candy is not charged. Same random-walk rules and
# per-swap budget as a charged candy. Not a joker: Polish, Mirror and Relay
# never touch it.
func _lightning_upgrade_origins(groups: Array, spawn_plan: Dictionary) -> Array:
	var out: Array = []
	var copies: int = RunData.upgrade_count(Upgrades.UPGRADE_LIGHTNING)
	if copies <= 0:
		return out
	for g in groups:
		if randf() >= _upgrade_chance(copies, g.cells.size()):
			continue
		var options: Array = []
		for c in g.cells:
			if not spawn_plan.has(c) and not out.has(c):
				options.append(c)
		if not options.is_empty():
			out.append(options[randi() % options.size()])
	return out


# Fire bolts from `origins` (any cells, charged or not: the Lightning upgrade
# passes a plain matched candy). `blocked`: cells a bolt may not step on (this wave's matches and super
# spawn cells); cells already in the wave's extra/void destroys block too. Hits go
# into wave.extra_destroys (scored like matched tiles) and wave.lightning_cells,
# spend _lightning_budget and bump the "lightning" stat. Returns one path per bolt
# for the overlay.
func _fire_lightning(origins: Array, wave: Dictionary, blocked: Dictionary) -> Array:
	if origins.is_empty() or _lightning_budget <= 0:
		return []
	var stop: Dictionary = blocked.duplicate()
	for c in wave.extra_destroys.keys():
		stop[c] = true
	for c in wave.void_destroys.keys():
		stop[c] = true
	var is_target: Callable = func(c: Vector2i) -> bool: return _is_bolt_target(c, stop)
	var is_charged: Callable = func(c: Vector2i) -> bool:
		var t = grid[c.x][c.y]
		return t != null and (t as Tile).is_charged
	# #312: a Blast-upgrade blast pops the cells around a match, so a bolt starting
	# there would have no target and fizzle. It may step through those cells (one
	# hop each, nothing new popped) to reach candies beyond the blast.
	var blasted: Dictionary = wave.get("blast_cells", {})
	var is_passable: Callable = func(c: Vector2i) -> bool: return blasted.has(c) and _in_bounds(c)
	var res: Dictionary = Lightning.resolve(origins, is_target, is_charged,
			Lightning.chain_length(), Lightning.fork_count(), _lightning_budget, is_passable)
	var hits: Array = res.hits
	if not wave.has("lightning_cells"):
		wave["lightning_cells"] = {}
	for h in hits:
		wave.extra_destroys[h] = true
		wave.lightning_cells[h] = true
	_lightning_budget -= hits.size()
	if not hits.is_empty():
		RunData.stat_add("lightning", hits.size())
	return res.paths


# --- Glass (#122) -----------------------------------------------------------

# A shard may hit this cell: any candy (glass, super and wildcard included) or a
# stone. Not a bomb, cotton candy (only the adjacent clear removes it), Blackout
# candy above its zone, or a cell in `blocked` (already popping).
func _is_shard_target(cell: Vector2i, blocked: Dictionary) -> bool:
	if not _in_bounds(cell) or blocked.has(cell):
		return false
	var tile = grid[cell.x][cell.y]
	if tile == null:
		return false
	var t: Tile = tile as Tile
	if not t.is_stone and _is_blackout_shielded(cell):
		return false
	return not (t.is_bomb or t.is_cotton_candy)


# Shatter every not-yet-shattered shell among `matches` and wave.extra_destroys
# (the scored pops; void_destroys throw nothing), as far as the move's cap goes.
# Shard hits join wave.extra_destroys, so they score like matched tiles and reach
# stones, jelly and seeds through the wave. skip_supers: for consumables, which
# pop without setting supers off. Adds wave.shattered and wave.shard_paths.
# Refraction (#484): a candy a shard turns into glass is no hit. It waits in _refracted,
# out of reach of this wave's other shards, for _place_refracted.
# Returns the new hits.
func _shatter_glass(matches: Array, wave: Dictionary, skip_supers: bool = false) -> Array:
	if not wave.has("shattered"):
		wave["shattered"] = {}
		wave["shard_paths"] = []
	var shattered: Dictionary = wave.shattered
	var blocked: Dictionary = {}
	var origins: Array = []
	for pool in [matches, wave.extra_destroys.keys()]:
		for c in pool:
			if blocked.has(c):
				continue
			blocked[c] = true
			var tile = grid[c.x][c.y]
			if tile != null and (tile as Tile).is_glass and not shattered.has(c):
				origins.append(c)
	for c in wave.void_destroys.keys():
		blocked[c] = true
	blocked.merge(_refracted)
	if origins.is_empty() or _glass_budget <= 0:
		return []
	var is_target: Callable = func(c: Vector2i) -> bool:
		return _is_shard_target(c, blocked) and not (skip_supers and (grid[c.x][c.y] as Tile).is_super)
	var is_glass: Callable = func(c: Vector2i) -> bool:
		var t = grid[c.x][c.y]
		return t != null and (t as Tile).is_glass
	# Shard Seeker (#125): each copy adds a shard to every shatter, and shards
	# prefer neighbouring glass.
	var seekers: int = RunData.count_permanent("shard_seeker")
	var res: Dictionary = Glass.resolve(origins, is_target, is_glass, _glass_budget, Callable(), seekers, seekers > 0,
			_shard_refracts if RunData.upgrade_count(Upgrades.UPGRADE_REFRACTION) > 0 else Callable())
	var storm: int = RunData.upgrade_count(Upgrades.UPGRADE_SHATTERSTORM)
	for c in res.shattered:
		shattered[c] = true
		if storm > 0:
			_add_late(Upgrades.UPGRADE_SHATTERSTORM, c, Upgrades.SHATTERSTORM_POINTS * storm)
	for c in res.refracted:
		_refracted[c] = true
	_glass_budget -= res.shattered.size()
	RunData.stat_max("shatter_best", _shatter_limit() - _glass_budget)
	if not res.shattered.is_empty():
		Sfx.clink()   # Sfx plays one per frame, so a chain of shells clinks once (#426)
	for h in res.hits:
		wave.extra_destroys[h] = true
	wave.shard_paths.append_array(res.paths)
	RunData.stat_add("shatters", res.shattered.size())
	if _player_has_joker("glassblower"):
		RunData.glassblower_shatters += res.shattered.size()   # Glassblower (#124): 1 per shell, not per copy
	var pops: int = res.hits.filter(func(h: Vector2i) -> bool: return _stone_at(h) == null).size()
	if pops > 0:
		RunData.stat_add("shard_pops", pops)
	return res.hits


# Shatters allowed per move: 10, more with Shatterstorm (#484).
func _shatter_limit() -> int:
	return Glass.shatter_limit(RunData.upgrade_count(Upgrades.UPGRADE_SHATTERSTORM))


# Refraction (#484): does the shard that picked `cell` leave glass there? Only a candy that
# can take a shell, and not one on a seed: that shard waters the seed.
func _shard_refracts(cell: Vector2i) -> bool:
	return not seeds.has(cell) and _is_bare_candy(grid[cell.x][cell.y] as Tile) and _flat_upgrade_hits(Upgrades.UPGRADE_REFRACTION)


# The wave's pops are done: the refracted candies still there get their shell. One that a
# blast or bolt of the same wave popped is gone.
func _place_refracted() -> void:
	for c in _refracted:
		if spawn_glass(c):
			RunData.stat_add("refracted")
			if _fx != null:
				_fx.sparkle(_grid_to_pos(c.x, c.y))
	_refracted.clear()


# Glass for the consumables that destroy candies themselves, outside the cascade
# resolver. A use is a move, so it starts a fresh cap (the cascade that follows
# shares it). Returns {"cells": `cells` plus the shard pops, "stones": stones the
# shards hit (pass to _damage_jelly_for_consumable), "paths": for the overlay}.
func _shatter_for_consumable(cells: Array) -> Dictionary:
	_glass_budget = _shatter_limit()
	var wave: Dictionary = {"extra_destroys": {}, "void_destroys": {}}
	var out: Array = cells.duplicate()
	out.append_array(_shatter_glass(cells, wave, true))
	var stones: Array = _extract_stones(out)
	return {"cells": out, "stones": stones, "paths": wave.shard_paths}


func _play_shards(paths: Array) -> void:
	if paths.is_empty() or not is_inside_tree() or _glass_overlay == null:
		return
	_glass_overlay.play(paths, func(c: Vector2i) -> Vector2: return _grid_to_pos(c.x, c.y), _anim(SHARD_TIME))


# Blackout candy takes no shell, but a recolor (Magnet, Transmute, Color Convert,
# a reshuffle) can turn a glass candy into one: drop it. Not done at the moment of
# the recolor, so a glass candy already popping in that wave keeps its x2.
func _strip_blackout_glass() -> void:
	if RunData.blackout_color < 0:
		return
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var t = grid[x][y]
			if t != null and _is_blackout_tile(t as Tile):
				(t as Tile).set_glass(false)


# Wrap the plain candy at `cell` in a glass shell. Producers (#123), scenarios and
# tests call this. False when the cell is empty or holds something that takes no
# shell (super, wildcard, bomb, cotton candy, stone, Blackout candy, glass).
func spawn_glass(cell: Vector2i) -> bool:
	if not _in_bounds(cell) or grid[cell.x][cell.y] == null:
		return false
	var t: Tile = grid[cell.x][cell.y] as Tile
	if not _is_bare_candy(t):
		return false
	t.set_glass(true)
	_idle_seconds = 0.0
	return true


func count_glass() -> int:
	var n: int = 0
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			if grid[x][y] != null and (grid[x][y] as Tile).is_glass:
				n += 1
	return n


# The pop set without lightning-only cells: bolts don't peel jelly or clear
# adjacent cotton candy (they still score and count for Drought).
func _layer_cells(pop_cells: Array, wave: Dictionary) -> Array:
	var bolt_cells: Dictionary = wave.get("lightning_cells", {})
	if bolt_cells.is_empty():
		return pop_cells
	var out: Array = []
	for c in pop_cells:
		if not bolt_cells.has(c):
			out.append(c)
	return out


# Queue every non-null cell of `cells` for destruction (scored). Shared by the
# row / column / area collectors and the Polish extra footprints.
func _destroy_cells(cells: Array, wave: Dictionary) -> void:
	for c in cells:
		if grid[c.x][c.y] != null:
			wave.extra_destroys[c] = true


# Column Clearer: mark every non-null cell in the column for destruction (scored).
func _collect_column_destroys(col: int, wave: Dictionary) -> void:
	_destroy_cells(EffectShapes.column(col), wave)


# Void: remove every tile of the least common color currently on the board.
# Per spec these are NOT scored — they go into void_destroys so the scoring
# pass skips them.
func _collect_void_destroys(wave: Dictionary, n_colors: int = 1) -> void:
	var counts: Dictionary = _board_color_counts()
	if counts.is_empty():
		return
	# Least-common first; ties broken by color index so the pick is stable.
	var by_rarity: Array = counts.keys()
	by_rarity.sort_custom(func(a, b): return counts[a] < counts[b] or (counts[a] == counts[b] and a < b))
	var doomed: Array = by_rarity.slice(0, maxi(1, n_colors))
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile != null and not tile.is_stone and doomed.has(tile.type):
				wave.void_destroys[Vector2i(x, y)] = true


# Magnet: find the most common color on board and recolor one random tile
# (not already that color) to it. Idempotent when board is single-color.
func _apply_magnet() -> void:
	var counts: Dictionary = _board_color_counts()
	if counts.is_empty():
		return
	var most_common: int = -1
	var best_count: int = -1
	for t in counts.keys():
		var c: int = counts[t]
		if c > best_count:
			best_count = c
			most_common = t
	var candidates: Array = []
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile != null and not tile.is_stone and tile.type != most_common:
				candidates.append(tile)
	if candidates.is_empty():
		return
	candidates.shuffle()
	var converted = candidates[0]
	var old_type: int = converted.type
	converted.set_type(most_common)
	converted.play_convert(old_type, _anim(CONVERT_TIME))   # recolor flash (#320)
	RunData.stat_add("magnet_recolors")


# --- Phase 3 super helpers -------------------------------------------------

# Transmute: pick a random color currently on the board and convert every tile
# of that color into another random present color. Returns an empty dict if
# the board has fewer than 2 distinct colors (no-op).
func _roll_transmute_pair() -> Dictionary:
	var types: Array = _board_color_counts().keys()
	if types.size() < 2:
		return {}
	types.shuffle()
	return {"from_type": types[0], "to_type": types[1]}


# Commit a queued transmute immediately: retype every tile on the board that
# currently has from_type to to_type. Called right before scoring in
# _resolve_cascade so affected tiles score under their new color this wave.
func _apply_transmute_now(from_type: int, to_type: int) -> void:
	if from_type == to_type:
		return
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile != null and not tile.is_stone and tile.type == from_type:
				tile.set_type(to_type)


# Area destruction: add every non-null cell within `radius` of `center` (chebyshev
# distance, so radius=1 is a 3×3 box, radius=2 is 5×5). Scored like matches.
# Used by Area Bomb (intersection) and Demolisher (5+).
func _collect_area_destroys(center: Vector2i, radius: int, wave: Dictionary) -> void:
	_destroy_cells(EffectShapes.area(center, radius), wave)


# Color Sweep (intersection): destroy every tile of `color` within `radius` of
# `center`. Scored.
func _collect_color_sweep_destroys(center: Vector2i, color: int, radius: int, wave: Dictionary) -> void:
	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			var c := Vector2i(center.x + dx, center.y + dy)
			if not _in_bounds(c):
				continue
			var tile = grid[c.x][c.y]
			if tile != null and not tile.is_stone and tile.type == color:
				wave.extra_destroys[c] = true


# Color Bomb (5+): destroy every tile on the board of the given color. Scored.
func _collect_color_bomb_destroys(color: int, wave: Dictionary) -> void:
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile != null and not tile.is_stone and tile.type == color:
				wave.extra_destroys[Vector2i(x, y)] = true


# Polished Color Bomb: a random color currently on the board other than
# `except`, or -1 when there is none. Random (not "most common") so it is not
# always the max.
func _random_present_color_except(except: int) -> int:
	var present: Array = []
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile != null and tile.type != except and not present.has(tile.type) and not tile.is_wildcard and not tile.is_super and not tile.is_stone:
				present.append(tile.type)
	if present.is_empty():
		return -1
	return present[randi() % present.size()]


# Count the tiles on the board currently of the given type. Used by Jackpot.
func _count_tiles_of_type(t: int) -> int:
	return _board_color_counts().get(t, 0)


# How many tiles on the board have each color (a stone has none). The keys are in the
# order the colors turn up, column by column: random picks over them depend on it.
func _board_color_counts() -> Dictionary:
	var counts: Dictionary = {}
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile != null and not tile.is_stone:
				counts[tile.type] = counts.get(tile.type, 0) + 1
	return counts


# Sniper joker: find the on-board super candy nearest to `from` (Euclidean
# distance, ties broken by scan order). Returns Vector2i(-1, -1) if no other
# supers exist. `from` itself is excluded.
func _find_nearest_other_super(from: Vector2i) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	var best_d: float = INF
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile == null or not (tile as Tile).is_super:
				continue
			var c: Vector2i = Vector2i(x, y)
			if c == from:
				continue
			var d: float = float(c.distance_squared_to(from))
			if d < best_d:
				best_d = d
				best = c
	return best


# Cotton candy adjacency destruction: after a match wave, any cotton candy tile
# that is an N/S/E/W neighbor of a cleared cell is destroyed and refilled
# normally. Deduped so a tile adjacent to multiple cleared cells only counts once.
func _destroy_adjacent_cotton_candy(cleared_cells: Array) -> void:
	var to_destroy: Dictionary = {}
	var offsets: Array[Vector2i] = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
	for c in cleared_cells:
		for off in offsets:
			var nc: Vector2i = c + off
			if not _in_bounds(nc) or to_destroy.has(nc):
				continue
			var tile = grid[nc.x][nc.y]
			if tile != null and (tile as Tile).is_cotton_candy:
				to_destroy[nc] = true
	if to_destroy.is_empty():
		return
	var tween: Tween = create_tween().set_parallel(true)
	for c in to_destroy.keys():
		var tile: Node2D = grid[c.x][c.y]
		grid[c.x][c.y] = null
		_credit_cotton(tile as Tile)
		_tween_pop(tween, tile)
		tween.tween_callback(tile.queue_free).set_delay(_anim(POP_TIME))
	Sfx.pop()
	await tween.finished


# Every removal of a tile from the board that can take a cotton candy calls this
# as the tile leaves the grid, before any await: each one counts, exactly once
# (#456). The signal handler runs synchronously.
func _credit_cotton(tile: Tile) -> void:
	if tile != null and tile.is_cotton_candy:
		cotton_candy_destroyed.emit(1)


# --- Stones (#116) ----------------------------------------------------------

# A stone at `cell`, or null.
func _stone_at(cell: Vector2i) -> Tile:
	if not _in_bounds(cell):
		return null
	var tile = grid[cell.x][cell.y]
	if tile != null and (tile as Tile).is_stone:
		return tile as Tile
	return null


# Remove every stone cell from `cells` in place and return them. Stones are never
# scored or popped; the caller hands the returned cells to _hit_stones as direct hits.
func _extract_stones(cells: Array) -> Array:
	var stones: Array = []
	var i: int = cells.size() - 1
	while i >= 0:
		if _stone_at(cells[i]) != null:
			stones.append(cells[i])
			cells.remove_at(i)
		i -= 1
	return stones


# Give every stone touched by this clear one hit: a stone sitting in `direct_cells` or
# `cleared_cells` (a blast), or orthogonally next to a cleared cell. Each stone takes at
# most one hit however many cells touch it. Returns the cells of stones that ran out of
# hit points (they are still in the grid; _break_stones removes them). Pure grid logic,
# no animation, so tests can drive it.
# Stone slams (#482): `owner` maps a cell to the stone cell whose slam broke it; that
# stone is not hurt by it. `direction` is the way the board is about to fall: a stone about
# to fall is being dug out, so cleared neighbours don't crack it, only direct hits do. A
# stone that breaks here leaves its cell empty for the ones behind it, unless its Geode puts
# a glass candy there, so direct hits land first, then the stones nearest the floor.
# "" (nothing falls into a slam) turns that off.
func _hit_stone_cells(cleared_cells: Array, direct_cells: Array = [], owner: Dictionary = {}, direction: String = "") -> Array:
	var touched: Dictionary = {}   # stone cell -> hit directly
	for c in direct_cells:
		if _stone_at(c) != null:
			touched[c] = true
	var offsets: Array[Vector2i] = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
	for c in cleared_cells:
		if _stone_at(c) != null:
			touched[c] = true
		for off in offsets:
			var nc: Vector2i = c + off
			if touched.has(nc) or _stone_at(nc) == null or owner.get(c) == nc:
				continue
			touched[nc] = false
	var order: Array = touched.keys().filter(func(c: Vector2i) -> bool: return touched[c])
	var beside: Array = touched.keys().filter(func(c: Vector2i) -> bool: return not touched[c])
	if direction != "":
		var lines: Array = _gravity_lines(direction)   # each from the floor up
		for i in range(lines[0].size()):
			for line in lines:
				if beside.has(line[i]):
					order.append(line[i])
	else:
		order.append_array(beside)
	var broken: Array = []
	var emptied: Array = []
	_geode_rolls.clear()
	for c in order:
		if direction != "" and not touched[c] and _fall_ahead(c, direction, emptied) > 0:
			continue
		var stone: Tile = _stone_at(c) as Tile
		var gone: bool = stone.hit_stone()
		if not gone and _flat_upgrade_hits(Upgrades.UPGRADE_PICKAXE):   # this hit counts twice (#430)
			gone = stone.hit_stone()
			RunData.stat_add("stone_double_hits", 1)
		if gone:
			broken.append(c)
			_geode_rolls[c] = _geode_roll(c)
			if _geode_rolls[c] != "glass":
				emptied.append(c)
	return broken


# _hit_stone_cells plus the break animation. Returns how many stones broke and emits
# stone_broken. Broken stones leave the grid before the first await.
func _hit_stones(cleared_cells: Array, direct_cells: Array = [], owner: Dictionary = {}, direction: String = "") -> int:
	var broken: Array = _hit_stone_cells(cleared_cells, direct_cells, owner, direction)
	if broken.is_empty():
		return 0
	await _break_stones(broken)
	stone_broken.emit(broken.size())
	return broken.size()


# --- Stone slams (#482) -----------------------------------------------------

# How many cells the tile at `cell` falls in the next gravity pass: the empty cells below
# it, plus any frozen candy it passes on the way (see _apply_gravity). `breaking`: stones
# still in the grid that are about to leave it, so they count as empty.
func _fall_ahead(cell: Vector2i, direction: String, breaking: Array = []) -> int:
	for line in _gravity_lines(direction):
		if not line.has(cell):
			continue
		var slots: Array = _gravity_slots(line)
		var at: int = slots.find(cell)
		if at < 0:
			return 0   # frozen itself
		var empty: int = slots.slice(0, at).filter(func(c: Vector2i) -> bool: return grid[c.x][c.y] == null or breaking.has(c)).size()
		var moved: Vector2i = (cell - slots[at - empty]).abs()
		return moved.x + moved.y
	return 0


# Every stone on the board: tile instance id -> cell.
func _stone_cells() -> Dictionary:
	var out: Dictionary = {}
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var stone: Tile = _stone_at(Vector2i(x, y))
			if stone != null:
				out[stone.get_instance_id()] = Vector2i(x, y)
	return out


# A gravity pass just moved the grid; `before` is _stone_cells() from before it. Adds what
# each stone fell to its total for the move. A stone the refill brought has no total.
func _note_stone_falls(before: Dictionary) -> void:
	if before.is_empty():
		return
	var after: Dictionary = _stone_cells()
	for id in after.keys():
		if not before.has(id):
			continue
		var way: Vector2i = after[id] - before[id]
		if way == Vector2i.ZERO:
			continue
		_stone_ways[id] = way.sign()
		var moved: Vector2i = way.abs()
		_stone_falls[id] = int(_stone_falls.get(id, 0)) + moved.x + moved.y
		RunData.stat_max("stone_fall_max", _stone_falls[id])


# The stones that crush now: [{"cell", "path": the candies it smashes through}]. A stone
# that fell at all this move crushes the next Upgrades.crush_cells() candies in its way,
# once per move, so it falls on and slams harder. Another stone, a bomb, cotton candy or a
# shielded Blackout candy stops it. None once the move's slams are used up.
func _crush_sources(direction: String) -> Array:
	var out: Array = []
	if _stone_falls.is_empty() or _impact_budget <= 0:
		return out
	var way: Vector2i = {"down": Vector2i.DOWN, "up": Vector2i.UP, "left": Vector2i.LEFT, "right": Vector2i.RIGHT}[direction]
	var most: int = Upgrades.crush_cells(RunData.upgrade_count(Upgrades.UPGRADE_HEAVY_STONES))
	var stones: Dictionary = _stone_cells()
	for id in stones.keys():
		if int(_stone_falls.get(id, 0)) <= 0 or _stones_crushed.has(id):
			continue
		var path: Array = []
		var c: Vector2i = stones[id] + way
		while path.size() < most and _in_bounds(c):
			if grid[c.x][c.y] != null:   # Drought can leave holes on the way
				if _stone_at(c) != null or not _is_shard_target(c, {}):
					break
				path.append(c)
			c += way
		if not path.is_empty():
			out.append({"cell": stones[id], "path": path})
	return out


# The candies of `crushes` join wave.extra_destroys, like the pieces of a slam.
func _resolve_crushes(crushes: Array, wave: Dictionary) -> void:
	for crush in crushes:
		for c in crush.path:
			wave.extra_destroys[c] = true
		_stones_crushed[_stone_at(crush.cell).get_instance_id()] = true
		RunData.stat_add("crushed", crush.path.size())


# The stones that slam now: [{"cell", "count": pieces to break}], longest fall first, as
# far as the move's limit goes. A stone with nothing breakable around it waits. Looks
# falls up from the stones on the board: a tile in _stone_falls may be freed by now.
func _impact_sources() -> Array:
	var out: Array = []
	if _stone_falls.is_empty() or _impact_budget <= 0:
		return out
	var stones: Dictionary = _stone_cells()
	var falls: Dictionary = {}   # cell -> cells fallen
	for id in stones.keys():
		var cell: Vector2i = stones[id]
		var fall: int = int(_stone_falls.get(id, 0))
		if fall >= Upgrades.IMPACT_MIN_FALL and not _slam_targets(cell, {}).is_empty():
			falls[cell] = fall
	var cells: Array = falls.keys()
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return falls[a] > falls[b] or (falls[a] == falls[b] and a < b))
	var heavy: int = RunData.upgrade_count(Upgrades.UPGRADE_HEAVY_STONES)
	for cell in cells.slice(0, _impact_budget):
		out.append({"cell": cell, "count": Upgrades.impact_pieces(falls[cell], heavy)})
	return out


# The cells around a stone its slam can break: what a glass shard could hit, minus
# `blocked` (already popping).
func _slam_targets(cell: Vector2i, blocked: Dictionary) -> Array:
	return Lightning.DIRS8.map(func(d: Vector2i) -> Vector2i: return cell + d).filter(
			func(c: Vector2i) -> bool: return _is_shard_target(c, blocked))


# Each stone of `impacts` breaks `count` random pieces around it. They join
# wave.extra_destroys, so they score, set off supers and glass and hit other stones like
# any blasted cell. wave.impact_owner says whose slam broke a cell (the stone itself takes
# no hit from it), wave.impact_paths feeds the animation. A slam that finds every piece
# already popping costs nothing and keeps its fall.
func _resolve_impacts(impacts: Array, wave: Dictionary) -> void:
	if impacts.is_empty():
		return
	wave["impact_owner"] = {}
	wave["impact_paths"] = []
	for impact in impacts:
		var targets: Array = _slam_targets(impact.cell, wave.extra_destroys.merged(wave.void_destroys))
		if targets.is_empty():
			continue
		targets.shuffle()
		var hits: Array = targets.slice(0, impact.count)
		for h in hits:
			wave.extra_destroys[h] = true
			wave.impact_owner[h] = impact.cell
		var id: int = _stone_at(impact.cell).get_instance_id()
		wave.impact_paths.append({"cell": impact.cell, "hits": hits, "way": _stone_ways[id]})
		_stone_falls.erase(id)
		_impact_budget -= 1
		RunData.stat_add("impacts", 1)
		RunData.stat_add("impact_pops", hits.size())
		RunData.stat_max("impact_best", hits.size())


# The stones are already at rest when they slam, so each one hops up first, comes down
# hard and squashes. Returns as they hit, so the pieces break with the blow; the dust and
# cracks play on over the pop. Each hits the way it last fell: a Gravity Flip has already
# turned the cascade's own direction for the next fall.
func _play_slams(paths: Array) -> void:
	if paths.is_empty() or not is_inside_tree() or _slam_overlay == null:
		return
	var time: float = _anim(SLAM_TIME)
	var windup: float = time * SlamOverlay.HIT_AT
	_slam_overlay.play(paths, func(c: Vector2i) -> Vector2: return _grid_to_pos(c.x, c.y), float(TILE_SIZE), time)
	if not Settings.reduce_motion():
		for p in paths:
			var fall := Vector2(p.way)
			var squash: Vector2 = Vector2(1.22, 0.74) if fall.x == 0.0 else Vector2(0.74, 1.22)
			var stone: Tile = _stone_at(p.cell)
			var rest: Vector2 = _grid_to_pos(p.cell.x, p.cell.y)
			var tween: Tween = stone.create_tween()   # the stone's own: it ends with the stone
			tween.tween_property(stone, "position", rest - fall * SlamOverlay.LIFT, windup * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tween.tween_property(stone, "position", rest, windup * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tween.tween_property(stone, "scale", squash, (time - windup) * 0.25)
			tween.tween_property(stone, "scale", Vector2.ONE, (time - windup) * 0.6)
	await get_tree().create_timer(windup).timeout


# Take the stones at `cells` out of the grid now and shrink them away. Geode drops
# (#120) land before the first await: the consumables don't wait for this and run
# gravity right after, so a later drop would miss the fall or overwrite a refill.
func _break_stones(cells: Array) -> void:
	var tween: Tween = create_tween().set_parallel(true)
	var removed: Array = []
	var dense: int = RunData.upgrade_count(Upgrades.UPGRADE_DENSE_ORE)
	for c in cells:
		var tile = grid[c.x][c.y]
		if tile == null:
			continue
		grid[c.x][c.y] = null
		if dense > 0:
			_add_late(Upgrades.UPGRADE_DENSE_ORE, c, Upgrades.ore_points((tile as Tile).stone_max, dense))
		_tween_pop(tween, tile)
		tween.tween_callback(tile.queue_free).set_delay(_anim(POP_TIME))
		removed.append(c)
	if not removed.is_empty():
		Sfx.pop()
	for c in removed:
		_geode_drop(c)
	_stone_gold(removed.size())
	_quarry_count(removed.size())
	if not removed.is_empty():
		await tween.finished
	else:
		tween.kill()


func _add_late(id: String, cell: Vector2i, points: int) -> void:
	_late_points.get_or_add(id, {})[cell] = points


# Dense Ore (#482), Harvest (#483) and Shatterstorm (#484): the stones broken, seeds hatched
# and shells shattered since the last call score now, as flat points through the multipliers
# of `wave` (an item without a wave has none of its own). First Strike is for matches and
# stays unused. Returns the points.
func _score_late(wave: Dictionary) -> int:
	if _late_points.is_empty():
		return 0
	var total: int = 0
	# In the Last wave view they join the candies of their own wave (or item); a wave
	# without a scored candy shows them alone.
	var own: ScoreTrace = wave.get("trace", last_trace)
	if own != null and own.candies == 0:
		own = null
	for id in _late_points:
		var points: Dictionary = _late_points[id]
		var base: int = points.values().reduce(func(sum: int, p: int) -> int: return sum + p, 0)
		var late_wave: Dictionary = {"score_mirror_mult": 1.0, "virtual_depth": 0}.merged(wave, true)
		late_wave.merge({"bonus_chips": 0, "chip_parts": {}, "touch": true}, true)
		_add_chips(late_wave, base, id)
		var gained: int = _score_wave([], late_wave)
		total += gained
		RunData.stat_add(LATE_STATS[id], base)
		if own != null:
			own.add_later(id, gained)
		else:
			own = late_wave.trace
		_show_score(points.keys(), gained)
	last_trace = own
	score += total
	_late_points = {}
	score_changed.emit(score)
	return total


# Quarry (#118): `count` stones just broke. While the joker is owned each one adds to the
# run-long counter that raises every scored tile's base points (1 per stone per copy,
# see RunData.quarry_bonus). The counter counts stones, not copies, so a second copy
# does not double it, it doubles what each stone is worth. Only real breaks come here:
# the deadlock crumble (_crumble_all_stones) does not.
func _quarry_count(count: int) -> void:
	if count <= 0 or not _player_has_joker("quarry"):
		return
	RunData.quarry_stones += count
	RunData.stat_add("quarry_stones", count)


# Gold Seam (#119): `count` stones just broke. Each owned copy rolls once per stone
# and a hit pays GOLD_SEAM_GOLD, times the gold multiplier, at this pay site. Only
# real breaks come here; the deadlock crumble does not. No copies, no roll, so the
# RNG stream is untouched without the item.
func _stone_gold(count: int) -> void:
	var copies: int = RunData.count_permanent("gold_seam")
	if copies <= 0 or count <= 0:
		return
	var chance: float = stone_gold_chance_override if stone_gold_chance_override >= 0.0 else RunData.GOLD_SEAM_CHANCE
	var hits: int = 0
	for _i in range(count * copies):
		if randf() < chance:
			hits += 1
	var pay: int = RunData.gold_seam_pay(hits)
	if pay > 0:
		RunData.add_gold(pay)
		RunData.stat_add("stone_gold", pay)


# What the Geode leaves in a broken stone's cell: "glass", "seed" or "" (nothing). Rolled as
# the stone breaks: a glass candy holds up the stones behind it (_hit_stone_cells). A cell
# that already has a seed gets glass.
func _geode_roll(cell: Vector2i) -> String:
	if RunData.count_permanent("geode") <= 0:
		return ""   # no roll, so the RNG stream is untouched without the item
	var chance: float = geode_chance_override if geode_chance_override >= 0.0 else RunData.geode_chance()
	if randf() >= chance:
		return ""
	var kind: String = "glass" if randf() < RunData.GEODE_GLASS_SHARE else "seed"
	if geode_kind_override != "":
		kind = geode_kind_override
	return "glass" if seeds.has(cell) else kind


# Geode (#120): a stone just broke at `cell`, which is now empty. With the item,
# roll to leave a glass candy (it falls like any candy) or a seed (common unless Rich
# Soil makes it rarer; it stays in the cell). A cell that already holds a seed gets
# glass instead. Only real breaks come here: the deadlock crumble
# (_crumble_all_stones) does not.
func _geode_drop(cell: Vector2i) -> void:
	var kind: String = _geode_rolls[cell] if _geode_rolls.has(cell) else _geode_roll(cell)
	_geode_rolls.erase(cell)
	if kind == "":
		return
	if kind == "seed":
		place_seed(cell, _planted_rarity())
		RunData.stat_add("geode_seeds", 1)
		return
	# Blackout candy takes no effects (#310), so the candy under the shell is never
	# the Blackout color. It is not a refill: no shiny, charge or stone roll.
	var type: int = _shuffle_type()
	var tile: Node2D = TileScene.instantiate()
	add_child(tile)
	tile.set_type(type)
	tile.position = _grid_to_pos(cell.x, cell.y)
	grid[cell.x][cell.y] = tile
	spawn_glass(cell)
	RunData.stat_add("geode_glass", 1)
	if is_inside_tree():
		tile.scale = Vector2.ZERO
		create_tween().tween_property(tile, "scale", Vector2.ONE, _anim(POP_TIME))


# Turn the plain candy at `cell` into a stone with `hp` hit points (1 to 3). Boulder and
# Bedrock use it, and the tests. False when the cell is empty or holds something that
# must not become a stone (super, wildcard, bomb, cotton candy, stone).
func spawn_stone(cell: Vector2i, hp: int = 1) -> bool:
	if not _in_bounds(cell) or grid[cell.x][cell.y] == null:
		return false
	var t: Tile = grid[cell.x][cell.y] as Tile
	if not _is_plain(t):
		return false
	t.set_stone(true, hp)
	_clear_idle_hint()
	return true


# Boulder and Bedrock (#482): turn a random plain candy into a stone, in the half of the
# board farthest from the floor of `direction` so it has room to fall, or anywhere when
# that half has none. False at the stone limit or without a plain candy.
func _place_upgrade_stone(direction: String) -> bool:
	if count_stones() >= Upgrades.stone_cap(RunData.upgrade_count(Upgrades.UPGRADE_ROCKSLIDE)):
		return false
	var far: Array = []
	var near: Array = []
	for line in _gravity_lines(direction):   # each runs from the floor up
		for i in range(line.size()):
			var t: Tile = grid[line[i].x][line[i].y]
			if t != null and _can_become_super(t) and not (t.is_charged or t.is_shiny or t.is_frozen()):
				(far if i >= line.size() / 2 else near).append(line[i])
	var cells: Array = near if far.is_empty() else far
	if cells.is_empty():
		return false
	var cell: Vector2i = cells[randi() % cells.size()]
	if _fx != null:
		_fx.sparkle(_grid_to_pos(cell.x, cell.y))
	return spawn_stone(cell, Upgrades.arrival_hits(Upgrades.STONE_ARRIVAL_HITS, RunData.upgrade_count(Upgrades.UPGRADE_DENSE_ORE)))


func count_stones() -> int:
	var n: int = 0
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			if grid[x][y] != null and (grid[x][y] as Tile).is_stone:
				n += 1
	return n


# Decrement jelly layer count for each cell in the cleared set. Returns the
# number of cells where at least one layer was removed (i.e. jelly_grid was > 0).
func _damage_jelly_at(cleared_cells: Array) -> int:
	var count: int = 0
	for c in cleared_cells:
		var layers: int = jelly_grid[c.x][c.y]
		if layers > 0:
			# Boss layers are the bottom of the stack and peel last (#127): the boss
			# count only drops once no regular layer is left above it.
			var boss: int = _boss_layers_at(c)
			_jelly_set(c, layers - 1, boss - 1 if layers <= boss else boss)
			count += 1
	return count


# Jelly Farmer (#127). How many of the cell's layers the Jelly boss put down.
func _boss_layers_at(c: Vector2i) -> int:
	if jelly_boss_grid.is_empty():
		return 0
	return mini(int(jelly_boss_grid[c.x][c.y]), int(jelly_grid[c.x][c.y]))


# The one writer for a cell's layers: clamps to 0..JELLY_MAX_LAYERS and keeps
# boss <= jelly. Builds jelly_boss_grid on first use for boards made without
# _init_grid.
func _jelly_set(c: Vector2i, layers: int, boss: int) -> void:
	if jelly_boss_grid.is_empty():
		for x in range(jelly_grid.size()):
			var boss_col: Array = []
			for y in range(Array(jelly_grid[x]).size()):
				boss_col.append(0)
			jelly_boss_grid.append(boss_col)
	var l: int = clampi(layers, 0, RunData.JELLY_MAX_LAYERS)
	jelly_grid[c.x][c.y] = l
	jelly_boss_grid[c.x][c.y] = clampi(boss, 0, l)


# What a wave over `cells` is about to peel, split by who put the layer down.
# Read-only; _damage_jelly_at peels exactly these (one layer per cell), so the
# layers Jelly Farmer pays for and the layers that come off cannot diverge.
func _peel_preview(cells: Array) -> Dictionary:
	var normal: int = 0
	var boss: int = 0
	for c in cells:
		var layers: int = jelly_grid[c.x][c.y]
		if layers <= 0:
			continue
		if layers > _boss_layers_at(c):
			normal += 1
		else:
			boss += 1
	return {"normal": normal, "boss": boss}


# Jelly Farmer pay for a wave, added to wave.bonus_chips BEFORE scoring (the peel
# happens after). Once per wave, so a Wax / Apprentice replay never re-pays.
# Only the scored cells pay: void destroys and consumable pops peel for free.
func _apply_jelly_farmer_pay(layer_cells: Array, wave: Dictionary) -> void:
	if not _player_has_joker("jelly_farmer"):
		return
	var pv: Dictionary = _peel_preview(layer_cells)
	var pay: int = BoardScorer.jelly_farmer_pay(int(pv.normal), int(pv.boss), RunData.count_joker_copies("jelly_farmer"))
	if pay > 0:
		_add_chips(wave, pay, "jelly_farmer")
		RunData.stat_add("jelly_farmer_pay", pay)


# Jelly Starter pay (#485), beside the Farmer's: a layer pays both. The copies raise the
# chance to lay only, never the pay.
func _apply_jelly_starter_pay(layer_cells: Array, wave: Dictionary) -> void:
	if RunData.upgrade_count(Upgrades.UPGRADE_JELLY_STARTER) <= 0:
		return
	var pv: Dictionary = _peel_preview(layer_cells)
	var pay: int = int(pv.normal) * Upgrades.JELLY_STARTER_PAY + int(pv.boss) * Upgrades.JELLY_STARTER_BOSS_PAY
	if pay > 0:
		_add_chips(wave, pay, Upgrades.UPGRADE_JELLY_STARTER)
		RunData.stat_add("starter_jelly_pay", pay)


# Jelly Farmer lay step: runs right after the wave's own peel, so a layer is never
# peeled by the wave that laid it. wave.farmer_lay maps cell -> layers rolled.
func _jelly_farmer_lay(wave: Dictionary) -> void:
	var lay: Dictionary = wave.get("farmer_lay", {})
	if lay.is_empty():
		return
	var laid: int = 0
	for c in lay.keys():
		var layers: int = jelly_grid[c.x][c.y]
		var add: int = mini(int(lay[c]), RunData.JELLY_MAX_LAYERS - layers)
		if add > 0:
			_jelly_set(c, layers + add, _boss_layers_at(c))
			laid += add
	wave["farmer_lay"] = {}
	if laid > 0:
		RunData.stat_add("jelly_farmer_laid", laid)
		_refresh_jelly_overlay()


# Consumable cascades (Cherry Pick, Super Cherry Pick, Chromatic Bomb, Detonator,
# Sugar Crusher) pop through BoardConsumables._destroy and don't route through the main
# cascade resolver, so they used to skip the jelly-damage + overlay-refresh
# step. This helper centralises both; `BoardConsumables._destroy` calls it right after the pop.
# `direction` is the way the caller's gravity pass will fall (digging under a stone, #482);
# `wave` is what the item scored through, if it has one (the points of _score_late pay through it too).
func _damage_jelly_for_consumable(cleared_cells: Array, direct_stone_cells: Array = [], direction: String = "down", wave: Dictionary = {}) -> void:
	_place_refracted()
	var count: int = _damage_jelly_at(cleared_cells)
	if count > 0:
		jelly_layer_destroyed.emit(count)
		_refresh_jelly_overlay()
	# Seeds (#111): one watering per consumable use. The hatch explosion's cells
	# are nulled synchronously; the pop tween finishes on its own.
	var seed_blast: Array = _water_seeds(cleared_cells)
	var direct: Array = direct_stone_cells + _extract_stones(seed_blast)
	if not seed_blast.is_empty():
		_pop_matches(seed_blast, {})   # before the hits: it may dig under a stone (#482)
	# Stones (#116): one hit each for the use (cleared neighbours, a blast on the
	# cell, a hatch blast). The grid is updated before the first await inside, so
	# the callers' gravity pass right after sees the final grid.
	_hit_stones(cleared_cells, direct, {}, direction)
	_score_late(wave)


# Seeds (#111): water every seed touched by `cleared_cells` once (cell or
# orthogonal neighbour), hatch those that run out, and return the cells a hatch
# explosion clears (the caller pops them: not scored, not counted for Big Pop or
# Collect Color). Seeds are never destroyed by blasts, only watered. `spawn_plan` holds
# the cells this wave is about to turn into super candies: a hatched super never lands
# there, nor on a cell a hatch explosion of the same wave clears (#423).
func _water_seeds(cleared_cells: Array, spawn_plan: Dictionary = {}) -> Array:
	if seeds.is_empty() or closed:   # after the round (Skip Token mid-swap) the garden is already kept (#483)
		return []
	var hatched: Array = SeedData.water(seeds, cleared_cells)
	# Roll every hatch first, so a super knows which cells the explosions take.
	var blast: Dictionary = {}
	var rolls: Array = []
	for h in hatched:
		var roll: Dictionary = SeedData.roll_hatch(str(h.rarity))
		if seed_hatch_override != "":
			roll["kind"] = seed_hatch_override
		rolls.append(roll)
		if str(roll.kind).begins_with("explosion"):
			for c in SeedData.explosion_cells(h.cell, str(roll.kind) == "explosion_big", GRID_WIDTH, GRID_HEIGHT):
				blast[c] = true
	var taken: Dictionary = spawn_plan.merged(blast)
	var harvest: int = RunData.upgrade_count(Upgrades.UPGRADE_HARVEST)
	for i in range(hatched.size()):
		var cell: Vector2i = hatched[i].cell
		var res: Dictionary = SeedData.grant(rolls[i])
		if str(res.kind) == "super":
			res = _hatch_super(res, taken)
		if RunData.has_active_joker("orchard_keeper"):
			RunData.orchard_hatches += 1   # Orchard Keeper (#114): 1 per hatch, not per copy
		if harvest > 0:
			_add_late(Upgrades.UPGRADE_HARVEST, cell, Upgrades.harvest_points(harvest, RunData.seed_hatches))
		RunData.seed_hatches += 1   # after its own points: only earlier hatches count
		RunData.stat_add("seeds_hatched")
		_show_hatch(cell, res)
		seed_hatched.emit(cell, res)
	_refresh_seed_overlay()
	return blast.keys()


# What the hatch gave, over the seed's cell (#391). Decoration only.
func _show_hatch(cell: Vector2i, res: Dictionary) -> void:
	if _fx == null:
		return
	_fx.reward_popup(_grid_to_pos(cell.x, cell.y), SeedData.hatch_text(res),
			SeedLayer.RARITY_COLORS.get(str(res.get("rarity", "")), SeedLayer.RARITY_COLORS["common"]))
	if res.has("cell"):   # the candy a super hatch promoted
		_fx.sparkle(_grid_to_pos(res.cell.x, res.cell.y))


# A plain candy with no glass shell that is not Blackout candy and not a Virus (#153).
func _is_bare_candy(t: Tile) -> bool:
	return _is_plain(t) and not (t.is_glass or t.is_virus or _is_blackout_tile(t))


# A bare candy (_is_bare_candy), free to be turned into a super (a hatch, an Early joker).
func _can_become_super(t: Tile) -> bool:
	return _is_bare_candy(t)


# Early jokers (#157): the super candy each one puts on the board at round start.
const STARTING_SUPERS: Dictionary = {
	"early_four": BoardMatcher.SHAPE_4,
	"early_square": BoardMatcher.SHAPE_SQUARE,
	"early_cross": BoardMatcher.SHAPE_INTERSECTION,
	"early_five": BoardMatcher.SHAPE_5,
}


# One super for each Early joker in `joker_ids` (repeats are copies); other ids are
# skipped. Main calls it once per fresh round with the active jokers, after everything
# else is on the board, and with one id when Joker Polish is used on an Early joker.
func place_starting_supers(joker_ids: Array) -> void:
	for id in joker_ids:
		if STARTING_SUPERS.has(id) and _place_starting_super(STARTING_SUPERS[id]):
			RunData.stat_add("starting_supers")


# Super Starter (#485), at a fresh round's start after the Early jokers: per copy, a super of
# a random match shape the player owns a joker for, or a wildcard while there is none.
func super_starter_round_start() -> void:
	var copies: int = mini(RunData.upgrade_count(Upgrades.UPGRADE_SUPER_STARTER), Upgrades.SUPER_STARTER_MAX_COPIES)
	if copies <= 0:
		return
	var shapes: Array = STARTING_SUPERS.values().filter(func(shape: String) -> bool:
		return not RunData.get_jokers_for_shape(BoardMatcher.shape_to_joker_category(shape)).is_empty())
	for _i in range(copies):
		var shape: String = "" if shapes.is_empty() else str(shapes[randi() % shapes.size()])
		var spot: Vector2i = _starter_candy_cell()
		if spot.x < 0:
			return
		if shape == "":
			(grid[spot.x][spot.y] as Tile).set_wildcard(true)
			_settle_starting_candy(spot)
			RunData.stat_add("starter_wildcards")
		else:
			_mark_starting_super(spot, shape)
			RunData.stat_add("starter_supers")


# The Super Starter's cell: the Early jokers' quiet one. With none, their fallback can finish a
# match no re-roll breaks (two wild candies and any third), so take a cell whose match can be
# re-rolled, or (-1, -1): a round never starts with a finished match.
func _starter_candy_cell() -> Vector2i:
	var spot: Vector2i = _quiet_candy_cell()
	if spot.x < 0 or _clears_as_wild(spot):
		return spot
	for c in _free_candy_cells():
		if c != spot and _clears_as_wild(c):
			return c
	return Vector2i(-1, -1)


# Try a wild candy on `c`: true when no finished match is left after the re-rolls, which then
# stay; otherwise the candies get their types back. A quiet cell draws no random number.
func _clears_as_wild(c: Vector2i) -> bool:
	var types: Array = grid.map(func(col: Array) -> Array:
		return col.map(func(t: Tile) -> int: return t.type if t != null else -1))
	var tile: Tile = grid[c.x][c.y]
	tile.is_wildcard = true
	var clean: bool = _break_ready_matches()
	tile.is_wildcard = false
	if not clean:
		for x in range(GRID_WIDTH):
			for y in range(GRID_HEIGHT):
				var t: Tile = grid[x][y]
				if t != null and t.type != types[x][y]:
					t.set_type(types[x][y])
	return clean


# Turn a random plain candy into a super carrying the jokers owned for `shape`.
func _place_starting_super(shape: String) -> bool:
	var spot: Vector2i = _quiet_candy_cell()
	if spot.x < 0:
		return false
	_mark_starting_super(spot, shape)
	return true


func _mark_starting_super(spot: Vector2i, shape: String) -> void:
	var ids: Array = RunData.get_jokers_for_shape(BoardMatcher.shape_to_joker_category(shape)).map(
			func(j: Dictionary) -> String: return j.id)
	(grid[spot.x][spot.y] as Tile).mark_super(shape, ids)
	_settle_starting_candy(spot)


# A random plain candy for a super or a wildcard to start the round on, or (-1, -1) when
# there is none. It matches any color, so it goes where it finishes no match (nothing would
# pop it there) as long as such a cell exists.
func _quiet_candy_cell() -> Vector2i:
	var cells: Array = _free_candy_cells()
	if cells.is_empty():
		return Vector2i(-1, -1)
	_clear_idle_hint()   # Joker Polish can do this on a still board
	cells.shuffle()
	for c in cells:
		var t: Tile = grid[c.x][c.y]
		t.is_wildcard = true   # only to ask the matcher
		var quiet: bool = BoardMatcher.find_all_matches(grid).is_empty()
		t.is_wildcard = false
		if quiet:
			return c
	return cells[0]


# The cells a candy can be turned into a super or a wildcard on, column by column.
func _free_candy_cells() -> Array:
	var cells: Array = []
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			if grid[x][y] != null and _can_become_super(grid[x][y] as Tile):
				cells.append(Vector2i(x, y))
	return cells


# What follows marking a starting super or wildcard.
func _settle_starting_candy(spot: Vector2i) -> void:
	_break_ready_matches()   # only when no cell was quiet: re-rolls the candies it lined up
	if _fx != null:   # a board outside the tree (tests) has no effects layer
		_fx.sparkle(_grid_to_pos(spot.x, spot.y))


# Hatched super (#111): promote a random plain candy to a super carrying the
# effects of an owned shape joker, or to a plain wildcard when there is none. Cells in
# `taken` are skipped.
func _hatch_super(res: Dictionary, taken: Dictionary = {}) -> Dictionary:
	var plain: Array = []
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var t = grid[x][y]
			if t != null and not taken.has(Vector2i(x, y)) and _can_become_super(t as Tile):
				plain.append(Vector2i(x, y))
	if plain.is_empty():
		return res
	var cell: Vector2i = plain[randi() % plain.size()]
	var tile: Tile = grid[cell.x][cell.y]
	var shapes: Array = [["shape_4", BoardMatcher.SHAPE_4], ["shape_5", BoardMatcher.SHAPE_5],
			["shape_intersection", BoardMatcher.SHAPE_INTERSECTION], ["shape_square", BoardMatcher.SHAPE_SQUARE]]
	shapes.shuffle()
	for sh in shapes:
		var js: Array = RunData.get_jokers_for_shape(sh[0])
		if js.is_empty():
			continue
		var ids: Array = []
		for j in js:
			ids.append(j.id)
		tile.mark_super(sh[1], ids)
		Sfx.clink()
		res["cell"] = cell
		return res
	tile.set_wildcard(true)
	res["cell"] = cell
	res["wildcard"] = true
	return res


# Shiny Candy (passive): for each cell about to be scored, if the tile at that
# cell is shiny, grant SHINY_GOLD_PER_TILE. Gold is added directly to RunData
# (not routed through `wave.bonus_chips` since the description says gold, not
# chips). Called by _score_wave when the joker is owned.
func _grant_shiny_gold(score_cells: Array) -> void:
	var total: int = 0
	for c in score_cells:
		var tile = grid[c.x][c.y]
		if tile != null and (tile as Tile).is_shiny:
			total += SHINY_GOLD_PER_TILE
	if total > 0:
		RunData.add_gold(total)


# Patience is Key (passive): count super candies currently sitting idle on the
# board. Called at score time — before activation — so it captures all supers
# the player has been leaving unactivated.
func count_super_candies() -> int:
	var n: int = 0
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile != null and (tile as Tile).is_super:
				n += 1
	return n


# Compute the score for a single wave:
#   base = Σ ((BoardScorer.tile_base_points() + Worn Path cell bonus) × shape_multiplier) over score_cells
#   base += wave.bonus_chips              (on-match + streak + super chip bonuses)
#   total = base × cascade_multiplier(wave.virtual_depth)
#
# score_cells = matches ∪ extra_destroys (void_destroys are excluded per spec).
# cell_colors maps Vector2i -> resolved color int for wildcard tiles (whose
# underlying `type` is meaningless). Cells not in the map fall back to
# tile.type. Pass an empty dict when there are no wildcards in play.
# Resolves which color a tile should score as. Wildcards have a meaningless
# underlying tile.type — their effective color comes from the match group they
# resolved into (cell_colors map). If a wildcard isn't in any group (e.g. it
# was destroyed as collateral by an area-blast super), returns -1 — callers
# treat -1 as a neutral 1.0× multiplier and skip color-collection credit.
func _scoring_color_for(cell: Vector2i, tile, cell_colors: Dictionary) -> int:
	if (tile as Tile).is_wildcard:
		return cell_colors.get(cell, -1)
	return (tile as Tile).type


# How many of the tiles at `cells` score as each color, for tiles_scored. A wildcard counts
# under its color in `cell_colors`, and not at all when it has none there.
func _count_colors(cells: Array, cell_colors: Dictionary = {}) -> Dictionary:
	var counts: Dictionary = {}
	for c in cells:
		var tile = grid[c.x][c.y]
		if tile == null:
			continue
		var color: int = _scoring_color_for(c, tile, cell_colors)
		if color >= 0:
			counts[color] = counts.get(color, 0) + 1
	return counts


func _score_wave(score_cells: Array, wave: Dictionary, cell_colors: Dictionary = {}) -> int:
	var trace := ScoreTrace.new()   # every number below goes through it (#167)
	var base_total: float = 0.0
	# Devotion (#137): cascade waves only; item pops and the Blackout sweep are not matches.
	var devotion_colors: Array = RunData.joker_copy_colors("devotion") if wave.get("from_cascade", false) else []
	# Looked up once for the wave, not for every candy.
	var base_points: int = BoardScorer.tile_base_points()
	var worn_copies: int = RunData.count_joker_copies("worn_path")
	var sweet_copies: int = RunData.count_permanent("sweet_spot")
	var shape_mults: Dictionary = {}   # scoring color -> its boost, filled as colors turn up
	for c in score_cells:
		var tile = grid[c.x][c.y]
		if tile == null:
			continue
		var scoring_color: int = _scoring_color_for(c, tile, cell_colors)
		if not shape_mults.has(scoring_color):
			shape_mults[scoring_color] = BoardScorer.shape_multiplier(scoring_color)
		base_total += trace.candy(base_points, _score_worn_cell(c, worn_copies), {
			"Candy boosts": shape_mults[scoring_color],
			"Sweet Spot": BoardScorer.sweet_spot_mult(c, sweet_copies),   # inner 4×4 (cols 2-5, rows 2-5): +25% per copy
			"Glass": BoardScorer.glass_mult(tile),
			"Devotion": BoardScorer.devotion_mult(scoring_color, devotion_colors, RunData.blackout_color),
		})
	base_total += trace.plus(float(wave.bonus_chips), wave.get("chip_parts", {}))
	# First Strike: first match of the round scores ×(1 + 0.75 × copies),
	# one-shot per round. Additive over copies (not multiplicative) so multi-
	# copy First Strike can't drive one-wave wins.
	if RunData.count_permanent("first_strike") > 0 and not RunData.first_strike_used and not wave.get("touch", false):
		RunData.first_strike_used = true
		base_total *= trace.times("First Strike", 1.0 + 0.75 * float(RunData.count_permanent("first_strike")))
	# Score Mirror: wave-bound ×1.25 per activation in this wave.
	base_total *= trace.times("Score Mirror", float(wave.score_mirror_mult))
	# Spice Up: +25% per copy on all match base score. Multiplicative per copy.
	if RunData.count_permanent("spice_up") > 0:
		base_total *= trace.times("Spice Up", RunData.spice_up_mult())
	# Sugar Rush: +40% on each charged swap's cascade waves (was 1.5× pre-EA).
	if RunData.sugar_rush_charges > 0:
		base_total *= trace.times("Sugar Rush", 1.4)
	# Risk Taker: +50% per copy at <= 3 swaps, computed per wave in
	# _apply_on_match_per_wave (so Wax / Apprentice can replay it).
	base_total *= trace.times("Risk Taker", 1.0 + float(wave.get("risk_taker_bonus", 0.0)))
	# Joker mult bucket (Score Nuke, Dual Match, Lone Wolf, Color Hoarder): additive
	# inside the bucket, capped, separate from every other multiplier.
	# The Glassblower's run-long mult (#124) sits inside the same bucket and cap.
	var gb_bonus: float = RunData.glassblower_mult_bonus(RunData.glassblower_shatters, RunData.count_joker_copies("glassblower"))
	var mult_parts: Dictionary = wave.get("mult_parts", {}).duplicate()
	if gb_bonus > 0.0:
		mult_parts["Glassblower"] = gb_bonus
	var bucket: float = BoardScorer.joker_mult_bucket(float(wave.get("mult_bonus", 0.0)), gb_bonus)
	base_total *= trace.times("Jokers", 1.0 + bucket, mult_parts, bucket >= BoardScorer.JOKER_MULT_BONUS_CAP)
	# Shiny Candy (passive): grant +5 gold per scored shiny tile. Fires as part
	# of scoring so it picks up both matches AND extra_destroys (e.g. a shiny
	# tile caught in an Area Bomb pays out too).
	if _player_has_joker("shiny_candy"):
		_grant_shiny_gold(score_cells)
	var mult: float = BoardScorer.cascade_multiplier(int(wave.virtual_depth), _round_mult_lock, _compound_sweetness_wave_index)
	var cascade_parts: Dictionary = {}
	if mult > 1.0:
		cascade_parts["Cascade" if mult != _round_mult_lock else ScoreTrace.joker_name("mult_lock")] = mult - 1.0
	if _player_has_joker("patience_is_key"):
		var patience: float = float(count_super_candies()) * PATIENCE_MULT_PER_SUPER \
				* RunData.count_joker_copies("patience_is_key")
		mult += patience
		if patience > 0.0:
			cascade_parts["Patience is Key"] = patience
	if _player_has_joker("last_stand"):
		# Mult Lock (round_mult_lock > 0) freezes the cascade multiplier for the
		# rest of the round; Last Stand respects the freeze and adds nothing.
		if _round_mult_lock <= 0.0:
			var deficit: int = max(0, LAST_STAND_THRESHOLD - _swaps_left_after_swap())
			if deficit > 0:
				cascade_parts["Last Stand"] = float(deficit) * LAST_STAND_PER_MOVE \
						* RunData.count_joker_copies("last_stand")
				mult += cascade_parts["Last Stand"]
	# Connoisseur: +0.05× per unique color matched this round, per joker copy,
	# capped at +0.30× per copy (full set of 6 colors). Mult Lock freezes the
	# cascade multiplier — Connoisseur respects the freeze (same as Last Stand).
	if _player_has_joker("connoisseur"):
		if _round_mult_lock <= 0.0:
			var unique: int = _color_match_count.size()
			var per_copy: float = min(0.3, float(unique) * 0.05)
			mult += per_copy * float(RunData.count_joker_copies("connoisseur"))
			if unique > 0:
				cascade_parts["Connoisseur"] = per_copy * float(RunData.count_joker_copies("connoisseur"))
	trace.times("Cascade", mult, cascade_parts)
	mult *= trace.times("Grizzled", wave.get("grizzled_mult", 1.0))
	trace.gained = int(base_total * mult)
	wave["trace"] = trace
	if trace.candies > 0:
		last_trace = trace
	return trace.gained


# Worn Path (#355): the points `cell` adds to the base of the candy scoring on it now;
# then the cell gains a level for the next one. Call it once per scored candy, with the
# Worn Path copies owned.
func _score_worn_cell(cell: Vector2i, copies: int) -> int:
	if copies == 0:
		return 0
	var level: int = cell_levels.get(cell, 0)
	var bonus: int = RunData.worn_path_bonus(level, copies)
	RunData.stat_add("worn_points", bonus)
	if level < RunData.WORN_PATH_CELL_CAP:
		cell_levels[cell] = level + 1
		RunData.stat_add("worn_growth")
		if _worn_layer != null:
			_worn_layer.queue_redraw()
	return bonus


# Shrink a popped tile away inside `tween`, with its bubble (#369). The extra swell
# is inside POP_TIME, so a cascade takes as long as it did.
func _tween_pop(tween: Tween, tile: Node2D) -> void:
	var shrink: PropertyTweener = tween.tween_property(tile, "scale", Vector2.ZERO, _anim(POP_TIME))
	if _fx == null or Settings.reduce_motion():
		return
	shrink.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	var t: Tile = tile as Tile
	var colored: bool = not (t.is_wildcard or _is_obstacle(t))
	_fx.pop(tile.position, Tile.COLORS[t.type] if colored else Color.WHITE, t.is_super)


# "+120" over the cells that scored (#369).
func _show_score(cells: Array, gained: int, hot: bool = false) -> void:
	if _fx == null or cells.is_empty():
		return
	var sum := Vector2.ZERO
	for c in cells:
		sum += _grid_to_pos(c.x, c.y)
	_fx.score_popup(sum / cells.size(), gained, hot)


# Pop the tiles at every cell in `cells`, EXCEPT any cell in `keep_plan`
# (those survive and will be marked as super candies by the caller).
# `cells` is the full pop set — matches plus any extra_destroys/void_destroys
# queued by super candy effects.
func _pop_matches(cells: Array, keep_plan: Dictionary) -> void:
	var tween: Tween = create_tween().set_parallel(true)
	var any: bool = false
	var viruses: Array = []   # [cell, color] of each Virus popping here (#153)
	for c in cells:
		# Before the keep_plan skip: a Virus used up by making a super spreads too. The flag
		# comes off here, so a later pop of the same wave cannot spread it again.
		var held: Tile = grid[c.x][c.y] as Tile
		if held != null and held.is_virus:
			viruses.append([c, held.type])
			held.set_virus(false)
		if keep_plan.has(c):
			continue
		var tile: Node2D = grid[c.x][c.y]
		if tile == null:
			continue
		if (tile as Tile).is_stone:
			continue   # stones are never popped: they crack (_hit_stones) and break there (#116)
		grid[c.x][c.y] = null
		_credit_cotton(tile as Tile)
		_tween_pop(tween, tile)
		tween.tween_callback(tile.queue_free).set_delay(_anim(POP_TIME))
		any = true
	_spread_viruses(viruses, keep_plan)   # before the await: not every caller waits
	if any:
		Sfx.pop()   # one per pop event, never one per tile (#426)
		await tween.finished
	else:
		tween.kill()


# Virus (#153): each popped one gives its color to the candies up, down, left and right of
# it, among what Paint may repaint (_paint_eligible_cells), so never another Virus. Not what
# the match leaves behind (keep_plan), and one candy is recolored once a pop.
func _spread_viruses(found: Array, keep_plan: Dictionary) -> void:
	var recolored: Dictionary = {}
	for virus in found:
		var at: Vector2i = virus[0]
		var color: int = virus[1]
		for c in _paint_eligible_cells(color):
			if absi(c.x - at.x) + absi(c.y - at.y) != 1 or keep_plan.has(c) or recolored.has(c):
				continue
			var t: Tile = grid[c.x][c.y]
			var old_type: int = t.type
			t.set_type(color)
			t.play_convert(old_type, _anim(CONVERT_TIME))   # recolor flash, like Paint's
			recolored[c] = true
	if not recolored.is_empty():
		RunData.stat_add("virus_recolors", recolored.size())


# Gravity slides tiles in the given direction and returns when the tween is
# done. Direction "down" (default) is the standard match-3 behavior: tiles
# fall to the bottom row. Direction "right" is the Gravity Flip mode (tiles
# slide toward the right column). "up" and "left" are also supported (Gravity
# Shift boss, Gravity Flip spin). A frozen candy (#156) stays put; the others
# pass it and fill the free cells beyond, so a settle leaves no hole behind it
# and the refill still enters from the edge.
# `slam`: stones that fall here count it toward a slam (#482). Off for the falls no
# cascade follows.
func _apply_gravity(direction: String = "down", slam: bool = true) -> void:
	var stones_before: Dictionary = _stone_cells() if slam else {}
	var tween: Tween = create_tween().set_parallel(true)
	var any: bool = false
	for line in _gravity_lines(direction):
		var slots: Array = _gravity_slots(line)
		var write: int = 0
		for from in slots:
			var tile = grid[from.x][from.y]
			if tile == null:
				continue
			var to: Vector2i = slots[write]
			write += 1
			if to == from:
				continue
			grid[to.x][to.y] = tile
			grid[from.x][from.y] = null
			tween.tween_property(tile, "position", _grid_to_pos(to.x, to.y), _anim(FALL_TIME))
			any = true
	_note_stone_falls(stones_before)
	if any:
		await tween.finished
	else:
		tween.kill()


# The cells of a gravity line that candies move between: a frozen one stays put (#156).
func _gravity_slots(line: Array) -> Array:
	return line.filter(func(c: Vector2i) -> bool: return not _is_frozen_slot(grid[c.x][c.y]))


# The columns or rows gravity works on, each listed from the side tiles fall to.
func _gravity_lines(direction: String) -> Array:
	var lines: Array = []
	match direction:
		"down", "up":
			for x in range(GRID_WIDTH):
				var column: Array = range(GRID_HEIGHT).map(func(y: int) -> Vector2i: return Vector2i(x, y))
				if direction == "down":
					column.reverse()
				lines.append(column)
		"right", "left":
			for y in range(GRID_HEIGHT):
				var row: Array = range(GRID_WIDTH).map(func(x: int) -> Vector2i: return Vector2i(x, y))
				if direction == "right":
					row.reverse()
				lines.append(row)
	return lines


# Charger (#186): a refilled candy may come in charged.
func _roll_charge(tile: Tile) -> void:
	if _is_blackout_tile(tile):
		return
	var chance: float = charger_chance_override
	if chance < 0.0:
		var copies: int = RunData.count_joker_copies("charger")
		# Charge Rate (#189) only works while a Charger is owned.
		var bonus: float = 0.0
		if copies > 0:
			bonus = Upgrades.charge_rate_bonus(RunData.upgrade_count(Upgrades.UPGRADE_CHARGE_RATE))
		chance = Lightning.charge_chance(copies, bonus)
	if chance > 0.0 and randf() < chance:
		tile.set_charged(true)
		RunData.stat_add("charged_spawned", 1)


# Stonemason (#117): a refilled candy may arrive as a stone, while fewer than
# Upgrades.stone_cap stones are on the board. Returns true when it became a stone.
# Rockslide raises the chance and the limit, Dense Ore the hits (#482).
func _stonemason_roll(tile: Tile) -> bool:
	var rockslide: int = mini(RunData.upgrade_count(Upgrades.UPGRADE_ROCKSLIDE), Upgrades.ROCKSLIDE_MAX_COPIES)
	var chance: float = stone_chance_override
	if chance < 0.0:
		chance = RunData.stonemason_chance(RunData.count_joker_copies("stonemason"))
		if chance > 0.0:
			chance += Upgrades.ROCKSLIDE_CHANCE * rockslide
	if chance <= 0.0 or count_stones() >= Upgrades.stone_cap(rockslide) or randf() >= chance:
		return false
	var hp: int = stone_hp_override if stone_hp_override > 0 else Upgrades.arrival_hits(RunData.stonemason_hp(randf()), RunData.upgrade_count(Upgrades.UPGRADE_DENSE_ORE))
	tile.set_stone(true, hp)
	RunData.stat_add("stones_spawned", 1)
	return true


# Paint (#136): cells Paint may repaint to `color`: bare candies only (not super, wildcard,
# bomb, cotton candy, stone or glass), not already that color, never Blackout candy. Nothing
# at all when `color` is the Blackout color (Paint never paints into it).
func _paint_eligible_cells(color: int) -> Array:
	var cells: Array = []
	if color < 0 or (RunData.blackout_color >= 0 and color == RunData.blackout_color):
		return cells
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile: Tile = grid[x][y] as Tile
			if tile == null or tile.type == color:
				continue
			if not _is_bare_candy(tile):
				continue
			cells.append(Vector2i(x, y))
	return cells


# Paint (#136): up to `count` distinct eligible cells, random (or the test hook's list),
# none of them in `skip`.
func _paint_pick(color: int, count: int, skip: Array = []) -> Array:
	var eligible: Array = _paint_eligible_cells(color).filter(func(c) -> bool: return not skip.has(c))
	var picked: Array = []
	if count <= 0 or eligible.is_empty():
		return picked
	if not paint_cells_override.is_empty():
		for c in paint_cells_override:
			if picked.size() >= count:
				break
			if eligible.has(c) and not picked.has(c):
				picked.append(c)
		return picked
	eligible.shuffle()
	return eligible.slice(0, mini(count, eligible.size()))


# Paint (#136): each copy repaints candies to its printed color (#135), in slot order,
# never a cell another copy painted on this swap. Returns how many changed. Free when
# fewer are eligible.
func _paint_repaint() -> int:
	var painted: Array = []
	for printed in RunData.joker_copy_colors("paint"):
		var color: int = paint_color_override if paint_color_override >= 0 else int(printed)
		for c in _paint_pick(color, RunData.paint_candy_count(1), painted):
			var t: Tile = grid[c.x][c.y] as Tile
			var old_type: int = t.type
			t.set_type(color)
			t.play_convert(old_type, _anim(CONVERT_TIME))   # recolor flash, like Magnet (#320)
			painted.append(c)
	if not painted.is_empty():
		RunData.stat_add("paint_repainted", painted.size())
	return painted.size()


# Paint (#136): after a committed match swap. A repaint can complete a match (decided on #136):
# those matches pop and score through one more cascade, run the way the swap path runs it.
# One repaint per swap; the extra cascade never repaints again.
func _paint_after_swap() -> void:
	var held: bool = _paint_pending   # the swap cascade left its deadlock check and arrow roll to us
	await _paint_after_swap_inner()
	_paint_chain = {}
	_paint_pending = false
	_reset_move_limits()
	if held:
		roll_pending_gravity_direction()   # once, for the NEXT swap (Gravity Shift arrow)


func _paint_after_swap_inner() -> void:
	if _paint_repaint() == 0:
		if _paint_pending:
			await _resolve_deadlock()
		return
	if BoardMatcher.find_all_matches(grid).is_empty():
		await _resolve_deadlock()
		return
	await get_tree().create_timer(_anim(CONVERT_TIME)).timeout   # let the recolor flash play
	RunData.stat_add("paint_cascades", 1)   # the repaint set off a match
	_swap_in_progress = true
	await _resolve_cascade(1)   # a follow-up of the swap, so "not via cascade" jokers do not fire again
	_swap_in_progress = false


# Glassblower (#123): a refilled candy may arrive wrapped in glass. Returns true when it did.
func _glassblower_roll(tile: Tile) -> bool:
	var chance: float = glass_chance_override
	if chance < 0.0:
		chance = RunData.glassblower_chance(RunData.count_joker_copies("glassblower"))
	if chance <= 0.0 or randf() >= chance:
		return false
	tile.set_glass(true)
	if not tile.is_glass:
		return false
	RunData.stat_add("glass_spawned", 1)
	return true


func _refill(direction: String = "down") -> void:
	var tween: Tween = create_tween().set_parallel(true)
	var any: bool = false
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			if grid[x][y] != null:
				continue
			# The Blackout color never refills into its clearance zone.
			var t: int = _shuffle_type() if y >= blackout_defuse_top_row() else _weighted_random_type()
			var tile: Node2D = TileScene.instantiate()
			add_child(tile)
			tile.set_type(t)
			# Blackout candy (#310) takes no effects: no stone, shiny, charge or seed.
			# Stonemason (#117): a stone takes none of the candy-only rolls below.
			if not _is_blackout_tile(tile as Tile) and not _stonemason_roll(tile as Tile):
				# Shiny Candy (passive): each newly spawned tile rolls the shiny
				# chance if the joker is owned. Visual highlight is driven by
				# Tile._draw based on the flag.
				if (_player_has_joker("shiny_candy") or RunData.purchased_vouchers.has(Vouchers.VOUCHER_LUCKY_SPAWN)) and randf() < SHINY_SPAWN_CHANCE:
					(tile as Tile).set_shiny(true)
				_roll_charge(tile as Tile)
				_glassblower_roll(tile as Tile)
				_gardener_roll(Vector2i(x, y))
			# Spawn offscreen on the appropriate entry edge and slide in.
			match direction:
				"down":
					tile.position = _grid_to_pos(x, -1)
				"up":
					tile.position = _grid_to_pos(x, GRID_HEIGHT)
				"right":
					tile.position = _grid_to_pos(-1, y)
				"left":
					tile.position = _grid_to_pos(GRID_WIDTH, y)
			grid[x][y] = tile
			tween.tween_property(tile, "position", _grid_to_pos(x, y), _anim(REFILL_TIME))
			any = true
	if any:
		await tween.finished
	else:
		tween.kill()


# --- Deadlock detection & shuffle -------------------------------------------


# --- Serialization (save/load) ----------------------------------------------

# Capture the full board state into a plain dict that can be JSON-encoded.
# Main calls this after every resolved swap, bundling it into RunData.save_game().
# Keys are intentionally short to keep the save file compact.
#
#   grid[x][y] — null for empty, or { "t": type, "sh": shiny, "su": super,
#                                      "st": shape_type, "ef": effects,
#                                      "cc": cotton_candy }
#                (sh/su/st/ef/cc omitted when false/empty to save space)
#   "ch": true marks a charged candy (#185, chain lightning); omitted when false
#   "gl": true marks a glass candy (#122); omitted when false
#   "fz": swaps left on a frozen candy (#156); omitted when not frozen
#   "sn" / "sm": a stone's hit points left / starting hit points (#116); omitted for candies
#   streak / mult_lock / free_move — board-scoped state vars
func serialize() -> Dictionary:
	var grid_data: Array = []
	for x in range(GRID_WIDTH):
		var col: Array = []
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile == null:
				col.append(null)
			else:
				var t: Tile = tile as Tile
				var cell: Dictionary = {"t": t.type}
				if t.is_shiny:
					cell["sh"] = true
				if t.is_super:
					cell["su"] = true
					cell["st"] = t.shape_type
					cell["ef"] = t.effects.duplicate()
				if t.is_cotton_candy:
					cell["cc"] = true
				if t.is_bomb:
					cell["bm"] = true
					cell["bt"] = t.bomb_timer
				if t.is_wildcard:
					cell["wc"] = true
				if t.is_charged:
					cell["ch"] = true
				if t.is_glass:
					cell["gl"] = true
				if t.is_virus:
					cell["vi"] = true   # Virus (#153); its color is "t"
				if t.is_frozen():
					cell["fz"] = t.freeze_left   # Tile Freeze swaps left (#156)
				if t.is_stone:
					cell["sn"] = t.stone_hp      # hit points left (#116)
					cell["sm"] = t.stone_max     # starting toughness, for the crack stage
				col.append(cell)
		grid_data.append(col)
	var jelly_flat: Array = []
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			jelly_flat.append(jelly_grid[x][y])
	# Jelly Farmer (#127): how many of each cell's layers are the Jelly boss's, same order.
	var jelly_boss_flat: Array = []
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			jelly_boss_flat.append(_boss_layers_at(Vector2i(x, y)))
	var seed_list: Array = []
	for cell in seeds.keys():
		seed_list.append([cell.x, cell.y, str(seeds[cell].rarity), int(seeds[cell].timer)])
	return {
		"grid":      grid_data,
		"jelly":     jelly_flat,
		"jelly_boss": jelly_boss_flat,
		"seeds":     seed_list,
		"streak":    _streak_bonus,
		"mult_lock": _round_mult_lock,
		"free_move": _free_move_armed,
		"wave_threshold": _wave_threshold,
		"wave_cleared":   _wave_cleared,
		"gflip_carry":    _gravity_flip_carry,
		"color_matches":  _color_match_count.duplicate(),
		"spread_cc":      _spread_cc_match_count,
		"spark_count":    _spark_match_count,
		"stone_count":    _stone_match_count,
		"hot":            _hot_cells_saved(),
		"hot_swaps":      _hot_swap_count,
		"worn":           cell_levels.keys().map(func(c: Vector2i) -> Array: return [c.x, c.y, cell_levels[c]]),
		"wc_charges":     _wildcard_charges_remaining,
	}


func _hot_cells_saved() -> Array:
	var out: Array = []
	for c in hot_cells:
		out.append([c.x, c.y])
	return out


# Hot Cells (#132) from a saved dict: bad entries dropped, JSON floats coerced,
# truncated to the cap. Missing keys give an empty set and counter 0.
func _load_hot_cells(data: Dictionary) -> void:
	hot_cells.clear()
	var raw = data.get("hot", [])
	if typeof(raw) == TYPE_ARRAY:
		var cap: int = Upgrades.hot_cap(RunData.upgrade_count(Upgrades.UPGRADE_HOTTER))
		for e in raw:
			if typeof(e) != TYPE_ARRAY or e.size() != 2:
				continue
			if not (typeof(e[0]) in [TYPE_INT, TYPE_FLOAT] and typeof(e[1]) in [TYPE_INT, TYPE_FLOAT]):
				continue
			var c := Vector2i(int(e[0]), int(e[1]))
			if c.x < 0 or c.x >= GRID_WIDTH or c.y < 0 or c.y >= GRID_HEIGHT or hot_cells.has(c):
				continue
			if hot_cells.size() >= cap:
				break
			hot_cells.append(c)
	_hot_swap_count = maxi(0, int(data.get("hot_swaps", 0)))


# Rebuild the board from a previously serialized dict. All current tiles are
# freed immediately (not queue_freed) and replaced with new ones matching the
# saved layout. Called by Main._ready() when loading a mid-round save.
# Does NOT touch board.score — Main handles that separately via add_score().
func deserialize(data: Dictionary) -> void:
	_clear_idle_hint()
	# Immediately free all existing tiles so there's no overlap with the new ones.
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			if grid[x][y] != null:
				grid[x][y].free()
				grid[x][y] = null
	_stone_falls.clear()

	var grid_data: Array = data.get("grid", [])
	for x in range(min(grid_data.size(), GRID_WIDTH)):
		var col = grid_data[x]
		if not col is Array:
			continue
		for y in range(min(col.size(), GRID_HEIGHT)):
			var cell = col[y]
			if cell == null or not cell is Dictionary:
				continue
			var tile: Node2D = TileScene.instantiate()
			add_child(tile)
			tile.set_type(int(cell.get("t", 0)))
			if cell.get("sh", false):
				(tile as Tile).set_shiny(true)
			if cell.get("su", false):
				(tile as Tile).mark_super(
					str(cell.get("st", "")),
					Array(cell.get("ef", []))
				)
			if cell.get("cc", false):
				(tile as Tile).set_cotton_candy(true)
			if cell.get("bm", false):
				(tile as Tile).set_bomb(true, int(cell.get("bt", BOMB_TIMER_MAX)))
			if cell.get("wc", false):
				(tile as Tile).set_wildcard(true)
			if cell.get("ch", false):
				(tile as Tile).set_charged(true)
			if cell.has("sn"):
				var sn_hp: int = int(cell.get("sn", 1))
				(tile as Tile).set_stone_state(sn_hp, int(cell.get("sm", sn_hp)))
			# Last, so set_glass and set_virus can refuse a save that puts one on a non-candy.
			if cell.get("gl", false):
				(tile as Tile).set_glass(true)
			if cell.get("vi", false):
				(tile as Tile).set_virus(true)
			var fz = cell.get("fz", 0)
			if typeof(fz) == TYPE_INT or typeof(fz) == TYPE_FLOAT:
				(tile as Tile).set_freeze(int(fz))   # clamped, and refused on an obstacle
			tile.position = _grid_to_pos(x, y)
			grid[x][y] = tile

	# Restore jelly grid from flattened 1D array (column-major: x outer, y inner).
	var jelly_flat: Array = Array(data.get("jelly", []))
	jelly_grid.clear()
	for x in range(GRID_WIDTH):
		var jelly_col: Array = []
		for y in range(GRID_HEIGHT):
			var idx: int = x * GRID_HEIGHT + y
			jelly_col.append(int(jelly_flat[idx]) if idx < jelly_flat.size() else 0)
		jelly_grid.append(jelly_col)
	# Boss layers (#127): a save without the key loads as all zeros (no boss tint,
	# full pay); each value is clamped to 0..that cell's layers by _jelly_set.
	var boss_flat: Array = Array(data.get("jelly_boss", []))
	jelly_boss_grid.clear()   # _jelly_set builds it again
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var bidx: int = x * GRID_HEIGHT + y
			var bc := Vector2i(x, y)
			_jelly_set(bc, int(jelly_grid[x][y]), int(boss_flat[bidx]) if bidx < boss_flat.size() else 0)
	# Farmer lay-chance hook for scenarios and tests only; serialize never writes it.
	jelly_farmer_chance = float(data.get("farmer_chance", RunData.JELLY_FARMER_LAY_CHANCE))
	charger_chance_override = float(data.get("charger_chance", -1.0))
	glass_chance_override = float(data.get("glass_chance", -1.0))
	paint_color_override = int(data.get("paint_color", -1))
	if data.has("pending_gravity"):   # test hook (Gravity Shift scenarios), never saved
		pending_gravity_direction = str(data["pending_gravity"])
	paint_cells_override = []
	for pc in data.get("paint_cells", []):
		if pc is Array and pc.size() >= 2:
			paint_cells_override.append(Vector2i(int(pc[0]), int(pc[1])))
	stone_chance_override = float(data.get("stone_chance", -1.0))
	stone_hp_override = int(data.get("stone_hp", 0))
	geode_chance_override = float(data.get("geode_chance", -1.0))
	geode_kind_override = str(data.get("geode_kind", ""))
	seed_hatch_override = str(data.get("seed_hatch", ""))
	stone_gold_chance_override = float(data.get("stone_gold_chance", -1.0))
	upgrade_chance_override = float(data.get("upgrade_chance", -1.0))
	virus_chance_override = float(data.get("virus_chance", -1.0))
	_refresh_jelly_overlay()
	# Seed layer (#111): [x, y, rarity, timer] rows. Old saves have no key.
	seeds.clear()
	for row in Array(data.get("seeds", [])):
		var r: Array = Array(row)
		if r.size() == 4:
			var sc := Vector2i(int(r[0]), int(r[1]))
			if _in_bounds(sc):
				seeds[sc] = {"rarity": str(r[2]), "timer": maxi(1, int(r[3]))}
	_refresh_seed_overlay()

	# Restore board-scoped state vars. (Trickle counter is on RunData now;
	# saves predating that move still have a "trickle" key — we let it drop.)
	_streak_bonus    = int(data.get("streak", 0))
	_round_mult_lock = float(data.get("mult_lock", 0.0))
	# free_move was a bool in older saves; int() of true/false = 1/0, so backwards-compatible.
	_free_move_armed = int(data.get("free_move", 0))
	# Drought boss threshold + cleared bank persist across mid-round saves. Old
	# saves predating these fields fall back to defaults (no progress to keep).
	_wave_threshold = int(data.get("wave_threshold", WAVE_BASE_THRESHOLD))
	_wave_cleared   = int(data.get("wave_cleared", 0))
	# Round-scoped joker/consumable state. Old saves lack these keys -> defaults.
	# JSON turns int dict keys into strings, so re-int them on load.
	# Old saves may carry "buffer_used" (the pre-#248 Buffer joker charge) and "conn_colors"
	# (Connoisseur's colors, now the keys of color_matches, #467); both are ignored.
	_gravity_flip_carry = int(data.get("gflip_carry", 0))
	_color_match_count.clear()
	var cm: Dictionary = data.get("color_matches", {})
	for k in cm:
		_color_match_count[int(k)] = int(cm[k])
	_spread_cc_match_count = int(data.get("spread_cc", 0))
	_spark_match_count = int(data.get("spark_count", 0))
	_stone_match_count = maxi(0, int(data.get("stone_count", 0)))
	_load_hot_cells(data)
	# Worn Path (#355): [x, y, level] rows; saves before it have no key.
	cell_levels.clear()
	for row in Array(data.get("worn", [])):
		var w: Array = Array(row)
		if w.size() == 3 and _in_bounds(Vector2i(int(w[0]), int(w[1]))):
			cell_levels[Vector2i(int(w[0]), int(w[1]))] = clampi(int(w[2]), 1, RunData.WORN_PATH_CELL_CAP)
	if _worn_layer != null:
		_worn_layer.queue_redraw()
	# Wildcard Candy mid-use (item already consumed, placements left): re-arm so
	# the remaining placements are not lost across save/load.
	_wildcard_charges_remaining = int(data.get("wc_charges", 0))
	if _wildcard_charges_remaining > 0 and _wildcard_charges_remaining < WILDCARD_PLACEMENTS_PER_USE:
		_armed_consumable = "wildcard_candy"
	else:
		_wildcard_charges_remaining = 0


# Score and pop any blackout-colored tiles that have settled on the bottom row.
# Called after each gravity pass. Blackout tiles can't be matched, so this is
# their only path out — they fall until they hit the defuse zone and score
# there. Zone widens at early antes (see blackout_defuse_top_row).
func _pop_blackout_bottom_row(silent: bool = false) -> bool:
	if RunData.blackout_color < 0:
		return false
	var top_y: int = blackout_defuse_top_row()
	var pop_cells: Array = []
	for y in range(top_y, GRID_HEIGHT):
		for x in range(GRID_WIDTH):
			var tile = grid[x][y]
			# Wildcards and supers keep an old Blackout type but are not Blackout
			# candy: never swept here (#460; Spark does the same on purpose).
			if tile != null and (tile as Tile).type == RunData.blackout_color \
					and not (tile as Tile).is_cotton_candy and not (tile as Tile).is_stone \
					and not (tile as Tile).is_wildcard:
				pop_cells.append(Vector2i(x, y))
	if pop_cells.is_empty():
		return false
	for c in pop_cells:
		(grid[c.x][c.y] as Tile).set_glass(false)   # no shell on Blackout candy (#122)
	# Silent mode (used by the round-init sweep — see clear_blackout_bottom_row_silent)
	# skips score + tiles_scored so the round-start cleanup of stale blackout tiles
	# from the prior round's grid doesn't credit progress on collect-color etc.
	if not silent:
		var type_counts: Dictionary = _count_colors(pop_cells)
		if not type_counts.is_empty():
			tiles_scored.emit(type_counts)
		var gained: int = _score_wave(pop_cells, _new_wave())
		score += gained
		_show_score(pop_cells, gained)
		score_changed.emit(score)
	await _pop_matches(pop_cells, {})
	return true


# Called from Main._ready immediately after _apply_boss_modifiers sets the
# blackout color. Board._init_grid runs in Board._ready (before Main sets
# blackout_color) so it can't keep the color out of the zone for a fresh round —
# this catches anything seeded there and clears it without scoring. The refill
# is random, so any match it leaves is re-rolled: a round never starts with one.
# The board is busy until then, so no click lands on a half-swept board.
func clear_blackout_bottom_row_silent() -> void:
	if RunData.blackout_color < 0:
		return
	busy = true
	# Pop → gravity → refill → repeat. Matches the in-cascade pattern at
	# _resolve_cascade so newly-fallen blackout tiles get caught too. Direction
	# is always "down" at round init — BOSS_GRAVITY_SHIFT and Blackout are
	# distinct bosses, never co-active.
	while await _pop_blackout_bottom_row(true):
		await _apply_gravity("down", false)
		await _refill("down")
	_break_ready_matches()
	busy = false


# --- Bomb mechanics ---------------------------------------------------------

# Place one bomb on a random empty, non-obstacle cell in the top BOMB_SPAWN_TOP_ROWS rows.
func has_active_bomb() -> bool:
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile != null and (tile as Tile).is_bomb:
				return true
	return false


func spawn_bomb() -> void:
	_clear_idle_hint()
	var candidates: Array = []
	for x in range(GRID_WIDTH):
		for y in range(BOMB_SPAWN_TOP_ROWS):
			var tile = grid[x][y]
			if tile != null:
				var t: Tile = tile as Tile
				if _is_plain(t):
					candidates.append(Vector2i(x, y))
	if candidates.is_empty():
		return
	candidates.shuffle()
	var cell: Vector2i = candidates[0]
	var bomb: Tile = grid[cell.x][cell.y] as Tile
	bomb.set_bomb(true, randi_range(BOMB_TIMER_MIN, BOMB_TIMER_MAX))
	_fresh_bombs[bomb.get_instance_id()] = true


# Bombs arriving on a settled board. A bomb can't be matched, so they may take away
# the last valid move (#454). A bomb placed during a defuse needs no check of its
# own: the board settles afterwards.
func spawn_bombs(count: int) -> void:
	for _i in range(count):
		spawn_bomb()
	_resolve_deadlock()


# Decrement every bomb timer by 1 and detonate those that hit 0, one after the
# other. Main awaits this on each move_made, and _commit_move keeps the board busy
# meanwhile. Returns without waiting when nothing explodes.
func tick_bomb_timers() -> void:
	var expired: int = 0
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile != null and (tile as Tile).is_bomb and not _fresh_bombs.has(tile.get_instance_id()):
				(tile as Tile).tick_bomb()
				if (tile as Tile).bomb_timer <= 0:
					expired += 1
	if expired == 0:
		return
	_bombs_detonating = true
	for _i in range(expired):
		# Look again each time: the last blast moved the tiles above it.
		var cell: Vector2i = _expired_bomb_cell()
		if cell.x >= 0:
			await _detonate_bomb_at(cell)
		else:
			# An earlier blast took this bomb with it: no second blast, same cost.
			bomb_detonated.emit(BOMB_DETONATE_MOVES_LOST)
	# What the blasts dropped into a zone is taken now (#468), once every expired
	# bomb has gone off: a defuse mid-loop would read as a bomb the blast took.
	await _settle_board("down", false, false)
	await _settle_unscored()
	_bombs_detonating = false
	bombs_settled.emit()


# A bomb whose timer has run out, or (-1, -1).
func _expired_bomb_cell() -> Vector2i:
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile != null and (tile as Tile).is_bomb and (tile as Tile).bomb_timer <= 0:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


# After a blast (#408) or a defuse without a match (#458) has refilled the board:
# no finished match is left, and there is a move.
func _settle_unscored() -> void:
	_break_blast_matches()
	await _resolve_deadlock()


# Neither a blast nor a defuse scores, so a match the falling candies land as would sit there
# unpopped and let the next swap through for free (#408): recolor it away. Glass,
# charged and shiny candies and Viruses keep their color unless a match has nothing else
# to change; they keep what makes them special either way, but a recolored Virus is over.
func _break_blast_matches() -> void:
	var special: Array = []
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var t: Tile = grid[x][y] as Tile
			if t != null and (t.is_glass or t.is_charged or t.is_shiny or t.is_virus):
				special.append(Vector2i(x, y))
	if _break_ready_matches(special) or _break_ready_matches():
		return
	# A wildcard or super fell between frozen candies (#156): thaw those in the match.
	for cell in BoardMatcher.find_all_matches(grid):
		(grid[cell.x][cell.y] as Tile).set_freeze(0)
	_break_ready_matches()


# Destroy the 3×3 area around a bomb with no score. Super candies in the blast
# radius are removed without triggering their effects (per design spec).
# Emits bomb_detonated so Main can subtract moves.
func _detonate_bomb_at(cell: Vector2i) -> void:
	var blast_cells: Array = []
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var c: Vector2i = Vector2i(cell.x + dx, cell.y + dy)
			if _in_bounds(c) and grid[c.x][c.y] != null:
				blast_cells.append(c)
	# A stone in the blast takes one hit instead of popping (#116).
	var blast_stones: Array = _extract_stones(blast_cells)
	# Pop without scoring — pass empty spawn plan, do NOT call _score_wave.
	await _pop_matches(blast_cells, {})
	await _hit_stones(blast_cells, blast_stones)
	_late_points = {}   # a bomb's blast never scores, so Dense Ore pays nothing (#482)
	bomb_detonated.emit(BOMB_DETONATE_MOVES_LOST)
	# Let tiles fall into the cleared space but don't cascade into scoring.
	await _apply_gravity("down", false)
	await _refill("down")


# Scan the defuse zone for any bomb tiles and defuse them (silent removal).
# Returns true if any bombs were defused so the caller can re-run gravity.
#
# Pre-EA fix (Jory 2026-05-19/20) — at low antes with no jokers/consumables,
# bombs got stuck 1-2 rows above the bottom row and the player couldn't
# clear the tiles below them to let bombs fall. Widen the defuse zone at
# early/mid antes so bombs auto-defuse anywhere in the bottom strip. Exact
# scaling lives in minefield_defuse_top_row().
func _check_bomb_defuses() -> bool:
	var top_y: int = minefield_defuse_top_row()
	var defused_cells: Array = []
	for y in range(top_y, GRID_HEIGHT):
		for x in range(GRID_WIDTH):
			var tile = grid[x][y]
			if tile != null and (tile as Tile).is_bomb:
				defused_cells.append(Vector2i(x, y))
	if defused_cells.is_empty():
		return false
	for cell in defused_cells:
		await _pop_matches([cell], {})
		bomb_defused.emit()
	return true


# Top row (lowest y-index) of the Minefield defuse zone for the current ante.
# Public so BombDefuseZone can size its overlay strip to match.
#
# Pre-EA balance (Jory 2026-05-19/20): widened more aggressively per Tommy's
# follow-up — Minefield is the most punishing boss without consumables, so
# the zone stays generous through mid-game and only shrinks to the single
# bottom row once the player has had time to assemble a build.
#   antes 1-2: 3 rows (y=5,6,7)
#   antes 3-5: 2 rows (y=6,7)
#   antes 6+:  1 row  (y=7, original behavior)
func minefield_defuse_top_row() -> int:
	var ante: int = RunData.get_ante()
	if ante <= 2:
		return GRID_HEIGHT - 3
	if ante <= 5:
		return GRID_HEIGHT - 2
	return GRID_HEIGHT - 1


# Top row (lowest y-index) of the Blackout clearance zone for the current
# ante. Blackout tiles can't form matches, so they fall until they hit this
# zone and then auto-pop (see _pop_blackout_bottom_row). Wider at early
# antes for the same reason Minefield's zone is — early-ante players don't
# have the engine to chain enough cascades to flush the bottom.
#   antes 1-4: 2 rows (y=6,7)
#   antes 5+:  1 row  (y=7, original behavior)
func blackout_defuse_top_row() -> int:
	var ante: int = RunData.get_ante()
	if ante <= 4:
		return GRID_HEIGHT - 2
	return GRID_HEIGHT - 1


# Something other than a board action may have removed the last move (a sold
# Spark Touch, #149): check now, or once the running action ends.
func recheck_deadlock() -> void:
	_clear_idle_hint()
	_deadlock_recheck_pending = busy
	if not busy:
		_resolve_deadlock()


# If no valid move exists, shuffle tile types in-place until one does.
# Emits board_shuffled so Main can show a message. No score or move change.
func _resolve_deadlock(weights: Array = []) -> void:
	if _has_move_after_swap():
		return
	if weights.is_empty():
		weights = _spawn_weights()
	# Collect all tile nodes in a flat list, shuffle their types.
	var tiles: Array = []
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			if grid[x][y] != null and not (grid[x][y] as Tile).is_stone:
				tiles.append(grid[x][y])
	# If every attempt fails (pathological RNG), force a seed: three same-type
	# tiles one swap from a match. Prevents a soft-lock where the player can't move.
	if not _shuffle_types(tiles, weights):
		push_warning("Board deadlock resolution exhausted %d shuffles; seeding a guaranteed match." % SHUFFLE_ATTEMPTS)
		_seed_or_crumble(weights)
	_strip_blackout_glass()
	board_shuffled.emit()


# True when the player has a move. A freeze on its last swap counts as gone while
# that swap is still resolving (#156), so it causes no needless shuffle.
func _has_move_after_swap() -> bool:
	var ending: Array = []
	if _freeze_tick_due:
		for col in grid:
			ending.append_array(col.filter(func(t) -> bool: return t != null and (t as Tile).freeze_left == 1))
	for t in ending:
		(t as Tile).freeze_left = 0   # set directly: nothing to redraw, put back below
	var found: bool = BoardMatcher.has_valid_move(grid) or not _spark_touch_move().is_empty()
	for t in ending:
		(t as Tile).freeze_left = 1
	return found


# Give `tiles` random types until the board has a valid move and no finished match
# (#382). Normally the first attempt does. False when every attempt failed.
func _shuffle_types(tiles: Array, weights: Array = []) -> bool:
	if weights.is_empty():
		weights = _spawn_weights()
	for attempt in range(SHUFFLE_ATTEMPTS):
		for t in tiles:
			if not (t as Tile).is_frozen():
				(t as Tile).set_type(_shuffle_type(weights))
		if _break_ready_matches([], weights) and BoardMatcher.has_valid_move(grid):
			return true
	return false


# Re-roll the candies of finished matches until none is left, so a shuffled board
# never shows a match that sits there unpopped (#382). `keep` lists cells to leave
# alone; frozen candies (#156) are left alone too. Wildcards and supers have no type
# of their own to change, so a match made only of those, frozen candies and `keep`
# stays: returns false.
func _break_ready_matches(keep: Array = [], weights: Array = []) -> bool:
	if weights.is_empty():
		weights = _spawn_weights()
	for i in range(SHUFFLE_ATTEMPTS):
		var matched: Array = BoardMatcher.find_all_matches(grid)
		var rolled: bool = false
		for cell in matched:
			var t: Tile = grid[cell.x][cell.y] as Tile
			if not t.is_wildcard and not t.is_frozen() and not keep.has(cell):
				t.set_type(_shuffle_type(weights))
				rolled = true
		if not rolled:
			return matched.is_empty()
	return BoardMatcher.find_all_matches(grid).is_empty()


# Forces a valid swap by placing a specific 4-tile pattern: two same-type tiles side
# by side, an odd one next to them, and a third same-type tile diagonal to the odd one,
# so one swap forms a 3-match. Called only when randomized shuffle attempts exhaust,
# so a seed always leaves the board solvable. Scans from the top-left (horizontal
# pattern first, then vertical) for the first window whose four cells hold no stone,
# cotton candy, bomb or frozen candy (those can't be swapped or retyped); on an ordinary board that
# is the top-left window. A window that leaves a finished match is passed over (#382):
# a wildcard or super in or beside it can complete one. Returns false when no window
# is left; the last one tried stays seeded, so there is still a move if any fitted.
# Spawns a fresh tile at any of the seed cells that happens to be null. Jory
# 2026-05-21: defensive — the cascade safety pass should prevent sparse grids,
# but if a future code path leaves a null at one of the seed cells, set_type
# on null would crash.
func _seed_guaranteed_match(weights: Array = []) -> bool:
	if weights.is_empty():
		weights = _spawn_weights()
	for y in range(GRID_HEIGHT):
		for x in range(GRID_WIDTH):
			for vertical in [false, true]:
				var cells: Array = _seed_window(x, y, vertical)
				if cells.is_empty():
					continue
				var t: int = _shuffle_type(weights)   # the Blackout color would leave no move
				# A different type for the odd cell so the seed doesn't create an
				# immediate 3-in-a-row (which would resolve before the player moves).
				var other: int = _shuffle_type(weights)
				while other == t:
					other = _shuffle_type(weights)
				_ensure_tile_at(cells[0]).set_type(t)
				_ensure_tile_at(cells[1]).set_type(t)
				_ensure_tile_at(cells[2]).set_type(other)
				_ensure_tile_at(cells[3]).set_type(t)
				if _break_ready_matches(cells, weights):
					return true
	return false


# Seed a guaranteed match; when frozen candies or stones leave no room for a clean
# 4-cell seed anywhere, thaw every freeze (#156) and, if that is not enough, crumble
# the stones (#116), so the board can never soft-lock.
func _seed_or_crumble(weights: Array = []) -> void:
	if weights.is_empty():
		weights = _spawn_weights()
	if _seed_guaranteed_match(weights):
		return
	if _thaw_all() and _seed_guaranteed_match(weights):
		return
	_crumble_all_stones(weights)
	_seed_guaranteed_match(weights)


# Drop every freeze; true when there was one.
func _thaw_all() -> bool:
	var thawed: bool = false
	for col in grid:
		for tile in col:
			if _is_frozen_slot(tile):
				(tile as Tile).set_freeze(0)
				thawed = true
	return thawed


# The four cells of a seed window anchored at (x, y), or [] when it does not fit or a
# cell can't take part. Horizontal: (x,y) (x+1,y) (x+2,y) (x+2,y+1). Vertical:
# (x,y) (x,y+1) (x,y+2) (x+1,y+2). Swapping cells 2 and 3 completes the run.
func _seed_window(x: int, y: int, vertical: bool) -> Array:
	var cells: Array = []
	if vertical:
		cells = [Vector2i(x, y), Vector2i(x, y + 1), Vector2i(x, y + 2), Vector2i(x + 1, y + 2)]
	else:
		cells = [Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x + 2, y), Vector2i(x + 2, y + 1)]
	for c in cells:
		if not _in_bounds(c):
			return []
		var tile = grid[c.x][c.y]
		if tile != null:
			var tt: Tile = tile as Tile
			if _is_obstacle(tt) or tt.is_frozen():
				return []
	return cells


# Last resort for a board no seed fits: turn every stone into a plain candy in place.
# Emits stone_broken so listeners count them. Used only by _resolve_deadlock.
func _crumble_all_stones(weights: Array = []) -> void:
	var n: int = 0
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile != null and (tile as Tile).is_stone:
				(tile as Tile).set_stone(false)
				(tile as Tile).set_type(_shuffle_type(weights))
				n += 1
	if n > 0:
		stone_broken.emit(n)


# Returns the tile at `cell`, instantiating a fresh one in place if the slot
# is null. Used by _seed_guaranteed_match to defend against sparse grids.
func _ensure_tile_at(cell: Vector2i) -> Tile:
	var existing = grid[cell.x][cell.y]
	if existing != null:
		return existing as Tile
	var tile: Node2D = TileScene.instantiate()
	add_child(tile)
	tile.position = _grid_to_pos(cell.x, cell.y)
	grid[cell.x][cell.y] = tile
	return tile as Tile
