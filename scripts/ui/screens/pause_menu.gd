class_name PauseMenuScreen
extends MenuScreen
## Pause menu — UI workstream restyle.
## Resume, Restart, Settings and Main Menu, plus the current run
## score / wave so the player sees where they paused. The tree is
## paused while this screen is open (process_mode ALWAYS on the base
## class).

var _info_label: Label
var _resume_button: Button
var _restart_button: Button
var _settings_button: Button
var _menu_button: Button


func _init() -> void:
	screen_title = "PAUSED"
	localized_title_key = "paused"


func _build_content() -> void:
	_content.add_child(UIStyle.make_icon("res://assets/ui/shield_rings.png", 64.0))
	_info_label = UIStyle.make_label("", 18, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_content.add_child(_info_label)
	_resume_button = UIStyle.make_button("RESUME", 24, UIStyle.COLOR_GOOD)
	_resume_button.pressed.connect(func() -> void: ui.request_resume())
	_content.add_child(_resume_button)
	var restart := UIStyle.make_button("RESTART", 22, UIStyle.COLOR_AMBER)
	_restart_button = restart
	restart.pressed.connect(func() -> void: ui.request_restart())
	_content.add_child(restart)
	var settings := UIStyle.make_button("SETTINGS", 22, UIStyle.COLOR_VIOLET)
	_settings_button = settings
	settings.pressed.connect(func() -> void: ui.show_screen("settings", "pause"))
	_content.add_child(settings)
	var menu := UIStyle.make_button("MAIN MENU", 22, UIStyle.COLOR_MUTED)
	_menu_button = menu
	menu.pressed.connect(func() -> void: ui.request_quit_to_menu())
	_content.add_child(menu)


func show_screen() -> void:
	super.show_screen()
	_refresh_info()


func refresh_localized_texts() -> void:
	super.refresh_localized_texts()
	if _resume_button != null:
		_resume_button.text = Localization.translate("resume", GameManager.language)
	if _restart_button != null:
		_restart_button.text = Localization.translate("restart", GameManager.language)
	if _settings_button != null:
		_settings_button.text = Localization.translate("settings", GameManager.language)
	if _menu_button != null:
		_menu_button.text = Localization.translate("main_menu", GameManager.language)
	_refresh_info()


func _refresh_info() -> void:
	if _info_label == null:
		return
	_info_label.text = "%s  %d    •    %s  %d" % [
		Localization.translate("score", GameManager.language), GameManager.score,
		Localization.translate("wave", GameManager.language), GameManager.wave,
	]
