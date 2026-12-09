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
## Carrier hull variants (Ben's sheet, 2026-12-09): the sheet has
## three carrier hulls but the game only used carrier_01. Vary the
## hull per spawn (cosmetic only — same HP/speed/behaviour, same
## launches). Set before super._ready() so the collision fits the
## chosen sprite. The smoke fleet test accepts any of the three.
const CARRIER_SPRITES: Array[String] = [
	"res://assets/enemies/carriers/carrier_01.png",
	"res://assets/enemies/carriers/carrier_02.png",
	"res://assets/enemies/carriers/carrier_03.png",
]

var _launch_timer: float = FIRST_LAUNCH_DELAY


func _ready() -> void:
	var sprite := get_node_or_null("Visual/ShipSprite") as Sprite2D
	if sprite != null:
		var tex := load(CARRIER_SPRITES[randi() % CARRIER_SPRITES.size()]) as Texture2D
		if tex != null:
			sprite.texture = tex
	super._ready()


func _move(delta: float) -> void:
	# Hold at the hover line instead of drifting down to the player.
	if global_position.y < HOVER_Y:
		super._move(delta)
	if global_position.y > 20.0:
		_launch_timer -= delta
		if _launch_timer <= 0.0:
			_launch_timer = LAUNCH_INTERVAL
			summon_requested.emit(LAUNCH_COUNT, global_position + Vector2(0, 30.0))
