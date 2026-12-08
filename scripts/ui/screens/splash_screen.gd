class_name SplashScreen
extends MenuScreen
## Splash screen — UI workstream redesign.
## Extracted GALAXY STRIKER logo + the hero ship sprite over the
## animated starfield (light dim, like the main menu), auto-advances
## after 1.6 s or on any tap/key. Not part of the back stack;
## UIManager shows it at boot only.

signal splash_finished

var _timer: float = 0.0
var _done: bool = false
var _tap_label: Label


func _init() -> void:
	screen_title = ""
	show_back_button = false
	dim_alpha = 0.45


func _build_content() -> void:
	var logo := UIStyle.make_icon("res://assets/ui/logo_galaxy_striker.png", 118.0)
	logo.custom_minimum_size = Vector2(380, 139)
	_content.add_child(logo)
	_content.add_child(UIStyle.make_ship_preview("striker_mk1", 120.0))
	_content.add_child(UIStyle.make_label(Localization.translate("subtitle", GameManager.language), 22, UIStyle.COLOR_CYAN, HORIZONTAL_ALIGNMENT_CENTER))
	_content.add_child(UIStyle.make_label("v%s" % GameManager.GAME_VERSION, 16, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_tap_label = UIStyle.make_label(Localization.translate("tap_to_continue", GameManager.language), 18, UIStyle.COLOR_AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	_content.add_child(_tap_label)


func refresh_localized_texts() -> void:
	super.refresh_localized_texts()
	if _tap_label != null:
		_tap_label.text = Localization.translate("tap_to_continue", GameManager.language)


func _process(delta: float) -> void:
	if _done or not visible:
		return
	_timer += delta
	if _timer >= 1.6:
		_finish()


func _gui_input(event: InputEvent) -> void:
	if _done:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_finish()
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		_finish()


func _unhandled_key_input(event: InputEvent) -> void:
	if _done:
		return
	if event is InputEventKey and (event as InputEventKey).pressed:
		_finish()


func _finish() -> void:
	_done = true
	splash_finished.emit()
