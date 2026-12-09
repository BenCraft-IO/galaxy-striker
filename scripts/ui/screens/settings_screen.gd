class_name SettingsScreen
extends MenuScreen
## Settings — UI workstream (full rewrite of the Phase 7 screen).
## Everything persists to the save file on change (via
## ui.set_setting) and applies immediately:
##   AUDIO    — music + SFX volume sliders (AudioManager, already wired)
##   GAMEPLAY — difficulty (GameManager), auto-fire (GameManager),
##              damage numbers, vibration, screen shake
##   GRAPHICS — quality LOW / MEDIUM / HIGH (GameManager, MEDIUM is
##              new — Phase 8 only had HIGH/LOW), frame rate 30 / 60 /
##              Unlimited (Engine.max_fps, applied in GameManager)
##   CONTROLS — left/right-handed (FIRE/BOMB swap sides in the HUD),
##              control sensitivity 0.5x–1.5x
##   LANGUAGE — English / Bangla (Localization; main menu, settings,
##              splash, pause/victory/game-over and HUD labels)
##   DATA     — reset settings (defaults, persisted + applied),
##              reset save (two-tap, as before)
## Honest wiring (see the UI workstream report): vibration, screen
## shake, damage numbers and sensitivity are stored + exposed through
## GameManager accessors; their gameplay consumption points live in
## files this workstream does not own (player.gd / main.gd /
## starfield.gd), so the exact one-line wiring for each is listed in
## the report instead of edited in here.

var _difficulty_button: OptionButton
var _quality_button: OptionButton
var _fps_button: OptionButton
var _music_slider: HSlider
var _sfx_slider: HSlider
var _auto_fire_check: CheckButton
var _damage_check: CheckButton
var _vibration_check: CheckButton
var _shake_check: CheckButton
var _handedness_button: OptionButton
var _sensitivity_slider: HSlider
var _sensitivity_label: Label
var _language_button: OptionButton
var _reset_settings_button: Button
var _reset_button: Button

var _difficulty_label: Label
var _quality_label: Label
var _fps_label: Label
var _music_label: Label
var _sfx_label: Label
var _sensitivity_header: Label
var _handedness_label: Label
var _language_label: Label
var _audio_header: Label
var _gameplay_header: Label
var _graphics_header: Label
var _controls_header: Label
var _data_header: Label
var _note_label: Label

## Tap-only OptionButton state (Ben's call, 2026-12-09): a scroll-drag
## that starts on an OptionButton must not change it.
var _opt_press_pos: Vector2 = Vector2.ZERO
var _opt_dragging: bool = false


func _init() -> void:
	screen_title = "SETTINGS"
	localized_title_key = "settings"
	# Save button top-right, opposite the Back button (Ben's call,
	# 2026-12-09) — a confirmation tap for the auto-save.
	show_save_button = true


