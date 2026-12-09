extends Area2D
class_name Powerup
## Power-up drop — icons from Ben's sheet (assets/powerups/sheet/,
## extracted 2026-12-09 from 1025_22_dori.jpg; the sheet copy is kept
## at assets/powerups/reference/powerups-icon-sheet.jpg, the old
## powerup_*.png sprites are still on disk but no longer wired).
## Enemies drop these on death (Main._on_enemy_destroyed rolls the
## chance: 10% drone, 12% weaver, 20% gunner, 100% boss). They drift
## down, bob gently, and are collected on player contact (layer 6
## "Powerup", mask 1 "Player"). Eleven types:
##   HEAL   — timed shield: invulnerable for 8 s (asteroids,
##            bullets, rams and boss shots all harmless). The
##            red-heart LIFE pickup is the +1 life one now.
##   SHIELD — +1 shield charge (max 3, absorbs one hit)
##   COIN   — +50 coins
##   GEM    — +100 XP
##   STAR   — +250 score
##   MAGNET — whole-screen pull for 8 s (2026-12-09, Ben's pick:
##            every pickup on screen is pulled to the ship. The
##            old 320 px radius left far drops untouched, which is
##            why it looked broken; replaces the old +150-coin
##            bonus — the +150 was never the magnet effect)
##   RAPID  — rapid fire for 8 s (fire interval x0.55)
##   LIFE   — +1 extra life (runs start at 5, cap 7; +100 score at max)
##   ROCKET — missile strike: one homing missile, 10 damage
##   ATOM   — nova bomb across the whole screen (boss takes 10, never
##            an automatic kill; does not use the manual bomb cooldown)
##   WEAPON — +1 weapon level for THIS RUN only (total shop + run
##            caps at laser level 5; +250 score at the cap)
##   MULTI  — +1 firing gun for THIS RUN (max 4 guns; +250 score at
##            the cap). Independent from WEAPON: arrows = damage,
##            MULTI = projectile positions.
## Collection plays AudioManager.play_pickup() (which had no caller
## before this system) and a small cyan impact ring.

enum Type { HEAL, SHIELD, COIN, GEM, STAR, MAGNET, RAPID, LIFE, ROCKET, ATOM, WEAPON, MULTI }

const TEXTURES: Dictionary = {
	Type.HEAL: preload("res://assets/powerups/sheet/heal_cross.png"),
	Type.SHIELD: preload("res://assets/powerups/sheet/shield.png"),
	Type.COIN: preload("res://assets/powerups/sheet/coin.png"),
	Type.GEM: preload("res://assets/powerups/sheet/gem.png"),
	Type.STAR: preload("res://assets/powerups/sheet/star.png"),
	Type.MAGNET: preload("res://assets/powerups/sheet/magnet.png"),
	Type.RAPID: preload("res://assets/powerups/sheet/rapid_bolt.png"),
	Type.LIFE: preload("res://assets/powerups/sheet/ui_heart.png"),
	Type.ROCKET: preload("res://assets/powerups/sheet/rocket.png"),
	Type.ATOM: preload("res://assets/powerups/sheet/atom.png"),
	Type.WEAPON: preload("res://assets/powerups/sheet/chevrons_green.png"),
	# MULTI icon: three parallel bolts (cyan / red / purple) cut
	# from the player-ship sheet's Weapon Effects panel
	# (1017_18_myjp.png) — no already-extracted icon fit: the ship
	# extraction deliberately skipped the weapon-effects strip
	# (ASSET_EXTRACTION_SHIPS.md). The ships themselves are untouched.
	Type.MULTI: preload("res://assets/powerups/sheet/multishot.png"),
}
## WEAPON arrow tiers (2026-12-09): the three chevron icons are one
## effect, not three — the colour shows the tier the pickup will
## grant you to: green = run weapon level 1–2, blue = 3–4,
## cyan = 5 (max). Chosen at drop time from the player's live run
## level and refreshed while it falls (see _weapon_tier).
const WEAPON_TIER_TEXTURES: Array[Texture2D] = [
	preload("res://assets/powerups/sheet/chevrons_green.png"),
	preload("res://assets/powerups/sheet/chevrons_blue.png"),
	preload("res://assets/powerups/sheet/chevrons_cyan.png"),
]
const TYPE_COUNT: int = 12
const FALL_SPEED: float = 70.0
const BOB_AMPLITUDE: float = 6.0
const BOB_FREQUENCY: float = 3.0
const RAPID_DURATION: float = 8.0
const MAGNET_DURATION: float = 8.0
## Timed shield (green cross, 2026-12-09, Ben's pick): invulnerable
## for this long. 8 s matches the magnet and rapid-fire durations
## and sits inside Ben's "five to ten seconds".
const SHIELD_DURATION: float = 8.0
## Magnet attraction: pickups within this radius of the ship are
## pulled toward it while the magnet runs. Whole-screen pull
## (2026-12-09, Ben's pick): 2000 px covers any phone's diagonal,
## so every pickup on screen is pulled. The old 320 px radius left
## drops more than 320 px away untouched — pickups fall straight
## down, so a far drop never entered the radius and the magnet
## looked broken.
const MAGNET_RADIUS: float = 2000.0
const MAGNET_PULL_SPEED: float = 420.0
const COIN_VALUE: int = 100
const GEM_XP: int = 100
const STAR_SCORE: int = 250
const FULL_LIFE_SCORE: int = 100
## HEAL '+' pickup size (2026-12-09, Ben's call): the 96 px icon
## rendered nearly double a drone (~50 px). At 0.5 it is 48 px —
## just under a drone, still easy to see and collect.
const HEAL_SCALE: float = 0.5
## Default pickup size (2026-12-09, Ben's call): non-HEAL pickups
## rendered at native scale (~44-57 px), the same size as or bigger
## than the drones (~29-51 px). At 0.8 they render a little smaller
## than the drones (magnet 57 -> ~46 px, star 53 -> ~42 px) — the
## pickups read as pickups, not enemies. HEAL stays 0.5.
const DEFAULT_SCALE: float = 0.8
## WEAPON at the cap: the pickup converts to score (same value as a
## STAR — a visible reward, not a silent nothing).
const WEAPON_MAX_SCORE: int = 250
## MULTI at the cap: same conversion as WEAPON (same rule, same value).
const MULTI_MAX_SCORE: int = 250

