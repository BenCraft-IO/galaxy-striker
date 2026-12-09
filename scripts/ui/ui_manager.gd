class_name UIManager
extends CanvasLayer
## UI manager — Phase 6.
## Owns the HUD and all 12 screens, the menu back-stack, the quit
## confirm, and the signals Main listens to for game flow. Screens are
## built in code (MenuScreen subclasses) and instanced from their .tscn
## files under scenes/ui/. process_mode is ALWAYS so menus work while
## the tree is paused; the HUD itself is PAUSABLE and freezes on pause.
## This layer sits above the gameplay CanvasLayer (layer 2).

signal play_requested(start_wave: int)
signal resume_requested
signal restart_requested
signal quit_to_menu_requested
signal continue_requested

const SPLASH_SCENE: PackedScene = preload("res://scenes/ui/splash.tscn")
const MAIN_MENU_SCENE: PackedScene = preload("res://scenes/ui/main_menu.tscn")
const SHIP_SELECT_SCENE: PackedScene = preload("res://scenes/ui/ship_select.tscn")
const HANGAR_SCENE: PackedScene = preload("res://scenes/ui/hangar.tscn")
const LEVEL_SELECT_SCENE: PackedScene = preload("res://scenes/ui/level_select.tscn")
const PAUSE_SCENE: PackedScene = preload("res://scenes/ui/pause_menu.tscn")
const VICTORY_SCENE: PackedScene = preload("res://scenes/ui/victory.tscn")
const GAME_OVER_SCENE: PackedScene = preload("res://scenes/ui/game_over.tscn")
const SETTINGS_SCENE: PackedScene = preload("res://scenes/ui/settings.tscn")
const ACHIEVEMENTS_SCENE: PackedScene = preload("res://scenes/ui/achievements.tscn")
const CREDITS_SCENE: PackedScene = preload("res://scenes/ui/credits.tscn")
const PILOT_GUIDE_SCENE: PackedScene = preload("res://scenes/ui/pilot_guide.tscn")
const ENEMY_DATABASE_SCENE: PackedScene = preload("res://scenes/ui/enemy_database.tscn")
const POWERUP_DATABASE_SCENE: PackedScene = preload("res://scenes/ui/powerup_database.tscn")
const HUD_SCENE: PackedScene = preload("res://scenes/ui/hud.tscn")

const STACK_SCREENS: Array[String] = ["main_menu", "ship_select", "hangar", "level_select", "settings", "achievements", "credits", "pilot_guide", "enemy_database", "powerup_database"]
const OVERLAY_SCREENS: Array[String] = ["pause", "victory", "game_over"]

var main: Node = null
var hud: HUD = null

var _save_data: Dictionary = {}
var _screens: Dictionary = {}
var _stack: Array[String] = []
var _current: String = ""
var _overlay: String = ""
var _settings_return: String = "menu"
var _quit_confirm: Control = null
var _quit_yes_button: Button = null
var _quit_no_button: Button = null
var _quit_title_label: Label = null
var _confirm_dialog: Control = null
var _confirm_title_label: Label = null
var _confirm_message_label: Label = null
var _confirm_yes_button: Button = null
var _confirm_no_button: Button = null
var _confirm_action: Callable = Callable()
## First-launch Pilot Guide suppression for the smoke/screenshot test
## modes (Main sets this at boot); the guide steps test the path
## explicitly through maybe_show_first_launch_guide().
var suppress_first_launch_guide: bool = false


func _ready() -> void:
	layer = 2
	process_mode = Node.PROCESS_MODE_ALWAYS
	_save_data = SaveManager.load_data()
	# UI workstream: apply the persisted settings (quality, FPS,
	# vibration, shake, damage numbers, sensitivity, handedness,
	# language) before any screen builds — Main's
	# _apply_saved_settings() still applies difficulty/volumes/
	# auto-fire/low_quality from the same save afterwards.
	GameManager.apply_settings_dict(_save_data.get("settings", {}))
	hud = HUD_SCENE.instantiate() as HUD
	hud.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(hud)
	hud.setup(main)
	hud.player_level = int((_save_data.get("player", {}) as Dictionary).get("level", 1))
	hud.visible = false
	apply_handedness_to_hud()
	_add_screen("splash", SPLASH_SCENE)
	_add_screen("main_menu", MAIN_MENU_SCENE)
	_add_screen("ship_select", SHIP_SELECT_SCENE)
	_add_screen("hangar", HANGAR_SCENE)
	_add_screen("level_select", LEVEL_SELECT_SCENE)
	_add_screen("pause", PAUSE_SCENE)
	_add_screen("victory", VICTORY_SCENE)
	_add_screen("game_over", GAME_OVER_SCENE)
	_add_screen("settings", SETTINGS_SCENE)
	_add_screen("achievements", ACHIEVEMENTS_SCENE)
	_add_screen("credits", CREDITS_SCENE)
	_add_screen("pilot_guide", PILOT_GUIDE_SCENE)
	_add_screen("enemy_database", ENEMY_DATABASE_SCENE)
	_add_screen("powerup_database", POWERUP_DATABASE_SCENE)
	(_screens["splash"] as SplashScreen).splash_finished.connect(_on_splash_finished)
	_build_quit_confirm()
	_build_confirm_dialog()
	show_splash()


