class_name HUD
extends Control
## Gameplay HUD — UI workstream redesign (same functionality as Phase 6).
## Score, coins, XP + player level (now with a progress bar), wave,
## lives (drawn ship icons), shield status (live charges from the
## player), boss HP bar with phase indicator, nova-bomb cooldown
## (label + progress bar), wave banner, and on-screen FIRE / BOMB /
## PAUSE touch buttons.
## Responsive + safe-area: the top bar, banner and touch buttons are
## laid out inside DisplayServer.get_display_safe_area(), so camera
## cutouts and Android system areas never cover them; on a full-rect
## safe area the layout is exactly the Phase 8 one (fire 120x120 at
## -148/-28, bomb beside it, pause 64x56 top-right).
## Handedness: left-handed swaps FIRE/BOMB to the bottom-left
## (apply_handedness, driven by GameManager.left_handed). The
## joystick is floating (spawns where the finger touches) and is NOT
## a HUD element — nothing here re-adds a fixed joystick.
## Updates live from GameManager signals; the boss bar is polled from
## Main (get_boss_hp / get_boss_max_hp / get_boss_phase) once per frame.
## The root Control ignores mouse input so gameplay taps pass through;
## the buttons themselves accept input. The HUD freezes with the tree
## when paused (process_mode PAUSABLE, set by UIManager).

signal pause_requested

const BOMB_COOLDOWN_TOTAL: float = 8.0

var player_level: int = 1

var main: Node = null

var _score: int = 0
var _coins: int = 0
var _xp: int = 0
var _lives: int = 3
var _wave: int = 1
var _banner_timer: float = 0.0
var _touch_buttons_on: bool = false
var _left_handed: bool = false

var _score_label: Label
var _coins_label: Label
var _xp_label: Label
var _xp_bar: ProgressBar
var _shield_label: Label
var _gun_label: Label
var _wave_label: Label
var _lives_display: LivesDisplay
var _top_bar: HBoxContainer
var _top_bg: PanelContainer
var _boss_box: VBoxContainer
var _boss_title_label: Label
var _boss_bar: ProgressBar
var _boss_phase_label: Label
var _banner_panel: PanelContainer
var _banner_label: Label
var _fire_button: Button
var _bomb_button: Button
var _bomb_label: Label
var _bomb_bar: ProgressBar
var _bomb_wrap: VBoxContainer
var _pause_button: Button