var type: int = Type.COIN
var _age: float = 0.0
var _base_scale: float = 1.0
var _spawn_y: float = 0.0
var _pool: ObjectPool = null
var _weapon_variant_timer: float = 0.0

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
	_base_scale = HEAL_SCALE if powerup_type == Type.HEAL else DEFAULT_SCALE
	_age = 0.0
	_weapon_variant_timer = 0.0
	global_position = spawn_position
	_spawn_y = spawn_position.y
	if type == Type.WEAPON:
		sprite.texture = WEAPON_TIER_TEXTURES[_weapon_tier()]
	else:
		sprite.texture = TEXTURES.get(type, TEXTURES[Type.COIN]) as Texture2D


## WEAPON tier (0 green / 1 blue / 2 cyan) from the weapon level the
## pickup will grant the player TO: shop laser level + run bonus + 1
## (the step this pickup adds), capped at the laser max. No player
## in the tree (menus, tests) reads as tier 0.
func _weapon_tier() -> int:
	var resulting := 1
	if is_inside_tree():
		var player := get_tree().get_first_node_in_group("player") as PlayerShip
		if player != null:
			var max_level := int(ProgressionManager.get_upgrade_def("laser_damage").get("max_level", 5))
			resulting = mini(max_level, ProgressionManager.get_upgrade_level("laser_damage") + player.run_weapon_bonus + 1)
	if resulting <= 2:
		return 0
	if resulting <= 4:
		return 1
	return 2


