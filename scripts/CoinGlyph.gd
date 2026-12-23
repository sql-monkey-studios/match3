extends RefCounted
class_name CoinGlyph

# The gold coin that stands for the word "gold" after an amount or price (#392).
# CHAR is a private-use character drawn by assets/fonts/coin/coin.ttf
# (tools/gen_coin_font.gd). The theme fonts fall back to that font, so it works
# in any Label, Button, RichTextLabel, tooltip or draw_string with a theme font.
# Write amounts with amount(); keep the word where it names a thing ("Gold
# challenge", "Gold Drain").

const CHAR: String = "\uE000"


# "45" followed by the coin. No space, so a line never breaks between them.
static func amount(value: int) -> String:
	return str(value) + CHAR
