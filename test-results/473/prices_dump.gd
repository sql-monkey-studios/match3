extends SceneTree

# Writes down every offer the shop can make, freshly rolled and brought back from a
# save, under each mix of the vouchers that change offers. Two versions of Shop.gd
# with the same discounts and the same rolls give the same file.
#   godot --headless --path . -s test-results/473/prices_dump.gd -- --out=<file>


func _process(_delta: float) -> bool:
	load("res://test-results/473/prices_dump_body.gd").new().run()
	quit()
	return true
