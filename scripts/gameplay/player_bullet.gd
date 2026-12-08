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
const TRAIL_POINTS: int = 10
const TRAIL_SPACING: float = 10.0
const TRAIL_COLOR: Color = Color(0.35, 0.9, 1.0)

var direction: Vector2 = Vector2.UP
# Phase 7: damage is set by Main at launch from
# ProgressionManager.get_weapon_damage() (1 base + laser_damage levels
# + selected-ship firepower bonus). Defaults to 1 when spawned directly.
var damage: int = 1
var _pool: ObjectPool = null
# A11 (2026-12-08): fading trail — the last few muzzle-to-tail
# positions, drawn as tapering segments in _draw (no extra nodes).
var _trail: Array[Vector2] = []


func _ready() -> void:
	area_entered.connect(_on_area_entered)
	# P0 (2026-12-08): the bolt's collision rect (10x44) was smaller
	# than its visible sprite (13.5x60), so a bolt could visibly
	# overlap a target — tip first — without registering a hit. Match
	# the rect to the bright core of the sprite. Duplicated before
	# resizing (same shared-sub-resource rule as Asteroid).
	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col != null and col.shape is RectangleShape2D:
		var rect := (col.shape as RectangleShape2D).duplicate() as RectangleShape2D
		rect.size = Vector2(14.0, 56.0)
		col.shape = rect
	_deactivate_self()


func set_pool(pool: ObjectPool) -> void:
	_pool = pool


func launch(muzzle_position: Vector2) -> void:
	global_position = muzzle_position
	direction = Vector2.UP
	_trail.clear()
	_trail.append(global_position)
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
	_trail.clear()
	set_process(false)
	set_physics_process(false)
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	position = Vector2(-9999.0, -9999.0)


func _physics_process(delta: float) -> void:
	global_position += direction * SPEED * delta
	# Trail: record a point every ~10 px travelled (distance-based, so
	# the trail length is stable at any frame rate), oldest first.
	if _trail.is_empty() or global_position.distance_to(_trail[_trail.size() - 1]) >= TRAIL_SPACING:
		_trail.append(global_position)
		if _trail.size() > TRAIL_POINTS:
			_trail.remove_at(0)
	queue_redraw()
	# Bug fix 2026-12-08: despawn past the TOP of the visible world
	# rect (the old fixed -48 assumed the screen top was y=0 — in
	# portrait the visible top is far above that, so bolts vanished
	# while still on screen).
	if global_position.y < ViewportUtil.visible_world_rect(get_viewport()).position.y - 48.0:
		deactivate()


func _draw() -> void:
	# A11: fading trail behind the bolt — tapering cyan segments from
	# the newest point (at the muzzle, opaque) to the tail (transparent).
	# Points are stored oldest-first; the bolt head is at local origin.
	if _trail.size() < 2:
		return
	for i in range(1, _trail.size()):
		var t := float(i) / float(_trail.size() - 1)
		var a := to_local(_trail[i - 1])
		var b := to_local(_trail[i])
		var alpha := 0.55 * t
		var width := 1.0 + 4.0 * t
		draw_line(a, b, Color(TRAIL_COLOR.r, TRAIL_COLOR.g, TRAIL_COLOR.b, alpha), width, true)
		# Hot core on the newest half of the trail.
		if t > 0.5:
			draw_line(a, b, Color(1.0, 1.0, 1.0, 0.5 * (t - 0.5) * 2.0), 1.5, true)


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
