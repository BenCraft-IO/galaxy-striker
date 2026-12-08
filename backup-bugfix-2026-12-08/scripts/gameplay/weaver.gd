extends EnemyBase
class_name Weaver
## Weaver — Phase 4. Sine-wave movement, 2 HP, 150 score.
## Sweeps side to side while drifting down, so the player has to lead
## their shots. Stats are set in weaver.tscn (max_hp 2, score_value 150,
## move_speed 95).

const SWAY_AMPLITUDE: float = 90.0
const SWAY_FREQUENCY: float = 2.2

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
