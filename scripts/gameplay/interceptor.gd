extends EnemyBase
class_name Interceptor
## Interceptor — Enemy Fleet (2026-12-09). The sprite already existed
## in the art pack with no implementation (see the old Database note).
## Very fast straight dive, 1 HP, 200 score, speed 170. Fires quick
## aimed shots at the player once on screen, one every 2.0 s at
## 320 px/s. Stats are set in interceptor.tscn (max_hp 1,
## score_value 200, move_speed 170). Shots are requested via
## shoot_requested — Main routes them to the enemy-bullet pool.

const FIRE_INTERVAL: float = 2.0
const FIRST_SHOT_DELAY: float = 0.8
const BULLET_SPEED: float = 320.0
const MUZZLE_OFFSET: float = 20.0

var _fire_timer: float = FIRST_SHOT_DELAY


func _move(delta: float) -> void:
	super._move(delta)
	if global_position.y > 20.0:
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
	shoot_requested.emit(from, direction, BULLET_SPEED)
