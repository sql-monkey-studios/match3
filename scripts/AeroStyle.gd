extends RefCounted
class_name AeroStyle

# The Frutiger Aero look (#298): one palette with a day and a night value for
# every token, and the styleboxes built from it. Static and stateless apart from
# the image cache; the AeroTheme autoload owns the current mood and writes these
# values into the project theme. Colours come from the 2026-12-09 mockup.

const DAY: String = "day"
const NIGHT: String = "night"
const MOODS: Array = [DAY, NIGHT]

# token -> [day, night]
const TOKENS: Dictionary = {
	# Text
	"ink":          [Color("0d2b45"), Color("e8f8ff")],
	"ink_soft":     [Color("2f5878"), Color("9fd0ea")],
	"gold_text":    [Color("6b4300"), Color("ffd84a")],
	# Coloured words in BBCode: write [color=accent_red] and pass it through tint()
	"accent_pink":   [Color("8f0f50"), Color("ff9fd0")],
	"accent_blue":   [Color("0a4a85"), Color("8fd0ff")],
	"accent_green":  [Color("0b5230"), Color("8ff0b8")],
	"accent_red":    [Color("9c1010"), Color("ff9c8c")],
	"accent_orange": [Color("7d3600"), Color("ffbe85")],
	"accent_violet": [Color("5b2a9c"), Color("d3b8ff")],
	# HUD panels: denser than glass, because small coloured text sits on them
	"hud_top":      [Color(1, 1, 1, 0.82), Color(0.02, 0.13, 0.23, 0.74)],
	"hud_bottom":   [Color(1, 1, 1, 0.64), Color(0.02, 0.10, 0.18, 0.66)],
	# Joker slots: filled and empty
	"slot":         [Color("ffffff"), Color("17486b")],
	"slot_empty":   [Color(0.05, 0.30, 0.45, 0.14), Color(0.60, 0.88, 1.0, 0.08)],
	"slot_line":    [Color(0.05, 0.30, 0.45, 0.35), Color(0.60, 0.88, 1.0, 0.30)],
	# Glass panels: top and bottom of the fill, and the rim
	"glass_top":    [Color(1, 1, 1, 0.72), Color(0.59, 0.86, 1.0, 0.22)],
	"glass_bottom": [Color(1, 1, 1, 0.38), Color(0.31, 0.67, 0.90, 0.10)],
	"glass_rim":    [Color(1, 1, 1, 0.90), Color(0.59, 0.90, 1.0, 0.55)],
	# Dark well behind the board (dark in both moods, so candies keep contrast)
	"well_top":     [Color(0.04, 0.31, 0.47, 0.78), Color(0.0, 0.10, 0.20, 0.80)],
	"well_hover":   [Color("ffffff"), Color("ffffff")],   # rim of a card under the mouse: wells are dark in both moods
	"well_bottom":  [Color(0.02, 0.16, 0.30, 0.86), Color(0.0, 0.05, 0.11, 0.90)],
	# Sky, top to horizon
	"sky_top":      [Color("3fb4ea"), Color("041a33")],
	"sky_mid":      [Color("8fd8f7"), Color("0a3a5e")],
	"sky_low":      [Color("dff6ff"), Color("0f5a7a")],
	"sky_horizon":  [Color("c9efb4"), Color("12705f")],
	# Night sky lights (never drawn by day), and the shade behind a modal
	"star":          [Color("e0f5ff"), Color("e0f5ff")],
	"aurora_green":  [Color("4dffb8"), Color("4dffb8")],
	"aurora_blue":   [Color("59bfff"), Color("59bfff")],
	"firefly":       [Color("ccff73"), Color("ccff73")],
	"firefly_core":  [Color("ffffcc"), Color("ffffcc")],
	# Effects (#369): sparkles, and the score a wave shows on the board
	"sparkle":       [Color("fff3b0"), Color("fff3b0")],
	"gold_shine":    [Color("e08a00"), Color("fff3b0")],   # over the gold counter's panel
	"popup":         [Color("ffffff"), Color("ffffff")],
	"popup_hot":     [Color("ffe14d"), Color("ffe14d")],
	"popup_edge":    [Color("0a2f52"), Color("041a30")],
	# Text fields, and the recording dot and pointer ring (red and yellow in
	# both moods)
	"field":         [Color("ffffff"), Color("061f35")],
	"field_line":    [Color("5a7f9a"), Color("62a5ca")],
	"field_select":  [Color("a9d8f5"), Color("1f6592")],
	"rec_dot":       [Color("e01b1b"), Color("ff5a4a")],
	"ring":          [Color("ffe633"), Color("ffe633")],
	"ring_edge":     [Color(0, 0, 0, 0.8), Color(0, 0, 0, 0.8)],
	"modal_dim":     [Color(0.05, 0.06, 0.10, 0.78), Color(0.05, 0.06, 0.10, 0.78)],
	# Backdrop: sun or moon, and the two hills (top, foot, bright ridge line)
	"sun":           [Color("fffbe0"), Color("bfe6ff")],
	"hill_far_top":  [Color("a5dc84"), Color("0e5048")],
	"hill_far_low":  [Color("7cc65c"), Color("0a3c3a")],
	"hill_near_top": [Color("7fcf45"), Color("0a3f36")],
	"hill_near_low": [Color("9fdf62"), Color("062a28")],
	"hill_rim":      [Color(1, 1, 1, 0.55), Color(0.45, 1.0, 0.80, 0.30)],
	# The bay between the hills (#425): water, the dolphin in it, and its splashes.
	# By night the dolphin is a pale shape with a glow round it (none by day).
	"water_top":     [Color("c4f0fb"), Color("12597a")],
	"water_low":     [Color("47bfe0"), Color("06304d")],
	"water_glint":   [Color(1, 1, 1, 0.85), Color(0.55, 0.95, 1.0, 0.45)],
	"dolphin":       [Color("5d86a8"), Color(0.56, 0.93, 0.95, 0.78)],
	"dolphin_belly": [Color("dbeaf3"), Color(0.90, 1.0, 1.0, 0.75)],
	"dolphin_edge":  [Color("2d4e6e"), Color(0.80, 1.0, 0.96, 0.95)],
	"dolphin_eye":   [Color("0d2b45"), Color("04293a")],
	"dolphin_glow":  [Color(0, 0, 0, 0), Color(0.30, 1.0, 0.86, 0.60)],
	"splash":        [Color(1, 1, 1, 0.95), Color(0.70, 1.0, 0.95, 0.85)],
	# Solid sheet for modals, which sit on other text and so can't be see-through
	"sheet_top":    [Color("fafdff"), Color("124566")],
	"sheet_bottom": [Color("dcf0fb"), Color("0a2c48")],
	"sheet_rim":    [Color("ffffff"), Color("5fb4d8")],
	# Rarity rims
	"rarity_common":   [Color("b9c8d6"), Color("8fa6ba")],
	"rarity_uncommon": [Color("1fb5d6"), Color("4fd0ee")],
	"rarity_rare":     [Color("f2b500"), Color("ffcb3a")],
	"rarity_legendary": [Color("9c1010"), Color("ff9c8c")],   # accent_red's pair
	"negative":        [Color("a94fdc"), Color("c87df0")],
	"upgrade_rim":     [Color("1c9a6c"), Color("4fd8a0")],
}

