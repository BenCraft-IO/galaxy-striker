class_name MenuScreen
extends Control
## Base class for every Galaxy Striker menu screen (Phase 6).
## A full-rect dimmed overlay with a centred title and an optional back
## button. Subclasses fill _build_content() with their own widgets.
## Screens are built in code (no hand-written node trees) and instanced
## by UIManager from their .tscn files under scenes/ui/.
## While a menu is open the game underneath keeps rendering but the
## screen blocks input (mouse_filter STOP). process_mode is ALWAYS so
## menus work while the tree is paused.

var ui: UIManager = null
var screen_title: String = ""
var show_back_button: bool = true
## UI workstream: dim alpha (main menu + splash use a light dim so the
## animated starfield shows through instead of a flat background) and
## wide_panel (hangar / ship / level screens get a wider cap on wide
## viewports). Set in _init() — _ready() reads them.
var dim_alpha: float = 0.82
var wide_panel: bool = false
## UI workstream: if set, the screen title is translated from this
## Localization key on every refresh (otherwise screen_title is used
## as-is — ship/upgrade names stay English, see Localization).
var localized_title_key: String = ""

var _content: VBoxContainer
var _back_button: Button
var _panel: PanelContainer
var _scroll: ScrollContainer
var _title_label: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.005, 0.03, dim_alpha)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = UIStyle.make_panel()
	center.add_child(_panel)
	# Device-feedback fix: tall screens (Hangar) used to overflow the
	# viewport with no way to scroll — the panel is now a scroll area
	# capped at 92% of the viewport height (see _fit_panel).
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.add_child(_scroll)
	_content = UIStyle.make_vbox(_scroll, 14)
	# A1 fix (2026-12-08): the ScrollContainer sizes its child to the
	# child's minimum size, so without EXPAND_FILL the VBox was only
	# as wide as its widest child (~570 px) while the panel is
	# 900-1100 px — every screen sat in a narrow left column with
	# the right half of the panel empty. EXPAND_FILL makes the
	# content fill the panel width (and its FILL children stretch
	# with it: buttons, sliders, hangar rows, ship-select grid).
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label = UIStyle.make_title(screen_title, UIStyle.FONT_HEADING, UIStyle.COLOR_VIOLET)
	_content.add_child(_title_label)
	_build_content()
	if show_back_button:
		_back_button = UIStyle.make_button("BACK", 20, UIStyle.COLOR_MUTED, Vector2(220, 50))
		_back_button.pressed.connect(func() -> void: ui.go_back())
		_content.add_child(_back_button)
	_fit_panel()
	_fit_panel.call_deferred()
	get_viewport().size_changed.connect(func() -> void: _fit_panel.call_deferred())
	_content.resized.connect(func() -> void: _fit_panel.call_deferred())


## Device-feedback fix (2026-12-08): menu panels used to size to
## their content minimum (~460 px), which looked lost on Ben's 2:1
## phone display (2048x1024). The panel is now viewport-relative —
## 44% of the viewport width, clamped to 460–780 px — and its height
## is capped at 92% of the viewport height with scrolling, so menus
## fit any ratio from a tall phone to a tablet.
## UI workstream: on wide viewports (aspect >= 1.9 — 2400x1080,
## 2560x1600, Ben's 2048x1024) menus must distribute content instead
## of sitting in a tiny centred panel: the width fraction rises to
## 52% and the cap to 900 px (1100 px for wide_panel screens such as
## the Hangar and Ship Selection, whose grids need the room). The
## width is also hard-capped at viewport - 32 px so the smoke test's
## panel-bounds check (and real phones) never see an overflowing panel.
func _fit_panel() -> void:
	if _panel == null or _content == null or _scroll == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var aspect := vp.x / maxf(vp.y, 1.0)
	var frac := 0.44
	var cap := 780.0
	if aspect >= 1.9:
		frac = 0.52
		cap = 1100.0 if wide_panel else 900.0
	var w := clampf(vp.x * frac, 460.0, cap)
	w = minf(w, maxf(vp.x - 32.0, 200.0))
	_panel.custom_minimum_size = Vector2(w, 0)
	var height_cap := vp.y * 0.92 - 24.0  # panel stylebox top+bottom margins
	var content_h := _content.get_combined_minimum_size().y
	# Always pin the scroll area to the content height (capped): a 0
	# minimum made the CenterContainer lay the panel out as a 24 px
	# strip (its stylebox margins only) for short menus — the panel
	# must always wrap its content. When content exceeds the cap the
	# scroll area takes the cap and the rest scrolls.
	_scroll.custom_minimum_size.y = maxf(minf(content_h, height_cap), 0.0)


## Re-run the fit after content is rebuilt (Hangar / ship cards).
func refit_panel() -> void:
	_fit_panel.call_deferred()


## Smoke-test hook: the panel's on-screen rect, for the
## viewport-proportion checks.
func get_panel_rect() -> Rect2:
	if _panel == null:
		return Rect2()
	return _panel.get_global_rect()


func _build_content() -> void:
	pass


func show_screen() -> void:
	visible = true
	refresh_localized_texts()
	_fit_panel.call_deferred()


## UI workstream: called on show and whenever the language changes
## (UIManager.refresh_localized_texts()). Base implementation does
## nothing; screens with localised strings override it and update
## their stored label/button refs. The back button is rebuilt here
## too, so every screen's BACK label translates.
func refresh_localized_texts() -> void:
	if _title_label != null and is_instance_valid(_title_label) and localized_title_key != "":
		_title_label.text = Localization.translate(localized_title_key, GameManager.language)
	if _back_button != null and is_instance_valid(_back_button):
		_back_button.text = Localization.translate("back", GameManager.language)


func hide_screen() -> void:
	visible = false


func content_box() -> VBoxContainer:
	return _content


func load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("[MenuScreen] Missing data file: %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		push_warning("[MenuScreen] Bad JSON in %s" % path)
		return {}
	var data = json.data
	if data is Dictionary:
		return data
	return {}