## Small ship icons for the lives display — drawn, never a font glyph.
## Life system (2026-12-08, cap 7 since 2026-12-09): one heart per
## life, up to GameManager.MAX_LIVES (7) slots — runs start at 5, so
## the last two slots sit empty until a LIFE power-up fills them.
## When a life is lost, the emptied slot pulses red briefly so the
## loss reads at a glance instead of only as a smaller count.
class LivesDisplay:
	extends Control
	var lives: int = GameManager.STARTING_LIVES
	var max_lives: int = GameManager.MAX_LIVES
	var _pulse_slot: int = -1
	var _pulse_timer: float = 0.0

	func set_lives(value: int) -> void:
		if value < lives:
			_pulse_slot = value
			_pulse_timer = 0.45
			set_process(true)
		lives = value
		queue_redraw()

	func _process(delta: float) -> void:
		if _pulse_timer > 0.0:
			_pulse_timer -= delta
			queue_redraw()
			if _pulse_timer <= 0.0:
				_pulse_slot = -1
				set_process(false)

	func _draw() -> void:
		var size := 22.0
		var gap := 30.0
		for i in max_lives:
			var x := float(i) * gap + size * 0.5
			var y := size * 0.5
			var points := PackedVector2Array([
				Vector2(x, y - size * 0.5),
				Vector2(x - size * 0.42, y + size * 0.4),
				Vector2(x, y + size * 0.18),
				Vector2(x + size * 0.42, y + size * 0.4),
			])
			if i < lives:
				draw_colored_polygon(points, Color(0.35, 0.9, 1.0))
			elif i == _pulse_slot and _pulse_timer > 0.0:
				# Lost heart: pulsing red outline, shrinking as the
				# pulse fades.
				var t := _pulse_timer / 0.45
				var s := 1.0 + 0.35 * t
				var pulse_points := PackedVector2Array()
				for p in points:
					pulse_points.append(Vector2(x, y) + (p - Vector2(x, y)) * s)
				draw_polyline(PackedVector2Array([pulse_points[0], pulse_points[1], pulse_points[2], pulse_points[3], pulse_points[0]]), Color(1.0, 0.35, 0.3, 0.4 + 0.6 * t), 2.0)
			else:
				draw_polyline(PackedVector2Array([points[0], points[1], points[2], points[3], points[0]]), Color(0.5, 0.5, 0.65, 0.6), 2.0)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_top_bar()
	_build_banner()
	_build_touch_buttons()
	_touch_buttons_on = DisplayServer.is_touchscreen_available()
	_set_touch_buttons_visible(_touch_buttons_on)
	_left_handed = GameManager.left_handed
	_apply_safe_area()
	get_viewport().size_changed.connect(func() -> void: _apply_safe_area())
	GameManager.score_changed.connect(_on_score_changed)
	GameManager.coins_changed.connect(_on_coins_changed)
	GameManager.xp_changed.connect(_on_xp_changed)
	GameManager.lives_changed.connect(_on_lives_changed)
	GameManager.wave_changed.connect(_on_wave_changed)
	GameManager.language_changed.connect(func(_lang: String) -> void: refresh_localized_texts())
	GameManager.settings_changed.connect(_on_settings_changed)
	refresh_all()


func setup(game_main: Node) -> void:
	main = game_main


func refresh_all() -> void:
	_on_score_changed(GameManager.score)
	_on_coins_changed(GameManager.coins)
	_on_xp_changed(GameManager.xp)
	_on_lives_changed(GameManager.lives)
	_on_wave_changed(GameManager.wave)
	_update_shield_label()


func refresh_localized_texts() -> void:
	_on_score_changed(_score)
	_on_coins_changed(_coins)
	_on_xp_changed(_xp)
	_on_wave_changed(_wave)
	_update_shield_label()
	if _fire_button != null:
		_fire_button.text = Localization.translate("fire", GameManager.language)
	if _bomb_button != null:
		_bomb_button.text = Localization.translate("bomb", GameManager.language)
	if _boss_title_label != null:
		_boss_title_label.text = Localization.translate("capital_ship", GameManager.language)
	if _bomb_label != null:
		_update_bomb_label()


func _on_settings_changed(key: String) -> void:
	if key == "handedness":
		apply_handedness(GameManager.left_handed)


## Handedness: left-handed puts FIRE/BOMB bottom-left, right-handed
## (default) bottom-right. Safe-area margins still apply.
func apply_handedness(left_handed: bool) -> void:
	_left_handed = left_handed
	_layout_touch_buttons()


func show_banner(text: String, duration: float = 2.0) -> void:
	_banner_label.text = text
	_banner_panel.visible = true
	_banner_timer = duration


func banner_visible() -> bool:
	return _banner_panel.visible


func banner_text() -> String:
	return _banner_label.text


func get_displayed_score() -> int:
	return _score


func get_displayed_coins() -> int:
	return _coins


func get_displayed_lives() -> int:
	return _lives


func get_displayed_wave() -> int:
	return _wave


func get_displayed_level() -> int:
	return player_level


func boss_bar_visible() -> bool:
	return _boss_box.visible


func get_boss_bar_value() -> float:
	return _boss_bar.value


func get_boss_bar_max() -> float:
	return _boss_bar.max_value


## Phase 8: public touch-button control + layout inspection, so the
## smoke test can prove the buttons stay inside the viewport at any
## resolution (1280x720, tall phone, tablet).
func set_touch_buttons_visible(value: bool) -> void:
	_set_touch_buttons_visible(value)