func get_save_data() -> Dictionary:
	return _save_data


## Called by Main once it is ready. UIManager._ready runs before
## Main._ready (children first), so main is null until this call —
## the HUD's setup(main) is re-applied here.
func attach_main(game_main: Node) -> void:
	main = game_main
	if hud != null:
		hud.setup(game_main)


func get_screen(screen_name: String) -> MenuScreen:
	return _screens.get(screen_name, null) as MenuScreen


## Current screen key ("main_menu", "ship_select", ...), "" if none.
func get_current_screen() -> String:
	return _current


func overlay_visible(screen_name: String) -> bool:
	if _overlay != screen_name:
		return false
	var screen := _screens.get(screen_name, null) as MenuScreen
	return screen != null and screen.visible


func reload_save_data() -> void:
	_save_data = SaveManager.load_data()
	hud.player_level = int((_save_data.get("player", {}) as Dictionary).get("level", 1))
	GameManager.apply_settings_dict(_save_data.get("settings", {}))
	apply_handedness_to_hud()
	hud.refresh_all()


## UI workstream: push the current handedness into the HUD (FIRE/BOMB
## sides). Called at boot, after a settings change and after a save
## reload. The HUD also listens to GameManager.settings_changed, so
## this is the belt-and-braces path for screens that set the flag.
func apply_handedness_to_hud() -> void:
	if hud != null:
		hud.apply_handedness(GameManager.left_handed)


## UI workstream: re-translate every visible screen + the HUD after a
## language change (Settings screen calls this; each screen updates
## its stored label/button refs in refresh_localized_texts()).
func refresh_localized_texts() -> void:
	for key in _screens:
		var screen := _screens[key] as MenuScreen
		if screen != null:
			screen.refresh_localized_texts()
	if hud != null:
		hud.refresh_localized_texts()
	if _quit_title_label != null:
		_quit_title_label.text = Localization.translate("quit_game", GameManager.language)
	if _quit_yes_button != null:
		_quit_yes_button.text = Localization.translate("yes_quit", GameManager.language)
	if _quit_no_button != null:
		_quit_no_button.text = Localization.translate("no_keep_playing", GameManager.language)


func set_selected_ship(ship_id: String) -> void:
	# Phase 7: selection goes through ProgressionManager (ownership is
	# validated — a locked ship can never become selected) and persists
	# immediately (Phase 6 only updated the in-memory save).
	if ProgressionManager.select_ship(ship_id):
		(_save_data.get("player", {}) as Dictionary)["selected_ship"] = ship_id
	else:
		push_warning("[UIManager] Refused to select locked ship: %s" % ship_id)


## Phase 7: settings changes persist to the save file on every change
## (Phase 6 only updated the in-memory save). The save is re-validated
## by SaveManager on write, so a bad value can never corrupt the file.
func set_setting(key: String, value: Variant) -> void:
	(_save_data.get("settings", {}) as Dictionary)[key] = value
	persist_save()


## Phase 6 name, kept as an alias so older callers keep working.
func set_setting_in_memory(key: String, value: Variant) -> void:
	set_setting(key, value)


## Player-section persistence (pilot_guide_seen) — mirrors
## set_setting(): writes the in-memory save back to disk.
## Double-show hardening (2026-12-09): the return value used to be
## ignored, so a failed write silently left the flag false and the
## guide showed again next launch. A failure is now loud.
func set_player_value(key: String, value: Variant) -> void:
	(_save_data.get("player", {}) as Dictionary)[key] = value
	if not persist_save():
		push_error("[UIManager] Failed to persist player value %s=%s." % [key, str(value)])


## MenuScreen's touch-drag handler asks this so a drag on the quit
## confirm dialog never scrolls the menu behind it.
func is_quit_confirm_visible() -> bool:
	return _quit_confirm != null and _quit_confirm.visible