func _build_content() -> void:
	_audio_header = UIStyle.make_section_header("AUDIO")
	_content.add_child(_audio_header)
	UIStyle.make_divider(_content)
	_music_label = UIStyle.make_label("MUSIC VOLUME", 18, UIStyle.COLOR_VIOLET)
	_content.add_child(_music_label)
	_music_slider = UIStyle.make_slider()
	_music_slider.min_value = 0.0
	_music_slider.max_value = 100.0
	_music_slider.step = 1.0
	_music_slider.value = AudioManager.music_volume * 100.0
	_music_slider.value_changed.connect(_on_music_volume_changed)
	_content.add_child(_music_slider)

	_sfx_label = UIStyle.make_label("SFX VOLUME", 18, UIStyle.COLOR_VIOLET)
	_content.add_child(_sfx_label)
	_sfx_slider = UIStyle.make_slider()
	_sfx_slider.min_value = 0.0
	_sfx_slider.max_value = 100.0
	_sfx_slider.step = 1.0
	_sfx_slider.value = AudioManager.sfx_volume * 100.0
	_sfx_slider.value_changed.connect(_on_sfx_volume_changed)
	_content.add_child(_sfx_slider)

	_gameplay_header = UIStyle.make_section_header("GAMEPLAY")
	_content.add_child(_gameplay_header)
	UIStyle.make_divider(_content)
	_difficulty_label = UIStyle.make_label("DIFFICULTY", 18, UIStyle.COLOR_VIOLET)
	_content.add_child(_difficulty_label)
	_difficulty_button = OptionButton.new()
	_difficulty_button.add_item("EASY", 0)
	_difficulty_button.add_item("NORMAL", 1)
	_difficulty_button.add_item("HARD", 2)
	_difficulty_button.selected = int(GameManager.difficulty)
	_difficulty_button.custom_minimum_size = Vector2(320, 48)
	_difficulty_button.add_theme_font_size_override("font_size", 20)
	_difficulty_button.item_selected.connect(_on_difficulty_selected)
	_make_option_tap_only(_difficulty_button)
	_content.add_child(_difficulty_button)
	_content.add_child(UIStyle.make_label("Easy: tougher ship, slower bullets. Hard: fewer lives, faster enemies.", 15, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER, true))

	_auto_fire_check = _make_check("Auto-fire (ship shoots on its own)", GameManager.auto_fire)
	_auto_fire_check.toggled.connect(_on_auto_fire_toggled)
	_damage_check = _make_check("Show damage numbers", GameManager.show_damage_numbers)
	_damage_check.toggled.connect(_on_damage_toggled)
	_vibration_check = _make_check("Vibration (buzz on hits)", GameManager.vibration_enabled)
	_vibration_check.toggled.connect(_on_vibration_toggled)
	_shake_check = _make_check("Screen shake", GameManager.screen_shake_enabled)
	_shake_check.toggled.connect(_on_shake_toggled)

	_graphics_header = UIStyle.make_section_header("GRAPHICS")
	_content.add_child(_graphics_header)
	UIStyle.make_divider(_content)
	_quality_label = UIStyle.make_label("GRAPHICS QUALITY", 18, UIStyle.COLOR_VIOLET)
	_content.add_child(_quality_label)
	_quality_button = OptionButton.new()
	_quality_button.add_item("HIGH — full effects", 0)
	_quality_button.add_item("MEDIUM — balanced effects", 1)
	_quality_button.add_item("LOW — fewer effects, smoother on old phones", 2)
	_quality_button.selected = _quality_index()
	_quality_button.custom_minimum_size = Vector2(320, 48)
	_quality_button.add_theme_font_size_override("font_size", 20)
	_quality_button.item_selected.connect(_on_quality_selected)
	_make_option_tap_only(_quality_button)
	_content.add_child(_quality_button)

	_fps_label = UIStyle.make_label("FRAME RATE", 18, UIStyle.COLOR_VIOLET)
	_content.add_child(_fps_label)
	_fps_button = OptionButton.new()
	_fps_button.add_item("30 FPS", 0)
	_fps_button.add_item("60 FPS", 1)
	_fps_button.add_item("UNLIMITED", 2)
	_fps_button.selected = _fps_index()
	_fps_button.custom_minimum_size = Vector2(320, 48)
	_fps_button.add_theme_font_size_override("font_size", 20)
	_fps_button.item_selected.connect(_on_fps_selected)
	_make_option_tap_only(_fps_button)
	_content.add_child(_fps_button)

	_controls_header = UIStyle.make_section_header("CONTROLS")
	_content.add_child(_controls_header)
	UIStyle.make_divider(_content)
	_handedness_label = UIStyle.make_label("CONTROLS", 18, UIStyle.COLOR_VIOLET)
	_content.add_child(_handedness_label)
	_handedness_button = OptionButton.new()
	_handedness_button.add_item("RIGHT-HANDED (FIRE on the right)", 0)
	_handedness_button.add_item("LEFT-HANDED (FIRE on the left)", 1)
	_handedness_button.selected = 1 if GameManager.left_handed else 0
	_handedness_button.custom_minimum_size = Vector2(320, 48)
	_handedness_button.add_theme_font_size_override("font_size", 20)
	_handedness_button.item_selected.connect(_on_handedness_selected)
	_make_option_tap_only(_handedness_button)
	_content.add_child(_handedness_button)

	_sensitivity_header = UIStyle.make_label("CONTROL SENSITIVITY  •  1.00x", 18, UIStyle.COLOR_VIOLET)
	_content.add_child(_sensitivity_header)
	_sensitivity_slider = UIStyle.make_slider()
	_sensitivity_slider.min_value = 0.5
	_sensitivity_slider.max_value = 1.5
	_sensitivity_slider.step = 0.05
	_sensitivity_slider.value = GameManager.control_sensitivity
	_sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	_content.add_child(_sensitivity_slider)

	_language_label = UIStyle.make_label("LANGUAGE", 18, UIStyle.COLOR_VIOLET)
	_content.add_child(_language_label)
	_language_button = OptionButton.new()
	_language_button.add_item("ENGLISH", 0)
	_language_button.add_item("বাংলা (BANGLA)", 1)
	_language_button.selected = 1 if GameManager.language == "bn" else 0
	_language_button.custom_minimum_size = Vector2(320, 48)
	_language_button.add_theme_font_size_override("font_size", 20)
	_language_button.item_selected.connect(_on_language_selected)
	_make_option_tap_only(_language_button)
	_content.add_child(_language_button)

	_data_header = UIStyle.make_section_header("DATA")
	_content.add_child(_data_header)
	UIStyle.make_divider(_content)
	_reset_settings_button = UIStyle.make_button("RESET SETTINGS TO DEFAULTS", 18, UIStyle.COLOR_AMBER, Vector2(300, 50))
	_reset_settings_button.pressed.connect(_on_reset_settings_pressed)
	_content.add_child(_reset_settings_button)
	_reset_button = UIStyle.make_button("RESET SAVE DATA", 18, UIStyle.COLOR_DANGER, Vector2(300, 50))
	_reset_button.pressed.connect(_on_reset_pressed)
	_content.add_child(_reset_button)
	_note_label = UIStyle.make_label("Note: settings auto-save as you change them. Tap SAVE (top right) to confirm.", 14, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER, true)
	_content.add_child(_note_label)