func get_touch_button_rects() -> Dictionary:
	return {
		"fire": _fire_button.get_global_rect(),
		"bomb": _bomb_button.get_global_rect(),
		"pause": _pause_button.get_global_rect(),
	}


func get_banner_rect() -> Rect2:
	return _banner_panel.get_global_rect()


func get_top_bar_rect() -> Rect2:
	return _top_bar.get_global_rect()


## WAVE label centring (2026-12-09): smoke accessor — the label's
## global rect, so the test can compare its centre to viewport/2.
func get_wave_label_rect() -> Rect2:
	return _wave_label.get_global_rect()


## Phase 8 diagnostic: why is the top bar the height it is?
func debug_top_bar() -> String:
	var parts: Array[String] = []
	parts.append("top anchors=(%.2f,%.2f,%.2f,%.2f) offsets=(%.0f,%.0f,%.0f,%.0f) min=%s" % [_top_bar.anchor_left, _top_bar.anchor_top, _top_bar.anchor_right, _top_bar.anchor_bottom, _top_bar.offset_left, _top_bar.offset_top, _top_bar.offset_right, _top_bar.offset_bottom, _top_bar.get_combined_minimum_size()])
	for child in _top_bar.get_children():
		parts.append("%s rect=%s min=%s visible=%s" % [child.name, (child as Control).get_global_rect(), (child as Control).get_combined_minimum_size(), child.visible])
		if child is Container:
			for grand in (child as Container).get_children():
				parts.append("  - %s rect=%s min=%s visible=%s text='%s'" % [grand.name, (grand as Control).get_global_rect(), (grand as Control).get_combined_minimum_size(), grand.visible, (grand as Label).text if grand is Label else ""])
	return " | ".join(parts)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		if not _touch_buttons_on:
			_touch_buttons_on = true
			_set_touch_buttons_visible(true)


func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			_banner_panel.visible = false
	_update_bomb_label()
	_update_boss_bar()
	_update_shield_label()
	_update_gun_label()


func _on_score_changed(new_score: int) -> void:
	_score = new_score
	_score_label.text = "%s  %d" % [Localization.translate("score", GameManager.language), new_score]


func _on_coins_changed(new_coins: int) -> void:
	_coins = new_coins
	_coins_label.text = "%s  %d" % [Localization.translate("coins", GameManager.language), new_coins]


func _on_xp_changed(new_xp: int) -> void:
	_xp = new_xp
	# Phase 7: show progress toward the next level, not just the run
	# total — "XP 120/200 • LVL 2".
	var progress := GameManager.get_xp_progress()
	_xp_label.text = "%s  %d/%d   •   %s %d" % [Localization.translate("xp", GameManager.language), int(progress["into"]), int(progress["needed"]), Localization.translate("level", GameManager.language), player_level]
	_xp_bar.max_value = maxi(1, int(progress["needed"]))
	_xp_bar.value = clampi(int(progress["into"]), 0, int(progress["needed"]))


func _on_lives_changed(new_lives: int) -> void:
	_lives = new_lives
	_lives_display.set_lives(new_lives)


func _on_wave_changed(new_wave: int) -> void:
	_wave = new_wave
	_wave_label.text = "%s  %d" % [Localization.translate("wave", GameManager.language), new_wave]


## Shield status: live charges from the player while a run is going;
## the loadout's max charges (ProgressionManager) when there is no
## player yet (menus — the HUD is hidden there anyway).
func _update_shield_label() -> void:
	if _shield_label == null:
		return
	var charges := ProgressionManager.get_shield_charges()
	if main != null and main.get("player") != null and is_instance_valid(main.player):
		charges = int(main.player.shield_charges)
	_shield_label.text = "%s  %d" % [Localization.translate("shield", GameManager.language), charges]
	_shield_label.visible = charges > 0


