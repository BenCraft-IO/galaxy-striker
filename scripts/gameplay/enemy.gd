extends Area2D
class_name EnemyBase
## Shared base for Phase 4 enemies (Drone / Weaver / Gunner) and the Boss.
## Collision layer 2 ("Enemy") for the three enemies, layer 7 ("Boss") for
## the boss — set in each .tscn. Mask 0: enemies never detect anything
## themselves; the player handles contact damage via its own area_entered,
## and player bullets damage via take_hit.
##
## Damage contract (from Phase 3): targets implement
## take_hit(damage, hit_position) and must NOT self-handle bullet collisions
## in area_entered — the player bullet calls take_hit, so double handling
## would double damage.
## Enemies never touch the projectile pools: Gunner/Boss request shots via
## the shoot_requested signal, routed through Main to the enemy-bullet pool.

signal destroyed(enemy: EnemyBase)
## Bug fix 2026-12-08: emitted when the enemy drifts off the bottom of
## the screen instead of being killed. The spawner erases it from its
## active list on this signal — the old code just queue_free'd it, so a
## single escaped enemy kept _active_enemies non-empty forever and the
## wave could never clear (destroyed would be wrong here: it awards
## score, explosions and power-up drops for a kill that never happened).
signal escaped(enemy: EnemyBase)
signal shoot_requested(position: Vector2, direction: Vector2, speed: float)
## Sprite integration: missiles (the orange atlas rocket) are requested
## on a separate signal so Main can route them to the enemy-bullet
## pool as Kind.MISSILE. Gunners fire one every 3rd shot; the Boss's
## aimed spread is all missiles.
signal missile_requested(position: Vector2, direction: Vector2, speed: float)

@export var max_hp: int = 1
@export var score_value: int = 100
@export var move_speed: float = 110.0

var hp: int = 1
var _dead: bool = false
var _flash_timer: float = 0.0
var _age: float = 0.0

@onready var visual: Node2D = $Visual


func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp


func take_hit(damage: int, hit_position: Vector2) -> void:
	if _dead:
		return
	hp -= damage
	_flash_timer = 0.09
	if hp <= 0:
		_die()


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_age += delta
	_move(delta)
	# Bug fix 2026-12-08: the despawn line is the bottom of the VISIBLE
	# world rect, not the window height in pixels (get_viewport_rect()
	# is window pixels — on Ben's 2:1 phone that is 1024, so enemies
	# drifted 300+ px invisibly below the screen before despawning).
	# Escaped enemies tell the spawner via `escaped` so the wave can
	# still clear (see the signal note above).
	if global_position.y > ViewportUtil.visible_world_rect(get_viewport()).end.y + 80.0:
		_dead = true
		escaped.emit(self)
		queue_free()


func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			modulate = Color.WHITE
		else:
			modulate = Color(3.0, 3.0, 3.0)


func _move(delta: float) -> void:
	# Default: drift straight down. Subclasses override for their patterns.
	global_position.y += move_speed * delta


func _die() -> void:
	_dead = true
	GameManager.add_score(score_value)
	destroyed.emit(self)
	queue_free()
