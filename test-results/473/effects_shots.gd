extends SceneTree
# Each effect at five moments, on a dark ground. Same script for the old and the new code.
func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 800)

	for c in root.get_children():
		if c is CanvasLayer: c.visible = false
	var bg := ColorRect.new()
	bg.color = Color("1d5a80")
	bg.size = Vector2(1280, 800)
	root.add_child(bg)
	var pos := func(c: Vector2i) -> Vector2: return Vector2(c) * 45.0
	var times: Array = [0.05, 0.3, 0.6, 0.8, 0.95]
	for i in times.size():
		var b = load("res://scripts/BlastOverlay.gd").new()
		var g = load("res://scripts/GlassOverlay.gd").new()
		var l = load("res://scripts/LightningOverlay.gd").new()
		var row := 0
		for fx in [b, g, l]:
			fx.position = Vector2(50 + 250 * i, 50 + 260 * row)
			row += 1
			fx.process_mode = Node.PROCESS_MODE_DISABLED   # its tween stands still; _set_t picks the moment
			root.add_child(fx)
		b.play([Vector2i(1, 1), Vector2i(3, 3)], pos, 45.0, 1000.0)
		g.play([[Vector2i(1, 1), Vector2i(3, 2)], [Vector2i(1, 1), Vector2i(0, 3)]], pos, 1000.0)
		l.play([[Vector2i(0, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 2)], [Vector2i(2, 1), Vector2i(2, 3)]], pos, 1000.0)
		for fx in [b, g, l]: fx._set_t(times[i])
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	quit()