## Multi-Shot gun level: live from the player while a run is going
## (1 at run start); the max (4) is always shown, so the cap reads.
func _update_gun_label() -> void:
	if _gun_label == null:
		return
	var level := 1
	if main != null and main.get("player") != null and is_instance_valid(main.player):
		level = int(main.player.gun_level)
	_gun_label.text = "GUN  %d/%d" % [level, PlayerShip.MAX_GUNS]
	_gun_label.add_theme_color_override("font_color", UIStyle.COLOR_AMBER if level >= PlayerShip.MAX_GUNS else UIStyle.COLOR_CYAN)


func _update_bomb_label() -> void:
	if main == null:
		return
	var remaining: float = main.special_cooldown_remaining()
	if remaining <= 0.0:
		_bomb_label.text = Localization.translate("ready", GameManager.language)
		_bomb_label.add_theme_color_override("font_color", UIStyle.COLOR_GOOD)
		_bomb_button.modulate = Color.WHITE
		_bomb_bar.value = 1.0
	else:
		_bomb_label.text = "%ds" % int(ceil(remaining))
		_bomb_label.add_theme_color_override("font_color", UIStyle.COLOR_AMBER)
		_bomb_button.modulate = Color(0.6, 0.6, 0.6)
		_bomb_bar.value = clampf(1.0 - remaining / BOMB_COOLDOWN_TOTAL, 0.0, 1.0)


func _update_boss_bar() -> void:
	if main == null:
		_boss_box.visible = false
		return
	var hp: int = main.get_boss_hp()
	if hp < 0:
		_boss_box.visible = false
		return
	_boss_box.visible = true
	_boss_bar.max_value = maxi(1, main.get_boss_max_hp())
	_boss_bar.value = hp
	# Enemy Fleet: the bar is titled with the boss's name
	# (e.g. "THE OVERLORD"), falling back to the generic label when
	# Main has no name (it always does while a boss is active).
	# Explicit String: main is untyped here, so := cannot infer.
	var boss_name: String = ""
	if main.has_method("get_boss_name"):
		boss_name = str(main.get_boss_name())
	_boss_title_label.text = boss_name if boss_name != "" else Localization.translate("capital_ship", GameManager.language)
	_boss_phase_label.text = "PHASE %d" % maxi(1, main.get_boss_phase())


## Safe area (camera cutouts / Android system areas): the top bar,
## banner and touch buttons are inset by it. Headless / desktop
## report a full-rect safe area, so the layout there is exactly the
## Phase 8 one. A zero/empty safe area is treated as full-rect.
func _get_safe_area() -> Rect2:
	var vp := get_viewport().get_visible_rect().size
	var safe := DisplayServer.get_display_safe_area()
	if safe.size.x <= 0 or safe.size.y <= 0:
		return Rect2(Vector2.ZERO, vp)
	var r := Rect2(Vector2(safe.position), Vector2(safe.size))
	r = r.intersection(Rect2(Vector2.ZERO, vp))
	if r.size.x <= 0 or r.size.y <= 0:
		return Rect2(Vector2.ZERO, vp)
	return r


func _apply_safe_area() -> void:
	var vp := get_viewport().get_visible_rect().size
	var safe := _get_safe_area()
	var right_margin := vp.x - safe.end.x
	var top := safe.position.y
	_top_bg.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bg.offset_left = safe.position.x + 8.0
	_top_bg.offset_top = top + 4.0
	_top_bg.offset_right = -right_margin - 8.0
	_top_bg.offset_bottom = top + 132.0
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.offset_left = safe.position.x + 16.0
	_top_bar.offset_top = top + 10.0
	_top_bar.offset_right = -right_margin - 16.0
	_top_bar.offset_bottom = top + 126.0
	_banner_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_banner_panel.offset_left = safe.position.x + 16.0
	_banner_panel.offset_top = top + 170.0
	_banner_panel.offset_right = -right_margin - 16.0
	_banner_panel.offset_bottom = top + 230.0
	_layout_touch_buttons()


