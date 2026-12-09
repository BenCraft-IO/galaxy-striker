class_name MenuScreen
extends Control
## Base class for every Galaxy Striker menu screen (Phase 6).
## A full-rect dimmed overlay with a centred panel. The panel has a
## FIXED header (Back button + title, never scrolls) above a
## ScrollContainer with the screen's content. Subclasses fill
## _build_content() with their own widgets. Screens are built in code
## (no hand-written node trees) and instanced by UIManager from their
## .tscn files under scenes/ui/.
## While a menu is open the game underneath keeps rendering but the
## screen blocks input (mouse_filter STOP). process_mode is ALWAYS so
## menus work while the tree is paused.
##
## Touch scrolling (2026-12-09, Job 1) — root cause, see PROGRESS.md:
## Godot 4.3's ScrollContainer has NO InputEventScreenTouch/Drag
## handler at all; its drag scrolling is driven by emulated MOUSE
## events (press starts the drag, motion scrolls) and only when a
## touchscreen is available — and a press on any child Button/Card
## is accepted by that child, so the container never sees the press
## and the drag never starts. So native drag scrolling works only
## from bare labels/gaps, never from cards or buttons. This base
## class therefore drives scrolling itself, in _input() (which runs
## BEFORE GUI dispatch, so it sees every press/drag no matter which
## child is under the finger): a vertical drag past a 12 px deadzone
## scrolls the container 1:1, a horizontal drag is left alone (so
## sliders keep working), and once a scroll is confirmed the release
## is marked handled so the gesture can never fire the button under
## the finger. Mouse wheel keeps working through the native path.
## A short fling on release (velocity decay in _process) keeps it
## feeling like a phone list.

## Fixed-header Back button: extracted atlas arrow + BACK label.
const BACK_ICON_PATH := "res://assets/ui/icons/icon_arrow_left.png"
const BACK_BUTTON_MIN_SIZE := Vector2(132, 56)
## Touch-drag scroll tuning.
const SCROLL_DEADZONE := 12.0
const FLING_MIN_SPEED := 300.0
## A real finger flick tops out around 3000-4000 px/s. Without a cap,
## bursty input (many drag events in one frame, dt ~ 0) inflates the
## smoothed velocity to tens of thousands of px/s and the list rockets
## to the end on release.
const FLING_MAX_SPEED := 4000.0

var ui: UIManager = null
var screen_title: String = ""
var show_back_button: bool = true
## Settings save button (Ben's call, 2026-12-09): when true, the header's
## right-hand spacer becomes a SAVE button (top-right, opposite the
## upper-left Back button) that calls _on_save_pressed() — a
## confirmation tap, since settings already auto-save on change.
var show_save_button: bool = false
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
var _save_button: Button
var _panel: PanelContainer
var _center: CenterContainer
var _panel_box: VBoxContainer
var _header: HBoxContainer
var _footer: HBoxContainer
var _scroll: ScrollContainer
var _title_label: Label
## Subclasses that need fixed buttons below the scroll area (the
## Pilot Guide's PREVIOUS / SKIP / NEXT row) set this in _init();
## MenuScreen builds the footer row and calls _build_footer().
var has_footer: bool = false

