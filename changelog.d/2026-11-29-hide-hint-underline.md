## [Tommy] Nov 29, 2026 — hide the dotted underline on item text (#166)

Items text (Main ItemsLabel, LeftItemsLabel, Shop ItemsLabel) no longer shows Godot's dotted `[hint=]` underline that looked like spellcheck marks. Uses the built-in `RichTextLabel.hint_underlined = false`, so hover descriptions work exactly as before.