func _layout_touch_buttons() -> void:
	if _fire_button == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var safe := _get_safe_area()
	var left_margin := safe.position.x
	var right_margin := vp.x - safe.end.x
	var bottom_margin := vp.y - safe.end.y
	if _left_handed:
		_fire_button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		_fire_button.offset_left = 28.0 + left_margin
		_fire_button.offset_top = -148.0 - bottom_margin
		_fire_button.offset_right = 148.0 + left_margin
		_fire_button.offset_bottom = -28.0 - bottom_margin
		_bomb_wrap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		_bomb_wrap.offset_left = 176.0 + left_margin
		_bomb_wrap.offset_top = -148.0 - bottom_margin
		_bomb_wrap.offset_right = 300.0 + left_margin
		_bomb_wrap.offset_bottom = -28.0 - bottom_margin
	else:
		_fire_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		_fire_button.offset_left = -148.0 - right_margin
		_fire_button.offset_top = -148.0 - bottom_margin
		_fire_button.offset_right = -28.0 - right_margin
		_fire_button.offset_bottom = -28.0 - bottom_margin
		_bomb_wrap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		_bomb_wrap.offset_left = -300.0 - right_margin
		_bomb_wrap.offset_top = -148.0 - bottom_margin
		_bomb_wrap.offset_right = -176.0 - right_margin
		_bomb_wrap.offset_bottom = -28.0 - bottom_margin


