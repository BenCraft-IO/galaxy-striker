extends Area2D
class_name EnemyBullet
## Enemy projectile — Phase 3.
## Glowing magenta orb on collision layer 4 ("Enemy Bullet"), mask 1 (Player).
## Pooled via ObjectPool. Damage is handled by the player's own area_entered
## wiring (PlayerShip._on_area_entered calls take_hit()) — this bullet only
## bursts with an impact effect and returns to the pool on contact, so a hit
## can never double-count a life.

const DEFAULT_SPEED: float = 320.0
const MARGIN: float = 80.0

var direction: Vector2 = Vector2.DOWN
var speed: float = DEFAULT_SPEED
var _pool: ObjectPool = null
var _pulse: float = 0.0


func _ready() -> void:
	area_entered.connect(_on_area_entered)
	_deactivate_self()


func set_pool(pool: ObjectPool) -> void:
	_pool = pool


func launch(spawn_position: Vector2, travel_direction: Vector2, launch_speed: float = DEFAULT_SPEED) -> void:
	global_position = spawn_position
	direction = travel_direction.normalized()
	speed = launch_speed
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


func _process(delta: float) -> void:
	_pulse += delta
	queue_redraw()


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	var size := get_viewport_rect().size
	if global_position.x < -MARGIN or global_position.x > size.x + MARGIN or global_position.y < -MARGIN or global_position.y > size.y + MARGIN:
		deactivate()


func _draw() -> void:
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
