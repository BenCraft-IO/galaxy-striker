extends EnemyBase
class_name Weaver
## Weaver — Phase 4. Sine-wave movement, 2 HP, 150 score.
## Sweeps side to side while drifting down, so the player has to lead
## their shots. Stats are set in weaver.tscn (max_hp 2, score_value 150,
## move_speed 95).

const SWAY_AMPLITUDE: float = 90.0
const SWAY_FREQUENCY: float = 2.2
## Bug fix 2026-12-08 (Ben's playtest: "the enemy ship didn't fire a
## thing"): like the Drone, the Weaver never fired — wave 2 (drones +
## weavers) had no enemy fire either. Weavers now fire straight-down
## shots once on screen (one every 3.2 s at 260 px/s). Requested via
## shoot_requested, routed by Main for every enemy type.
const FIRE_INTERVAL: float = 3.2
const FIRST_SHOT_DELAY: float = 1.4
const BULLET_SPEED: float = 260.0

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
			shoot_requested.emit(global_position + Vector2(0, 20.0), Vector2.DOWN, BULLET_SPEED)