func _make_check(text: String, pressed: bool) -> CheckButton:
	var check := CheckButton.new()
	check.text = text
	check.button_pressed = pressed
	check.add_theme_font_size_override("font_size", 18)
	_content.add_child(check)
	return check


func show_screen() -> void:
	super.show_screen()
	_sync_controls()


func refresh_localized_texts() -> void:
	super.refresh_localized_texts()
	var lang := GameManager.language
	_audio_header.text = Localization.translate("audio", lang)
	_gameplay_header.text = Localization.translate("gameplay", lang)
	_graphics_header.text = Localization.translate("graphics", lang)
	_controls_header.text = Localization.translate("controls", lang)
	_data_header.text = Localization.translate("data", lang)
	_music_label.text = Localization.translate("music_volume", lang)
	_sfx_label.text = Localization.translate("sfx_volume", lang)
	_difficulty_label.text = Localization.translate("difficulty", lang)
	_quality_label.text = Localization.translate("graphics_quality", lang)
	_fps_label.text = Localization.translate("fps", lang)
	_handedness_label.text = Localization.translate("handedness", lang)
	_language_label.text = Localization.translate("language", lang)
	_auto_fire_check.text = Localization.translate("auto_fire", lang)
	_damage_check.text = Localization.translate("damage_numbers", lang)
	_vibration_check.text = Localization.translate("vibration", lang)
	_shake_check.text = Localization.translate("screen_shake", lang)
	_reset_settings_button.text = Localization.translate("reset_settings", lang)
	_reset_button.text = Localization.translate("reset_save", lang)
	_note_label.text = Localization.translate("settings_note", lang)
	_update_sensitivity_label()


func _sync_controls() -> void:
	_difficulty_button.selected = int(GameManager.difficulty)
	_quality_button.selected = _quality_index()
	_fps_button.selected = _fps_index()
	_music_slider.value = AudioManager.music_volume * 100.0
	_sfx_slider.value = AudioManager.sfx_volume * 100.0
	_auto_fire_check.button_pressed = GameManager.auto_fire
	_damage_check.button_pressed = GameManager.show_damage_numbers
	_vibration_check.button_pressed = GameManager.vibration_enabled
	_shake_check.button_pressed = GameManager.screen_shake_enabled
	_handedness_button.selected = 1 if GameManager.left_handed else 0
	_sensitivity_slider.value = GameManager.control_sensitivity
	_language_button.selected = 1 if GameManager.language == "bn" else 0
	_reset_button.text = Localization.translate("reset_save", GameManager.language)
	_reset_settings_button.text = Localization.translate("reset_settings", GameManager.language)
	_update_sensitivity_label()


func _quality_index() -> int:
	match GameManager.graphics_quality:
		GameManager.GraphicsQuality.LOW:
			return 2
		GameManager.GraphicsQuality.MEDIUM:
			return 1
		_:
			return 0


func _fps_index() -> int:
	match GameManager.fps_preference:
		"30":
			return 0
		"unlimited":
			return 2
		_:
			return 1


func _update_sensitivity_label() -> void:
	_sensitivity_header.text = "%s  •  %.2fx" % [Localization.translate("sensitivity", GameManager.language), GameManager.control_sensitivity]


# ------------------------------------------------------- public test hooks
# The smoke test / UI check script drive the real UI paths through
# these (setting a control value emits its signal, which persists).

