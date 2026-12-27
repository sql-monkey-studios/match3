extends RefCounted

var tree: SceneTree


func run(dir: String) -> int:
	PlaytestBoot.no_save = true
	Settings.path = "user://glossary_shot.cfg"
	Settings.clear_cache()
	Scenarios.apply_setup({"jokers": [], "round": 1, "gold": 500})
	var ok: bool = true
	for mood in [AeroStyle.DAY, AeroStyle.NIGHT]:
		for from in ["title", "shop"]:
			AeroTheme.set_mood(mood)
			var path: String = "res://scenes/StartMenu.tscn" if from == "title" else "res://scenes/Shop.tscn"
			var screen: Node = load(path).instantiate()
			tree.root.add_child(screen)
			await tree.create_timer(1.0).timeout
			screen._on_glossary_pressed()
			await tree.create_timer(0.5).timeout
			var layer: CanvasLayer = screen._glossary_layer
			var text: RichTextLabel = layer.find_children("*", "RichTextLabel", true, false)[0]
			var bar: VScrollBar = text.get_v_scroll_bar()
			var name: String = "%s_%s" % [from, "night" if mood == AeroStyle.NIGHT else "day"]
			var pages: int = ceili(bar.max_value / bar.page)
			var shots: Array = [0]
			# Every page from the title by day; top and end elsewhere.
			if from == "title" and mood == AeroStyle.DAY:
				shots = range(pages)
			else:
				shots.append(pages - 1)
			for i in shots:
				bar.value = i * bar.page
				await tree.create_timer(0.3).timeout
				var err: int = tree.root.get_texture().get_image().save_png("%s/%s_%d.png" % [dir, name, i + 1])
				ok = ok and err == OK
			print("%s: %d pages, shots %s" % [name, pages, shots])
			screen.free()
			await tree.process_frame
	print("RESULT %s" % ("ok" if ok else "FAILED"))
	return 0 if ok else 1
