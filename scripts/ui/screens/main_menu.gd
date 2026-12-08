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
## A1 adaptive layout (2026-12-08): on wide viewports (aspect >= 1.9
## — 2400x1080, 2560x1600, Ben's 2048x1024) the menu is two columns
## (logo + subtitle + ship preview + name + stat chips left, the 7
## nav buttons right) so the wide panel is actually used; narrower
## viewports keep the single column. The layout rebuilds when a
## resize crosses the aspect threshold (re-creating the controls is
## fine — every stored ref is re-assigned by _build_layout()).

var _logo: TextureRect
var _ship_preview: TextureRect
var _ship_name_label: Label
var _subtitle_label: Label
var _buttons: Dictionary = {}
var _best_chip: PanelContainer
var _coins_chip: PanelContainer
var _level_chip: PanelContainer
var _wide_layout: bool = false


func _init() -> void:
	screen_title = ""
	show_back_button = false
	dim_alpha = 0.45


## Wide viewports (aspect >= 1.9) get the two-column layout.
func _is_wide() -> bool:
	var vp := get_viewport().get_visible_rect().size
	return vp.x / maxf(vp.y, 1.0) >= 1.9


## Smoke-test hook: which layout is live.
func is_two_column_layout() -> bool:
	return _wide_layout


func _build_content() -> void:
	_wide_layout = _is_wide()
	_build_layout()
	get_viewport().size_changed.connect(_on_viewport_resized)


## Rebuild only when a resize crosses the aspect threshold — a plain
## resize inside one layout needs no rebuild (the panel refit in
## MenuScreen handles the sizing).
func _on_viewport_resized() -> void:
	if _is_wide() == _wide_layout:
		return
	_wide_layout = _is_wide()
	_rebuild_layout()


## Free every content child except the (empty) title label, then
## rebuild for the current aspect. All stored refs are re-assigned
## by _build_layout(), so refresh_localized_texts() and
## _refresh_footer() keep working after a rebuild.
func _rebuild_layout() -> void:
	for child in _content.get_children():
		if child != _title_label:
			child.free()
	_build_layout()


func _build_layout() -> void:
	_buttons.clear()
	if _wide_layout:
		var columns := UIStyle.make_hbox(_content, 18)
		columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var left := UIStyle.make_vbox(columns, 12)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var right := UIStyle.make_vbox(columns, 12)
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_build_brand(left)
		UIStyle.make_divider(left)
		var chips := UIStyle.make_hbox(left, 10)
		chips.alignment = BoxContainer.ALIGNMENT_CENTER
		_build_chips(chips)
		_build_buttons(right)
	else:
		_build_brand(_content)
		UIStyle.make_divider(_content)
		_build_buttons(_content)
		var chips := UIStyle.make_hbox(_content, 10)
		chips.alignment = BoxContainer.ALIGNMENT_CENTER
		_build_chips(chips)
	_refresh_footer()


## Logo + subtitle + ship preview + ship name.
func _build_brand(parent: Control) -> void:
	_logo = UIStyle.make_icon("res://assets/ui/logo_galaxy_striker.png", 118.0)
	_logo.custom_minimum_size = Vector2(360, 132)
	parent.add_child(_logo)
	_subtitle_label = UIStyle.make_label(Localization.translate("subtitle", GameManager.language), 20, UIStyle.COLOR_CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	parent.add_child(_subtitle_label)
	_ship_preview = UIStyle.make_ship_preview(ProgressionManager.get_selected_ship_id(), 110.0)
	parent.add_child(_ship_preview)
	_ship_name_label = UIStyle.make_label("", 18, UIStyle.COLOR_VIOLET, HORIZONTAL_ALIGNMENT_CENTER)
	parent.add_child(_ship_name_label)


## The seven nav buttons, filling their column / the content width.
func _build_buttons(parent: Control) -> void:
	_add_button("play", "PLAY", 28, UIStyle.COLOR_MAGENTA, Vector2(320, 64), func() -> void: ui.request_play(1), parent)
	_add_button("ships", "SHIPS", 22, UIStyle.COLOR_CYAN, Vector2(300, 58), func() -> void: ui.show_screen("ship_select"), parent)
	_add_button("hangar", "HANGAR", 22, UIStyle.COLOR_CYAN, Vector2(300, 58), func() -> void: ui.show_screen("hangar"), parent)
	_add_button("levels", "LEVELS", 22, UIStyle.COLOR_CYAN, Vector2(300, 58), func() -> void: ui.show_screen("level_select"), parent)
	_add_button("settings", "SETTINGS", 22, UIStyle.COLOR_VIOLET, Vector2(300, 58), func() -> void: ui.show_screen("settings"), parent)
	_add_button("achievements", "ACHIEVEMENTS", 22, UIStyle.COLOR_VIOLET, Vector2(300, 58), func() -> void: ui.show_screen("achievements"), parent)
	_add_button("credits", "CREDITS", 22, UIStyle.COLOR_VIOLET, Vector2(300, 58), func() -> void: ui.show_screen("credits"), parent)


## BEST / COINS / LVL stat chips.
func _build_chips(parent: Control) -> void:
	_best_chip = UIStyle.make_stat_chip("BEST", "0", UIStyle.COLOR_AMBER)
	parent.add_child(_best_chip)
	_coins_chip = UIStyle.make_stat_chip("COINS", "0", UIStyle.COLOR_AMBER)
	parent.add_child(_coins_chip)
	_level_chip = UIStyle.make_stat_chip("LVL", "1", UIStyle.COLOR_CYAN)
	parent.add_child(_level_chip)


func _add_button(key: String, text: String, font_size: int, accent: Color, min_size: Vector2, on_pressed: Callable, parent: Control) -> void:
	var button := UIStyle.make_button(text, font_size, accent, min_size)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(on_pressed)
	_buttons[key] = button
	parent.add_child(button)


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
