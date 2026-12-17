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
## Multi-Shot (2026-12-09): gun levels 1–4, one firing position per
## level, whole-run (no timer). Muzzle x-offsets per level, in px
## from the ship centre — the ship is ~72 px wide, so the outer guns
## sit just inside the wingtips. All guns fire straight up on the
## same interval; each gun is its own projectile (no split damage).
const MAX_GUNS: int = 4
const GUN_OFFSETS: Array = [[0.0], [-16.0, 16.0], [-30.0, 0.0, 30.0], [-34.0, -12.0, 12.0, 34.0]]
# Ship id (data/ships.json) -> extracted sprite (ASSET_EXTRACTION_SHIPS.md:
# all 11 clean, all point UP, baked-in flames at the bottom). Widths are
# normalised in _apply_ship_sprite so every ship reads the same size on
# screen (collision radius 26 is unchanged). Old atlas-2 player sprites
# in assets/ships/player/ are kept as spares, not deleted.
const SHIP_SPRITES: Dictionary = {
	"aurora": "res://assets/ships/aurora/aurora.png",
	"vulcan": "res://assets/ships/vulcan/vulcan.png",
	"nyx": "res://assets/ships/nyx/nyx.png",
	"orion": "res://assets/ships/orion/orion.png",
	"zenith": "res://assets/ships/zenith/zenith.png",
	"celestia": "res://assets/ships/celestia/celestia.png",
	"nova": "res://assets/ships/nova/nova.png",
	"vega": "res://assets/ships/vega/vega.png",
	"lyra": "res://assets/ships/lyra/lyra.png",
	"astra": "res://assets/ships/astra/astra.png",
	"solis": "res://assets/ships/solis/solis.png",
}
const SHIP_TARGET_WIDTH: float = 72.0
## Aurora is wider than tall (279x178): at 72 px wide it would be only
## ~46 px tall, visibly shorter than the other five (~71-81 px). Its
## target width (90 px -> ~57 px tall) area-matches the rest instead:
## on-screen areas are aurora ~5160 px^2 vs vulcan ~5070, nyx/orion
## ~5800, zenith ~5230, celestia ~5180. Wingtips stay well inside the
## fixed 26 px collision radius.
const SHIP_TARGET_WIDTHS: Dictionary = {
	"aurora": 90.0,
	# 2026-12-17: five new ships area-matched (~5400 px^2) like aurora;
	# vega is tall/narrow, solis wide/short at the 72 px default.
	"nova": 70.0,
	"vega": 56.0,
	"lyra": 79.0,
	"astra": 76.0,
	"solis": 86.0,
}
## Baked-in engine-flame height in source px per ship (extraction
## report, hull-vs-flame split): aurora 23, vulcan 32, nyx 28, orion
## 31, zenith 41, celestia 44. Fractions run 0.116-0.180, all below the
## old fixed 20% assumption — _apply_ship_sprite uses these per ship.
const SHIP_FLAME_HEIGHT_PX: Dictionary = {
	"aurora": 23.0,
	"vulcan": 32.0,
	"nyx": 28.0,
	"orion": 31.0,
	"zenith": 41.0,
	"celestia": 44.0,
	# 2026-12-17: estimated from baked-in flame extent in source art.
	"nova": 174.0,
	"vega": 282.0,
	"lyra": 180.0,
	"astra": 149.0,
	"solis": 183.0,
}
const FLAME_BASE_SCALE: Vector2 = Vector2(0.55, 0.55)

var joystick: VirtualJoystick = null
var velocity: Vector2 = Vector2.ZERO
var debug_input_vector: Vector2 = Vector2.ZERO  # smoke-test only
# Loadout values (Phase 7): set from ProgressionManager on every
# run start (reset_player with fresh_run=true), so purchases apply
# on the next run. A mid-run respawn keeps the live values instead —
# re-applying the loadout there would wipe shield charges collected
# mid-run (see reset_player).
var speed: float = SPEED_BASE
var fire_interval: float = FIRE_INTERVAL_BASE
var shield_charges: int = 0
var run_weapon_bonus: int = 0
## Multi-Shot gun level (2026-12-09): 1 gun at run start, +1 per
## MULTI power-up, max MAX_GUNS (4). Independent from
## run_weapon_bonus (arrows = damage, this = projectile positions).
## Resets on run start only — pause/resume/menus never touch it.
var gun_level: int = 1