# Gel button kinds: a glossy band (top, above the gloss line, below it, bottom),
# rim and text. The same in both moods: buttons are lit objects.
const GEL: Dictionary = {
	"PrimaryButton": {
		"stops": [Color("e2ffb0"), Color("94e244"), Color("5cbc1c"), Color("84dc3e")],
		"rim": Color("3f8f12"), "text": Color("0a2a02")},
	# The mockup's white text on aqua is too faint to read, so it is navy here.
	"SecondaryButton": {
		"stops": [Color("d6f6ff"), Color("7fd6f7"), Color("4bbbe8"), Color("7fdcf8")],
		"rim": Color("157aa8"), "text": Color("06304a")},
	"QuietButton": {
		"stops": [Color("ffffff"), Color("e8eff5"), Color("cfdae4"), Color("eaf1f7")],
		"rim": Color("9fb0c0"), "text": Color("23394d")},
}
const GEL_DISABLED: Dictionary = {
	"stops": [Color("f4f7fa"), Color("ebf0f4"), Color("e4eaef"), Color("dde4ea")],
	"rim": Color("b4c1cc"), "text": Color("4f6172")}
const GEL_STOPS: Array = [0.0, 0.48, 0.52, 1.0]

const TEX_SIZE: int = 64
const PANEL_RADIUS: int = 20
const GEL_RADIUS: int = 22
const SMALL_RADIUS: int = 8         # SmallButton: 18 to 36 px high