func set_quality_option(low: bool) -> void:
	_quality_button.selected = 2 if low else 0
	_on_quality_selected(2 if low else 0)


func set_quality_name(quality_name: String) -> void:
	var index := 0
	match quality_name:
		"medium":
			index = 1
		"low":
			index = 2
	_quality_button.selected = index
	_on_quality_selected(index)


func set_fps_option(fps: String) -> void:
	var index := 1
	match fps:
		"30":
			index = 0
		"unlimited":
			index = 2
	_fps_button.selected = index
	_on_fps_selected(index)


func set_handedness_option(left_handed: bool) -> void:
	_handedness_button.selected = 1 if left_handed else 0
	_on_handedness_selected(1 if left_handed else 0)


func set_language_option(language: String) -> void:
	_language_button.selected = 1 if language == "bn" else 0
	_on_language_selected(1 if language == "bn" else 0)


func set_sensitivity_value(value: float) -> void:
	_sensitivity_slider.value = value


func set_vibration_option(value: bool) -> void:
	_vibration_check.button_pressed = value


func set_screen_shake_option(value: bool) -> void:
	_shake_check.button_pressed = value


func set_damage_numbers_option(value: bool) -> void:
	_damage_check.button_pressed = value


func reset_settings() -> void:
	_apply_settings_defaults()


# ------------------------------------------------------------ handlers

## Save-button tap (Ben's call, 2026-12-09): settings already auto-save
## on change, so SAVE is a confirmation — show it in the bottom note
## for a moment, then restore the auto-save text.
func _on_save_pressed() -> void:
	_note_label.text = "✓ Settings saved."
	get_tree().create_timer(2.0).timeout.connect(_restore_note_text)


func _restore_note_text() -> void:
	if is_instance_valid(_note_label):
		_note_label.text = Localization.translate("settings_note", GameManager.language)


## Tap-only OptionButtons (Ben's call, 2026-12-09): on a phone, a
## touch-drag that scrolls the settings list starts on an OptionButton
## (graphics quality, frame rate, ...) and the drag opens its popup and
## picks whatever item the finger lands on — quality/fps jump without a
## deliberate tap. This makes an OptionButton ignore drags: if the
## finger moves more than the scroll deadzone (12 px) after pressing,
## the popup is hidden and nothing is selected. A clean tap (press +
## release, no drag) still opens the popup normally, and the smoke test
## (which calls the handlers directly) is unaffected.
func _make_option_tap_only(button: OptionButton) -> void:
	button.gui_input.connect(_on_option_gui_input.bind(button))


func _on_option_gui_input(event: InputEvent, button: OptionButton) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_opt_press_pos = event.position
			_opt_dragging = false
		elif _opt_dragging:
			_opt_dragging = false
	elif event is InputEventScreenDrag:
		if event.position.distance_to(_opt_press_pos) > 12.0:
			_opt_dragging = true
			_hide_option_popup(button)
	elif event is InputEventMouseButton:
		if event.pressed:
			_opt_press_pos = event.position
			_opt_dragging = false
		elif _opt_dragging:
			_opt_dragging = false
	elif event is InputEventMouseMotion:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and event.position.distance_to(_opt_press_pos) > 12.0:
			_opt_dragging = true
			_hide_option_popup(button)


func _hide_option_popup(button: OptionButton) -> void:
	var popup := button.get_popup()
	if popup != null and popup.visible:
		popup.hide()

func _on_quality_selected(index: int) -> void:
	var quality := GameManager.GraphicsQuality.HIGH
	var quality_name := "high"
	match index:
		1:
			quality = GameManager.GraphicsQuality.MEDIUM
			quality_name = "medium"
		2:
			quality = GameManager.GraphicsQuality.LOW
			quality_name = "low"
	GameManager.set_graphics_quality(quality)
	ui.set_setting("quality", quality_name)


func _on_fps_selected(index: int) -> void:
	var fps := "60"
	match index:
		0:
			fps = "30"
		2:
			fps = "unlimited"
	GameManager.set_fps_preference(fps)
	ui.set_setting("fps", fps)


func _on_handedness_selected(index: int) -> void:
	var left := index == 1
	GameManager.set_left_handed(left)
	ui.set_setting("handedness", "left" if left else "right")
	ui.apply_handedness_to_hud()


func _on_language_selected(index: int) -> void:
	var language := "bn" if index == 1 else "en"
	GameManager.set_language(language)
	ui.set_setting("language", language)
	ui.refresh_localized_texts()


func _on_sensitivity_changed(value: float) -> void:
	GameManager.set_control_sensitivity(value)
	ui.set_setting("sensitivity", float(value))
	_update_sensitivity_label()


