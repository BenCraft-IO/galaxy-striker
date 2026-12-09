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
## Enemy Fleet (2026-12-09): drone summons. Carriers launch drones and
## some bosses summon them — requested on this signal so Main can
## route them through the spawner hook (spawner.spawn_drones_at).
## Enemies never spawn other enemies directly.
signal summon_requested(count: int, at_position: Vector2)

## A11 (2026-12-08): engine flame — the existing orange flame texture,
## flickering above the hull (enemies fly downward, so the exhaust
## trails behind them at the top). One small Sprite2D per enemy, no
## new animation frames invented.
const FLAME_TEXTURE: Texture2D = preload("res://assets/explosions/flame_orange.png")
const FLAME_BASE_SCALE: Vector2 = Vector2(0.45, 0.45)
const FLAME_BOSS_SCALE: Vector2 = Vector2(0.85, 0.85)
const FLAME_FLICKER_INTERVAL: float = 0.06

@export var max_hp: int = 1
@export var score_value: int = 100
@export var move_speed: float = 110.0

var hp: int = 1
var _dead: bool = false
var _flash_timer: float = 0.0
var _age: float = 0.0
var flame: Sprite2D = null
var _flame_base_scale: Vector2 = FLAME_BASE_SCALE
var _flame_timer: float = 0.0

@onready var visual: Node2D = $Visual


func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp
	_fit_collision_to_sprite()
	_add_engine_flame()


## A11: engine flame above the hull. The flame texture's tip points
## up and its base sits at the hull's top edge, so the exhaust reads
## as trailing behind the descending ship. Drawn behind the ship
## sprite (z_index -1) so the hull overlaps the flame's base.
func _add_engine_flame() -> void:
	var ship_sprite := visual.get_node_or_null("ShipSprite") as Sprite2D
	if ship_sprite == null or ship_sprite.texture == null:
		return
	_flame_base_scale = FLAME_BOSS_SCALE if self is Boss else FLAME_BASE_SCALE
	flame = Sprite2D.new()
	flame.name = "EngineFlame"
	flame.texture = FLAME_TEXTURE
	flame.z_index = -1
	flame.scale = _flame_base_scale
	var tex := ship_sprite.texture
	var half_y := float(tex.get_height()) * 0.5 * ship_sprite.scale.y
	# Centre the flame just above the hull top: its base (bottom edge)
	# overlaps the hull by ~10 px, the tip points up away from the ship.
	flame.position = Vector2(0, -(half_y + 6.0))
	visual.add_child(flame)


## P0 (2026-12-08, Ben's v3 playtest: "shots hit but the enemy doesn't
## die"): the scene collision circles were sized to the hull CORE, not
## the sprite — drone 18 vs a 48 px wide sprite, gunner 26 vs 73 px,
## boss 72 vs 202 px — so bullets could visibly strike a wingtip or
## gun pod without registering a hit. The radius now follows the ship
## sprite's on-screen half-extent. Same duplicate-the-shape pattern
## as Asteroid._set_collision_radius: the .tscn sub-resource is shared
## by every instance of the scene, so it is duplicated before resizing.
## The boss is capped at 85: it is a wide capital ship, and a circle
## big enough to cover its wingtips (101) would balloon past the hull
## top and bottom.
func _fit_collision_to_sprite() -> void:
	var ship_sprite := visual.get_node_or_null("ShipSprite") as Sprite2D
	if ship_sprite == null or ship_sprite.texture == null:
		return
	var tex := ship_sprite.texture
	var half := Vector2(float(tex.get_width()), float(tex.get_height())) * 0.5 * ship_sprite.scale
	var radius := maxf(half.x, half.y)
	if self is Boss:
		radius = minf(radius, 85.0)
	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col == null or col.shape == null:
		return
	var shape := col.shape.duplicate() as CircleShape2D
	if shape == null:
		return
	shape.radius = radius
	col.shape = shape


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
	# A11: engine-flame flicker — random scale/alpha around the base
	# (same feel as the player's flame, smaller and orange).
	if flame != null and not _dead:
		_flame_timer += delta
		if _flame_timer >= FLAME_FLICKER_INTERVAL:
			_flame_timer = 0.0
			flame.scale = _flame_base_scale * Vector2(randf_range(0.9, 1.1), randf_range(0.8, 1.3))
			flame.modulate = Color(1.0, 1.0, 1.0, randf_range(0.7, 1.0))


func _move(delta: float) -> void:
	# Default: drift straight down. Subclasses override for their patterns.
	global_position.y += move_speed * delta


func _die() -> void:
	_dead = true
	GameManager.add_score(score_value)
	destroyed.emit(self)
	queue_free()
