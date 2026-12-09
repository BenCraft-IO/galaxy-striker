class_name PowerupDatabaseScreen
extends MenuScreen
## Power-up Database (2026-12-09). One card per power-up, built from
## Powerup.get_database_entries() — the same live values the game
## plays with (durations, radius, caps, rewards and damage numbers
## come from Powerup's own constants, never copied by hand), so the
## screen can never drift from the game. Drop chances are the real
## ones from Main._try_powerup_drop. The list rebuilds on every show.
## The fixed Back button (upper-left, MenuScreen) and touch-drag
## scrolling come from the base class, like the Enemy Database.

## The entries the screen was built from — the smoke test reads this
## and checks the count against Powerup.TYPE_COUNT.
var _entries: Array[Dictionary] = []


func _init() -> void:
	screen_title = "POWER-UP DATABASE"
	localized_title_key = "powerup_database"


func _build_content() -> void:
	_build_database()


func show_screen() -> void:
	super.show_screen()
	# Rebuild from live data every time, and start at the top.
	_build_database()
	_scroll.scroll_vertical = 0


func _build_database() -> void:
	for child in _content.get_children():
		child.free()
	_entries = Powerup.get_database_entries()
	var intro := "Every power-up in the game, with its real effect — the numbers below are the ones the game plays with.\n\nDropped at random when an enemy is destroyed: drone 10%, weaver / raider / viper 12%, gunner / marauder / phantom / bomber / interceptor 20%, carrier 50%, boss 100%. A drop drifts down the screen — fly into it to collect it."
	_content.add_child(UIStyle.make_label(intro, 16, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER, true))
	_content.add_child(UIStyle.make_section_header("POWER-UPS"))
	UIStyle.make_divider(_content)
	for entry in _entries:
		_build_card(entry)
	_content.add_child(UIStyle.make_label("Runs start with %d lives. HEAL restores a life and LIFE adds one, both up to %d total — at the cap either one pays +100 score instead." % [GameManager.STARTING_LIVES, GameManager.MAX_LIVES], 14, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER, true))
	refit_panel()


func _build_card(entry: Dictionary) -> void:
	var card := UIStyle.make_panel()
	_content.add_child(card)
	var box := UIStyle.make_vbox(card, 6)
	var head := UIStyle.make_hbox(box, 12)
	head.add_child(_make_sprite(entry.get("icon") as Texture2D, 72.0))
	var name_box := UIStyle.make_vbox(head, 2)
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_box.add_child(UIStyle.make_label(str(entry.get("name", "?")), 20, UIStyle.COLOR_VIOLET))
	name_box.add_child(UIStyle.make_label(str(entry.get("effect", "")), 16, UIStyle.COLOR_CYAN))
	box.add_child(UIStyle.make_label(str(entry.get("detail", "")), 15, UIStyle.COLOR_TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))


func _make_sprite(tex: Texture2D, size: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = tex
	rect.custom_minimum_size = Vector2(size, size)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
