extends Area2D
class_name PlayerShip
## Player spacecraft — Phase 2, sprite-integrated 2026-12-08.
## Sprite ship (atlas 2, per selected ship id) + animated engine-flame
## sprite; Area2D on collision layer 1 (Player), mask layers
## 2/4/5/6/7 (Enemy, Enemy Bullet, Asteroid, Powerup, Boss).
## Movement: keyboard (input actions) + the floating virtual joystick
## (touch anywhere on the playfield; drag sets the direction, hold to
## keep flying). Shooting is wired to the Phase 3 projectile pool
## (shoot_requested signal); the special is the Phase 3 nova bomb
## (special_requested signal). Rapid-fire power-up temporarily shortens
## the fire interval (grant_rapid_fire).

signal shoot_requested(muzzle_position: Vector2)
signal special_requested
signal player_died
signal hit_taken(lives_left: int)

const SPEED_BASE: float = 640.0
const ACCEL: float = 3400.0
const DECEL: float = 3800.0
const BANK_ANGLE: float = 0.28
const FIRE_INTERVAL_BASE: float = 0.15
const INVULN_TIME: float = 2.0
const SHIELD_INVULN_TIME: float = 0.8
const SPAWN_GRACE: float = 1.0
const MARGIN: float = 36.0
const MAX_SHIELD_CHARGES: int = 3
const RAPID_FIRE_MULTIPLIER: float = 0.55
# Ship id (data/ships.json) -> atlas sprite. Widths are normalised in
# _apply_ship_sprite so every ship reads the same size on screen
# (collision radius 26 is unchanged). player_small.png is the spare.
const SHIP_SPRITES: Dictionary = {
	"striker_mk1": "res://assets/ships/player/player_hero.png",
	"viper_mk2": "res://assets/ships/player/player_anim_a.png",
	"nebula_hawk": "res://assets/ships/player/player_alt.png",
	"solaris_prime": "res://assets/ships/player/player_anim_b.png",
}
const SHIP_TARGET_WIDTH: float = 72.0
const FLAME_BASE_SCALE: Vector2 = Vector2(0.55, 0.55)

var joystick: VirtualJoystick = null
var velocity: Vector2 = Vector2.ZERO
var debug_input_vector: Vector2 = Vector2.ZERO  # smoke-test only
# Loadout values (Phase 7): set from ProgressionManager on every
# reset_player, so purchases apply on the next run.
var speed: float = SPEED_BASE
var fire_interval: float = FIRE_INTERVAL_BASE
var shield_charges: int = 0

var _dead: bool = false
var _respawning: bool = false
var _spawn_pos: Vector2 = Vector2.ZERO
var _invuln_timer: float = 0.0
var _blink_accum: float = 0.0
var _shoot_cooldown: float = 0.0
var _rapid_timer: float = 0.0

@onready var visual: Node2D = $Visual
@onready var ship_sprite: Sprite2D = $Visual/ShipSprite
@onready var flame: Sprite2D = $Visual/Flame
@onready var shield_ring: ShieldRing = $Visual/ShieldRing

var _flame_timer: float = 0.0
var _flame_thrust: float = 0.0  # A11: smoothed 0..1 throttle for the flame


func _ready() -> void:
	add_to_group("player")
	area_entered.connect(_on_area_entered)
	shield_ring.set_shield_active(false)


func reset_player(spawn_pos: Vector2) -> void:
	global_position = spawn_pos
	_spawn_pos = spawn_pos
	velocity = Vector2.ZERO
	_dead = false
	_respawning = false
	visible = true
	visual.visible = true
	visual.rotation = 0.0
	set_deferred("monitoring", true)
	set_physics_process(true)
	set_process(true)
	_invuln_timer = SPAWN_GRACE
	_blink_accum = 0.0
	_shoot_cooldown = 0.0
	_apply_loadout()


## Phase 7 loadout: ship speed (selected ship + engine_boost), fire
## interval (fire_rate), shield charges (shield_capacity). Called on
## every run start so purchases apply on the next run.
func _apply_loadout() -> void:
	speed = ProgressionManager.get_ship_speed()
	fire_interval = ProgressionManager.get_fire_interval()
	shield_charges = ProgressionManager.get_shield_charges()
	set_shield(shield_charges > 0)
	_apply_ship_sprite()


