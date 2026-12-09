extends Area2D
class_name Asteroid
## Real asteroids — Phase 4. Replaces the Phase 3 TargetDummy (same role:
## the bullet-provable target) with varied sizes, speeds and tumbling.
## Layer 5 ("Asteroid"), mask 0. HP/score/speed scale with size; every
## asteroid drifts down with a slight horizontal drift and spins.
## Sprite integration (2026-12-08): a per-size atlas rock sprite
## (small/medium/large) replaces the drawn polygons; the Visual scale
## and collision radius still come from the size, and the rock tumbles
## via visual.rotation as before.
##
## Damage contract (from Phase 3): targets implement
## take_hit(damage, hit_position) and must NOT self-handle bullet
## collisions in area_entered — the player bullet calls take_hit.

signal destroyed(asteroid: Asteroid)
signal escaped(asteroid: Asteroid)

enum Size { SMALL, MEDIUM, LARGE }

const SCORE_SMALL: int = 25
const SCORE_MEDIUM: int = 50
const SCORE_LARGE: int = 100
## Enemy Database (2026-12-09, Job 2) reads these — the setup()
## values below use the same constants, so the database and the
## game can never disagree about asteroid stats.
const HP_SMALL: int = 1
const HP_MEDIUM: int = 3
const HP_LARGE: int = 5
const SPEED_SMALL: float = 95.0
const SPEED_MEDIUM: float = 55.0
const SPEED_LARGE: float = 35.0

const ROCK_TEXTURES: Dictionary = {
	Size.SMALL: preload("res://assets/asteroids/asteroid_small.png"),
	Size.MEDIUM: preload("res://assets/asteroids/asteroid_med.png"),
	Size.LARGE: preload("res://assets/asteroids/asteroid_large.png"),
}

var hp: int = 3
var score_value: int = SCORE_MEDIUM
var size_category: int = Size.MEDIUM

var _dead: bool = false
var _flash_timer: float = 0.0
var _drift_speed: float = 55.0
var _h_drift: float = 0.0
var _spin_speed: float = 0.5
var _base_scale: Vector2 = Vector2.ONE

@onready var visual: Node2D = $Visual
@onready var rock_sprite: Sprite2D = $Visual/RockSprite
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	# Bug fix 2026-12-08: the nova bomb finds its targets through the
	# "asteroids" group (like enemies through "enemies").
	add_to_group("asteroids")


func setup(size: int, h_drift: float = NAN) -> void:
	size_category = size
	rock_sprite.texture = ROCK_TEXTURES.get(size, ROCK_TEXTURES[Size.MEDIUM]) as Texture2D
	match size:
		Size.SMALL:
			hp = HP_SMALL
			score_value = SCORE_SMALL
			_drift_speed = SPEED_SMALL
			_spin_speed = randf_range(0.6, 0.9) * (1.0 if randf() > 0.5 else -1.0)
			visual.scale = Vector2(0.6, 0.6)
			_set_collision_radius(18.0)
		Size.LARGE:
			hp = HP_LARGE
			score_value = SCORE_LARGE
			_drift_speed = SPEED_LARGE
			_spin_speed = randf_range(0.2, 0.35) * (1.0 if randf() > 0.5 else -1.0)
			visual.scale = Vector2(1.6, 1.6)
			_set_collision_radius(48.0)
		_:
			hp = HP_MEDIUM
			score_value = SCORE_MEDIUM
			_drift_speed = SPEED_MEDIUM
			_spin_speed = randf_range(0.35, 0.6) * (1.0 if randf() > 0.5 else -1.0)
			visual.scale = Vector2.ONE
			_set_collision_radius(30.0)
	if is_nan(h_drift):
		_h_drift = randf_range(-35.0, 35.0)
	else:
		_h_drift = h_drift
	# Phase 5: difficulty HP multiplier (wave scaling does not apply to
	# asteroids — they are environmental hazards, not wave enemies).
	hp = maxi(1, int(round(hp * GameManager.get_enemy_hp_multiplier())))
	if randf() > 0.5:
		visual.scale.x *= -1.0
	_base_scale = visual.scale
	visual.rotation = randf() * TAU


func _set_collision_radius(radius: float) -> void:
	# Duplicate the shape: the .tscn sub-resource is shared by every
	# instance of this scene, so resizing it in place would resize all.
	var shape := collision_shape.shape.duplicate() as CircleShape2D
	shape.radius = radius
	collision_shape.shape = shape


func take_hit(damage: int, hit_position: Vector2) -> void:
	if _dead:
		return
	hp -= damage
	_flash_timer = 0.09
	visual.scale = _base_scale * 1.12
	modulate = Color(3.0, 3.0, 3.0)
	if hp <= 0:
		_die()


func _physics_process(delta: float) -> void:
	if _dead:
		return
	global_position.y += _drift_speed * delta
	global_position.x += _h_drift * delta
	visual.rotation += _spin_speed * delta
	# Bug fix 2026-12-08: despawn at the bottom of the VISIBLE world
	# rect, not the window height in pixels (same wrong-space bug as
	# the enemies — asteroids lingered invisibly below the screen).
	if global_position.y > ViewportUtil.visible_world_rect(get_viewport()).end.y + 80.0:
		_dead = true
		escaped.emit(self)
		queue_free()


func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			visual.scale = _base_scale
			modulate = Color.WHITE


func _die() -> void:
	_dead = true
	GameManager.add_score(score_value)
	destroyed.emit(self)
	queue_free()
