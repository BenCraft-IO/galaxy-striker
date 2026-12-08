extends Area2D
class_name EnemyBullet
## Enemy projectile — Phase 3, sprite-integrated 2026-12-08.
## Two kinds: ORB (the glowing purple atlas orb + the drawn magenta
## glow behind it) and MISSILE (the orange atlas rocket, nose along its
## travel direction — fired by Gunners every 3rd shot and by the Boss's
## aimed spread). Collision layer 8 ("Enemy Bullet"), mask 1 (Player).
## Pooled via ObjectPool. Damage is handled by the player's own area_entered
## wiring (PlayerShip._on_area_entered calls take_hit()) — this bullet only
## bursts with an impact effect and returns to the pool on contact, so a hit
## can never double-count a life.

enum Kind { ORB, MISSILE }

const DEFAULT_SPEED: float = 320.0
const MARGIN: float = 80.0
const ORB_BASE_SCALE: Vector2 = Vector2(0.7, 0.7)
const MISSILE_BASE_SCALE: Vector2 = Vector2(0.7, 0.7)
# A11 (2026-12-08): fading trail (same distance-based scheme as the
# player bolt — no extra nodes, drawn in _draw).
const TRAIL_POINTS: int = 8
const TRAIL_SPACING: float = 10.0
const ORB_TRAIL_COLOR: Color = Color(1.0, 0.25, 0.65)
const MISSILE_TRAIL_COLOR: Color = Color(1.0, 0.6, 0.2)

var direction: Vector2 = Vector2.DOWN
var speed: float = DEFAULT_SPEED
var kind: int = Kind.ORB
var _pool: ObjectPool = null
var _pulse: float = 0.0
var _trail: Array[Vector2] = []

@onready var orb_sprite: Sprite2D = $OrbSprite
@onready var missile_sprite: Sprite2D = $MissileSprite


func _ready() -> void:
	area_entered.connect(_on_area_entered)
	_deactivate_self()


func set_pool(pool: ObjectPool) -> void:
	_pool = pool


func set_kind(new_kind: int) -> void:
	kind = new_kind
	var is_missile := kind == Kind.MISSILE
	orb_sprite.visible = not is_missile
	missile_sprite.visible = is_missile
	if is_missile:
		# The missile sprite points up (-Y); rotate its nose onto the
		# travel direction.
		missile_sprite.rotation = direction.angle() + PI * 0.5
		missile_sprite.scale = MISSILE_BASE_SCALE
	else:
		orb_sprite.scale = ORB_BASE_SCALE
		missile_sprite.rotation = 0.0
	queue_redraw()


func launch(spawn_position: Vector2, travel_direction: Vector2, launch_speed: float = DEFAULT_SPEED) -> void:
	global_position = spawn_position
	direction = travel_direction.normalized()
	speed = launch_speed
	_trail.clear()
	_trail.append(global_position)
	# Pooled instances keep their last kind; reset to the orb unless
	# the spawner set a kind right after launch.
	set_kind(kind)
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


func _process(delta: float) -> void:
	_pulse += delta
	if kind == Kind.ORB:
		var pulse_scale := 1.0 + 0.08 * sin(_pulse * 10.0)
		orb_sprite.scale = ORB_BASE_SCALE * pulse_scale
	# A11: the trail redraws every frame for both kinds (the old code
	# only redrew orbs for the pulse).
	queue_redraw()


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	if _trail.is_empty() or global_position.distance_to(_trail[_trail.size() - 1]) >= TRAIL_SPACING:
		_trail.append(global_position)
		if _trail.size() > TRAIL_POINTS:
			_trail.remove_at(0)
	# Bug fix 2026-12-08: despawn outside the VISIBLE world rect, not
	# the window size in pixels (same wrong-space bug as the player
	# clamp — on Ben's 2:1 phone bullets flew ~700 px past the screen
	# edge before despawning).
	var rect := ViewportUtil.visible_world_rect(get_viewport()).grow(MARGIN)
	if not rect.has_point(global_position):
		deactivate()


func _draw() -> void:
	# A11: fading trail behind the projectile — magenta for orbs,
	# orange for missiles (tapering, newest = most opaque).
	if _trail.size() >= 2:
		var base := ORB_TRAIL_COLOR if kind == Kind.ORB else MISSILE_TRAIL_COLOR
		for i in range(1, _trail.size()):
			var t := float(i) / float(_trail.size() - 1)
			var a := to_local(_trail[i - 1])
			var b := to_local(_trail[i])
			draw_line(a, b, Color(base.r, base.g, base.b, 0.5 * t), 1.0 + 3.5 * t, true)
	# Orb only: a soft magenta halo behind the purple orb sprite.
	# Missiles carry their own flame in the sprite, so no drawn glow.
	if kind != Kind.ORB:
		return
	var pulse_scale := 1.0 + 0.08 * sin(_pulse * 10.0)
	draw_circle(Vector2.ZERO, 15.0 * pulse_scale, Color(1.0, 0.2, 0.6, 0.22))
	draw_circle(Vector2.ZERO, 10.0 * pulse_scale, Color(1.0, 0.25, 0.65, 0.6))
	draw_circle(Vector2.ZERO, 5.5 * pulse_scale, Color(1.0, 0.75, 0.9, 0.95))


func _on_area_entered(area: Area2D) -> void:
	# Damage is dealt by the player's own area_entered wiring; this bullet
	# just bursts with an impact effect and returns to the pool.
	if (area.collision_layer & 1) != 0:
		var main := get_tree().current_scene
		if main != null and main.has_method("_spawn_impact"):
			main._spawn_impact(global_position, Color(1.0, 0.25, 0.65), 26.0, 0.2)
		deactivate()