static var _textures: Dictionary = {}   # "kind" -> ImageTexture


static func color(token: String, mood: String) -> Color:
	return TOKENS[token][1 if mood == NIGHT else 0]


# --- Styleboxes -------------------------------------------------------------

# Frosted glass for plain panels. Tooltips and overlays that sit on other text
# must stay opaque and do not use this.
static func glass_box(mood: String) -> StyleBoxTexture:
	var key: String = "glass_" + mood
	if not _textures.has(key):
		_textures[key] = ImageTexture.create_from_image(rounded_gradient(
			[color("glass_top", mood), color("glass_bottom", mood)], [0.0, 1.0],
			color("glass_rim", mood), PANEL_RADIUS))
	return _nine_slice(_textures[key], PANEL_RADIUS + 2, Vector2(18, 14))


# A modal's solid panel.
static func sheet_box(mood: String) -> StyleBoxTexture:
	var key: String = "sheet_" + mood
	if not _textures.has(key):
		_textures[key] = ImageTexture.create_from_image(rounded_gradient(
			[color("sheet_top", mood), color("sheet_bottom", mood)], [0.0, 1.0],
			color("sheet_rim", mood), PANEL_RADIUS))
	return _nine_slice(_textures[key], PANEL_RADIUS + 2, Vector2(18, 14))


static func hud_box(mood: String) -> StyleBoxTexture:
	var key: String = "hud_" + mood
	if not _textures.has(key):
		_textures[key] = ImageTexture.create_from_image(rounded_gradient(
			[color("hud_top", mood), color("hud_bottom", mood)], [0.0, 1.0],
			color("glass_rim", mood), PANEL_RADIUS))
	return _nine_slice(_textures[key], PANEL_RADIUS + 2, Vector2(18, 12))


# The dark well the board sits in.
static func well_box(mood: String) -> StyleBoxTexture:
	var key: String = "well_" + mood
	if not _textures.has(key):
		_textures[key] = ImageTexture.create_from_image(rounded_gradient(
			[color("well_top", mood), color("well_bottom", mood)], [0.0, 1.0],
			color("glass_rim", mood), PANEL_RADIUS))
	return _nine_slice(_textures[key], PANEL_RADIUS + 2, Vector2(12, 12))


# A joker slot. rarity "" = empty. Negative keeps its magenta rim in both moods.
static func slot_box(rarity: String, negative: bool, mood: String) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(9)
	if rarity == "":
		box.bg_color = color("slot_empty", mood)
		box.border_color = color("slot_line", mood)
		box.set_border_width_all(1)
		return box
	box.bg_color = color("slot", mood)
	var token: String = "rarity_" + rarity
	box.border_color = Color(GameUI.NEGATIVE_HEX) if negative else color(token if TOKENS.has(token) else "rarity_common", mood)
	box.set_border_width_all(4 if negative else 3)
	box.shadow_color = Color(0, 0, 0, 0.25)
	box.shadow_size = 3
	return box


# A shop card: the HUD panel's fill with a rarity-coloured rim. rarity "" = sold
# out, "upgrade" = the Upgrades row (green, not a rarity colour).
static func card_box(rarity: String, negative: bool, mood: String) -> StyleBoxTexture:
	var kind: String = "negative" if negative else rarity
	var key: String = "card_%s_%s" % [kind, mood]
	if not _textures.has(key):
		var rim: Color = color("slot_line", mood)
		if negative:
			rim = Color(GameUI.NEGATIVE_HEX)
		elif rarity == "upgrade":
			rim = color("upgrade_rim", mood)
		elif rarity != "":
			var token: String = "rarity_" + rarity
			rim = color(token if TOKENS.has(token) else "rarity_common", mood)
		_textures[key] = ImageTexture.create_from_image(rounded_gradient(
			[color("hud_top", mood), color("hud_bottom", mood)], [0.0, 1.0],
			rim, PANEL_RADIUS, 1.0 if rarity == "" and not negative else 3.0))
	return _nine_slice(_textures[key], PANEL_RADIUS + 2, Vector2(12, 8))