## Touch-drag scroll state (see the class comment above).
var _drag_touch_index: int = -1
var _drag_mouse_active: bool = false
var _drag_start_pos: Vector2 = Vector2.ZERO
var _drag_scrolling: bool = false
var _drag_horizontal: bool = false
## True when the tracked drag began on an OptionButton. The button
## opens its popup on press, so a scroll-drag that starts there must
## hide the popup once it moves past the deadzone (see _update_drag).
var _drag_started_on_option: bool = false
var _drag_last_ms: int = 0
var _drag_velocity: float = 0.0
var _drag_accum_y: float = 0.0
var _fling_velocity: float = 0.0
var _fling_active: bool = false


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
	_center = CenterContainer.new()
	_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_center)
	_panel = UIStyle.make_panel()
	_center.add_child(_panel)
	_panel_box = UIStyle.make_vbox(_panel, 8)
	# Fixed header (Job 1): Back + Title sit ABOVE the ScrollContainer
	# and never scroll. Screens with no title and no Back button
	# (splash, main menu) get no header at all, so their layout is
	# unchanged; their title label stays in the scroll content, as
	# before (the main menu's layout rebuild relies on it).
	if show_back_button or screen_title != "":
		_header = UIStyle.make_hbox(_panel_box, 10)
		if show_back_button:
			_back_button = UIStyle.make_button("BACK", 20, UIStyle.COLOR_CYAN, BACK_BUTTON_MIN_SIZE)
			_back_button.icon = load(BACK_ICON_PATH) as Texture2D
			_back_button.expand_icon = true
			_back_button.pressed.connect(func() -> void: ui.go_back())
			_header.add_child(_back_button)
		_title_label = UIStyle.make_title(screen_title, UIStyle.FONT_HEADING, UIStyle.COLOR_VIOLET)
		_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_header.add_child(_title_label)
		if show_save_button:
			# SAVE sits top-right, opposite the upper-left Back button
			# (Ben's call, 2026-12-09) — a confirmation tap for the
			# auto-save. Text only, same size/style as BACK, no sprite.
			_save_button = UIStyle.make_button("SAVE", 20, UIStyle.COLOR_GOOD, BACK_BUTTON_MIN_SIZE)
			_save_button.pressed.connect(_on_save_pressed)
			_header.add_child(_save_button)
		elif show_back_button:
			# Same-size spacer on the right so the title stays
			# visually centred in the panel.
			var spacer := Control.new()
			spacer.custom_minimum_size = BACK_BUTTON_MIN_SIZE
			spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_header.add_child(spacer)
	# Device-feedback fix: tall screens (Hangar) used to overflow the
	# viewport with no way to scroll — the panel is now a scroll area
	# capped at 92% of the viewport height (see _fit_panel).
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel_box.add_child(_scroll)
	_content = UIStyle.make_vbox(_scroll, 14)
	# A1 fix (2026-12-08): the ScrollContainer sizes its child to the
	# child's minimum size, so without EXPAND_FILL the VBox was only
	# as wide as its widest child (~570 px) while the panel is
	# 900-1100 px — every screen sat in a narrow left column with
	# the right half of the panel empty. EXPAND_FILL makes the
	# content fill the panel width (and its FILL children stretch
	# with it: buttons, sliders, hangar rows, ship-select grid).
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _header == null:
		_title_label = UIStyle.make_title(screen_title, UIStyle.FONT_HEADING, UIStyle.COLOR_VIOLET)
		_content.add_child(_title_label)
	# Fixed footer (Pilot Guide): built by the subclass, never scrolls.
	if has_footer:
		_footer = UIStyle.make_hbox(_panel_box, 10)
	_build_content()
	_build_footer()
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
## Job 1: the panel centres inside the display safe area
## (DisplayServer.get_display_safe_area — a no-op on desktop, where
## the safe area IS the window), so a notch/cutout never covers the
## header or the Back button; and the scroll-area cap subtracts the
## fixed header height, so header + scroll never overflow the panel.
func _fit_panel() -> void:
	if _panel == null or _content == null or _scroll == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var area := vp
	# get_display_safe_area() returns a Rect2i in WINDOW pixels,
	# but the panel is laid out in CANVAS units — convert by the
	# GUI scale (window / visible rect) first. Without the
	# conversion a 2400x1080 window's safe area (2400x1080 px)
	# was mistaken for a 2400x1080 canvas, so the panel was sized
	# for a 1080-tall area and overflowed the real 1600x720
	# visible rect (ultrawide smoke run: panel 993 tall in a
	# 720-tall viewport). At 1280x720 window == canvas, which is
	# why the bug was invisible there.
	var gui_scale := Vector2.ONE
	if vp.x > 0.0 and vp.y > 0.0:
		gui_scale = Vector2(get_viewport().size) / vp
	var safe := DisplayServer.get_display_safe_area()
	if safe.size.x > 0 and safe.size.y > 0:
		var safe_rect := Rect2(Vector2(safe.position) / gui_scale, Vector2(safe.size) / gui_scale)
		if safe_rect != Rect2(Vector2.ZERO, vp):
			area = safe_rect.size
			if _center != null:
				_center.offset_left = safe_rect.position.x
				_center.offset_top = safe_rect.position.y
				_center.offset_right = -(vp.x - safe_rect.end.x)
				_center.offset_bottom = -(vp.y - safe_rect.end.y)
		elif _center != null:
			_center.offset_left = 0.0
			_center.offset_top = 0.0
			_center.offset_right = 0.0
			_center.offset_bottom = 0.0
	elif _center != null:
		_center.offset_left = 0.0
		_center.offset_top = 0.0
		_center.offset_right = 0.0
		_center.offset_bottom = 0.0
	var aspect := area.x / maxf(area.y, 1.0)
	var frac := 0.44
	var cap := 780.0
	if aspect >= 1.9:
		frac = 0.52
		cap = 1100.0 if wide_panel else 900.0
	var w := clampf(area.x * frac, 460.0, cap)
	w = minf(w, maxf(area.x - 32.0, 200.0))
	_panel.custom_minimum_size = Vector2(w, 0)
	var header_h := 0.0
	if _header != null:
		header_h = _header.get_combined_minimum_size().y + 8.0
	var footer_h := 0.0
	if _footer != null:
		footer_h = _footer.get_combined_minimum_size().y + 8.0
	var height_cap := area.y * 0.92 - 24.0 - header_h - footer_h  # panel stylebox top+bottom margins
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


