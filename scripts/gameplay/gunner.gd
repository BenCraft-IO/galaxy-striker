extends EnemyBase
class_name Gunner
## Gunner — Phase 4. Descends, hovers, fires aimed shots at the player.
## 2 HP, 250 score. Stats are set in gunner.tscn (max_hp 2, score_value 250,
## move_speed 80). Shots are requested via shoot_requested — Main routes
## them to the enemy-bullet pool; the Gunner never touches pools directly.
## The player is found through the "player" group (PlayerShip adds itself
## to it in _ready()).

const FIRE_INTERVAL: float = 1.4
const FIRST_SHOT_DELAY: float = 0.8
const BULLET_SPEED: float = 300.0
const MISSILE_SPEED: float = 220.0
const MISSILE_EVERY: int = 3
const MUZZLE_OFFSET: float = 20.0

var _hover_y: float = 200.0
var _hovering: bool = false
var _fire_timer: float = FIRST_SHOT_DELAY
var _hover_phase: float = 0.0
var _base_x: float = 0.0
var _initialized: bool = false
var _shot_count: int = 0


func _move(delta: float) -> void:
	if not _initialized:
		# Captured lazily: the spawner sets global_position after add_child.
		_base_x = global_position.x
		_hover_y = randf_range(160.0, 260.0)
		_initialized = true
	if not _hovering:
		global_position.y += move_speed * delta
		if global_position.y >= _hover_y:
			_hovering = true
	else:
		_hover_phase += delta
		global_position.x = _base_x + sin(_hover_phase * 1.1) * 36.0
		_fire_timer -= delta
		if _fire_timer <= 0.0:
			_fire_timer = FIRE_INTERVAL
			_fire_aimed_shot()


func _fire_aimed_shot() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var from := global_position + Vector2(0, MUZZLE_OFFSET)
	var direction := (player.global_position - from).normalized()
	_shot_count += 1
	# Every 3rd shot is a missile: slower, bigger, clearly visible.
	if _shot_count % MISSILE_EVERY == 0:
		missile_requested.emit(from, direction, MISSILE_SPEED)
	else:
		shoot_requested.emit(from, direction, BULLET_SPEED)
