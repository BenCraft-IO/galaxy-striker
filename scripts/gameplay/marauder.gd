extends EnemyBase
class_name Marauder
## Marauder — Enemy Fleet (2026-12-09). Advanced purple fighter.
## Sine-wave sway ±50 px while drifting down, 3 HP, 300 score.
## Fires an aimed 3-shot spread (±0.25 rad) once on screen, one
## spread every 2.6 s at 280 px/s. Stats are set in marauder.tscn
## (max_hp 3, score_value 300, move_speed 110). Shots are requested
## via shoot_requested — Main routes them to the enemy-bullet pool.

const SWAY_AMPLITUDE: float = 50.0
const SWAY_FREQUENCY: float = 1.8
const FIRE_INTERVAL: float = 2.6
const FIRST_SHOT_DELAY: float = 1.2
const BULLET_SPEED: float = 280.0
const SPREAD_COUNT: int = 3
const SPREAD_HALF_ANGLE: float = 0.25
const MUZZLE_OFFSET: float = 20.0

var _fire_timer: float = FIRST_SHOT_DELAY
var _base_x: float = 0.0
var _initialized: bool = false


func _move(delta: float) -> void:
	if not _initialized:
		# Captured lazily: the spawner sets global_position after add_child,
		# so _ready() would still see the scene default.
		_base_x = global_position.x
		_initialized = true
	global_position.y += move_speed * delta
	global_position.x = _base_x + sin(_age * SWAY_FREQUENCY) * SWAY_AMPLITUDE
	if global_position.y > 20.0:
		_fire_timer -= delta
		if _fire_timer <= 0.0:
			_fire_timer = FIRE_INTERVAL
			_fire_aimed_spread()


func _fire_aimed_spread() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var from := global_position + Vector2(0, MUZZLE_OFFSET)
	var base_dir := (player.global_position - from).normalized()
	var half := float(SPREAD_COUNT - 1) * 0.5
	for i in SPREAD_COUNT:
		var offset := (float(i) - half) * (SPREAD_HALF_ANGLE * 2.0 / maxf(1.0, float(SPREAD_COUNT - 1)))
		shoot_requested.emit(from, base_dir.rotated(offset), BULLET_SPEED)