var _dead: bool = false
var _respawning: bool = false
var _spawn_pos: Vector2 = Vector2.ZERO
var _invuln_timer: float = 0.0
var _blink_accum: float = 0.0
var _shoot_cooldown: float = 0.0
var _rapid_timer: float = 0.0
var _magnet_timer: float = 0.0
## Run-scoped weapon bonus (2026-12-09, WEAPON power-up): +1 bullet
## damage per pickup this run, on top of the shop laser_damage level
## (see grant_weapon_upgrade). Resets on run start; never written to
## the save file — the shop levels are the persistent ones.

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


func reset_player(spawn_pos: Vector2, fresh_run: bool = true) -> void:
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
	# Run start applies the full loadout (speed / fire interval /
	# shield charges from progression). A mid-run respawn must NOT
	# re-apply it: speed and fire interval cannot change mid-run, but
	# shield_charges is live state — re-deriving it from progression
	# silently wiped a shield collected mid-run (e.g. a drop picked
	# up while the ship was hidden for the respawn), so the next hit
	# cost a life exactly as if no shield had been collected. The
	# respawn keeps the live charges instead (see finish_respawn).
	if fresh_run:
		_apply_loadout()
	else:
		set_shield(shield_charges > 0)
		_apply_ship_sprite()


## Phase 7 loadout: ship speed (selected ship + engine_boost), fire
## interval (fire_rate), shield charges (shield_capacity). Called on
## every run start so purchases apply on the next run. Run-scoped
## power-up state resets here too: the WEAPON bonus and the magnet
## timer belong to one run only (the rapid timer is time-based and
## was already left to expire on its own — out of scope here).
func _apply_loadout() -> void:
	speed = ProgressionManager.get_ship_speed()
	fire_interval = ProgressionManager.get_fire_interval()
	shield_charges = ProgressionManager.get_shield_charges()
	run_weapon_bonus = 0
	gun_level = 1
	_magnet_timer = 0.0
	set_shield(shield_charges > 0)
	_apply_ship_sprite()


## Sprite integration: swap the ship sprite for the selected ship and
## normalise its on-screen width (aurora gets a wider target — see
## SHIP_TARGET_WIDTHS); the sprite's baked-in engine flame sits at its
## bottom, so the animated flame sprite is re-anchored just below the
## hull and the hull is centred on the collision circle. The flame
## fraction is per ship (SHIP_FLAME_HEIGHT_PX); f = 0.20 reproduces the
## old fixed-20% offsets exactly.
func _apply_ship_sprite() -> void:
	var ship_id := ProgressionManager.get_selected_ship_id()
	var path := str(SHIP_SPRITES.get(ship_id, SHIP_SPRITES["aurora"]))
	var tex := load(path) as Texture2D
	if tex == null:
		return
	ship_sprite.texture = tex
	var target_width := float(SHIP_TARGET_WIDTHS.get(ship_id, SHIP_TARGET_WIDTH))
	var s := target_width / maxf(1.0, float(tex.get_width()))
	ship_sprite.scale = Vector2(s, s)
	# Hull centre sits flame_frac/2 of the image height above the
	# image centre (the bottom flame_frac is the baked-in flame).
	var flame_frac := float(SHIP_FLAME_HEIGHT_PX.get(ship_id, 0.2 * float(tex.get_height()))) / maxf(1.0, float(tex.get_height()))
	ship_sprite.position = Vector2(0, -0.5 * flame_frac * float(tex.get_height()) * s)
	# Animated flame: top at the hull bottom ((0.5 - flame_frac) of
	# the image height, plus the sprite offset), centred on the flame
	# sprite's own half-height.
	var hull_bottom := (0.5 - flame_frac) * float(tex.get_height()) * s + ship_sprite.position.y
	flame.position = Vector2(0, hull_bottom + FLAME_BASE_SCALE.y * 39.0)
	flame.scale = FLAME_BASE_SCALE


## Power-up hooks (called by the Powerup on collection).
## Life cap is the single source of truth: GameManager.MAX_LIVES (7);
## runs start at GameManager.STARTING_LIVES (5). The old
## PlayerShip-local MAX_LIVES (4) duplicate is gone.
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
	# Respawn, not a new run: reset_player(..., false) restores the
	# ship without re-applying the run-start loadout, so shield
	# charges collected while the ship was hidden survive.
	reset_player(_spawn_pos, false)
	_invuln_timer = INVULN_TIME
	_blink_accum = 0.0


func add_shield_charge() -> void:
	shield_charges = mini(MAX_SHIELD_CHARGES, shield_charges + 1)
	set_shield(true)


func grant_rapid_fire(duration: float) -> void:
	_rapid_timer = maxf(_rapid_timer, duration)


