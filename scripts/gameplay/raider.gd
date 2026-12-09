extends EnemyBase
class_name Raider
## Raider — Enemy Fleet (2026-12-09). Standard red fighter.
## Straight drift down, 2 HP, 150 score. Fires a steady aimed shot at
## the player once on screen (one every 2.8 s at 280 px/s). Stats are
## set in raider.tscn (max_hp 2, score_value 150, move_speed 125).
## Shots are requested via shoot_requested — Main routes them to the
## enemy-bullet pool; the Raider never touches pools directly.

const FIRE_INTERVAL: float = 2.8
const FIRST_SHOT_DELAY: float = 1.0
const BULLET_SPEED: float = 280.0
const MUZZLE_OFFSET: float = 20.0

var _fire_timer: float = FIRST_SHOT_DELAY


func _move(delta: float) -> void:
	super._move(delta)
	# Fire only once on screen: shots from above the top edge would
	# arrive out of nowhere.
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
