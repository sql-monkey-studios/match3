extends SceneTree

func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	load("res://scripts/PlaytestBoot.gd").no_save = true
	var out: String = OS.get_cmdline_user_args()[0]
	var rd: Node = root.get_node("RunData")
	for bonus in [0, 6, 7]:
		rd.start_new_run()
		rd.gold = 500
		rd.ante_boss_id = "blackout"
		rd.ante_voucher_id = "compound_interest"
		rd.bonus_joker_slots = bonus
		rd.clear_saved_round_state()
		change_scene_to_file("res://scenes/Shop.tscn")
		for i in range(60):
			await process_frame
		var banner: RichTextLabel = current_scene.get_node("BossBanner")
		var line: String = "bonus_slots=%d banner_content_h=%d box_h=%d" % [bonus, banner.get_content_height(), int(banner.size.y)]
		print(line)
		root.get_texture().get_image().save_png("%s/shop_bonus_slots_%d.png" % [out, bonus])
	quit()
