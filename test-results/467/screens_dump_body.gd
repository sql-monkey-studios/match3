extends RefCounted

# Body of screens_dump.gd, loaded at runtime because autoload names are not known
# while a -s script compiles.

const JOKERS: Array = ["edge_case", "gardener", "stonks", "quarry", "scatter", "deep_pockets", "charger"]

var _lines: PackedStringArray = []


func run(tree: SceneTree) -> void:
	PlaytestBoot.no_save = true
	var out: String = ""
	var shots: String = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
	for mood in AeroStyle.MOODS:
		AeroTheme.set_mood(mood)
		for scene in ["Main", "Shop", "RoundIntro"]:
			# [jokers owned, extra joker slots, vouchers]
			for setup in [[0, 0, []], [3, 0, []], [5, 0, ["wider_selection", "branching_path"]], [7, 2, ["foresight_permit"]]]:
				var name: String = "%s_%s_%djokers" % [scene, mood, setup[0]]
				seed(467)
				RunData.start_new_run()
				RunData.gold = 500
				RunData.ante_boss_id = "blackout"
				RunData.ante_voucher_id = "compound_interest"
				RunData.bonus_joker_slots = setup[1]
				RunData.purchased_vouchers.assign(setup[2])
				for i in range(setup[0]):
					RunData.add_joker(JOKERS[i])
				RunData.clear_saved_round_state()
				# The Shop draws at random, so it gets fixed offers: a Negative joker, a joker, items.
				RunData.set_shop_state(["stonks", "mirror", "geode", "mult_circle"].slice(0, RunData.effective_shop_offer_count()), 1,
						[{"is_negative": true, "printed_color": 2}, {"printed_color": 4}, {}, {}], ["blast", "spark", "lightning"])
				seed(467)
				var screen: Node = load("res://scenes/%s.tscn" % scene).instantiate()
				tree.root.add_child(screen)
				for i in range(8):
					await tree.process_frame
				_lines.append("=== " + name)
				_dump(screen)
				var hud = screen.get("_joker_hud")
				if hud != null and setup[0] > 1:   # the second slot's tooltip, as a hover shows it
					hud.show_for_slot(1)
					for i in range(3):
						await tree.process_frame
					_lines.append("--- hover on slot 2")
					_dump(screen)
				if shots != "":
					for i in range(20):
						await tree.process_frame
					tree.root.get_texture().get_image().save_png("%s/%s.png" % [shots, name])
				tree.root.remove_child(screen)
				screen.queue_free()
				await tree.process_frame
	if out != "":
		var f: FileAccess = FileAccess.open(out, FileAccess.WRITE)
		f.store_string("\n".join(_lines) + "\n")
		f.close()
	print("%d lines" % _lines.size())


func _dump(node: Node) -> void:
	if node is Control:
		var c: Control = node
		if not c.is_visible_in_tree():
			return
		var row: Array = [c.get_class(), c.name if not String(c.name).begins_with("@") else "", c.get_global_rect(), c.theme_type_variation, c.modulate, c.mouse_filter, c.tooltip_text]
		if c.has_meta("slot_index"):
			row.append("slot %d" % c.get_meta("slot_index"))
		if c is RichTextLabel:
			row.append_array([c.text, c.get_theme_font_size("normal_font_size"), c.get_theme_font_size("bold_font_size"), c.get_content_height()])
		elif c is Label or c is Button:
			row.append_array([c.text, c.get_theme_font_size("font_size"), c.get_theme_color("font_color")])
		var box: StyleBox = c.get_theme_stylebox("panel") if c is Panel or c is PanelContainer else null
		if box is StyleBoxFlat:
			row.append_array([box.bg_color, box.border_color, box.border_width_left])
		_lines.append(" | ".join(row.map(func(v) -> String: return str(v).replace("\n", "\\n"))))
	for child in node.get_children():
		_dump(child)
