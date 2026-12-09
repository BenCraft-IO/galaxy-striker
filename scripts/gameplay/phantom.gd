extends EnemyBase
class_name Phantom
## Phantom — Enemy Fleet (2026-12-09). Advanced purple fighter.
## Descends, hovers and strafes like the Gunner, 4 HP, 400 score.
## Fires an aimed 3-round burst (0.15 s apart) once hovering, one
## burst every 2.4 s at 300 px/s. Stats are set in phantom.tscn
## (max_hp 4, score_value 400, move_speed 95). Shots are requested
## via shoot_requested — Main routes them to the enemy-bullet pool.

const FIRE_INTERVAL: float = 2.4
const FIRST_SHOT_DELAY: float = 0.8
const BULLET_SPEED: float = 300.0
const BURST_SHOTS: int = 3
const BURST_GAP: float = 0.15
const MUZZLE_OFFSET: float = 20.0
const STRAFE_AMPLITUDE: float = 40.0
const STRAFE_FREQUENCY: float = 1.0

var _hover_y: float = 220.0
var _hovering: bool = false
var _fire_timer: float = FIRST_SHOT_DELAY
var _hover_phase: float = 0.0
var _base_x: float = 0.0
var _initialized: bool = false
var _burst_left: int = 0
var _burst_timer: float = 0.0


func _move(delta: float) -> void:
	if not _initialized:
		# Captured lazily: the spawner sets global_position after add_child.
		_base_x = global_position.x
		_hover_y = randf_range(180.0, 280.0)
		_initialized = true
	if not _hovering:
		global_position.y += move_speed * delta
		if global_position.y >= _hover_y:
			_hovering = true
		return
	_hover_phase += delta
	global_position.x = _base_x + sin(_hover_phase * STRAFE_FREQUENCY) * STRAFE_AMPLITUDE
	if _burst_left > 0:
		_burst_timer -= delta
		if _burst_timer <= 0.0:
			_burst_left -= 1
			_burst_timer = BURST_GAP
			_fire_aimed_shot()
		return
	_fire_timer -= delta
	if _fire_timer <= 0.0:
		_fire_timer = FIRE_INTERVAL
		_burst_left = BURST_SHOTS
		_burst_timer = 0.0


func _fire_aimed_shot() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var from := global_position + Vector2(0, MUZZLE_OFFSET)
	var direction := (player.global_position - from).normalized()
	shoot_requested.emit(from, direction, BULLET_SPEED)
