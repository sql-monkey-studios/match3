extends SceneTree

# Draws the gold coin (#392) as a one-glyph colour font (TrueType with COLR/CPAL
# layers), so plain Labels and Buttons can show it. The theme fonts fall back to
# it. Run after changing the drawing, and commit the font:
#   godot --headless --path . -s tools/gen_coin_font.gd

const OUT := "res://assets/fonts/coin/coin.ttf"
const CODEPOINT := 0xE000   # CoinGlyph.CHAR
const UNITS := 1000
const ASCENT := 800         # inside Nunito's, so a coin never makes a line taller
const DESCENT := -200
const ADVANCE := 900        # the left bearing is the gap after the number
const CENTER := Vector2(480, 352)
const RADIUS := 390.0

# Layer colours, back to front.
const PALETTE: Array = ["7a4a00", "ffc62b", "c98a05", "ffd84a", "8a5600", "fff6c2"]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUT.get_base_dir())
	var file := FileAccess.open(OUT, FileAccess.WRITE)
	file.store_buffer(_font())
	file.close()
	print("wrote %s" % OUT)
	quit()


# Glyph 0 is .notdef, glyph 1 the coin (its outline is what gets stroked), and
# the rest are its colour layers in PALETTE order.
func _font() -> PackedByteArray:
	var glyphs: Array = [
		[],
		[_circle(RADIUS)],
		[_circle(RADIUS)],                  # dark rim
		[_circle(RADIUS - 55.0)],           # gold band
		[_circle(RADIUS - 135.0)],          # groove
		[_circle(RADIUS - 165.0)],          # face
		[_star(170.0, 55.0)],               # a four-point candy sparkle
		[_glint()],                         # light on the upper left of the band
	]
	var glyf := PackedByteArray()
	var loca := _buffer()
	var max_points: int = 0
	for contours in glyphs:
		loca.put_u32(glyf.size())
		var data: PackedByteArray = _glyph(contours)
		glyf.append_array(data)
		for c in contours:
			max_points = maxi(max_points, c.size())
	loca.put_u32(glyf.size())
	var count: int = glyphs.size()

	var head := _buffer()
	for v in [0x00010000, 0x00010000, 0, 0x5F0F3CF5]:   # version, revision, checksum, magic
		head.put_u32(v)
	head.put_u16(0x000B)
	head.put_u16(UNITS)
	head.put_64(0)   # created
	head.put_64(0)   # modified
	for v in [0, DESCENT, UNITS, ASCENT]:
		head.put_16(v)
	for v in [0, 8, 2, 1, 0]:   # style, smallest ppem, direction, long loca, glyf format
		head.put_16(v)

	var hhea := _buffer()
	hhea.put_u32(0x00010000)
	for v in [ASCENT, DESCENT, 0, ADVANCE, 0, 0, UNITS, 1, 0, 0, 0, 0, 0, 0, 0, count]:
		hhea.put_16(v)

	var hmtx := _buffer()
	for i in range(count):
		hmtx.put_u16(ADVANCE)
		hmtx.put_16(0 if i == 0 else int(CENTER.x - RADIUS))

	var maxp := _buffer()
	maxp.put_u32(0x00010000)
	for v in [count, max_points, 1, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0]:
		maxp.put_u16(v)

	var cmap := _buffer()
	for v in [0, 1, 3, 1]:   # version, one table: Windows, Unicode BMP
		cmap.put_u16(v)
	cmap.put_u32(12)
	for v in [4, 32, 0, 4, 4, 1, 0, CODEPOINT, 0xFFFF, 0, CODEPOINT, 0xFFFF,
			(1 - CODEPOINT) & 0xFFFF, 1, 0, 0]:
		cmap.put_u16(v)

	var post := _buffer()
	post.put_u32(0x00030000)
	for i in range(7):
		post.put_u32(0)

	var colr := _buffer()
	var layers: int = PALETTE.size()
	colr.put_u16(0)
	colr.put_u16(1)    # one base glyph
	colr.put_u32(14)
	colr.put_u32(20)
	colr.put_u16(layers)
	for v in [1, 0, layers]:
		colr.put_u16(v)
	for i in range(layers):
		colr.put_u16(2 + i)
		colr.put_u16(i)

	var cpal := _buffer()
	for v in [0, layers, 1, layers]:
		cpal.put_u16(v)
	cpal.put_u32(14)
	cpal.put_u16(0)
	for hex in PALETTE:
		var c := Color(hex)
		for v in [c.b8, c.g8, c.r8, c.a8]:
			cpal.put_u8(v)

	return _sfnt({
		"COLR": colr.data_array, "CPAL": cpal.data_array, "cmap": cmap.data_array,
		"glyf": glyf, "head": head.data_array, "hhea": hhea.data_array,
		"hmtx": hmtx.data_array, "loca": loca.data_array, "maxp": maxp.data_array,
		"name": _name_table(), "post": post.data_array,
	})