## Sprite integration: swap the ship sprite for the selected ship and
## normalise its on-screen width; the sprite's baked-in engine flame
## sits at its bottom, so the animated flame sprite is re-anchored
## just below the hull and the hull is centred on the collision circle.
func _apply_ship_sprite() -> void:
	var ship_id := ProgressionManager.get_selected_ship_id()
	var path := str(SHIP_SPRITES.get(ship_id, SHIP_SPRITES["striker_mk1"]))
	var tex := load(path) as Texture2D
	if tex == null:
		return
	ship_sprite.texture = tex
	var s := SHIP_TARGET_WIDTH / maxf(1.0, float(tex.get_width()))
	ship_sprite.scale = Vector2(s, s)
	# Hull centre sits ~10% of the image height above the image centre
	# (the bottom ~20% is the baked-in flame).
	ship_sprite.position = Vector2(0, -0.10 * float(tex.get_height()) * s)
	# Animated flame: top at the hull bottom (~80% of the image height),
	# centred on the flame sprite's own half-height.
	var hull_bottom := 0.30 * float(tex.get_height()) * s + ship_sprite.position.y
	flame.position = Vector2(0, hull_bottom + FLAME_BASE_SCALE.y * 39.0)
	flame.scale = FLAME_BASE_SCALE


## Power-up hooks (called by the Powerup on collection).
## Life cap is the single source of truth: GameManager.MAX_LIVES (5).
## The old PlayerShip-local MAX_LIVES (4) duplicate is gone.
func add_life() -> bool:
	if GameManager.lives >= GameManager.MAX_LIVES:
		return false
	GameManager.lives = mini(GameManager.MAX_LIVES, GameManager.lives + 1)
	GameManager.lives_changed.emit(GameManager.lives)
	return true


## Respawn (life system, 2026-12-08): Main calls this pair on a
## non-fatal life loss. begin_respawn hides/disables the ship while
## the respawn explosion plays; finish_respawn puts it back at the
## starting position with a full ~2 s of invulnerability (INVULN_TIME).
## Score, coins, XP and wave are untouched — only the ship resets.
func begin_respawn() -> void:
	_respawning = true
	visible = false
	set_deferred("monitoring", false)
	set_physics_process(false)


func finish_respawn() -> void:
	reset_player(_spawn_pos)
	_invuln_timer = INVULN_TIME
	_blink_accum = 0.0


func add_shield_charge() -> void:
	shield_charges = mini(MAX_SHIELD_CHARGES, shield_charges + 1)
	set_shield(true)


func grant_rapid_fire(duration: float) -> void:
	_rapid_timer = maxf(_rapid_timer, duration)


func is_rapid_fire() -> bool:
	return _rapid_timer > 0.0


func set_shield(active: bool) -> void:
	shield_ring.set_shield_active(active)


func take_hit() -> void:
	if _dead or _respawning or _invuln_timer > 0.0:
		return
	if GameManager.state != GameManager.State.PLAYING:
		return
	# Phase 7 shield: a charge absorbs the hit entirely — no life lost.
	if shield_charges > 0:
		shield_charges -= 1
		set_shield(shield_charges > 0)
		_invuln_timer = SHIELD_INVULN_TIME
		_blink_accum = 0.0
		AudioManager.play_hit()
		GameManager.vibrate(30)
		print("[Player] Shield absorbed a hit (%d charges left)." % shield_charges)
		return
	GameManager.lose_life()
	AudioManager.play_hit()
	GameManager.vibrate(80)
	hit_taken.emit(GameManager.lives)
	if GameManager.lives <= 0:
		_die()
	else:
		_invuln_timer = INVULN_TIME
		_blink_accum = 0.0


func debug_clear_invulnerability() -> void:
	_invuln_timer = 0.0
	visual.visible = true


## Life-system test hooks (smoke suite): is the ship currently
## invulnerable / mid-respawn? (The timers themselves stay private.)
func is_invulnerable() -> bool:
	return _invuln_timer > 0.0


func is_respawning() -> bool:
	return _respawning


func try_shoot() -> void:
	if _dead or GameManager.state != GameManager.State.PLAYING:
		return
	if _shoot_cooldown > 0.0:
		return
	# Rapid-fire power-up shortens the interval while it lasts.
	_shoot_cooldown = fire_interval * (RAPID_FIRE_MULTIPLIER if _rapid_timer > 0.0 else 1.0)
	shoot_requested.emit(global_position + Vector2(0, -36))


func try_special() -> void:
	if _dead or GameManager.state != GameManager.State.PLAYING:
		return
	special_requested.emit()