func _build_top_bar() -> void:
	_top_bg = PanelContainer.new()
	_top_bg.add_theme_stylebox_override("panel", UIStyle.panel_style(Color(0.03, 0.01, 0.09, 0.55), Color(0.85, 0.45, 1.0, 0.25), 1, 10))
	_top_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Floating HUD (2026-12-09, Ben's call): the dark panel behind the
	# scoreboard is gone — score/coins/XP/guns/lives float on the
	# background. The node stays (safe-area layout positions it) but
	# hidden; the boss bar keeps its own track and floats too.
	_top_bg.visible = false
	add_child(_top_bg)

	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 16.0
	top.offset_top = 10.0
	top.offset_right = -16.0
	top.offset_bottom = 126.0
	top.add_theme_constant_override("separation", 24)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	_top_bar = top

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 2)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(left)
	# Phase 8: these are single-line status readouts in a narrow
	# column — autowrap (UIStyle.make_label's default) let them wrap
	# at the column width, which ballooned the column's minimum
	# height to 267 px and stretched the whole top bar (and the
	# pause button) to 267 px tall. Wrapping off: the column is as
	# wide as its longest line and ~107 px tall.
	_score_label = UIStyle.make_label("SCORE  0", 24, UIStyle.COLOR_TEXT)
	_score_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_coins_label = UIStyle.make_label("COINS  0", 18, UIStyle.COLOR_AMBER)
	_coins_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_xp_label = UIStyle.make_label("XP  0/100   •   LVL 1", 18, UIStyle.COLOR_CYAN)
	_xp_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	left.add_child(_score_label)
	left.add_child(_coins_label)
	left.add_child(_xp_label)
	_xp_bar = ProgressBar.new()
	_xp_bar.min_value = 0.0
	_xp_bar.max_value = 100.0
	_xp_bar.value = 0.0
	_xp_bar.show_percentage = false
	_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xp_bar.custom_minimum_size = Vector2(150, 8)
	_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var xp_bg := StyleBoxFlat.new()
	xp_bg.bg_color = Color(0.05, 0.02, 0.12, 0.9)
	xp_bg.set_corner_radius_all(4)
	var xp_fill := StyleBoxFlat.new()
	xp_fill.bg_color = UIStyle.COLOR_CYAN
	xp_fill.set_corner_radius_all(4)
	_xp_bar.add_theme_stylebox_override("background", xp_bg)
	_xp_bar.add_theme_stylebox_override("fill", xp_fill)
	left.add_child(_xp_bar)
	_shield_label = UIStyle.make_label("SHIELD  0", 16, UIStyle.COLOR_GOOD)
	_shield_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_shield_label.visible = false
	left.add_child(_shield_label)
	# Multi-Shot gun level (2026-12-09): always visible — "GUN 1/4"
	# up to "GUN 4/4" — so the max is clear without redesigning the HUD.
	_gun_label = UIStyle.make_label("GUN  1/4", 16, UIStyle.COLOR_CYAN)
	_gun_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	left.add_child(_gun_label)
	# WAVE label (2026-12-09, Ben's final word): on the LEFT,
	# directly under the GUN label, left-aligned like the other
	# left-column labels — same font (26, violet). NOT centred:
	# the earlier true-centre pinning was wrong and is removed.
	_wave_label = UIStyle.make_label("WAVE  1", 26, UIStyle.COLOR_VIOLET, HORIZONTAL_ALIGNMENT_LEFT)
	_wave_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	left.add_child(_wave_label)
	_lives_display = LivesDisplay.new()
	_lives_display.custom_minimum_size = Vector2(152, 24)
	_lives_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(_lives_display)
	# Boss bar (2026-12-09, Ben's call): compact and on the LEFT,
	# under the lives — not a full-width bar across the screen.
	_boss_box = VBoxContainer.new()
	_boss_box.add_theme_constant_override("separation", 2)
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.visible = false
	left.add_child(_boss_box)
	_boss_title_label = UIStyle.make_label("CAPITAL SHIP", 14, UIStyle.COLOR_MAGENTA, HORIZONTAL_ALIGNMENT_LEFT)
	_boss_title_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_boss_box.add_child(_boss_title_label)
	_boss_bar = ProgressBar.new()
	_boss_bar.min_value = 0.0
	_boss_bar.max_value = 60.0
	_boss_bar.value = 60.0
	_boss_bar.show_percentage = false
	_boss_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_boss_bar.custom_minimum_size = Vector2(300, 12)
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var boss_bg := StyleBoxFlat.new()
	boss_bg.bg_color = Color(0.05, 0.02, 0.12, 0.9)
	boss_bg.set_corner_radius_all(4)
	var boss_fill := StyleBoxFlat.new()
	boss_fill.bg_color = UIStyle.COLOR_MAGENTA
	boss_fill.set_corner_radius_all(4)
	_boss_bar.add_theme_stylebox_override("background", boss_bg)
	_boss_bar.add_theme_stylebox_override("fill", boss_fill)
	_boss_box.add_child(_boss_bar)
	_boss_phase_label = UIStyle.make_label("PHASE 1", 12, UIStyle.COLOR_AMBER, HORIZONTAL_ALIGNMENT_LEFT)
	_boss_phase_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_boss_box.add_child(_boss_phase_label)

	# Spacer keeps the pause button at the right edge: the left
	# column does not expand, so without it the button would sit
	# right next to the column.
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(spacer)

	_pause_button = UIStyle.make_button("II", 22, UIStyle.COLOR_VIOLET, Vector2(64, 56))
	# Phase 8: keep the button its designed 64x56, centred in the bar,
	# instead of stretching to the bar's full height (267 px before
	# the autowrap fix above, ~107 px after it).
	_pause_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pause_button.pressed.connect(func() -> void: pause_requested.emit())
	top.add_child(_pause_button)
	# Floating HUD: no panel behind the top bar, so the labels get a
	# soft drop shadow to stay readable over the bright nebula.
	for label in [_score_label, _coins_label, _xp_label, _shield_label, _gun_label, _wave_label, _boss_title_label, _boss_phase_label]:
		label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
		label.add_theme_constant_override("shadow_offset_x", 2)
		label.add_theme_constant_override("shadow_offset_y", 2)


