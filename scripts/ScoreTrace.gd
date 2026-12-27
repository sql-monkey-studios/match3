extends RefCounted
class_name ScoreTrace

# How the last wave's score was built (#167). Board._score_wave and
# BoardConsumables._tally pass every number they apply through candy(), plus() and
# times(), which note it and hand it back, so the trace can't drift from the score.
# Main shows it in the Match Stats box.

var title: String = "Last wave"
var candies: int = 0
var candy_points: float = 0.0    # the candies' base points, before anything below
var candy_parts: Dictionary = {} # label -> points it added over all candies
var steps: Array = []            # {"label", "add"} or {"label", "factor", "parts": {label: added to the factor}}
var gained: int = 0


# The points of one candy: `base` + `worn` (its cell's bonus), times each factor in order.
func candy(base: int, worn: int, factors: Dictionary) -> float:
	candies += 1
	candy_points += base
	_note("Worn Path", worn)
	var points: float = base + worn
	for label in factors:
		var before: float = points
		points *= float(factors[label])
		_note(label, points - before)
	return points


func _note(label: String, points: float) -> void:
	if points != 0.0:
		candy_parts[label] = float(candy_parts.get(label, 0.0)) + points


# Items round every candy down by itself: a line for what that took off, so the lines
# still end at the `points` scored.
func round_candies(points: int) -> void:
	var exact: float = candy_points
	for label in candy_parts:
		exact += candy_parts[label]
	if exact - points > 0.001:
		_note("Rounded down", points - exact)


# Flat points. `parts` = joker id -> points; what it does not explain is "Other".
func plus(points: float, parts: Dictionary) -> float:
	var left: float = points
	for id in parts:
		left -= float(parts[id])
		steps.append({"label": joker_name(id), "add": float(parts[id])})
	if left != 0.0:
		steps.append({"label": "Other", "add": left})
	return points


# Points that came after the wave had scored, their own multipliers already in them.
func add_later(id: String, points: int) -> void:
	steps.append({"label": joker_name(id), "add": float(points)})
	gained += points


# A factor on the whole wave. With one part, the line is named after that part.
func times(label: String, factor: float, parts: Dictionary = {}, at_limit: bool = false) -> float:
	if factor != 1.0:
		var named: String = label if parts.size() != 1 else String(parts.keys()[0])
		steps.append({"label": named + (" (at the limit)" if at_limit else ""), "factor": factor, "parts": parts})
	return factor


# The name of a joker, or of a shop upgrade that scores (Dense Ore, #482).
static func joker_name(id: String) -> String:
	return Jokers.by_id(id).get("name", Upgrades.by_id(id).get("name", id))


# [label, change, total so far] per line, in the order the score applies them.
func rows() -> Array:
	var total: float = candy_points
	var out: Array = []
	if candies > 0:   # none when a wave broke only stones (Dense Ore, #482)
		out.append(["%d %s" % [candies, "candy" if candies == 1 else "candies"], "×" + _num(candy_points / candies), total])
	for label in candy_parts:
		total += candy_parts[label]
		out.append([label, _signed(candy_parts[label]), total])
	for s in steps:
		var label: String = s.label
		if s.has("add"):
			total += s.add
			out.append([label, _signed(s.add), total])
			continue
		total *= s.factor
		if s.parts.size() > 1:
			var why: Array = s.parts.keys().map(func(k: String) -> String: return "%s +%s" % [k, _num(s.parts[k])])
			label += "\n[font_size=12][color=ink_soft]%s[/color][/font_size]" % ", ".join(why)
		out.append([label, "×" + _num(s.factor), total])
	return out


# Up to two decimals, none that say nothing: 12, 12.5, 1.25.
# Round to hundredths here, halves away from zero, before formatting: String.num rounds
# a halfway value (2.625) differently per platform, so the same score read differently (#520).
static func _num(v: float) -> String:
	return String.num(roundf(v * 100.0) / 100.0, 2).trim_suffix(".0")


static func _signed(v: float) -> String:
	return ("+" if v >= 0.0 else "-") + _num(absf(v))


func bbcode() -> String:
	var text: String = "[b]%s: %d points[/b]\n[table=3]" % [title, gained]
	for r in rows():
		text += "[cell expand=1]%s[/cell][cell padding=4,0,4,0][right]%s[/right][/cell][cell][right]%s[/right][/cell]" % [r[0], r[1], _num(r[2])]
	return text + "[/table]"
