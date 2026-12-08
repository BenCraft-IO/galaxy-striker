extends Area2D
class_name PlayerBullet
## Player projectile — Phase 3.
## Neon bolt (cyan core, violet glow) on collision layer 3 ("Player Bullet"),
## mask 2/5/7 (Enemy/Asteroid/Boss). Pooled via ObjectPool: launch() activates,
## deactivate() returns it to the pool. On hit it spawns an impact effect and
## calls the target's take_hit(damage, hit_position) — the shared damage
## contract (Phase 4 enemies/asteroids/bosses implement take_hit and must NOT
## self-handle bullet collisions in area_entered; double handling would
## double damage).

const SPEED: float = 720.0

var direction: Vector2 = Vector2.UP
# Phase 7: damage is set by Main at launch from
# ProgressionManager.get_weapon_damage() (1 base + laser_damage levels
# + selected-ship firepower bonus). Defaults to 1 when spawned directly.
var damage: int = 1
var _pool: ObjectPool = null


func _ready() -> void:
	area_entered.connect(_on_area_entered)
	_deactivate_self()


func set_pool(pool: ObjectPool) -> void:
	_pool = pool


func launch(muzzle_position: Vector2) -> void:
	global_position = muzzle_position
	direction = Vector2.UP
	visible = true
	set_process(true)
	set_physics_process(true)
	set_deferred("monitoring", true)
	set_deferred("monitorable", true)


func deactivate() -> void:
	_deactivate_self()
	if _pool != null:
		_pool.release_object(self)


func _deactivate_self() -> void:
	visible = false
	set_process(false)
	set_physics_process(false)
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	position = Vector2(-9999.0, -9999.0)


func _physics_process(delta: float) -> void:
	global_position += direction * SPEED * delta
	# Bug fix 2026-12-08: despawn past the TOP of the visible world
	# rect (the old fixed -48 assumed the screen top was y=0 — in
	# portrait the visible top is far above that, so bolts vanished
	# while still on screen).
	if global_position.y < ViewportUtil.visible_world_rect(get_viewport()).position.y - 48.0:
		deactivate()


func _on_area_entered(area: Area2D) -> void:
	# Impact feedback first, then damage through the shared contract.
	var main := get_tree().current_scene
	if main != null and main.has_method("_spawn_impact"):
		main._spawn_impact(global_position, Color(0.35, 0.9, 1.0), 22.0, 0.18)
	if area.has_method("take_hit"):
		area.take_hit(damage, global_position)
		# Settings wiring: floating damage number at the hit point
		# (a no-op while the setting is off).
		if main != null and main.has_method("spawn_damage_number"):
			main.spawn_damage_number(damage, global_position)
	deactivate()
