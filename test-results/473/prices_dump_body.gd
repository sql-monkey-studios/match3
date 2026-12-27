extends RefCounted

# The work of prices_dump.gd, in its own file because autoload names are not known
# yet while a `-s` script is compiled.


func run() -> void:
	var out: String = ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	var shop: Control = load("res://scripts/Shop.gd").new()
	RunData.joker_slots = []
	RunData.joker_modifiers = {}
	var lines: PackedStringArray = []
	var kinds: Array = [Vouchers.VOUCHER_SHAPE_LIBRARY, Vouchers.VOUCHER_BARGAIN_HUNTER, Vouchers.VOUCHER_RARE_MAGNET]
	for mix in range(1 << kinds.size()):
		var owned: Array = []
		for k in range(kinds.size()):
			if mix & (1 << k):
				owned.append(kinds[k])
		RunData.purchased_vouchers.assign(owned)
		lines.append("== %s" % [owned])
		# The whole pool in the order it is drawn, then normal three-card shops.
		seed(473)
		for offer in shop._roll_offers(10000):
			lines.append("rolled %s" % [offer])
			if offer.get("is_joker", false):
				shop._apply_negative_modifier(offer)
				lines.append("negative %s: %d, sells for %d" % [offer.id, offer.cost, offer.sell_price])
		for i in range(300):
			lines.append("shop %d: %s" % [i, shop._roll_offers(3).map(func(o: Dictionary) -> Array: return [o.id, o.cost])])
		for entry in Items.catalog() + Jokers.catalog():
			lines.append("restored %s" % [shop._offer_from_id(entry.id)])
	shop.free()
	var file := FileAccess.open(out, FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n")
	file.close()
	print("%d lines written" % lines.size())