# Contours are lists of [point, on_curve], clockwise, in font units (y up).
func _circle(r: float) -> Array:
	var out: Array = []
	for i in range(16):
		var on: bool = i % 2 == 0
		var reach: float = r if on else r / cos(PI / 8.0)
		out.append([CENTER + Vector2.from_angle(-PI / 8.0 * i) * reach, on])
	return out


func _star(long: float, short: float) -> Array:
	var out: Array = []
	for i in range(8):
		var reach: float = long if i % 2 == 0 else short
		out.append([CENTER + Vector2.from_angle(PI / 2.0 - PI / 4.0 * i) * reach, true])
	return out


# A short arc on the band, between 100 and 170 degrees.
func _glint() -> Array:
	var out: Array = []
	for i in range(8):
		out.append([CENTER + Vector2.from_angle(deg_to_rad(170.0 - 10.0 * i)) * (RADIUS - 75.0), true])
	for i in range(8):
		out.append([CENTER + Vector2.from_angle(deg_to_rad(100.0 + 10.0 * i)) * (RADIUS - 115.0), true])
	return out


func _glyph(contours: Array) -> PackedByteArray:
	if contours.is_empty():
		return PackedByteArray()
	var points: Array = []
	var ends: Array = []
	for c in contours:
		points.append_array(c)
		ends.append(points.size() - 1)
	var box := Rect2(Vector2(points[0][0].round()), Vector2.ZERO)
	for p in points:
		box = box.expand(p[0].round())
	var b := _buffer()
	b.put_16(contours.size())
	for v in [box.position.x, box.position.y, box.end.x, box.end.y]:
		b.put_16(int(v))
	for e in ends:
		b.put_u16(e)
	b.put_u16(0)   # no instructions
	for p in points:
		b.put_u8(1 if p[1] else 0)
	for axis in [0, 1]:
		var last: int = 0
		for p in points:
			var at: int = int(round(p[0][axis]))
			b.put_16(at - last)
			last = at
	while b.get_size() % 4 != 0:
		b.put_u8(0)
	return b.data_array


func _name_table() -> PackedByteArray:
	var names: Dictionary = {1: "Match3 Coin", 2: "Regular", 4: "Match3 Coin", 6: "Match3Coin"}
	var records := _buffer()
	var strings := PackedByteArray()
	for id in names:
		var bytes := PackedByteArray()
		for ch in str(names[id]):
			bytes.append(0)
			bytes.append(ch.unicode_at(0))
		for v in [3, 1, 0x409, id, bytes.size(), strings.size()]:
			records.put_u16(v)
		strings.append_array(bytes)
	var out := _buffer()
	for v in [0, names.size(), 6 + records.get_size()]:
		out.put_u16(v)
	out.put_data(records.data_array)
	out.put_data(strings)
	return out.data_array


# `tables` is tag -> bytes, keys already in the order the directory needs.
func _sfnt(tables: Dictionary) -> PackedByteArray:
	var dir := _buffer()
	var count: int = tables.size()
	var power: int = 1
	var log2: int = 0
	while power * 2 <= count:
		power *= 2
		log2 += 1
	dir.put_u32(0x00010000)
	for v in [count, power * 16, log2, count * 16 - power * 16]:
		dir.put_u16(v)
	var body := PackedByteArray()
	var start: int = 12 + 16 * count
	var head_at: int = 0
	for tag in tables:
		var data: PackedByteArray = tables[tag].duplicate()
		var length: int = data.size()
		data.resize((length + 3) / 4 * 4)
		if tag == "head":
			head_at = start + body.size()
		dir.put_data(str(tag).to_ascii_buffer())
		dir.put_u32(_checksum(data))
		dir.put_u32(start + body.size())
		dir.put_u32(length)
		body.append_array(data)
	var font: PackedByteArray = dir.data_array
	font.append_array(body)
	var adjust := _buffer()
	adjust.put_u32((0xB1B0AFBA - _checksum(font)) & 0xFFFFFFFF)
	for i in range(4):
		font[head_at + 8 + i] = adjust.data_array[i]
	return font


func _checksum(data: PackedByteArray) -> int:
	var sum: int = 0
	for i in range(0, data.size(), 4):
		sum = (sum + (data[i] << 24) + (data[i + 1] << 16) + (data[i + 2] << 8) + data[i + 3]) & 0xFFFFFFFF
	return sum


func _buffer() -> StreamPeerBuffer:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	return b