# The text colour (a token) for a rarity's name: the rims are too pale to read.
static func rarity_ink(rarity: String) -> String:
	return {"uncommon": "accent_blue", "rare": "gold_text", "legendary": "accent_red"}.get(rarity, "ink_soft")


# Outline of the thing under the mouse, just outside a card or joker slot.
static func hover_box(mood: String) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = color("ink", mood)
	box.set_border_width_all(3)
	return box


# "[color=accent_red]" -> "[color=#9c1010]". Plain hex colours pass through.
static func tint(bbcode: String, mood: String) -> String:
	if bbcode.contains("[color="):
		for token in TOKENS:
			bbcode = bbcode.replace("[color=%s]" % token, "[color=#%s]" % color(token, mood).to_html(false))
	return bbcode


# On / off switch for a CheckButton: a gel pill (lime when on) with a white knob.
static func switch_icon(on: bool) -> ImageTexture:
	var key: String = "switch_%s" % on
	if not _textures.has(key):
		var stops: Array = GEL["PrimaryButton"].stops if on else [Color("8fa3b5"), Color("a3b5c5"), Color("b3c3d1"), Color("c6d4e0")]
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array(GEL_STOPS)
		gradient.colors = PackedColorArray(stops)
		var rim: Color = GEL["PrimaryButton"].rim if on else Color("5d7285")
		var size := Vector2(56, 30)
		var knob := Vector2(size.x - 15.0 if on else 15.0, 15.0)
		var img := Image.create_empty(int(size.x), int(size.y), false, Image.FORMAT_RGBA8)
		for y in range(int(size.y)):
			for x in range(int(size.x)):
				var at := Vector2(x + 0.5, y + 0.5)
				var d: float = at.distance_to(Vector2(clampf(at.x, 15.0, size.x - 15.0), 15.0)) - 14.5
				var c: Color = gradient.sample(at.y / size.y).lerp(rim, clampf(d + 1.8, 0.0, 1.0))
				var k: float = at.distance_to(knob) - 11.0
				var white: Color = Color.WHITE.lerp(Color("d3dfe9"), at.y / size.y).lerp(rim, clampf(k + 1.2, 0.0, 1.0))
				c = c.lerp(white, clampf(0.5 - k, 0.0, 1.0))
				c.a = clampf(0.5 - d, 0.0, 1.0)
				img.set_pixel(x, y, c)
		_textures[key] = ImageTexture.create_from_image(img)
	return _textures[key]


# state: normal, hover, pressed or disabled.
static func gel_box(kind: String, state: String, radius: int = GEL_RADIUS) -> StyleBoxTexture:
	var key: String = ("gel_disabled" if state == "disabled" else "gel_%s_%s" % [kind, state]) + "_%d" % radius
	if not _textures.has(key):
		var spec: Dictionary = GEL_DISABLED if state == "disabled" else GEL[kind]
		var stops: Array = []
		for c in spec.stops:
			stops.append(_state_color(c, state))
		_textures[key] = ImageTexture.create_from_image(rounded_gradient(
			stops, GEL_STOPS, _state_color(spec.rim, state), radius))
	return _nine_slice(_textures[key], radius + 1, Vector2(22, 11))


# Keyboard / gamepad focus ring, drawn over the button's own box.
static func focus_box(mood: String, radius: int = GEL_RADIUS) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = color("ink", mood)
	box.set_border_width_all(3)
	box.set_corner_radius_all(radius)
	return box


# A small solid strip for a line of text on any screen: the call and REC
# indicators, the toast, the playtest note.
static func strip_box(mood: String) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color("sheet_top", mood)
	box.border_color = color("field_line", mood)
	box.set_border_width_all(1)
	box.set_corner_radius_all(SMALL_RADIUS)
	box.content_margin_left = 8.0
	box.content_margin_right = 8.0
	return box


# A text field or dropdown.
static func field_box(mood: String, focused: bool = false) -> StyleBoxFlat:
	var box := strip_box(mood)
	box.bg_color = color("field", mood)
	if focused:
		box.border_color = color("ink", mood)
		box.set_border_width_all(2)
	box.content_margin_top = 2.0
	box.content_margin_bottom = 2.0
	return box


