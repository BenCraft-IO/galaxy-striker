extends EnemyBase
class_name Drone
## Drone — Phase 4. Drifts straight down, 1 HP, 100 score.
## Movement is the EnemyBase default (straight drift); this class exists so
## the type is distinct, typed and spawnable by name. Stats are set in
## drone.tscn (max_hp 1, score_value 100, move_speed 110).
##
## Bug fix 2026-12-08 (Ben's playtest: "the enemy ship didn't fire a
## thing"): the Drone never fired at all, and wave 1 spawns ONLY drones
## — so Ben's whole first wave had zero enemy fire by design. Drones
## now fire slow aimed shots once they are on screen (slower and rarer
## than the Gunner's: one shot every 3 s at 260 px/s, so wave 1 stays
## fair). Shots are requested via shoot_requested — Main routes them to
## the enemy-bullet pool for every enemy type now, not just Gunners.

const FIRE_INTERVAL: float = 3.0
const FIRST_SHOT_DELAY: float = 1.2
const BULLET_SPEED: float = 260.0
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