## Smoke-test hook: the fixed header's Back button (null on screens
## without one — main menu, splash, game over, victory).
func get_back_button() -> Button:
	return _back_button


func _build_content() -> void:
	pass


## Fixed-footer builder: subclasses with has_footer == true fill
## _footer here (it exists by the time this runs).
func _build_footer() -> void:
	pass


## Save-button tap (Settings only — see show_save_button). Base version
## does nothing; SettingsScreen overrides it to confirm the save.
func _on_save_pressed() -> void:
	pass


## Called when a horizontal swipe (past the scroll deadzone) is
## detected. Base does nothing; PilotGuide overrides it to turn
## pages. Vertical scrolling is handled here and is unaffected.
func _on_horizontal_swipe(direction: int) -> void:
	pass


## True when this screen turns pages (or otherwise acts) on a
## horizontal swipe. Base: no. PilotGuide overrides it — its pages
## must swipe even when the current page fits without scrolling
## (otherwise a swipe on a short page would do nothing at all).
func _handles_horizontal_swipe() -> bool:
	return false


## Hide any open OptionButton popup (a scroll-drag that started on
## an OptionButton). Base: no OptionButtons, so nothing to hide.
## SettingsScreen overrides it to hide all five of its popups.
func _hide_option_popups() -> void:
	pass


## Touch-drag scrolling (Job 1): _input runs BEFORE GUI dispatch, so
## every press/drag reaches this handler no matter which child is
## under the finger — that is the whole fix (see the class comment).
func _input(event: InputEvent) -> void:
	if not visible:
		_cancel_drag()
		return
	if ui != null and ui.is_quit_confirm_visible():
		_cancel_drag()
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _drag_touch_index == -1 and not _drag_mouse_active and _try_begin_drag(touch.position):
				_drag_touch_index = touch.index
		elif touch.index == _drag_touch_index:
			_end_drag()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _drag_touch_index:
			_update_drag(drag.position, drag.relative)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _drag_touch_index == -1 and not _drag_mouse_active and _try_begin_drag(mb.position):
					_drag_mouse_active = true
			elif _drag_mouse_active:
				_drag_mouse_active = false
				_end_drag()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _drag_mouse_active and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_update_drag(mm.position, mm.relative)


## Start tracking a possible scroll gesture at `pos`. Returns false
## (and tracks nothing) when the press cannot scroll: outside the
## scroll area, on the scrollbar itself (it drags natively), when
## there is nothing to scroll, or on an OptionButton (it opens its
## popup on press — scrolling under an open popup would be wrong).
func _try_begin_drag(pos: Vector2) -> bool:
	_fling_active = false
	_drag_scrolling = false
	_drag_horizontal = false
	_drag_velocity = 0.0
	_drag_accum_y = 0.0
	if _scroll == null:
		return false
	if not _scroll.get_global_rect().has_point(pos):
		return false
	var bar := _scroll.get_v_scroll_bar()
	if bar.visible and bar.get_global_rect().has_point(pos):
		return false
	# "Nothing to scroll" is the EFFECTIVE range (max - page), not
	# max_value alone: Godot 4.3 sets the bar's max to the content
	# height and its page to the viewport height, so a screen whose
	# content exactly fits still reads max_value == content height
	# (level_select: 387) while its true range is 0 — tracking a
	# drag there would swallow wobbly taps for nothing. Screens
	# that turn pages on a horizontal swipe (Pilot Guide) still
	# track the gesture when they cannot scroll.
	if bar.max_value - bar.page <= 0.0 and not _handles_horizontal_swipe():
		return false
	# A press on an OptionButton no longer refuses the drag (the old
	# behaviour, 2026-12-09). The button opens its popup on press,
	# and once that popup is modal it grabs all input — so the drag
	# never reached the scroll handler and the popup ate the gesture
	# instead (Ben re-reported it on device). Now the drag IS tracked;
	# _update_drag hides the popup the moment the finger moves past
	# the 12 px deadzone, and the list scrolls. A clean tap (press +
	# release, no drag) never passes the deadzone, so the popup stays
	# open and picking a value still works.
	_drag_started_on_option = _press_on_option_button(pos)
	_drag_start_pos = pos
	_drag_last_ms = Time.get_ticks_msec()
	return true


