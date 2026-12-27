extends RefCounted
class_name GameUI

# Shared display helpers used by both Main and Shop.
# All functions are static so callers need no instance.

# Magenta border / accent for negative-modifier jokers (matches Balatro). Used
# on shop card borders, slot HUD borders, and the NEGATIVE badge text.
const NEGATIVE_HEX: String = "#c87df0"


# Plain-text shape name (singular). Used by Label widgets that don't support
# BBCode [img] tags — e.g. the round-result overlay.
static func shape_name(tile_type: int) -> String:
	match tile_type:
		0: return "circle"
		1: return "square"
		2: return "triangle"
		3: return "diamond"
		4: return "cross"
		5: return "hexagon"
	return "candy"


# Path to the candy icon SVG for the given tile_type. Used by HUD/Shop labels
# instead of Unicode shape glyphs — web fonts don't reliably include the
# geometric shapes block (U+25A0-U+25FF), so images give us consistent
# cross-platform rendering and an easy hook to swap in real art later.
static func shape_icon_path(tile_type: int) -> String:
	match tile_type:
		0: return "res://assets/icons/candies/circle.svg"
		1: return "res://assets/icons/candies/square.svg"
		2: return "res://assets/icons/candies/triangle.svg"
		3: return "res://assets/icons/candies/diamond.svg"
		4: return "res://assets/icons/candies/cross.svg"
		5: return "res://assets/icons/candies/hexagon.svg"
	return ""


# BBCode snippet for embedding a candy icon inline in a RichTextLabel.
# Color is baked into the SVG so no surrounding [color] tag is needed.
static func shape_icon_bbcode(tile_type: int, size: int = 24) -> String:
	var path: String = shape_icon_path(tile_type)
	if path == "":
		return "?"
	return "[img=%d]%s[/img]" % [size, path]


static func shape_color_hex(tile_type: int) -> String:
	if tile_type < 0 or tile_type >= Tile.COLORS.size():
		return "#ffffff"
	return "#" + Tile.COLORS[tile_type].to_html(false)


# The permanent items you own as BBCode lines with hover texts, for the Items
# lists of Main and the Shop (#470). `icon_size`: the candy icon and multiplier
# text of a shape row.
static func owned_item_lines(icon_size: int) -> Array:
	var counts: Dictionary = {}
	for id in RunData.permanent_items:
		counts[id] = counts.get(id, 0) + 1

	# Build shape-multiplier rows with hints. Each row covers one tile_type and
	# folds contributions from that color's Boost item + Sweet Glaze.
	var lines: Array = []
	var global_count: int = counts.get("global_boost", 0)
	var shown_types: Dictionary = {}
	var shape_entries: Array = []
	for id in counts.keys():
		var item: Dictionary = Items.by_id(id)
		if item.get("effect", "") != "shape_multiplier":
			continue
		var tile_type: int = item.get("tile_type", -1)
		shown_types[tile_type] = true
		var mult: float = 1.0 + float(counts[id]) * 0.25 + float(global_count) * 0.05
		shape_entries.append({"mult": mult, "tile_type": tile_type, "boost_id": id, "boost_n": counts[id]})
	if global_count > 0:
		for tile_type in range(6):
			if shown_types.has(tile_type):
				continue
			shape_entries.append({"mult": 1.0 + float(global_count) * 0.05, "tile_type": tile_type, "boost_id": "", "boost_n": 0})
	shape_entries.sort_custom(func(a, b): return a.mult > b.mult)
	for e in shape_entries:
		var line_body: String = "%s [font_size=%d]×%.2f[/font_size]" % [
			shape_icon_bbcode(e.tile_type, icon_size), icon_size, e.mult,
		]
		var hint_parts: Array = []
		if e.boost_id != "":
			var bd: Dictionary = Items.by_id(e.boost_id)
			hint_parts.append("%s ×%d: %s" % [bd.get("name", e.boost_id), e.boost_n, bd.get("description", "")])
		if global_count > 0:
			var gd: Dictionary = Items.by_id("global_boost")
			hint_parts.append("Sweet Glaze ×%d: %s" % [global_count, gd.get("description", "")])
		# Godot's [hint=...] attribute is single-line — joining hint_parts with
		# a literal "\n" breaks BBCode parsing on the Sweet-Glaze + shape-boost
		# combo and the raw [hint=...]...[/hint] markup renders as visible text.
		lines.append(hint(" · ".join(hint_parts), line_body))

	for id in counts.keys():
		var item: Dictionary = Items.by_id(id)
		var line: String = ""
		match item.get("effect", ""):
			"shape_multiplier", "global_shape_multiplier":
				continue  # already rendered in the shape rows above
			"cascade_multiplier":
				line = "[color=accent_blue]Cascade[/color] +%.2f×/chain" % (float(counts[id]) * 0.25)
			"spawn_tilt":
				var tilt_icon: String = shape_icon_bbcode(int(item.get("tile_type", -1)), 22)
				line = "%s Tilt +%d%% spawn" % [tilt_icon, int(counts[id]) * 5]
			_:
				var nm: String = item.get("name", id)
				if int(counts[id]) > 1:
					line = "%s ×%d" % [nm, int(counts[id])]
				else:
					line = nm
		var desc: String = String(item.get("description", ""))
		var note: String = Jokers.copy_note(id)
		if note != "":
			desc += " · " + note   # [hint=] must stay single-line
		if desc != "":
			lines.append(hint(desc, line))
		else:
			lines.append(line)
	return lines