## Smoke-test accessor (level-100 celebration, 2026-12-09): is the
## generic confirm dialog (reset warnings, Celestia / level-100
## congratulations) currently shown?
func is_confirm_visible() -> bool:
	return _confirm_dialog != null and _confirm_dialog.visible


## Hide the generic confirm dialog without running its action
## (same as tapping CANCEL). Smoke-test cleanup after the
## level-100 celebration check.
func hide_confirm() -> void:
	if _confirm_dialog != null:
		_confirm_dialog.visible = false
	_confirm_action = Callable()


## Write the in-memory save back to disk. Returns false on failure.
func persist_save() -> bool:
	return SaveManager.save_data(_save_data)


# ------------------------------------------------------------ navigation

func show_splash() -> void:
	_hide_all_screens()
	_current = "splash"
	(_screens["splash"] as MenuScreen).show_screen()


func show_main_menu() -> void:
	_hide_all_screens()
	_stack = ["main_menu"]
	_current = "main_menu"
	show_hud(false)
	(_screens["main_menu"] as MenuScreen).show_screen()


func show_screen(screen_name: String, return_to: String = "") -> void:
	if not screen_name in STACK_SCREENS:
		push_warning("[UIManager] show_screen called for non-stack screen: %s" % screen_name)
		return
	if _overlay != "":
		hide_overlay()
	_hide_current_stack_screen()
	_settings_return = return_to if return_to != "" else "menu"
	_stack.append(screen_name)
	_current = screen_name
	show_hud(false)
	(_screens[screen_name] as MenuScreen).show_screen()


func go_back() -> void:
	if _quit_confirm != null and _quit_confirm.visible:
		_quit_confirm.visible = false
		return
	if _overlay == "pause":
		request_resume()
		return
	if _overlay == "victory" or _overlay == "game_over":
		request_quit_to_menu()
		return
	if _current == "settings" and _settings_return == "pause":
		_settings_return = "menu"
		_hide_current_stack_screen()
		_stack.pop_back()
		_current = ""
		show_overlay("pause")
		return
	if _stack.size() > 1:
		_hide_current_stack_screen()
		_stack.pop_back()
		_current = _stack[_stack.size() - 1]
		(_screens[_current] as MenuScreen).show_screen()
		return
	if _current == "main_menu":
		_show_quit_confirm()
		return
	show_main_menu()


func show_overlay(screen_name: String) -> void:
	if not screen_name in OVERLAY_SCREENS:
		push_warning("[UIManager] show_overlay called for non-overlay screen: %s" % screen_name)
		return
	_hide_current_stack_screen()
	_overlay = screen_name
	(_screens[screen_name] as MenuScreen).show_screen()


func hide_overlay() -> void:
	if _overlay != "":
		(_screens[_overlay] as MenuScreen).hide_screen()
		_overlay = ""


func show_pause_menu() -> void:
	show_hud(false)
	show_overlay("pause")


func show_victory(wave_award: Dictionary, boss_award: Dictionary, cleared_wave: int) -> void:
	(_screens["victory"] as VictoryScreen).set_results(wave_award, boss_award, cleared_wave)
	show_hud(false)
	show_overlay("victory")


func show_game_over(score: int, best: int, coins: int, wave: int, kills: int = 0) -> void:
	(_screens["game_over"] as GameOverScreen).set_results(score, best, coins, wave, kills)
	show_hud(false)
	show_overlay("game_over")


func show_hud(value: bool) -> void:
	if hud != null:
		hud.visible = value
		if value:
			hud.refresh_all()


func hide_all_menus() -> void:
	_hide_all_screens()
	hide_overlay()
	if _quit_confirm != null:
		_quit_confirm.visible = false
	_stack.clear()
	_current = ""


# ------------------------------------------------------------ flow signals

func request_play(start_wave: int) -> void:
	hide_all_menus()
	show_hud(true)
	play_requested.emit(start_wave)


func request_resume() -> void:
	hide_overlay()
	show_hud(true)
	resume_requested.emit()


func request_restart() -> void:
	hide_overlay()
	hide_all_menus()
	show_hud(true)
	restart_requested.emit()


func request_quit_to_menu() -> void:
	hide_overlay()
	hide_all_menus()
	quit_to_menu_requested.emit()


func request_continue() -> void:
	hide_overlay()
	show_hud(true)
	continue_requested.emit()


# ------------------------------------------------------------- internals