# The tick box: an empty white square, or a green one with a white tick.
static func check_icon(on: bool, usable: bool) -> ImageTexture:
	var key: String = "check_%s_%s" % [on, usable]
	if not _textures.has(key):
		var stops: Array = GEL_DISABLED.stops if not usable else (GEL["PrimaryButton"].stops if on else GEL["QuietButton"].stops)
		var img: Image = rounded_gradient(stops, GEL_STOPS, GEL_DISABLED.rim if not usable else color("field_line", DAY), 14, 4.0)
		img.resize(20, 20, Image.INTERPOLATE_LANCZOS)
		if on:
			for y in range(20):
				for x in range(20):
					var at := Vector2(x + 0.5, y + 0.5)
					var d: float = INF
					for line in [[Vector2(5.0, 10.5), Vector2(8.5, 14.0)], [Vector2(8.5, 14.0), Vector2(15.0, 6.0)]]:
						d = minf(d, at.distance_to(Geometry2D.get_closest_point_to_segment(at, line[0], line[1])))
					img.set_pixel(x, y, img.get_pixel(x, y).lerp(GEL["PrimaryButton"].text, clampf(1.9 - d, 0.0, 1.0)))
		_textures[key] = ImageTexture.create_from_image(img)
	return _textures[key]


static func _state_color(c: Color, state: String) -> Color:
	match state:
		"hover":   return c.lightened(0.22)
		"pressed": return c.darkened(0.14)
	return c


static func _nine_slice(tex: Texture2D, margin: float, content: Vector2) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = tex
	box.set_texture_margin_all(margin)
	box.content_margin_left = content.x
	box.content_margin_right = content.x
	box.content_margin_top = content.y
	box.content_margin_bottom = content.y
	return box


