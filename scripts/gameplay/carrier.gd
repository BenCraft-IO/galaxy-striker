extends EnemyBase
class_name Carrier
## Carrier — Enemy Fleet (2026-12-09). Large slow hull, 10 HP,
## 500 score, speed 45. No direct fire: it slowly descends to y=300,
## holds there and launches 2 drones every 6.0 s through the summon hook
## (summon_requested → Main → spawner.spawn_drones_at). At most one
## carrier is ever active (the spawner enforces the cap, wave 8+).
## Stats are set in carrier.tscn (max_hp 10, score_value 500,
## move_speed 45). The Carrier never spawns enemies directly.

const LAUNCH_INTERVAL: float = 6.0
const FIRST_LAUNCH_DELAY: float = 2.5
const LAUNCH_COUNT: int = 2
## Hover line: the carrier stops descending here instead of diving
## down to the player's row (2026-12-09 fix — it was parking next
## to the player ship at the bottom of the screen).
const HOVER_Y: float = 300.0

var _launch_timer: float = FIRST_LAUNCH_DELAY


func _move(delta: float) -> void:
	# Hold at the hover line instead of drifting down to the player.
	if global_position.y < HOVER_Y:
		super._move(delta)
	if global_position.y > 20.0:
		_launch_timer -= delta
		if _launch_timer <= 0.0:
			_launch_timer = LAUNCH_INTERVAL
			summon_requested.emit(LAUNCH_COUNT, global_position + Vector2(0, 30.0))