func _update_drag(pos: Vector2, relative: Vector2) -> void:
	if not _drag_scrolling and not _drag_horizontal:
		var total := pos - _drag_start_pos
		if total.length() <= SCROLL_DEADZONE:
			return
		# The finger has moved past the deadzone: this is a scroll
		# (or swipe), not a tap. If it started on an OptionButton,
		# that button's popup opened on press — hide it now, before
		# scrolling, or the modal popup keeps eating the gesture
		# and the list never moves (Ben's re-report, 2026-12-09).
		if _drag_started_on_option:
			_hide_option_popups()
			_drag_started_on_option = false
		if absf(total.y) > absf(total.x):
			_drag_scrolling = true
		else:
			# Horizontal gesture: not a scroll — hand it to the
			# screen (PilotGuide turns pages on a swipe) and leave
			# the event alone so sliders keep working.
			_drag_horizontal = true
			_on_horizontal_swipe(1 if total.x > 0.0 else -1)
			return
	if _drag_scrolling:
		var now_ms := Time.get_ticks_msec()
		var dt := maxf(float(now_ms - _drag_last_ms) / 1000.0, 0.001)
		_drag_last_ms = now_ms
		# Scroll rate in px/s (positive = finger moving up, content
		# scrolling down) — exponentially smoothed for the fling,
		# and capped: bursty input (many drags in one frame) would
		# otherwise inflate it to tens of thousands of px/s.
		var inst := -relative.y / dt
		_drag_velocity = clampf(_drag_velocity * 0.6 + inst * 0.4, -FLING_MAX_SPEED, FLING_MAX_SPEED)
		# Sub-pixel accumulator: a slow drag moves < 1 px/frame and
		# int() truncation would otherwise swallow it entirely.
		_drag_accum_y += -relative.y
		var step := int(_drag_accum_y)
		if step != 0:
			_scroll.scroll_vertical += step
			_drag_accum_y -= float(step)
		get_viewport().set_input_as_handled()


func _end_drag() -> void:
	if _drag_scrolling:
		if absf(_drag_velocity) > FLING_MIN_SPEED:
			_fling_velocity = _drag_velocity
			_fling_active = true
		# The release belongs to the scroll gesture, not to the
		# button under the finger — a scroll must never buy,
		# select or toggle anything.
		get_viewport().set_input_as_handled()
	_drag_touch_index = -1
	_drag_mouse_active = false
	_drag_scrolling = false
	_drag_horizontal = false
	_drag_velocity = 0.0
	_drag_accum_y = 0.0


func _cancel_drag() -> void:
	_drag_touch_index = -1
	_drag_mouse_active = false
	_drag_scrolling = false
	_drag_horizontal = false
	_drag_started_on_option = false
	_drag_velocity = 0.0
	_drag_accum_y = 0.0
	_fling_active = false


## Fling decay after a scroll gesture is released.
func _process(delta: float) -> void:
	if not _fling_active:
		return
	if not visible or _scroll == null:
		_fling_active = false
		return
	var before := _scroll.scroll_vertical
	_scroll.scroll_vertical += int(_fling_velocity * delta)
	_fling_velocity *= exp(-3.0 * delta)
	if absf(_fling_velocity) < 30.0 or _scroll.scroll_vertical == before:
		_fling_active = false


## True when the topmost control at `pos` is an OptionButton.
func _press_on_option_button(pos: Vector2) -> bool:
	var top := _top_control_at(self, pos)
	return top != null and top is OptionButton


## Topmost visible control at `pos` (deepest wins, last child wins
## among siblings). Controls with MOUSE_FILTER_IGNORE never take
## input, so they are skipped.
func _top_control_at(node: Node, pos: Vector2) -> Control:
	for i in range(node.get_child_count() - 1, -1, -1):
		var child := node.get_child(i)
		if not (child is Control):
			continue
		var c := child as Control
		if not c.visible or c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		if not c.get_global_rect().has_point(pos):
			continue
		var deep := _top_control_at(c, pos)
		if deep != null:
			return deep
		return c
	return null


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
	_cancel_drag()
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
