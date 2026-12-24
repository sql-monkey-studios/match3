extends RefCounted

var tree: SceneTree
var _tip: PopupPanel = null


func run(png: String) -> int:
	PlaytestBoot.no_save = true
	Scenarios.apply_setup({"jokers": [], "round": 1, "gold": 500})
	RunData.set_shop_state(["magnet", "cascade_bonus", "magnet"], 0,
			[{"printed_color": 0}, {}, {"printed_color": 2, "is_negative": true}], Upgrades.roll_row())
	tree.node_added.connect(func(n: Node) -> void:
		if n is PopupPanel and n.theme_type_variation == &"TooltipPanel":
			_tip = n)
	var shop = load("res://scenes/Shop.tscn").instantiate()
	tree.root.add_child(shop)
	await tree.create_timer(1.0).timeout
	var ok: bool = true
	await _hover(shop.get_node("Card1"))   # warm-up: the window's first hover opens nothing
	# Card2 holds an item (no hover text); the screenshot is taken on the last one.
	for spot in ["Card2/DescLabel", "Card3/DescLabel", "Card1/NameLabel", "Card1", "Card1/DescLabel"]:
		var text: String = await _hover(shop.get_node(spot))
		print("hover %s -> %s" % [spot, JSON.stringify(text)])
		ok = ok and (text == "" if spot.begins_with("Card2") else text.begins_with("Magnet\n"))
	await tree.create_timer(0.3).timeout
	ok = ok and is_instance_valid(_tip) and _tip.visible
	print("hover box open for the screenshot: %s" % (is_instance_valid(_tip) and _tip.visible))
	var err: int = tree.root.get_texture().get_image().save_png(png)
	print("screenshot %s (%s)" % [png.get_file(), "ok" if err == OK else "error %d" % err])
	shop._on_glossary_pressed()
	await tree.create_timer(0.3).timeout
	var under: String = await _hover(shop.get_node("Card1/DescLabel"))
	print("hover Card1/DescLabel under the Glossary -> %s" % JSON.stringify(under))
	ok = ok and under == "" and err == OK
	print("RESULT %s" % ("ok" if ok else "FAILED"))
	return 0 if ok else 1


# Move the mouse away, then onto `target`, and return the text of the hover box
# that opens ("" when none does).
func _hover(target: Control) -> String:
	await _move(Vector2(4, 4))
	_tip = null
	await _move(target.get_global_rect().get_center() - Vector2(3, 3))
	await _move(target.get_global_rect().get_center())
	await tree.create_timer(1.2).timeout
	if not is_instance_valid(_tip) or not _tip.visible:
		return ""
	var texts: Array = []
	for label in _tip.find_children("*", "Label", true, false):
		texts.append((label as Label).text)
	if texts.is_empty():
		for child in _tip.get_children(true):
			if child is Label:
				texts.append(child.text)
	return "\n".join(texts)


func _move(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	tree.root.push_input(ev, true)
	await tree.create_timer(0.1).timeout
