extends SceneTree

# Takes a picture of the Geode card in the real Shop, with the old and the new text,
# in the 3-card shop and the narrower 4-card one. Saving is off.
#   godot --path . -s test-results/536/geode_shot.gd -- test-results/536

const OLD_TEXT: String = "A broken stone may leave a glass candy or a common seed in its cell: 30% per copy, up to 90%. Stones come from Stonemason or the Boulder upgrade."


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	load("res://scripts/PlaytestBoot.gd").no_save = true
	var out: String = OS.get_cmdline_user_args()[0]
	var rd: Node = root.get_node("RunData")
	for cards in [3, 4]:
		rd.start_new_run()
		rd.gold = 500
		if cards == 4:
			rd.purchased_vouchers.append("wider_selection")
		rd.clear_saved_round_state()
		var shop: Node = load("res://scenes/Shop.tscn").instantiate()
		root.add_child(shop)
		for i in range(60):
			await process_frame
		for version in ["before", "after"]:
			var offer: Dictionary = load("res://scripts/Items.gd").by_id("geode").duplicate(true)
			if version == "before":
				offer["description"] = OLD_TEXT
			shop.current_offers[0] = offer
			shop._refresh_card(0)
			for i in range(10):
				await process_frame
			var label: RichTextLabel = shop.cards[0].desc_label
			print("%d cards, %s: text %d px in a %d px box, offers %d" % [cards, version, label.get_content_height(), int(label.size.y), shop.current_offers.size()])
			root.get_texture().get_image().save_png("%s/geode_%d_cards_%s.png" % [out, cards, version])
		shop.queue_free()
		await process_frame
	quit()
