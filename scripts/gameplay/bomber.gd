extends EnemyBase
class_name Bomber
## Bomber — Enemy Fleet (2026-12-09). The sprite already existed in
## the art pack with no implementation (see the old Database note).
## Slow dive, 3 HP, 300 score. Slides toward the player's lane while
## descending, then drops a slow aimed bomb (a MISSILE — big, slow and
## clearly visible) once on screen, one every 3.5 s at 200 px/s.
## Stats are set in bomber.tscn (max_hp 3, score_value 300,
## move_speed 70). Bombs are requested via missile_requested — Main
## routes them to the enemy-bullet pool as Kind.MISSILE.

const FIRE_INTERVAL: float = 3.5
const FIRST_SHOT_DELAY: float = 1.5
const BOMB_SPEED: float = 200.0
const LANE_DRIFT: float = 55.0
const MUZZLE_OFFSET: float = 20.0

var _fire_timer: float = FIRST_SHOT_DELAY


func _move(delta: float) -> void:
	super._move(delta)
	# Slide toward the player's lane while descending, so the dive
	# reads as an attack run and not a random drift.
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null and global_position.y > 0.0:
		var dx := clampf(player.global_position.x - global_position.x, -LANE_DRIFT * delta, LANE_DRIFT * delta)
		global_position.x += dx
	if global_position.y > 20.0:
		_fire_timer -= delta
		if _fire_timer <= 0.0:
			_fire_timer = FIRE_INTERVAL
			_drop_bomb()


func _drop_bomb() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var from := global_position + Vector2(0, MUZZLE_OFFSET)
	var direction := (player.global_position - from).normalized()
	missile_requested.emit(from, direction, BOMB_SPEED)
