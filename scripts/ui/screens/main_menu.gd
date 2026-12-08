class_name MainMenuScreen
extends MenuScreen
## Main menu — UI workstream redesign.
## Extracted GALAXY STRIKER logo (assets/ui/logo_galaxy_striker.png),
## a preview of the currently selected ship (extracted sprite), the
## seven nav buttons and player stats as three no-wrap chips (BEST /
## COINS / LVL). The dim is light (dim_alpha 0.45) so the animated
## starfield behind the menu stays visible instead of a flat
## background. All button/title strings go through Localization
## (EN + Bangla); the version string stays as-is.

var _logo: TextureRect
var _ship_preview: TextureRect
var _ship_name_label: Label
var _subtitle_label: Label
var _buttons: Dictionary = {}
var _best_chip: PanelContainer
var _coins_chip: PanelContainer
var _level_chip: PanelContainer


func _init() -> void:
	screen_title = ""
	show_back_button = false
	dim_alpha = 0.45


func _build_content() -> void:
	_logo = UIStyle.make_icon("res://assets/ui/logo_galaxy_striker.png", 118.0)
	_logo.custom_minimum_size = Vector2(360, 132)
	_content.add_child(_logo)
	_subtitle_label = UIStyle.make_label(Localization.translate("subtitle", GameManager.language), 20, UIStyle.COLOR_CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	_content.add_child(_subtitle_label)
	_ship_preview = UIStyle.make_ship_preview(ProgressionManager.get_selected_ship_id(), 110.0)
	_content.add_child(_ship_preview)
	_ship_name_label = UIStyle.make_label("", 18, UIStyle.COLOR_VIOLET, HORIZONTAL_ALIGNMENT_CENTER)
	_content.add_child(_ship_name_label)
	UIStyle.make_divider(_content)
	_add_button("play", "PLAY", 28, UIStyle.COLOR_MAGENTA, Vector2(320, 64), func() -> void: ui.request_play(1))
	_add_button("ships", "SHIPS", 22, UIStyle.COLOR_CYAN, Vector2(300, 58), func() -> void: ui.show_screen("ship_select"))
	_add_button("hangar", "HANGAR", 22, UIStyle.COLOR_CYAN, Vector2(300, 58), func() -> void: ui.show_screen("hangar"))
	_add_button("levels", "LEVELS", 22, UIStyle.COLOR_CYAN, Vector2(300, 58), func() -> void: ui.show_screen("level_select"))
	_add_button("settings", "SETTINGS", 22, UIStyle.COLOR_VIOLET, Vector2(300, 58), func() -> void: ui.show_screen("settings"))
	_add_button("achievements", "ACHIEVEMENTS", 22, UIStyle.COLOR_VIOLET, Vector2(300, 58), func() -> void: ui.show_screen("achievements"))
	_add_button("credits", "CREDITS", 22, UIStyle.COLOR_VIOLET, Vector2(300, 58), func() -> void: ui.show_screen("credits"))
	var chips := UIStyle.make_hbox(_content, 10)
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	_best_chip = UIStyle.make_stat_chip("BEST", "0", UIStyle.COLOR_AMBER)
	chips.add_child(_best_chip)
	_coins_chip = UIStyle.make_stat_chip("COINS", "0", UIStyle.COLOR_AMBER)
	chips.add_child(_coins_chip)
	_level_chip = UIStyle.make_stat_chip("LVL", "1", UIStyle.COLOR_CYAN)
	chips.add_child(_level_chip)
	_refresh_footer()


func _add_button(key: String, text: String, font_size: int, accent: Color, min_size: Vector2, on_pressed: Callable) -> void:
	var button := UIStyle.make_button(text, font_size, accent, min_size)
	button.pressed.connect(on_pressed)
	_buttons[key] = button
	_content.add_child(button)


func show_screen() -> void:
	super.show_screen()
	_refresh_footer()


func refresh_localized_texts() -> void:
	super.refresh_localized_texts()
	var lang := GameManager.language
	for key in _buttons:
		(_buttons[key] as Button).text = Localization.translate(key, lang)
	if _subtitle_label != null:
		_subtitle_label.text = Localization.translate("subtitle", lang)
	_refresh_footer()


func _refresh_footer() -> void:
	var data: Dictionary = ui.get_save_data()
	var stats: Dictionary = data.get("stats", {})
	var player: Dictionary = data.get("player", {})
	var ship_id := ProgressionManager.get_selected_ship_id()
	var ship_def := ProgressionManager.get_ship_def(ship_id)
	if _ship_preview != null:
		_ship_preview.texture = UIStyle.ship_texture(ship_id)
	if _ship_name_label != null:
		_ship_name_label.text = str(ship_def.get("name", "STRIKER MK-1"))
	if _best_chip != null:
		UIStyle.set_chip_value(_best_chip, str(int(stats.get("high_score", 0))))
	if _coins_chip != null:
		UIStyle.set_chip_value(_coins_chip, str(int(player.get("coins", 0))))
	if _level_chip != null:
		UIStyle.set_chip_value(_level_chip, str(int(player.get("level", 1))))
