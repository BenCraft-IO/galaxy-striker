extends Control
class_name VirtualJoystick
## Floating joystick (Ben's control-scheme change, 2026-12-08) — replaces
## the old fixed bottom-left joystick entirely.
##
## The Control is full-screen and draws NOTHING while idle. Wherever the
## player touches the playfield, the joystick base appears at that exact
## touch point; dragging from there sets the movement direction, and the
## ship keeps moving in that direction for as long as the finger is held
## (output magnitude scales with drag distance, 0 at the deadzone to 1 at
## full deflection). On release the joystick disappears and the output
## returns to zero, so the ship eases to a stop. A quick tap (press and
## release with no drag) never moves the ship: the deflection must pass
## the deadzone before any output appears.
##
## The joystick never spawns on top of the FIRE/BOMB/PAUSE buttons:
## those buttons live in the UIManager layer above this CanvasLayer and
## consume their touches first, and as defence in depth this control
## also refuses any press inside their rects (see _point_on_button).
## Only one touch drives it; a second finger is ignored.
## Mouse works the same way (click + drag) for desktop testing.
## Hidden on menus (Main hides this Control) — it only ever exists
## during gameplay, and only visibly while a finger is down.

const BASE_RADIUS := 84.0
const KNOB_RADIUS := 34.0
const DEADZONE := 0.12

var output: Vector2 = Vector2.ZERO
## Optional HUD reference (set by Main) for the button-rect guard.
var hud: HUD = null

var _active: bool = false
var _touch_index: int = -1
var _mouse_dragging: bool = false
var _base_pos: Vector2 = Vector2.ZERO
var _knob_offset: Vector2 = Vector2.ZERO


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false  # Main shows it during gameplay only.


func is_active() -> bool:
	return _active


func get_output() -> Vector2:
	# A3 fix (2026-12-08): return the RAW joystick output — do NOT
	# scale by control_sensitivity here. PlayerShip applies the
	# sensitivity once, uniformly, for keyboard AND joystick input
	# (player.gd:212); scaling here too squared it on touch
	# (0.5x setting -> 0.25x touch speed, 1.5x -> 2.25x).
	return output


func _gui_input(event: InputEvent) -> void:
	if GameManager.state != GameManager.State.PLAYING:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_try_spawn(touch.position, touch.index)
		elif touch.index == _touch_index:
			_release()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _active and drag.index == _touch_index:
			_update_knob(drag.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_try_spawn(mb.position, -1)
				_mouse_dragging = _active
			elif _mouse_dragging:
				_release()
	elif event is InputEventMouseMotion:
		if _active and _mouse_dragging:
			_update_knob((event as InputEventMouseMotion).position)


## Spawn the joystick at the touch point — unless a finger is already
## driving it, or the point is on a HUD button (FIRE/BOMB/PAUSE).
func _try_spawn(pos: Vector2, touch_index: int) -> void:
	if _active:
		return
	if _point_on_button(pos):
		return
	_active = true
	_touch_index = touch_index
	_base_pos = pos
	_knob_offset = Vector2.ZERO
	output = Vector2.ZERO
	queue_redraw()


func _update_knob(pos: Vector2) -> void:
	var offset := pos - _base_pos
	if offset.length() > BASE_RADIUS:
		offset = offset.normalized() * BASE_RADIUS
	_knob_offset = offset
	output = offset / BASE_RADIUS
	if output.length() < DEADZONE:
		output = Vector2.ZERO
	queue_redraw()


func _release() -> void:
	_active = false
	_touch_index = -1
	_mouse_dragging = false
	_knob_offset = Vector2.ZERO
	output = Vector2.ZERO
	queue_redraw()


## Defence in depth: the buttons are above this layer and consume their
## touches first, but refuse their rects here too so a layout change can
## never let the joystick spawn on top of FIRE/BOMB/PAUSE.
func _point_on_button(pos: Vector2) -> bool:
	if hud == null:
		return false
	for rect in hud.get_touch_button_rects().values():
		if (rect as Rect2).has_point(pos):
			return true
	return false


func _draw() -> void:
	if not _active:
		return
	# Base ring (translucent violet) at the touch point.
	draw_circle(_base_pos, BASE_RADIUS, Color(0.85, 0.45, 1.0, 0.10))
	draw_arc(_base_pos, BASE_RADIUS, 0.0, TAU, 48, Color(0.85, 0.45, 1.0, 0.55), 3.0, true)
	# Knob (cyan) follows the drag.
	draw_circle(_base_pos + _knob_offset, KNOB_RADIUS, Color(0.35, 0.9, 1.0, 0.35))
	draw_arc(_base_pos + _knob_offset, KNOB_RADIUS, 0.0, TAU, 32, Color(0.35, 0.9, 1.0, 0.9), 2.5, true)
