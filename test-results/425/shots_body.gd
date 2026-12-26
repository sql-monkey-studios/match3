extends RefCounted
# [file, scene, mood, side of the board, how far along the leap]
const SHOTS: Array = [
	["day", "StartMenu", "day", "left", 0.24],
	["night", "StartMenu", "night", "right", 0.34],
	["round", "Main", "day", "left", 0.45],
]
func run(tree: SceneTree) -> void:
	PlaytestBoot.no_save = true
	for shot in SHOTS:
		await _shoot(tree, shot)
func _shoot(tree: SceneTree, shot: Array) -> void:
	seed(425)
	AeroTheme.set_mood(shot[2])
	if shot[1] == "Main":
		Scenarios.apply_setup({"round": 1, "gold": 0, "jokers": [], "items": []})
	var screen: Node = load("res://scenes/%s.tscn" % shot[1]).instantiate()
	tree.root.add_child(screen)
	await tree.create_timer(1.5).timeout
	for child in screen.get_children():
		if child is AeroBackdrop:
			_leap(child.dolphins, shot[3] == "left", shot[4])
	await tree.create_timer(0.2).timeout
	tree.root.get_texture().get_image().save_png("res://test-results/425/%s.png" % shot[0])
	print("saved %s.png" % shot[0])
	screen.queue_free()
	await tree.process_frame
# Runs the dolphins' clock forward to a leap on that side, `u` of the way along, and holds it there.
func _leap(dolphins: AeroDolphins, left: bool, u: float) -> void:
	dolphins.set_process(false)
	for i in range(100000):
		dolphins.advance(0.01)
		if dolphins.visible and (dolphins._leap.from < 640.0) == left:
			break
	dolphins.advance((u + AeroDolphins.LEAD) * AeroDolphins.LEAP_TIME - dolphins._clock)
