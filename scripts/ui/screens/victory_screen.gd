class_name VictoryScreen
extends MenuScreen
## Victory screen — UI workstream restyle.
## Shown when a boss wave (a Campaign stage) is cleared: the
## wave-clear award plus the boss-defeat bonus, shown as two award
## panels under a gold star. CONTINUE resumes the run into the next
## wave (the spawner's breather resumes); MAIN MENU quits the run.
## No back button — Android back goes to the main menu (Main handles it).

var _wave_label: Label
var _boss_label: Label
var _continue_button: Button
var _menu_button: Button


func _init() -> void:
	screen_title = "STAGE CLEAR!"
	localized_title_key = "stage_clear"
	show_back_button = false


func _build_content() -> void:
	_content.add_child(UIStyle.make_icon("res://assets/powerups/powerup_star.png", 72.0))
	_wave_label = UIStyle.make_label("", 20, UIStyle.COLOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_content.add_child(_wave_label)
	_boss_label = UIStyle.make_label("", 20, UIStyle.COLOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_content.add_child(_boss_label)
	var cont := UIStyle.make_button("CONTINUE", 26, UIStyle.COLOR_GOOD, Vector2(320, 64))
	_continue_button = cont
	cont.pressed.connect(func() -> void: ui.request_continue())
	_content.add_child(cont)
	var menu := UIStyle.make_button("MAIN MENU", 22, UIStyle.COLOR_MUTED)
	_menu_button = menu
	menu.pressed.connect(func() -> void: ui.request_quit_to_menu())
	_content.add_child(menu)


func refresh_localized_texts() -> void:
	super.refresh_localized_texts()
	if _continue_button != null:
		_continue_button.text = Localization.translate("continue", GameManager.language)
	if _menu_button != null:
		_menu_button.text = Localization.translate("main_menu", GameManager.language)


func set_results(wave_award: Dictionary, boss_award: Dictionary, cleared_wave: int) -> void:
	_wave_label.text = "Wave %d cleared!\nWave bonus:  +%d score   +%d coins   +%d XP" % [
		cleared_wave,
		int(wave_award.get("score", 0)), int(wave_award.get("coins", 0)), int(wave_award.get("xp", 0)),
	]
	_boss_label.text = "Boss bonus:  +%d score   +%d coins   +%d XP" % [
		int(boss_award.get("score", 0)), int(boss_award.get("coins", 0)), int(boss_award.get("xp", 0)),
	]
