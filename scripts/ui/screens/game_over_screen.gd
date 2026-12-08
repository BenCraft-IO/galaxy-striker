class_name GameOverScreen
extends MenuScreen
## Game over screen — UI workstream restyle.
## Final score, best score (from the save — updated on game over),
## coins earned and wave reached, shown as a summary panel with an
## explosion icon and a NEW BEST badge when the run set a record.
## RETRY starts a fresh run at wave 1. No back button — Android back
## goes to the main menu (Main handles it).

var _summary_label: Label
var _best_badge: Label
var _retry_button: Button
var _menu_button: Button


func _init() -> void:
	screen_title = "GAME OVER"
	localized_title_key = "game_over"
	show_back_button = false


func _build_content() -> void:
	_content.add_child(UIStyle.make_icon("res://assets/explosions/explosion_med.png", 72.0))
	_best_badge = UIStyle.make_label("", 22, UIStyle.COLOR_AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	_best_badge.visible = false
	_content.add_child(_best_badge)
	_summary_label = UIStyle.make_label("", 20, UIStyle.COLOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_content.add_child(_summary_label)
	var retry := UIStyle.make_button("RETRY", 26, UIStyle.COLOR_MAGENTA, Vector2(320, 64))
	_retry_button = retry
	retry.pressed.connect(func() -> void: ui.request_restart())
	_content.add_child(retry)
	var menu := UIStyle.make_button("MAIN MENU", 22, UIStyle.COLOR_MUTED)
	_menu_button = menu
	menu.pressed.connect(func() -> void: ui.request_quit_to_menu())
	_content.add_child(menu)


func refresh_localized_texts() -> void:
	super.refresh_localized_texts()
	if _retry_button != null:
		_retry_button.text = Localization.translate("retry", GameManager.language)
	if _menu_button != null:
		_menu_button.text = Localization.translate("main_menu", GameManager.language)


func set_results(score: int, best: int, coins: int, wave: int, kills: int = 0) -> void:
	var is_new_best := score >= best and score > 0
	_best_badge.visible = is_new_best
	if is_new_best:
		_best_badge.text = Localization.translate("new_best", GameManager.language)
	_summary_label.text = "Score:  %d\nBest:  %d\nCoins earned:  %d\nWave reached:  %d\nEnemies destroyed:  %d" % [score, best, coins, wave, kills]