func is_rapid_fire() -> bool:
	return _rapid_timer > 0.0


## Magnet power-up (2026-12-09): while the timer runs, every active
## power-up within Powerup.MAGNET_RADIUS is pulled toward the ship
## (Powerup._process reads this). Re-collecting refreshes the timer.
func grant_magnet(duration: float) -> void:
	_magnet_timer = maxf(_magnet_timer, duration)


func is_magnet_active() -> bool:
	return _magnet_timer > 0.0


## Timed shield (green cross, 2026-12-09, Ben's pick): invulnerable
## for `duration` seconds — asteroids, bullets, rams and boss shots
## all pass through harmlessly (take_hit returns early while the
## timer runs, and a shield charge is NOT consumed). The ring shows
## while it lasts (see _process). Re-collecting refreshes the timer.
func grant_timed_shield(duration: float) -> void:
	_invuln_timer = maxf(_invuln_timer, duration)


## WEAPON power-up (2026-12-09): +1 bullet damage for the CURRENT
## RUN only — the run bonus stacks on top of the shop laser_damage
## level, and the TOTAL (shop + run) caps at the shop system's own
## max_level (laser_damage max 5, data/upgrades.json), so the run
## bonus can never push damage past a fully maxed shop weapon.
## Returns false at the cap (the Powerup converts the pickup to
## score instead). Nothing here touches the save file.
func grant_weapon_upgrade() -> bool:
	var max_level := int(ProgressionManager.get_upgrade_def("laser_damage").get("max_level", -1))
	if max_level < 0:
		return false
	var total := ProgressionManager.get_upgrade_level("laser_damage") + run_weapon_bonus
	if total >= max_level:
		return false
	run_weapon_bonus += 1
	return true


## Bullet damage for THIS run: the shop loadout plus the run bonus.
## Main._on_shoot_requested is the one consumer.
func get_run_weapon_damage() -> int:
	return ProgressionManager.get_weapon_damage() + run_weapon_bonus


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


## Debug/test hook: hold invulnerability for `duration` seconds. The
## smoke boss test sits under fire for ~6 s and would otherwise die
## before the firing / HP-bar / pause checks run — the fight, not
## the player's survival, is what's under test there.
func debug_set_invulnerable(duration: float) -> void:
	_invuln_timer = maxf(_invuln_timer, duration)


## Life-system test hooks (smoke suite): is the ship currently
## invulnerable / mid-respawn? (The timers themselves stay private.)
func is_invulnerable() -> bool:
	return _invuln_timer > 0.0


func is_respawning() -> bool:
	return _respawning


## Multi-Shot (2026-12-09): +1 gun for the CURRENT RUN, up to
## MAX_GUNS (4). No timer — the level persists until the run ends.
## Returns false at the cap (the Powerup converts the pickup to
## score instead). Independent from grant_weapon_upgrade (damage).
func grant_multishot() -> bool:
	if gun_level >= MAX_GUNS:
		return false
	gun_level += 1
	return true


## Muzzle x-offsets for the current gun level (px from ship centre).
func get_gun_offsets() -> Array:
	return GUN_OFFSETS[clampi(gun_level - 1, 0, MAX_GUNS - 1)]


func try_shoot() -> void:
	if _dead or GameManager.state != GameManager.State.PLAYING:
		return
	if _shoot_cooldown > 0.0:
		return
	# Rapid-fire power-up shortens the interval while it lasts.
	_shoot_cooldown = fire_interval * (RAPID_FIRE_MULTIPLIER if _rapid_timer > 0.0 else 1.0)
	# Multi-Shot: one shoot_requested per gun position — Main spawns
	# one projectile per signal through the normal bullet path, so
	# every gun shares the same interval, damage and collision, and
	# no shot can double-count. All muzzles sit 36 px above the hull.
	for offset in get_gun_offsets():
		shoot_requested.emit(global_position + Vector2(float(offset), -36))


func try_special() -> void:
	if _dead or GameManager.state != GameManager.State.PLAYING:
		return
	special_requested.emit()


func _physics_process(delta: float) -> void:
	if _dead or _respawning:
		return
	_shoot_cooldown = maxf(0.0, _shoot_cooldown - delta)
	_rapid_timer = maxf(0.0, _rapid_timer - delta)
	_magnet_timer = maxf(0.0, _magnet_timer - delta)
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
	# Timed shield (green cross, 2026-12-09): while the timer runs
	# the ring shows, so the player can see the shield; it drops
	# when the timer ends unless a shield charge is held.
	set_shield(_invuln_timer > 0.0 or shield_charges > 0)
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