func _on_vibration_toggled(pressed: bool) -> void:
	GameManager.set_vibration_enabled(pressed)
	ui.set_setting("vibration", pressed)


func _on_shake_toggled(pressed: bool) -> void:
	GameManager.set_screen_shake_enabled(pressed)
	ui.set_setting("screen_shake", pressed)


func _on_damage_toggled(pressed: bool) -> void:
	GameManager.set_show_damage_numbers(pressed)
	ui.set_setting("damage_numbers", pressed)


## Public so the smoke test can exercise the real UI wiring path.
func set_difficulty_option(difficulty: GameManager.Difficulty) -> void:
	_difficulty_button.selected = int(difficulty)
	_on_difficulty_selected(int(difficulty))


func _on_difficulty_selected(index: int) -> void:
	var difficulties := [GameManager.Difficulty.EASY, GameManager.Difficulty.NORMAL, GameManager.Difficulty.HARD]
	GameManager.set_difficulty(difficulties[clampi(index, 0, 2)])
	ui.set_setting("difficulty", ["easy", "normal", "hard"][clampi(index, 0, 2)])


func _on_music_volume_changed(value: float) -> void:
	AudioManager.set_music_volume(value / 100.0)
	ui.set_setting("music_volume", value / 100.0)


func _on_sfx_volume_changed(value: float) -> void:
	AudioManager.set_sfx_volume(value / 100.0)
	ui.set_setting("sfx_volume", value / 100.0)


func _on_auto_fire_toggled(pressed: bool) -> void:
	GameManager.auto_fire = pressed
	ui.set_setting("auto_fire", pressed)


## Public so the smoke test can drive the real slider path (setting the
## slider value emits value_changed, which persists to the save file).
func set_music_volume_percent(value: float) -> void:
	_music_slider.value = value


func set_sfx_volume_percent(value: float) -> void:
	_sfx_slider.value = value


func _on_reset_settings_pressed() -> void:
	# Warning dialog (2026-12-09, Ben's request): a mistaken tap
	# must never reset anything — the dialog says what it does
	# (settings only, progress kept) and Confirm runs it once.
	ui.show_confirm("RESET SETTINGS?", "This restores sound, controls and display to their defaults.\nYour progress — coins, levels, ships and upgrades — is kept.", "YES, RESET SETTINGS", _apply_settings_defaults)


## Restore every setting to the SaveManager defaults, persist, apply
## (FPS, quality, handedness, language) and re-sync the controls.
func _apply_settings_defaults() -> void:
	var defaults: Dictionary = SaveManager.default_data()["settings"]
	GameManager.set_difficulty(GameManager.Difficulty.NORMAL)
	AudioManager.set_music_volume(float(defaults["music_volume"]))
	AudioManager.set_sfx_volume(float(defaults["sfx_volume"]))
	GameManager.auto_fire = true
	GameManager.apply_settings_dict(defaults)
	for key in defaults:
		ui.set_setting(key, defaults[key])
	ui.set_setting("difficulty", "normal")
	ui.set_setting("music_volume", float(defaults["music_volume"]))
	ui.set_setting("sfx_volume", float(defaults["sfx_volume"]))
	ui.set_setting("auto_fire", true)
	ui.apply_handedness_to_hud()
	ui.refresh_localized_texts()
	_sync_controls()


func _on_reset_pressed() -> void:
	# Warning dialog (2026-12-09, Ben's request): wiping the save
	# is permanent, so it needs an explicit warning first — not
	# just a second tap on the same button.
	ui.show_confirm("RESET SAVE DATA?", "This erases EVERYTHING — coins, levels, ships, upgrades and achievements — and starts the game fresh.\nThis cannot be undone.", "YES, ERASE EVERYTHING", _do_reset_save)


## The actual save wipe, run once from the confirm dialog.
func _do_reset_save() -> void:
	_reset_button.text = Localization.translate("reset_save", GameManager.language)
	SaveManager.reset_to_defaults()
	ui.reload_save_data()
	_difficulty_button.selected = int(GameManager.Difficulty.NORMAL)
	GameManager.set_difficulty(GameManager.Difficulty.NORMAL)
	GameManager.set_graphics_quality(GameManager.GraphicsQuality.HIGH)
	_quality_button.selected = 0
	AudioManager.set_music_volume(0.8)
	AudioManager.set_sfx_volume(0.8)
	GameManager.auto_fire = true
	_auto_fire_check.button_pressed = true
	_sync_controls()