func _process(delta: float) -> void:
	_age += delta
	# Magnet attraction: while the player's magnet timer runs, every
	# pickup within MAGNET_RADIUS is pulled toward the ship instead
	# of falling — the area overlap then collects it as normal.
	var magnetised := false
	if is_inside_tree():
		var player := get_tree().get_first_node_in_group("player") as PlayerShip
		if player != null and player.is_magnet_active():
			var to_player := player.global_position - global_position
			if to_player.length() <= MAGNET_RADIUS:
				magnetised = true
				global_position += to_player.normalized() * MAGNET_PULL_SPEED * delta
	if not magnetised:
		global_position.y += FALL_SPEED * delta
	# Gentle bob around the falling path + a slow pulse.
	sprite.position.y = sin(_age * BOB_FREQUENCY) * BOB_AMPLITUDE
	var pulse := 1.0 + 0.06 * sin(_age * 5.0)
	sprite.scale = Vector2(pulse * _base_scale, pulse * _base_scale)
	# WEAPON tier refresh: the player may level up between the drop
	# and the collection — re-read the tier twice a second so the
	# arrow colour still shows the level the pickup will grant.
	if type == Type.WEAPON:
		_weapon_variant_timer += delta
		if _weapon_variant_timer >= 0.5:
			_weapon_variant_timer = 0.0
			sprite.texture = WEAPON_TIER_TEXTURES[_weapon_tier()]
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
			# Timed shield (2026-12-09, Ben's pick): the green cross
			# no longer gives a life — the red-heart LIFE pickup is
			# the extra-life one now. This one makes the ship
			# invulnerable for SHIELD_DURATION seconds.
			player.grant_timed_shield(SHIELD_DURATION)
		Type.SHIELD:
			player.add_shield_charge()
		Type.COIN:
			GameManager.add_coins(COIN_VALUE)
		Type.GEM:
			GameManager.add_xp(GEM_XP)
		Type.STAR:
			GameManager.add_score(STAR_SCORE)
		Type.MAGNET:
			player.grant_magnet(MAGNET_DURATION)
		Type.RAPID:
			player.grant_rapid_fire(RAPID_DURATION)
		Type.LIFE:
			# An extra life up to the cap (7); at the cap it pays
			# +100 score instead. LIFE is the only +1 life pickup
			# now — the green cross gives a timed shield instead.
			if not player.add_life():
				GameManager.add_score(FULL_LIFE_SCORE)
		Type.ROCKET:
			var main := get_tree().current_scene
			if main != null and main.has_method("launch_missile_strike"):
				main.launch_missile_strike(player.global_position)
		Type.ATOM:
			var main := get_tree().current_scene
			if main != null and main.has_method("detonate_atom_bomb"):
				main.detonate_atom_bomb()
		Type.WEAPON:
			if not player.grant_weapon_upgrade():
				GameManager.add_score(WEAPON_MAX_SCORE)
		Type.MULTI:
			# No timer — the gun level persists for the whole run.
			# At the cap (4 guns) the pickup converts to score.
			if player.grant_multishot():
				var main := get_tree().current_scene
				if main != null and main.has_method("show_banner"):
					main.show_banner("MULTI-SHOT LVL %d" % player.gun_level, 1.5)
			else:
				GameManager.add_score(MULTI_MAX_SCORE)


