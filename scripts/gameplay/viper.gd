extends EnemyBase
class_name Viper
## Viper — Enemy Fleet (2026-12-09). Fast standard red fighter.
## Straight dive down, 2 HP, 175 score, speed 140. Fires a straight-down
## 2-shot burst (0.15 s apart) once on screen, one burst every 3.2 s
## at 280 px/s. Stats are set in viper.tscn (max_hp 2, score_value
## 175, move_speed 140). Shots are requested via shoot_requested —
## Main routes them to the enemy-bullet pool.

const FIRE_INTERVAL: float = 3.2
const FIRST_SHOT_DELAY: float = 1.0
const BULLET_SPEED: float = 280.0
const BURST_SHOTS: int = 2
const BURST_GAP: float = 0.15
const MUZZLE_OFFSET: float = 20.0

var _fire_timer: float = FIRST_SHOT_DELAY
var _burst_left: int = 0
var _burst_timer: float = 0.0


func _move(delta: float) -> void:
	super._move(delta)
	if global_position.y <= 20.0:
		return
	if _burst_left > 0:
		_burst_timer -= delta
		if _burst_timer <= 0.0:
			_burst_left -= 1
			_burst_timer = BURST_GAP
			shoot_requested.emit(global_position + Vector2(0, MUZZLE_OFFSET), Vector2.DOWN, BULLET_SPEED)
		return
	_fire_timer -= delta
	if _fire_timer <= 0.0:
		_fire_timer = FIRE_INTERVAL
		_burst_left = BURST_SHOTS
		_burst_timer = 0.0