# `body` with a hover text, as BBCode. The quotes matter: without them one
# apostrophe in the text ("candy's") makes Godot print the tag instead.
static func hint(text: String, body: String) -> String:
	return "[hint=\"%s\"]%s[/hint]" % [text.replace("\"", "'"), body]


# --- Text modal -------------------------------------------------------------
# Builds a centered scrollable text panel on its own CanvasLayer, dim-to-close
# background, "Got it" button at the bottom. Used by the Glossary buttons on
# StartMenu and Shop (and any future read-only popup of this shape).
#
# Returns the CanvasLayer so the caller can guard against double-open by
# nulling its own tracker on close — pass a Callable via `on_closed` to be
# notified. ASCII / Latin-1 only in the body to dodge the itch.io web build's
# tofu-on-U+00FF+ font issue. `aero`: the new look, for hosts already converted.
# "Got it" holds the keyboard while the window is open (Escape presses it), and
# closing gives the focus back to where it was (#375). A mouse player, whose focus
# is hidden, gets no focus ring from this.
static func open_text_modal(host: Node, title_text: String, body_bbcode: String,
		on_closed: Callable = Callable()) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 10
	host.add_child(layer)
	var had: Control = host.get_viewport().gui_get_focus_owner() if host.is_inside_tree() else null
	var ring: bool = had == null or had.has_focus(true)   # false: the mouse put it there
	var opener: WeakRef = weakref(had)

	var close_fn := func():
		if is_instance_valid(layer):
			layer.queue_free()
		if on_closed.is_valid():
			on_closed.call()
		var back: Control = opener.get_ref() if opener != null else null
		if back != null and back.is_visible_in_tree():
			back.grab_focus(not ring)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.06, 0.10, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			close_fn.call()
	)
	layer.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.theme_type_variation = "SheetPanelContainer"
	panel.custom_minimum_size = Vector2(760, 620)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.offset_left   = -380.0
	panel.offset_top    = -310.0
	panel.offset_right  =  380.0
	panel.offset_bottom =  310.0
	layer.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left",   28)
	margin.add_theme_constant_override("margin_right",  28)
	margin.add_theme_constant_override("margin_top",    24)
	margin.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = title_text
	title.theme_type_variation = "ScreenTitle"
	title.add_theme_font_size_override("font_size", 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var body := RichTextLabel.new()
	body.theme_type_variation = "GlassText"
	body.bbcode_enabled = true
	body.fit_content = false
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.scroll_active = true
	body.add_theme_font_size_override("normal_font_size", 16)
	body.add_theme_font_size_override("bold_font_size",   16)
	body.text = body_bbcode
	vbox.add_child(body)

	var close_btn := Button.new()
	close_btn.theme_type_variation = "PrimaryButton"
	close_btn.text = "Got it"
	close_btn.custom_minimum_size = Vector2(0, 48)
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_btn.add_theme_font_size_override("font_size", 20)
	close_btn.shortcut = Shortcut.new()
	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	close_btn.shortcut.events = [escape]
	close_btn.shortcut_in_tooltip = false
	close_btn.pressed.connect(close_fn)
	vbox.add_child(close_btn)
	if close_btn.is_inside_tree():
		close_btn.grab_focus(not ring)
		_hold_focus(host, layer, close_btn)

	return layer


# The screen under a text window never gets the keyboard back while the window is
# up, also not after a window on top of it (Feedback) closed and left nothing
# focused (#375).
static func _hold_focus(host: Node, layer: CanvasLayer, button: Button) -> void:
	var viewport := host.get_viewport()
	var pull := func(node: Control):
		if layer.is_queued_for_deletion() or not host.is_ancestor_of(node):
			return
		var top: Node = node
		while top.get_parent() != host:
			top = top.get_parent()
		if top is CanvasLayer and top.layer >= layer.layer:
			return   # this window, or another one on top of it
		button.grab_focus()
	viewport.gui_focus_changed.connect(pull)
	layer.tree_exiting.connect(func(): viewport.gui_focus_changed.disconnect(pull))


# A yes / no question in the new look (#366). "No" has the focus, so Enter never
# does the thing being asked about; Escape also means no. Frees itself.
static func open_confirm(host: Node, title_text: String, body_text: String,
		yes_text: String, no_text: String, on_yes: Callable) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.name = "ConfirmModal"
	layer.layer = 10
	host.add_child(layer)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = AeroTheme.color("modal_dim")
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = "SheetPanelContainer"
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 20)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = title_text
	title.theme_type_variation = "ScreenTitle"
	title.add_theme_font_size_override("font_size", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	var body := Label.new()
	body.text = body_text
	body.theme_type_variation = "GlassLabel"
	body.add_theme_font_size_override("font_size", 18)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(body)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	vbox.add_child(row)
	var no := Button.new()
	no.name = "No"
	no.text = no_text
	no.theme_type_variation = "PrimaryButton"
	no.shortcut = Shortcut.new()
	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	no.shortcut.events = [escape]
	no.shortcut_in_tooltip = false
	no.pressed.connect(layer.queue_free)
	var yes := Button.new()
	yes.name = "Yes"
	yes.text = yes_text
	yes.theme_type_variation = "QuietButton"
	yes.pressed.connect(func():
		layer.queue_free()
		on_yes.call())
	for b in [yes, no]:
		b.custom_minimum_size = Vector2(210, 50)
		b.add_theme_font_size_override("font_size", 18)
		row.add_child(b)
	if no.is_inside_tree():
		no.grab_focus()
	return layer


# The Glossary: the words that joker, item, upgrade and challenge cards use. Opened
# from the Glossary buttons on StartMenu and Shop. A new mechanic with its own word
# gets an entry here and a line in tests/suite.gd (_test_glossary). Latin-1 and the
# coin only (other glyphs show as boxes on web). Numbers that balance can move come
# from their constants.
static func glossary_text() -> String:
	return (
		"Words that show up on cards and during a round. If a card's wording is unclear, the answer is probably here.\n\n"
		+ "[b]== Scoring ==[/b]\n"
		+ "[b]Base points[/b]: What candy is worth before multipliers. Each scored candy starts at %d, boosts such as shape multipliers, Sweet Spot and glass scale it, and some jokers add more on top.\n" % BoardScorer.BASE_SCORE_PER_TILE
		+ "[b]Multiplier (mult)[/b]: A number the base points are multiplied by. Jokers, items and vouchers raise it, some of them more for deeper cascades.\n"
		+ "[b]Wave[/b]: One batch of clears that score together. Then candy falls, which may set off the next wave.\n"
		+ "[b]Cascade[/b]: A chain of waves set off by one swap. On its own a later wave scores like the first; Cascade Bonus, Cascade Boost and Compound Sweetness make later waves worth more.\n"
		+ "[b]Cascade depth[/b]: How far into the chain you are. The first wave is depth 0 and the first follow-on wave is depth 1.\n"
		+ "[b]Shape multiplier[/b]: Each candy shape has its own score multiplier. Circle Boost, Square Boost and the other boosts raise one shape, and Sweet Glaze raises them all.\n"
		+ "[b]Sweet Spot[/b]: The middle of the board, away from the edges. The Sweet Spot item makes candy matched there worth more.\n\n"
		+ "[b]== Tiles ==[/b]\n"
		+ "[b]Super candy[/b]: A glowing candy left behind by a 4-in-a-row, 5+, intersection or square match when you own a joker for that shape (some jokers, items, upgrades and seeds make them too). Match it, or catch it in a joker, Blast or slam explosion, to activate (set off) that joker's effect. Bombs, seed explosions and items like Detonator just remove it.\n"
		+ "[b]Wildcard[/b]: A rainbow candy that counts as any color in matches. Super candies are wild too.\n"
		+ "[b]Charged candy[/b]: A candy with a flickering spark, made by the Charger joker. When a match or blast pops it (items don't count), it fires chain lightning: a bolt that hops between nearby plain candies and clears them. The Lightning upgrade can fire the same bolts from matches.\n"
		+ "[b]Glass candy[/b]: A candy in a glass shell, which matches as usual, scores ×%s (more with Fine Crystal) and shatters when cleared. The shell throws shards into the cells around it that clear candy, hit stones and break other shells, up to %d shatters per swap (more with Shatterstorm). With Refraction, a shard can turn a plain candy into glass instead.\n" % [str(Glass.SCORE_MULT).trim_suffix(".0"), Glass.SHATTERS_PER_MOVE]
		+ "[b]Virus[/b]: A candy with spikes that a match sometimes leaves on the board. When it pops, the plain candies directly next to it take its color. Giving it another color turns it back into a normal candy.\n"
		+ "[b]Frozen candy[/b]: A candy that Tile Freeze holds in place for your next %d swaps. It can't be swapped, but it still matches and scores, and other candy falls around it.\n" % Tile.FREEZE_SWAPS
		+ "[b]Shiny[/b]: A candy with a small gold sparkle, from the Shiny Candy joker. Clearing it pays bonus gold while you own that joker.\n"
		+ "[b]Seed[/b]: Planted in a cell under the candy, it gets watered when the candy on it or right beside it is cleared (lightning bolts don't count), and after enough watering it hatches a reward. Its rarity is common, uncommon or rare: rarer seeds take longer and give better rewards.\n"
		+ "[b]Stone[/b]: A grey block from Stonemason, Boulder or Bedrock that falls like candy but can't be matched or swapped. Clearing a candy next to it or blasting it is a hit that cracks it (lightning bolts don't count), and it breaks after at most %d hits (the dots show how many are left); clearing the space under it drops it instead.\n" % Tile.STONE_MAX_HP
		+ "[b]Slam[/b]: A stone that falls %d or more cells in one swap slams and breaks pieces around it, more the further it fell. It counts as a cascade step, and at most %d slams happen per swap.\n" % [Upgrades.IMPACT_MIN_FALL, Board.IMPACTS_PER_MOVE]
		+ "[b]Crush[/b]: A stone that starts to fall first smashes through up to %d candies under it (more with Heavy Stones), then falls on. So one match under a stone can be enough for a slam.\n" % Upgrades.CRUSH_CELLS
		+ "[b]Ore[/b]: With the Dense Ore upgrade, a broken stone scores points, and tougher stones pay more.\n"
		+ "[b]Cotton candy[/b]: A pink obstacle that can't be matched. Match or blast a candy right next to it, or catch it in a joker or Blast explosion, to destroy it. Lightning bolts, and items that pop candy next to it, don't.\n"
		+ "[b]Jelly[/b]: A tinted layer on a cell. Clearing the candy there peels one layer (lightning bolts don't), and jelly goals count the layers you peel.\n"
		+ "[b]Bomb[/b]: Dropped in Minefield rounds, it counts down with every swap, so get it into the defuse zone in time. At 0 it blows up, taking the candy around it and %d of your swaps.\n\n" % Board.BOMB_DETONATE_MOVES_LOST
		+ "[b]== Match shapes ==[/b]\n"
		+ "[b]3-in-a-row[/b]: Standard match. Scores normally; no super.\n"
		+ "[b]4-in-a-row, 5+, Intersection (T/L/+), Square (2x2)[/b]: Special shapes; each leaves a super candy if you own a joker for it. A 2x2 square is a match with or without one.\n"
		+ "[b]Long match[/b]: A match of 4 or more candies. Some challenges count these, and the Blast and Lightning upgrades are likelier to fire on them.\n\n"
		+ "[b]== Round structure ==[/b]\n"
		+ "[b]Ante[/b]: A group of %d rounds, the last one a boss round. Beat the boss of ante %d to win; you can then play on in endless mode.\n" % [RunData.ROUNDS_PER_ANTE, RunData.ANTE_BASE_TARGETS.size()]
		+ "[b]Boss round[/b]: The last round of an ante, with a special modifier such as Gold Drain, Blackout or Minefield. Its goal may be something other than score, and it has no challenge.\n"
		+ "[b]Swap[/b]: Trading two neighbouring candies (some jokers and items reach further) uses one swap, unless something gives it back. One that makes no match is undone for free unless a joker, an item or the defuse zone lets it stand (Reckless charges 2 swaps for it). Stones, cotton candy and frozen candy can't be swapped.\n"
		+ "[b]Banked swap[/b]: A free swap saved up from the Banked Swap item or Free Lookahead. Press Use Banked Swap and your next swap costs nothing; unused ones carry to the next round.\n"
		+ "[b]Challenge[/b]: An optional extra goal on a card before the second round of each ante. Finishing it pays a reward and failing it costs nothing, but you still need the score to pass.\n"
		+ "[b]Bronze / Silver / Gold[/b]: The three sizes of a challenge, where a higher one asks more and pays more. Gold also gives a free joker, or more gold if your joker slots are full.\n"
		+ "[b]Defuse zone[/b]: The green strip at the bottom of the board in Minefield and Blackout rounds. Bombs that reach it are defused and blacked-out candy that reaches it is cleared; it gets thinner in later antes.\n\n"
		+ "[b]== Economy ==[/b]\n"
		+ "[b]Gold[/b]: The currency, shown as " + CoinGlyph.CHAR + ". Swaps left over when you win a round pay it (the first few pay most), then interest; some jokers, items, seeds and challenges pay more.\n"
		+ "[b]Interest[/b]: A bonus when you win a round, for the gold you were already holding, paid in full steps and capped. Some vouchers raise the rate or the cap.\n"
		+ "[b]Reroll[/b]: Pay for new shop cards and upgrades. The price rises with each reroll in the same visit and is higher in later antes; vouchers can soften it.\n"
		+ "[b]Voucher[/b]: One offered per ante. If bought, the effect lasts for the rest of the run.\n"
		+ "[b]Negative joker[/b]: A rare version of a joker in the shop. It costs more, but doesn't use up a joker slot.\n"
		+ "[b]Second copy[/b]: The shop may offer a joker you already own if another copy would add something. It costs more for each one you hold, takes a slot of its own and is never Negative.\n\n"
		+ "[b]== Upgrades ==[/b]\n"
		+ "[b]Upgrades row[/b]: The row under the shop cards. Upgrades aren't jokers: they take no slot and last the whole run, and Mirror, Relay and Joker Polish never touch them.\n"
		+ "[b]Stacks[/b]: Buying an upgrade again adds a stack that makes it stronger. Each one costs more than the last, and some upgrades have a limit.\n"
		+ "[b]Upgrade requirements[/b]: Some upgrades only appear once you own the joker or the other upgrade they build on.\n\n"
		+ "[b]== Joker and item effects ==[/b]\n"
		+ "[b]Printed color[/b]: The candy color on each joker you own. Only jokers that mention it, such as Paint and Devotion, use it, and a Mirror or Polish copy takes the original's color. The Color Starter upgrade's card prints one too: the color the copy you buy is for.\n"
		+ "[b]Copies[/b]: A joker counts once more for a second copy, a Mirror (which copies the joker to its right) or Joker Polish. More copies mean a bigger or repeated effect, though some jokers can't be copied or gain nothing from it.\n"
		+ "[b]Joker Polish[/b]: An item: pick a joker and it counts as one more copy for this round, for a double effect or a bigger area. Some jokers can't be polished.\n"
		+ "[b]Relay[/b]: A joker that wires its neighbours: once per wave, when the joker on its left fires, the one on its right fires too. Passive jokers and a few others can't be wired.\n"
		+ "[b]Hot cells[/b]: Cells that light up every few swaps while you own the Hot Cells joker. Match a candy on a glowing cell for extra base points, which puts the glow out.\n"
		+ "[b]Worn cells[/b]: With the Worn Path joker, a cell gains a bonus each time a candy scores on it, up to a limit, for the rest of the round. The number on a cell is added to the base points of the next candy scored there.\n"
		+ "[b]Mult Lock[/b]: From the Multiplier Lock joker. The first time it goes off in a round, it sets a floor under the cascade multiplier for the rest of the round; deeper cascades can still score higher. While it holds, Last Stand and Connoisseur add nothing.\n"
		+ "[b]Score Mirror[/b]: A super effect that multiplies the score of the wave it goes off in by ×%s, once per activation.\n" % Board.SCORE_MIRROR_FACTOR
		+ "[b]Echo[/b]: An item: the first super candy with a joker effect that you match each round goes off twice.\n"
		+ "[b]First Strike[/b]: An item: the first scoring wave of each round scores more, and more with each copy. That is usually your first match, but an item such as Chromatic Bomb can use it up.\n"
		+ "[b]Compound Sweetness[/b]: An item: each later wave in a cascade adds a little to the multiplier, growing up to wave %d.\n" % BoardScorer.COMPOUND_SWEETNESS_WAVE_CAP
	)


# True while the mouse is on a control of a canvas layer above `c`'s, such as a pop-up
# over it. Every pop-up has its own layer. Hover code that compares rectangles instead
# of using mouse signals must ask this first (#431).
static func is_covered(c: Control) -> bool:
	return c.is_inside_tree() and is_layer_covered(c.get_viewport(), _layer_of(c))


# The same for something that is no Control, such as the board: is the mouse on a control
# of a canvas layer above `layer`?
static func is_layer_covered(viewport: Viewport, layer: int) -> bool:
	var hovered: Control = viewport.gui_get_hovered_control()
	return hovered != null and _layer_of(hovered) > layer


static func _layer_of(c: Control) -> int:
	var layer: CanvasLayer = c.get_canvas_layer_node()
	return layer.layer if layer != null else 0