## Power-up Database data (2026-12-09): one entry per type, built
## from the REAL values above (durations, radius, caps, rewards) so
## the database screen can never drift from the game. Fields: id,
## name, icon (Texture2D), effect (one line), detail (the numbers).
static func get_database_entries() -> Array[Dictionary]:
	var laser_max := int(ProgressionManager.get_upgrade_def("laser_damage").get("max_level", -1))
	var entries: Array[Dictionary] = [
		{
			"id": "coin", "name": "GOLD COIN",
			"icon": TEXTURES[Type.COIN],
			"effect": "+%d coins" % COIN_VALUE,
			"detail": "Adds %d coins to the run total. Coins buy new ships in SHIPS and upgrades in the HANGAR." % COIN_VALUE,
		},
		{
			"id": "gem", "name": "BLUE GEM",
			"icon": TEXTURES[Type.GEM],
			"effect": "+%d XP" % GEM_XP,
			"detail": "Adds %d XP toward the next level. Levelling up pays bonus coins." % GEM_XP,
		},
		{
			"id": "heal", "name": "GREEN CROSS",
			"icon": TEXTURES[Type.HEAL],
			"effect": "Shield: invulnerable for %d s" % int(SHIELD_DURATION),
			"detail": "For %d s nothing can hurt you — asteroids, bullets, rams and boss shots all pass through harmlessly, and the shield ring shows while it lasts. The red-heart LIFE pickup is the extra-life one now." % int(SHIELD_DURATION),
		},
		{
			"id": "shield", "name": "BLUE SHIELD",
			"icon": TEXTURES[Type.SHIELD],
			"effect": "+1 shield charge (max %d)" % PlayerShip.MAX_SHIELD_CHARGES,
			"detail": "One charge absorbs one hit completely — bullet, ram, asteroid or boss. Max %d charges; a charge breaks instead of costing a life." % PlayerShip.MAX_SHIELD_CHARGES,
		},
		{
			"id": "star", "name": "YELLOW STAR",
			"icon": TEXTURES[Type.STAR],
			"effect": "+%d score" % STAR_SCORE,
			"detail": "Adds %d score to the run total." % STAR_SCORE,
		},
		{
			"id": "magnet", "name": "MAGNET",
			"icon": TEXTURES[Type.MAGNET],
			"effect": "Attracts pickups for %d s" % int(MAGNET_DURATION),
			"detail": "For %d s, every pickup on the screen is pulled toward you and collected on contact. (The old +150-coin bonus is gone — that was never the magnet effect.)" % int(MAGNET_DURATION),
		},
		{
			"id": "rapid", "name": "LIGHTNING BOLT",
			"icon": TEXTURES[Type.RAPID],
			"effect": "Rapid fire for %d s" % int(RAPID_DURATION),
			"detail": "Fire interval x%.2f for %d s — about 13 shots/s instead of ~7." % [PlayerShip.RAPID_FIRE_MULTIPLIER, int(RAPID_DURATION)],
		},
		{
			"id": "life", "name": "RED HEART",
			"icon": TEXTURES[Type.LIFE],
			"effect": "+1 extra life (up to %d)" % GameManager.MAX_LIVES,
			"detail": "Adds 1 life above the %d you start each run with, up to %d total. Collected at %d lives it pays +%d score instead." % [GameManager.STARTING_LIVES, GameManager.MAX_LIVES, GameManager.MAX_LIVES, FULL_LIFE_SCORE],
		},
		{
			"id": "rocket", "name": "ROCKET",
			"icon": TEXTURES[Type.ROCKET],
			"effect": "Missile strike (%d damage)" % HomingMissile.DAMAGE,
			"detail": "Launches one homing missile at the nearest enemy. It steers toward its target and deals %d damage on impact — enough for any normal enemy, and it dents a boss for %d. One missile per pickup." % [HomingMissile.DAMAGE, HomingMissile.DAMAGE],
		},
		{
			"id": "atom", "name": "PURPLE ATOM",
			"icon": TEXTURES[Type.ATOM],
			"effect": "Nova bomb (whole screen)",
			"detail": "Triggers the nova bomb across the whole screen: every regular enemy and asteroid on screen is destroyed and all enemy bullets are cleared. A boss takes %d damage — never an automatic kill. It does not use the manual bomb's %.0f s cooldown." % [EnemyDatabase.BOMB_DAMAGE_BOSS, EnemyDatabase.BOMB_COOLDOWN_S],
		},
		{
			"id": "weapon", "name": "UP ARROWS",
			"icon": WEAPON_TIER_TEXTURES[0],
			"effect": "+1 weapon level (this run)",
			"detail": "Raises your weapon one level for THIS RUN only (+1 bullet damage). The total (shop laser level + run bonus) caps at laser level %d; at the cap the pickup pays +%d score instead. Arrow colour shows the tier it grants: green levels 1–2, blue 3–4, cyan 5. Run bonus resets when a new run starts." % [laser_max, WEAPON_MAX_SCORE],
		},
		{
			"id": "multi", "name": "MULTI-SHOT",
			"icon": TEXTURES[Type.MULTI],
			"effect": "+1 firing gun (this run, max %d)" % PlayerShip.MAX_GUNS,
			"detail": "Adds one firing gun for the WHOLE run — no timer. Level 1: 1 central shot. Level 2: 2 symmetrical shots (%s px). Level 3: 3 shots (%s px). Level 4: 4 shots (%s px). Every gun fires on the same interval with the same damage. At gun level %d further pickups pay +%d score instead. Resets to 1 gun when a new run starts. Separate from UP ARROWS (those raise damage; this adds guns)." % [
				_offsets_text(PlayerShip.GUN_OFFSETS[1]),
				_offsets_text(PlayerShip.GUN_OFFSETS[2]),
				_offsets_text(PlayerShip.GUN_OFFSETS[3]),
				PlayerShip.MAX_GUNS, MULTI_MAX_SCORE,
			],
		},
	]
	return entries


static func _offsets_text(offsets: Array) -> String:
	var parts: PackedStringArray = []
	for off in offsets:
		parts.append("%+d" % int(off))
	return ", ".join(parts)
