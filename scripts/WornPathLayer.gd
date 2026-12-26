extends Node2D
class_name WornPathLayer

# Drawn as a child of Board, over the candies (#355). While Worn Path is owned, every
# cell that has gained points shows its bonus ("+3") in its bottom-right corner, clear
# of the jelly count (top right) and the seed icon (bottom left). Gold once it is full.
# Board asks for a redraw when a cell grows; only the copy count is watched here.

const FONT_SIZE: int = 16
const OUTLINE := Color(0.03, 0.03, 0.06)

var board: Board
var _copies: int = 0


func _process(_delta: float) -> void:
	var copies: int = RunData.count_joker_copies("worn_path")
	if copies != _copies:
		_copies = copies
		queue_redraw()


func _draw() -> void:
	var copies: int = RunData.count_joker_copies("worn_path")
	if board == null or copies == 0:
		return
	var font: Font = ThemeDB.fallback_font
	var width: float = board.TILE_SIZE
	for cell in board.cell_levels:
		var level: int = board.cell_levels[cell]
		var text: String = "+%d" % RunData.worn_path_bonus(level, copies)
		# Right-aligned: the string's box ends just inside the cell's right edge.
		var at: Vector2 = board._grid_to_pos(cell.x, cell.y) + Vector2(-width * 0.5 - 4.0, width * 0.5 - 5.0)
		# Night values: the board well is dark in both moods.
		var ink: Color = AeroStyle.color("gold_text" if level >= RunData.WORN_PATH_CELL_CAP else "ink", "night")
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_RIGHT, width, FONT_SIZE, 6, OUTLINE)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_RIGHT, width, FONT_SIZE, ink)