# A TEX_SIZE square with rounded corners, a vertical gradient and a 1 px rim,
# made for 9-slicing: StyleBoxFlat has no gradients, and a shader per button
# would cost more on the web build.
static func rounded_gradient(stops: Array, offsets: Array, rim: Color, radius: int, rim_width: float = 1.0) -> Image:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(offsets)
	gradient.colors = PackedColorArray(stops)
	var img := Image.create_empty(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	var half: float = TEX_SIZE / 2.0
	for y in range(TEX_SIZE):
		var fill: Color = gradient.sample((y + 0.5) / TEX_SIZE)
		for x in range(TEX_SIZE):
			# Signed distance to the rounded edge: negative inside.
			var q := Vector2(absf(x + 0.5 - half), absf(y + 0.5 - half)) - Vector2.ONE * (half - radius)
			var d: float = q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - radius
			var c: Color = fill.lerp(rim, clampf(d + rim_width + 0.5, 0.0, 1.0))
			c.a *= clampf(0.5 - d, 0.0, 1.0)
			img.set_pixel(x, y, c)
	return img


# --- Theme ------------------------------------------------------------------

# Write `mood` into `theme` as type variations. The base Label / Button / Panel
# types are left alone on purpose: a screen changes only where it sets
# theme_type_variation, so unconverted screens keep their look. A variation must
# not share a built-in class name (Godot refuses it).
static func fill_theme(theme: Theme, mood: String) -> void:
	var bold: Font = theme.get_font("bold_font", "RichTextLabel")

	for kind in GEL:
		theme.set_type_variation(kind, "Button")
		for state in ["normal", "hover", "pressed", "disabled"]:
			theme.set_stylebox(state, kind, gel_box(kind, state))
		theme.set_stylebox("hover_pressed", kind, gel_box(kind, "pressed"))
		theme.set_stylebox("focus", kind, focus_box(mood))
		for item in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			theme.set_color(item, kind, GEL[kind].text)
		theme.set_color("font_disabled_color", kind, GEL_DISABLED.text)
		theme.set_font("font", kind, bold)

	for panel in [["GlassPanel", "Panel"], ["GlassPanelContainer", "PanelContainer"]]:
		theme.set_type_variation(panel[0], panel[1])
		theme.set_stylebox("panel", panel[0], glass_box(mood))
	theme.set_type_variation("SheetPanelContainer", "PanelContainer")
	theme.set_stylebox("panel", "SheetPanelContainer", sheet_box(mood))

	theme.set_type_variation("SheetPanel", "Panel")
	theme.set_stylebox("panel", "SheetPanel", sheet_box(mood))
	# Godot's own hover texts (#396): see-through by default, over cards full of text.
	theme.set_stylebox("panel", "TooltipPanel", sheet_box(mood))
	theme.set_color("font_color", "TooltipLabel", color("ink", mood))
	theme.set_color("font_outline_color", "TooltipLabel", Color.TRANSPARENT)
	theme.set_color("font_shadow_color", "TooltipLabel", Color.TRANSPARENT)
	theme.set_type_variation("HudPanel", "Panel")
	theme.set_stylebox("panel", "HudPanel", hud_box(mood))
	theme.set_type_variation("WellPanel", "Panel")
	theme.set_stylebox("panel", "WellPanel", well_box(mood))
	# The round's goal line: as heavy as the Score label it stands in for.
	theme.set_type_variation("GoalText", "RichTextLabel")
	theme.set_color("default_color", "GoalText", color("ink", mood))
	theme.set_font("normal_font", "GoalText", bold)
	# Text that brings its own panel: a banner on the open sky.
	theme.set_type_variation("BannerText", "RichTextLabel")
	theme.set_color("default_color", "BannerText", color("ink", mood))
	theme.set_stylebox("normal", "BannerText", hud_box(mood))
	theme.set_type_variation("HudGold", "Label")
	theme.set_color("font_color", "HudGold", color("gold_text", mood))
	theme.set_font("font", "HudGold", bold)
	# Compact gel buttons for crowded places (HudButton, and BuyButton for the main
	# action on a card), and a bare one for "x" corners.
	theme.set_type_variation("HudButton", "Button")
	theme.set_type_variation("BuyButton", "Button")
	theme.set_type_variation("BareButton", "Button")
	for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var box: StyleBoxTexture = gel_box("SecondaryButton", "pressed" if state == "hover_pressed" else state)
		box.content_margin_top = 6.0
		box.content_margin_bottom = 6.0
		theme.set_stylebox(state, "HudButton", box)
		var buy: StyleBoxTexture = gel_box("PrimaryButton", "pressed" if state == "hover_pressed" else state)
		buy.content_margin_top = 6.0
		buy.content_margin_bottom = 6.0
		theme.set_stylebox(state, "BuyButton", buy)
		theme.set_stylebox(state, "BareButton", StyleBoxEmpty.new())
	for kind in ["HudButton", "BuyButton", "BareButton"]:
		theme.set_stylebox("focus", kind, focus_box(mood))
		theme.set_font("font", kind, bold)
		for item in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			theme.set_color(item, kind, {"HudButton": GEL["SecondaryButton"].text, "BuyButton": GEL["PrimaryButton"].text}.get(kind, color("ink", mood)))
	theme.set_color("font_disabled_color", "HudButton", GEL_DISABLED.text)
	theme.set_color("font_disabled_color", "BuyButton", GEL_DISABLED.text)

	_fill_small_parts(theme, mood, bold)

	theme.set_type_variation("GlassToggle", "CheckButton")
	theme.set_icon("checked", "GlassToggle", switch_icon(true))
	theme.set_icon("unchecked", "GlassToggle", switch_icon(false))
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		theme.set_stylebox(state, "GlassToggle", StyleBoxEmpty.new())
	theme.set_stylebox("focus", "GlassToggle", focus_box(mood))
	for item in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		theme.set_color(item, "GlassToggle", color("ink", mood))

	for label in [["ScreenTitle", "ink", 48], ["HudTitle", "ink_soft", 14], ["HudValue", "ink", 32], ["GlassLabel", "ink", 16], ["SoftLabel", "ink_soft", 12]]:
		theme.set_type_variation(label[0], "Label")
		theme.set_color("font_color", label[0], color(label[1], mood))
		theme.set_font_size("font_size", label[0], label[2])
		if not label[0] in ["GlassLabel", "SoftLabel"]:
			theme.set_font("font", label[0], bold)

	theme.set_type_variation("GlassText", "RichTextLabel")
	theme.set_color("default_color", "GlassText", color("ink", mood))


# Small buttons, strips and form fields (#378).
static func _fill_small_parts(theme: Theme, mood: String, bold: Font) -> void:
	var ink: Color = color("ink", mood)
	theme.set_type_variation("SmallButton", "Button")
	for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var box: StyleBoxTexture = gel_box("QuietButton", "pressed" if state == "hover_pressed" else state, SMALL_RADIUS)
		box.content_margin_left = 10.0
		box.content_margin_right = 10.0
		box.content_margin_top = 0.0   # the REC strip's Stop button is 18 px high
		box.content_margin_bottom = 0.0
		theme.set_stylebox(state, "SmallButton", box)
	theme.set_stylebox("focus", "SmallButton", focus_box(mood, SMALL_RADIUS))
	theme.set_font("font", "SmallButton", bold)
	for item in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		theme.set_color(item, "SmallButton", GEL["QuietButton"].text)
	theme.set_color("font_disabled_color", "SmallButton", GEL_DISABLED.text)

	theme.set_type_variation("StripPanel", "Panel")
	theme.set_stylebox("panel", "StripPanel", strip_box(mood))
	theme.set_type_variation("StripLabel", "Label")
	theme.set_stylebox("normal", "StripLabel", strip_box(mood))
	theme.set_color("font_color", "StripLabel", ink)
	theme.set_type_variation("SheetLine", "HSeparator")
	var line := StyleBoxLine.new()
	line.color = Color(color("field_line", mood), 0.6)
	theme.set_stylebox("separator", "SheetLine", line)

	for field in [["AeroField", "LineEdit"], ["AeroTextBox", "TextEdit"]]:
		theme.set_type_variation(field[0], field[1])
		theme.set_stylebox("normal", field[0], field_box(mood))
		theme.set_stylebox("read_only", field[0], field_box(mood))
		theme.set_stylebox("focus", field[0], field_box(mood, true))
		for item in ["font_color", "font_selected_color", "caret_color"]:
			theme.set_color(item, field[0], ink)
		theme.set_color("font_placeholder_color", field[0], color("ink_soft", mood))
		theme.set_color("selection_color", field[0], color("field_select", mood))
	theme.set_type_variation("AeroScroll", "VScrollBar")
	for part in [["scroll", 0.18], ["scroll_focus", 0.18], ["grabber", 0.55], ["grabber_highlight", 0.8], ["grabber_pressed", 0.8]]:
		var bar := StyleBoxFlat.new()
		bar.bg_color = Color(ink, part[1])
		bar.set_corner_radius_all(4)
		bar.content_margin_left = 4.0
		bar.content_margin_right = 4.0
		theme.set_stylebox(part[0], "AeroScroll", bar)
	theme.set_type_variation("AeroSpin", "SpinBox")
	for way in ["up", "down"]:
		for state in ["", "_hover", "_pressed"]:
			theme.set_color("%s%s_icon_modulate" % [way, state], "AeroSpin", ink)

	theme.set_type_variation("AeroOption", "OptionButton")
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		theme.set_stylebox(state, "AeroOption", field_box(mood, state != "normal"))
	theme.set_stylebox("focus", "AeroOption", focus_box(mood, SMALL_RADIUS))
	theme.set_constant("modulate_arrow", "AeroOption", 1)
	theme.set_type_variation("AeroMenu", "PopupMenu")
	theme.set_stylebox("panel", "AeroMenu", field_box(mood))
	var row := StyleBoxFlat.new()
	row.bg_color = color("field_select", mood)
	theme.set_stylebox("hover", "AeroMenu", row)

	theme.set_type_variation("AeroCheck", "CheckBox")
	theme.set_icon("checked", "AeroCheck", check_icon(true, true))
	theme.set_icon("unchecked", "AeroCheck", check_icon(false, true))
	theme.set_icon("checked_disabled", "AeroCheck", check_icon(true, false))
	theme.set_icon("unchecked_disabled", "AeroCheck", check_icon(false, false))
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		theme.set_stylebox(state, "AeroCheck", StyleBoxEmpty.new())
	theme.set_stylebox("focus", "AeroCheck", focus_box(mood, SMALL_RADIUS))
	for kind in ["AeroOption", "AeroMenu", "AeroCheck"]:
		for item in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			theme.set_color(item, kind, ink)