func _build_banner() -> void:
	_banner_panel = UIStyle.make_panel()
	# Phase 8: full-width top banner with 16 px side margins instead of
	# a fixed 840 px wide centred panel — the old width clipped 60 px
	# off each side on a 720 px wide phone screen.
	_banner_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_banner_panel.offset_left = 16.0
	_banner_panel.offset_top = 170.0
	_banner_panel.offset_right = -16.0
	_banner_panel.offset_bottom = 230.0
	_banner_panel.visible = false
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner_panel)
	_banner_label = UIStyle.make_label("WAVE 1", 34, UIStyle.COLOR_AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_panel.add_child(_banner_label)


func _build_touch_buttons() -> void:
	_fire_button = UIStyle.make_button("FIRE", 22, UIStyle.COLOR_MAGENTA, Vector2(120, 120))
	_fire_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_fire_button.offset_left = -148.0
	_fire_button.offset_top = -148.0
	_fire_button.offset_right = -28.0
	_fire_button.offset_bottom = -28.0
	_fire_button.add_theme_stylebox_override("normal", _round_button_style(UIStyle.COLOR_MAGENTA))
	_fire_button.add_theme_stylebox_override("hover", _round_button_style(UIStyle.COLOR_MAGENTA))
	_fire_button.add_theme_stylebox_override("pressed", _round_button_style(Color.WHITE))
	_fire_button.button_down.connect(func() -> void: Input.action_press("shoot"))
	_fire_button.button_up.connect(func() -> void: Input.action_release("shoot"))
	add_child(_fire_button)

	_bomb_wrap = VBoxContainer.new()
	_bomb_wrap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_bomb_wrap.offset_left = -300.0
	_bomb_wrap.offset_top = -148.0
	_bomb_wrap.offset_right = -176.0
	_bomb_wrap.offset_bottom = -28.0
	_bomb_wrap.add_theme_constant_override("separation", 4)
	add_child(_bomb_wrap)
	_bomb_button = UIStyle.make_button("BOMB", 18, UIStyle.COLOR_CYAN, Vector2(112, 84))
	_bomb_button.add_theme_stylebox_override("normal", _round_button_style(UIStyle.COLOR_CYAN))
	_bomb_button.add_theme_stylebox_override("hover", _round_button_style(UIStyle.COLOR_CYAN))
	_bomb_button.add_theme_stylebox_override("pressed", _round_button_style(Color.WHITE))
	_bomb_button.pressed.connect(_on_bomb_pressed)
	_bomb_wrap.add_child(_bomb_button)
	_bomb_label = UIStyle.make_label("READY", 16, UIStyle.COLOR_GOOD, HORIZONTAL_ALIGNMENT_CENTER)
	_bomb_wrap.add_child(_bomb_label)
	_bomb_bar = ProgressBar.new()
	_bomb_bar.min_value = 0.0
	_bomb_bar.max_value = 1.0
	_bomb_bar.value = 1.0
	_bomb_bar.show_percentage = false
	_bomb_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bomb_bar.custom_minimum_size = Vector2(112, 8)
	_bomb_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bomb_bg := StyleBoxFlat.new()
	bomb_bg.bg_color = Color(0.05, 0.02, 0.12, 0.9)
	bomb_bg.set_corner_radius_all(4)
	var bomb_fill := StyleBoxFlat.new()
	bomb_fill.bg_color = UIStyle.COLOR_CYAN
	bomb_fill.set_corner_radius_all(4)
	_bomb_bar.add_theme_stylebox_override("background", bomb_bg)
	_bomb_bar.add_theme_stylebox_override("fill", bomb_fill)
	_bomb_wrap.add_child(_bomb_bar)


func _round_button_style(border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.12, 0.05, 0.26, 0.85)
	box.border_color = border
	box.set_border_width_all(3)
	box.set_corner_radius_all(60)
	return box


func _on_bomb_pressed() -> void:
	if main == null:
		return
	if main.player != null and is_instance_valid(main.player):
		main.player.try_special()


func _set_touch_buttons_visible(value: bool) -> void:
	_fire_button.visible = value
	_bomb_button.visible = value
	_bomb_label.visible = value
	_bomb_bar.visible = value
