extends Area2D
class_name HomingMissile
## Missile Strike (2026-12-09, ROCKET power-up): one homing missile
## per pickup, fired on collection — NOT a player ability, so there
## is no cooldown to track; the pickup itself is the cost.
## Flies on the player-bullet layer (4, mask 2/5/7 Enemy/Asteroid/
## Boss) so it damages through the SAME take_hit contract as the
## player's bolts (Phase 3/4): no second damage path. Steers toward
## the nearest live enemy or asteroid every frame (turn rate capped,
## so it visibly curves instead of snapping), 10 damage on impact —
## enough for any normal enemy, a 10-dent on a boss, never a boss
## kill by itself. Standalone (queue_free on hit/expiry), not pooled:
## at most one flies per pickup, so a pool would buy nothing.
## Visual: Ben's rocket icon (assets/powerups/sheet/rocket.png) with
## an orange impact burst from Main._spawn_impact.
## The scene keeps monitoring AND monitorable off: the missile is
## added during a physics flush (power-up collection), and an Area2D
## that enters the tree with monitorable on trips "can't change this
## state while flushing queries". launch() turns them on deferred.

const SPEED: float = 520.0
## Max turn rate: a target 90° off the nose takes ~0.26 s to line up
## — a visible curve, not a teleport.
const TURN_RATE: float = 6.0
const DAMAGE: int = 10
const MAX_LIFETIME: float = 3.0
const ROCKET_TEXTURE: Texture2D = preload("res://assets/powerups/sheet/rocket.png")

var direction: Vector2 = Vector2.UP
var _age: float = 0.0
var _target: Node2D = null

@onready var missile_sprite: Sprite2D = $MissileSprite


func _ready() -> void:
	add_to_group("homing_missiles")
	area_entered.connect(_on_area_entered)
	_deactivate_self()


func launch(origin: Vector2) -> void:
	global_position = origin
	direction = Vector2.UP
	_age = 0.0
	_target = null
	visible = true
	set_process(true)
	set_physics_process(true)
	set_deferred("monitoring", true)
	set_deferred("monitorable", true)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age > MAX_LIFETIME:
		queue_free()
		return
	# Re-acquire every frame: the nearest target may die or leave,
	# and a new closer one may appear — the missile always chases
	# the nearest live enemy or asteroid.
	_target = _nearest_target()
	if _target != null and is_instance_valid(_target):
		var desired := (_target.global_position - global_position).normalized()
		var turn := clampf(direction.angle_to(desired), -TURN_RATE * delta, TURN_RATE * delta)
		direction = direction.rotated(turn)
	global_position += direction * SPEED * delta
	# The rocket icon's nose points up-right (-45°), so the sprite
	# needs +45° to sit on the travel direction.
	if missile_sprite != null:
		missile_sprite.rotation = direction.angle() + PI * 0.25
	var rect := ViewportUtil.visible_world_rect(get_viewport()).grow(80.0)
	if not rect.has_point(global_position):
		queue_free()


func _nearest_target() -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for group in ["enemies", "asteroids"]:
		for node in get_tree().get_nodes_in_group(group):
			var target := node as Node2D
			if target == null or not is_instance_valid(target):
				continue
			# Dead enemies/asteroids stay in the group until freed;
			# never chase a corpse.
			if bool(target.get("_dead")):
				continue
			var d := global_position.distance_squared_to(target.global_position)
			if d < best_d:
				best_d = d
				best = target
	return best


func _deactivate_self() -> void:
	visible = false
	set_process(false)
	set_physics_process(false)
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	position = Vector2(-9999.0, -9999.0)


func _on_area_entered(area: Area2D) -> void:
	var main := get_tree().current_scene
	if main != null and main.has_method("_spawn_impact"):
		main._spawn_impact(global_position, Color(1.0, 0.6, 0.2), 40.0, 0.3)
	AudioManager.play_explosion()
	if area.has_method("take_hit"):
		area.take_hit(DAMAGE, global_position)
		if main != null and main.has_method("spawn_damage_number"):
			main.spawn_damage_number(DAMAGE, global_position)
	queue_free()