func _add_screen(screen_name: String, scene: PackedScene) -> void:
	var screen := scene.instantiate() as MenuScreen
	screen.ui = self
	add_child(screen)
	_screens[screen_name] = screen


func _hide_current_stack_screen() -> void:
	if _current != "" and _current in _screens and _current in STACK_SCREENS:
		(_screens[_current] as MenuScreen).hide_screen()


func _hide_all_screens() -> void:
	for key in _screens:
		(_screens[key] as MenuScreen).hide_screen()


func _on_splash_finished() -> void:
	if _current == "splash":
		show_main_menu()
		maybe_show_first_launch_guide()


## First-launch Pilot Guide (2026-12-09, Job 2): shown once, right
## after the splash, until the player finishes it (SKIP or START
## GAME — both persist pilot_guide_seen). Leaving via the Back button
## does NOT mark it seen, so it shows again next launch. Suppressed
## in the smoke/screenshot test modes (Main sets the flag) so those
## runs stay deterministic; the guide smoke steps test this path
## explicitly through maybe_show_first_launch_guide().
## Double-show hardening (2026-12-09, Ben: guide showed twice on
## entry): _guide_shown_this_session is set the moment the guide is
## shown and never cleared this session, so even if the trigger fires
## twice (double splash finish, activity restart, repeated call) the
## guide appears exactly once per session. The disk flag is the
## cross-session guard; the session flag is the in-session one.
var _guide_shown_this_session: bool = false
func maybe_show_first_launch_guide() -> void:
	if suppress_first_launch_guide:
		return
	if _current != "main_menu":
		return
	if _guide_shown_this_session:
		return
	var player: Dictionary = _save_data.get("player", {})
	if bool(player.get("pilot_guide_seen", false)):
		return
	_guide_shown_this_session = true
	show_screen("pilot_guide")


func _build_quit_confirm() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.visible = false
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.005, 0.03, 0.85)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := UIStyle.make_panel()
	center.add_child(panel)
	var box := UIStyle.make_vbox(panel, 14)
	_quit_title_label = UIStyle.make_label("QUIT GAME?", 28, UIStyle.COLOR_AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(_quit_title_label)
	var yes := UIStyle.make_button("YES, QUIT", 22, UIStyle.COLOR_DANGER)
	_quit_yes_button = yes
	yes.pressed.connect(func() -> void: get_tree().quit())
	box.add_child(yes)
	var no := UIStyle.make_button("NO, KEEP PLAYING", 22, UIStyle.COLOR_GOOD)
	_quit_no_button = no
	no.pressed.connect(func() -> void: root.visible = false)
	box.add_child(no)
	_quit_confirm = root


func _show_quit_confirm() -> void:
	if _quit_confirm != null:
		_quit_confirm.visible = true


## Generic confirm dialog (2026-12-09, Ben's request): the Settings
## reset buttons use this instead of tap-again-to-confirm, so a
## mistaken tap can never wipe progress. Same shape as the quit
## confirm (dim + panel + title + message + two buttons), no sprite.
## show_confirm() sets the text and the action; YES runs the action
## once and hides, NO just hides (and drops the action).
func _build_confirm_dialog() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.visible = false
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.005, 0.03, 0.85)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := UIStyle.make_panel()
	panel.custom_minimum_size = Vector2(620, 0)
	center.add_child(panel)
	var box := UIStyle.make_vbox(panel, 14)
	_confirm_title_label = UIStyle.make_label("CONFIRM?", 28, UIStyle.COLOR_AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(_confirm_title_label)
	_confirm_message_label = UIStyle.make_label("", 18, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER, true)
	box.add_child(_confirm_message_label)
	var yes := UIStyle.make_button("YES", 22, UIStyle.COLOR_DANGER)
	_confirm_yes_button = yes
	yes.pressed.connect(func() -> void:
		root.visible = false
		if _confirm_action.is_valid():
			var action := _confirm_action
			_confirm_action = Callable()
			action.call()
	)
	box.add_child(yes)
	var no := UIStyle.make_button("CANCEL", 22, UIStyle.COLOR_GOOD)
	_confirm_no_button = no
	no.pressed.connect(func() -> void:
		_confirm_action = Callable()
		root.visible = false
	)
	box.add_child(no)
	_confirm_dialog = root


func show_confirm(title: String, message: String, confirm_text: String, action: Callable) -> void:
	if _confirm_dialog == null:
		return
	_confirm_title_label.text = title
	_confirm_message_label.text = message
	_confirm_yes_button.text = confirm_text
	_confirm_action = action
	_confirm_dialog.visible = true
