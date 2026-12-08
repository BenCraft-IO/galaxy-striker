extends Node2D
class_name ShieldRing
## Pulsing shield ring around the player ship.
## Hidden by default; PlayerShip.set_shield() toggles it (Phase 7 power-ups).
## Sprite integration: the atlas shield sphere (a hex-pattern bubble)
## sits inside the two drawn arcs, semi-transparent and pulsing with them.

const SHIELD_SPHERE_TEXTURE: Texture2D = preload("res://assets/ui/shield_sphere.png")

@export var radius: float = 38.0

var _pulse: float = 0.0
var _sphere: Sprite2D = null


func _ready() -> void:
	visible = false
	_sphere = Sprite2D.new()
	_sphere.texture = SHIELD_SPHERE_TEXTURE
	# 87 px wide -> 2 * radius across, semi-transparent.
	var s := (radius * 2.0) / maxf(1.0, float(SHIELD_SPHERE_TEXTURE.get_width()))
	_sphere.scale = Vector2(s, s)
	_sphere.modulate = Color(1.0, 1.0, 1.0, 0.45)
	add_child(_sphere)


func set_shield_active(active: bool) -> void:
	visible = active
	_pulse = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_pulse += delta
	if _sphere != null:
		var s := (radius * 2.0) / maxf(1.0, float(SHIELD_SPHERE_TEXTURE.get_width()))
		var breathe := 1.0 + 0.05 * sin(_pulse * 4.0)
		_sphere.scale = Vector2(s * breathe, s * breathe)
		_sphere.modulate = Color(1.0, 1.0, 1.0, 0.35 + 0.15 * sin(_pulse * 4.0))
	queue_redraw()


func _draw() -> void:
	var pulse_alpha := 0.55 + 0.25 * sin(_pulse * 4.0)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, Color(0.35, 0.9, 1.0, pulse_alpha), 3.0, true)
	draw_arc(Vector2.ZERO, radius - 6.0, 0.0, TAU, 64, Color(0.35, 0.9, 1.0, pulse_alpha * 0.4), 2.0, true)