func _physics_process(delta: float) -> void:
	if _dead or _respawning:
		return
	_shoot_cooldown = maxf(0.0, _shoot_cooldown - delta)
	_rapid_timer = maxf(0.0, _rapid_timer - delta)
	if GameManager.state != GameManager.State.PLAYING:
		# Frozen outside gameplay (menus, pause overlay, victory):
		# ease to a stop and skip input and shooting.
		velocity = velocity.move_toward(Vector2.ZERO, DECEL * delta)
		global_position += velocity * delta
		return
	# Movement comes from keyboard / floating joystick / debug vector
	# only. (The old position-chase touch drag was removed with the
	# floating-joystick change: it fought the joystick for the same
	# touch, and the joystick's held-drag direction is the scheme now.)
	# Control sensitivity (settings) scales the final move speed.
	var input_vec := _get_input_vector()
	var target_velocity := input_vec * speed * GameManager.control_sensitivity
	if input_vec.length() > 0.05:
		velocity = velocity.move_toward(target_velocity, ACCEL * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, DECEL * delta)
	global_position += velocity * delta
	_clamp_to_viewport()
	var target_rot := clampf(velocity.x / speed, -1.0, 1.0) * BANK_ANGLE
	visual.rotation = lerpf(visual.rotation, target_rot, minf(1.0, delta * 10.0))
	# Auto-fire (Phase 6, GameManager.auto_fire, default on): the ship
	# shoots on its own; holding shoot works the same either way.
	if GameManager.auto_fire or Input.is_action_pressed("shoot"):
		try_shoot()
	if Input.is_action_just_pressed("special"):
		try_special()


func _process(delta: float) -> void:
	if _dead or _respawning:
		return
	# Invulnerability blink.
	if _invuln_timer > 0.0:
		_invuln_timer -= delta
		_blink_accum += delta
		if _blink_accum >= 0.09:
			_blink_accum = 0.0
			visual.visible = not visual.visible
		if _invuln_timer <= 0.0:
			visual.visible = true
	# Engine flame flicker (sprite): scale around the base scale and
	# flicker the alpha — the sprite's own blue flame colour is kept.
	# A11: the old flicker was pure random. It now also answers the
	# throttle — a smoothed thrust factor (0 idle .. 1 full speed)
	# stretches the flame longer and brighter when the ship moves fast,
	# while the random element keeps the organic flicker.
	var thrust_target := clampf(velocity.length() / maxf(1.0, speed), 0.0, 1.0)
	_flame_thrust = lerpf(_flame_thrust, thrust_target, minf(1.0, delta * 6.0))
	_flame_timer += delta
	if _flame_timer >= 0.05:
		_flame_timer = 0.0
		var stretch := 0.7 + 0.55 * _flame_thrust
		flame.scale = FLAME_BASE_SCALE * Vector2(randf_range(0.9, 1.1), stretch * randf_range(0.9, 1.15))
		flame.modulate = Color(1.0, 1.0, 1.0, randf_range(0.7, 0.85) + 0.15 * _flame_thrust)


func _get_input_vector() -> Vector2:
	var kb := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if kb.length() > 0.05:
		return kb
	if joystick != null:
		var joy := joystick.get_output()
		if joy.length() > 0.05:
			return joy
	if debug_input_vector.length() > 0.05:
		return debug_input_vector
	return Vector2.ZERO


func _clamp_to_viewport() -> void:
	# Bug fix 2026-12-08 (Ben's playtest: the ship flew off the screen
	# on his 2:1 phone): the visible WORLD rect is centred on the
	# GameCamera, not anchored at (0, 0) — clamping against
	# get_visible_rect().size alone let the ship reach x=1404 while
	# the right edge of the screen is at x=1360 on a 2:1 display.
	# ViewportUtil accounts for the camera centre at every aspect.
	var rect := ViewportUtil.visible_world_rect(get_viewport())
	global_position.x = clampf(global_position.x, rect.position.x + MARGIN, rect.end.x - MARGIN)
	global_position.y = clampf(global_position.y, rect.position.y + MARGIN, rect.end.y - MARGIN)


func _on_area_entered(area: Area2D) -> void:
	# Layers: 2 Enemy, 4 Enemy Bullet, 5 Asteroid, 7 Boss.
	# Layer 6 (Powerup) is collected in Phase 7; ignore it here.
	if (area.collision_layer & (2 | 8 | 16 | 64)) != 0:
		take_hit()
		# P0 (2026-12-08, Ben's v3 playtest: "ships collide but nothing
		# happens"): a collision used to hurt ONLY the player — the
		# rammed enemy flew on unharmed, so a ram read as having no
		# effect at all. A collision is two-sided now: normal enemies
		# and asteroids are destroyed on impact (kamikaze — the
		# normal score / explosion / drop path runs through take_hit),
		# and the boss takes a small dent instead of dying to a ram.
		# Enemy bullets (layer 8) are not EnemyBase/Asteroid, so they
		# are unaffected by this branch.
		if area is EnemyBase:
			if area is Boss:
				(area as Boss).take_hit(2, global_position)
			else:
				(area as EnemyBase).take_hit(999, global_position)
		elif area is Asteroid:
			(area as Asteroid).take_hit(999, global_position)


func _die() -> void:
	_dead = true
	set_deferred("monitoring", false)
	set_physics_process(false)
	visible = false
	player_died.emit()
	print("[Player] Ship destroyed.")
