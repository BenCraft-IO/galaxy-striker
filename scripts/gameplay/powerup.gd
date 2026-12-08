extends Area2D
class_name Powerup
## Power-up drop — sprite integration (2026-12-08).
## Enemies drop these on death (Main._on_enemy_destroyed rolls the
## chance: 10% drone, 12% weaver, 20% gunner, 100% boss). They drift
## down, bob gently, and are collected on player contact (layer 6
## "Powerup", mask 1 "Player"). Seven types:
##   HEAL   — +1 life (or +100 score when already at max lives)
##   SHIELD — +1 shield charge (max 3)
##   COIN   — +50 coins
##   GEM    — +100 XP
##   STAR   — +250 score
##   MAGNET — +150 coins (the magnet "pulls in" a coin bonus)
##   RAPID  — rapid fire for 8 s (fire interval x0.55)
## Collection plays AudioManager.play_pickup() (which had no caller
## before this system) and a small cyan impact ring.

enum Type { HEAL, SHIELD, COIN, GEM, STAR, MAGNET, RAPID }

const TEXTURES: Dictionary = {
	Type.HEAL: preload("res://assets/powerups/powerup_heal.png"),
	Type.SHIELD: preload("res://assets/powerups/powerup_shield.png"),
	Type.COIN: preload("res://assets/powerups/powerup_coin.png"),
	Type.GEM: preload("res://assets/powerups/powerup_gem.png"),
	Type.STAR: preload("res://assets/powerups/powerup_star.png"),
	Type.MAGNET: preload("res://assets/powerups/powerup_magnet.png"),
	Type.RAPID: preload("res://assets/powerups/powerup_rapid.png"),
}
const TYPE_COUNT: int = 7
const FALL_SPEED: float = 70.0
const BOB_AMPLITUDE: float = 6.0
const BOB_FREQUENCY: float = 3.0
const RAPID_DURATION: float = 8.0
const COIN_VALUE: int = 50
const GEM_XP: int = 100
const STAR_SCORE: int = 250
const MAGNET_COINS: int = 150
const FULL_LIFE_SCORE: int = 100

var type: int = Type.COIN
var _age: float = 0.0
var _spawn_y: float = 0.0
var _pool: ObjectPool = null

@onready var sprite: Sprite2D = $Sprite


func _ready() -> void:
	area_entered.connect(_on_area_entered)


## Pool contract (see ObjectPool): the pool calls this on every
## instance it creates so the power-up knows where to return itself.
func set_pool(pool: ObjectPool) -> void:
	_pool = pool


## Pool contract: (re)activate a pooled instance. Same arguments as
## setup(), plus visibility/processing so a released instance restarts.
func launch(powerup_type: int, spawn_position: Vector2) -> void:
	setup(powerup_type, spawn_position)
	visible = true
	set_process(true)
	set_deferred("monitoring", true)
	set_deferred("monitorable", true)


## Pool contract: hand this instance back to the pool (called by the
## pool itself on release and by _process / _on_area_entered).
## A standalone instance (no pool) frees itself instead.
func deactivate() -> void:
	if _pool != null:
		_pool.release_object(self)
	else:
		queue_free()


func setup(powerup_type: int, spawn_position: Vector2) -> void:
	type = powerup_type
	global_position = spawn_position
	_spawn_y = spawn_position.y
	sprite.texture = TEXTURES.get(type, TEXTURES[Type.COIN]) as Texture2D


func _process(delta: float) -> void:
	_age += delta
	global_position.y += FALL_SPEED * delta
	# Gentle bob around the falling path + a slow pulse.
	sprite.position.y = sin(_age * BOB_FREQUENCY) * BOB_AMPLITUDE
	var pulse := 1.0 + 0.06 * sin(_age * 5.0)
	sprite.scale = Vector2(pulse, pulse)
	# Bug fix 2026-12-08: despawn past the bottom of the VISIBLE world
	# rect, not the window height in pixels (same wrong-space bug as
	# the enemies — power-ups fell invisibly below the screen).
	if global_position.y > ViewportUtil.visible_world_rect(get_viewport()).end.y + 40.0:
		deactivate()


func _on_area_entered(area: Area2D) -> void:
	var player := area as PlayerShip
	if player == null:
		return
	_apply_effect(player)
	AudioManager.play_pickup()
	var main := get_tree().current_scene
	if main != null and main.has_method("_spawn_impact"):
		main._spawn_impact(global_position, Color(0.35, 0.9, 1.0), 30.0, 0.2)
		# A11 (2026-12-08): collection burst — a bigger gold ring +
		# flash on top of the cyan ring, so the pickup reads at a
		# glance instead of only as a sound.
		main._spawn_impact(global_position, Color(1.0, 0.85, 0.3), 55.0, 0.28)
	deactivate()


func _apply_effect(player: PlayerShip) -> void:
	match type:
		Type.HEAL:
			if not player.add_life():
				GameManager.add_score(FULL_LIFE_SCORE)
		Type.SHIELD:
			player.add_shield_charge()
		Type.COIN:
			GameManager.add_coins(COIN_VALUE)
		Type.GEM:
			GameManager.add_xp(GEM_XP)
		Type.STAR:
			GameManager.add_score(STAR_SCORE)
		Type.MAGNET:
			GameManager.add_coins(MAGNET_COINS)
		Type.RAPID:
			player.grant_rapid_fire(RAPID_DURATION)
