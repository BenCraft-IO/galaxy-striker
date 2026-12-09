class_name EnemyDatabase
## Shared enemy data for the Enemy Database screen (2026-12-09, Job 2).
## Reads the SAME config the game plays with — no duplicated stats:
##   HP / score / speed / sprite: read off the enemy scenes
##   themselves (instantiated, read, freed — _ready never runs).
##   Fire interval / bullet speed / specials: the enemy classes'
##   own constants (Drone.FIRE_INTERVAL, Gunner.MISSILE_SPEED, ...).
##   Wave scaling: Spawner.WAVE_HP_SCALE_PER_WAVE and friends.
##   Asteroids: Asteroid.HP_* / SPEED_* constants.
##   Player weapon: ProgressionManager (current ship + upgrades).
## All values shown are WAVE 1 / NORMAL difficulty base values; the
## screen states the wave + difficulty scaling next to them.
## Damage model (honest): the game has no per-projectile damage
## numbers — EVERY enemy hit (bullet or ram) costs exactly 1 life
## out of 5 starting lives (up to 7 with LIFE power-ups)
## (PlayerShip.take_hit takes no damage argument). So
## "projectile damage" and "contact damage" are both "1 life".
## No encounter tracking exists in the game, so the database shows
## every entry (see NOT_IMPLEMENTED_NOTE) instead of inventing
## LOCKED/UNKNOWN states.

const DRONE_SCENE_PATH := "res://scenes/enemies/drone.tscn"
const WEAVER_SCENE_PATH := "res://scenes/enemies/weaver.tscn"
const GUNNER_SCENE_PATH := "res://scenes/enemies/gunner.tscn"
const RAIDER_SCENE_PATH := "res://scenes/enemies/raider.tscn"
const VIPER_SCENE_PATH := "res://scenes/enemies/viper.tscn"
const MARAUDER_SCENE_PATH := "res://scenes/enemies/marauder.tscn"
const PHANTOM_SCENE_PATH := "res://scenes/enemies/phantom.tscn"
const BOMBER_SCENE_PATH := "res://scenes/enemies/bomber.tscn"
const INTERCEPTOR_SCENE_PATH := "res://scenes/enemies/interceptor.tscn"
const CARRIER_SCENE_PATH := "res://scenes/enemies/carrier.tscn"
const BOSS_SCENE_PATH := "res://scenes/bosses/boss.tscn"
const BOSS_SPRITE_PATH := "res://assets/ships/bosses/boss_a2.png"
const ASTEROID_SPRITE_SMALL := "res://assets/asteroids/asteroid_small.png"
const ASTEROID_SPRITE_MEDIUM := "res://assets/asteroids/asteroid_med.png"
const ASTEROID_SPRITE_LARGE := "res://assets/asteroids/asteroid_large.png"

## TTK assumption, stated on every card: the range the estimate is
## computed at. The enemy closes on the player, so a closer fight is
## faster and a longer-range one slower — the card says so.
const TTK_ASSUMED_RANGE_PX := 500.0

## Nova bomb / ram — the real mechanics, with their source, so the
## Destruction Guide never invents a number:
##   Main.BOMB_SHOCKWAVE_RADIUS (320 px) + Main.SPECIAL_COOLDOWN
##   (8 s): Main._on_special_requested destroys every normal enemy
##   and asteroid within the radius (take_hit(999)) and deals 10
##   damage to a boss caught in the blast.
##   PlayerShip._on_area_entered: a ram destroys a normal enemy /
##   asteroid on contact (take_hit(999)) and dents a boss for 2 —
##   and costs the player 1 life either way (take_hit()).
const BOMB_RADIUS_PX: float = 320.0
const BOMB_COOLDOWN_S: float = 8.0
const BOMB_DAMAGE_BOSS: int = 10
const RAM_DAMAGE_BOSS: int = 2

const NOT_IMPLEMENTED_NOTE := "Elite enemies: no enemy of this type is implemented in the current build. The blue/green/white enemy variants from the art sheets are also not in the build — they would read as player ships. Unused art (carrier_02/03, the boss mini/phase variants, animation frames, projectile and destruction sprites) is extracted but not wired into any enemy."

const CATEGORIES := ["Standard Fighters", "Advanced Fighters", "Carriers", "Bosses", "Hazards"]


## One dictionary per enemy. Fields: id, name, category, sprite
## (Texture2D), hp (wave-1 base), score, speed (px/s), fire_interval
## (seconds between shots, -1 if it never fires), first_shot (delay
## before the first shot), bullet_speed (px/s, -1 if none),
## missile_speed / missile_every (Gunner only), special (abilities),
## strategy, first_wave (first wave it appears in), boss (bool),
## boss_extra (Dictionary, boss only).
static func get_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	entries.append(_enemy_from_scene("drone", "DRONE", "Standard Fighters", DRONE_SCENE_PATH, {
		"fire_interval": Drone.FIRE_INTERVAL,
		"first_shot": Drone.FIRST_SHOT_DELAY,
		"bullet_speed": Drone.BULLET_SPEED,
		"special": "Aimed shot at the player, once on screen.",
		"strategy": "One hit kills it. Shoot it before it lines up — it only fires once every 3 s.",
		"first_wave": 1,
	}))
	entries.append(_enemy_from_scene("weaver", "WEAVER", "Standard Fighters", WEAVER_SCENE_PATH, {
		"fire_interval": Weaver.FIRE_INTERVAL,
		"first_shot": Weaver.FIRST_SHOT_DELAY,
		"bullet_speed": Weaver.BULLET_SPEED,
		"special": "Sine-wave sway ±90 px — its shots fall straight down.",
		"strategy": "Two hits. Aim where it will be, not where it is, and stay out of its lane.",
		"first_wave": 2,
	}))
	entries.append(_enemy_from_scene("raider", "RAIDER", "Standard Fighters", RAIDER_SCENE_PATH, {
		"fire_interval": Raider.FIRE_INTERVAL,
		"first_shot": Raider.FIRST_SHOT_DELAY,
		"bullet_speed": Raider.BULLET_SPEED,
		"special": "Straight drift with a steady aimed shot.",
		"strategy": "Two hits. It fires straight at you — keep sliding sideways between its shots.",
		"first_wave": 2,
	}))
	entries.append(_enemy_from_scene("viper", "VIPER", "Standard Fighters", VIPER_SCENE_PATH, {
		"fire_interval": Viper.FIRE_INTERVAL,
		"first_shot": Viper.FIRST_SHOT_DELAY,
		"bullet_speed": Viper.BULLET_SPEED,
		"special": "Fast straight dive; fires a straight-down 2-shot burst.",
		"strategy": "Two hits, but it is quick — kill it early or step out of its lane when the burst comes.",
		"first_wave": 3,
	}))
	entries.append(_enemy_from_scene("gunner", "GUNNER", "Advanced Fighters", GUNNER_SCENE_PATH, {
		"fire_interval": Gunner.FIRE_INTERVAL,
		"first_shot": Gunner.FIRST_SHOT_DELAY,
		"bullet_speed": Gunner.BULLET_SPEED,
		"missile_speed": Gunner.MISSILE_SPEED,
		"missile_every": Gunner.MISSILE_EVERY,
		"special": "Hovers at 160–260 px and strafes ±36 px. Every 3rd shot is a slower missile.",
		"strategy": "Two hits, but it shoots fast — kill it first when it appears. Dodge sideways; its shots are aimed at where you were.",
		"first_wave": 3,
	}))
	entries.append(_enemy_from_scene("bomber", "BOMBER", "Advanced Fighters", BOMBER_SCENE_PATH, {
		"fire_interval": Bomber.FIRE_INTERVAL,
		"first_shot": Bomber.FIRST_SHOT_DELAY,
		"bullet_speed": -1.0,
		"missile_speed": Bomber.BOMB_SPEED,
		"missile_every": 1,
		"special": "Slow dive toward your lane; drops a slow aimed bomb (missile).",
		"strategy": "Three hits. It telegraphs its dive by sliding toward you — shoot it before it lines up the drop.",
		"first_wave": 5,
	}))
	entries.append(_enemy_from_scene("interceptor", "INTERCEPTOR", "Advanced Fighters", INTERCEPTOR_SCENE_PATH, {
		"fire_interval": Interceptor.FIRE_INTERVAL,
		"first_shot": Interceptor.FIRST_SHOT_DELAY,
		"bullet_speed": Interceptor.BULLET_SPEED,
		"special": "Very fast dive with quick aimed shots.",
		"strategy": "One hit, but it crosses the screen fast — lead your shots and don't let it sit above you.",
		"first_wave": 5,
	}))
	entries.append(_enemy_from_scene("marauder", "MARAUDER", "Advanced Fighters", MARAUDER_SCENE_PATH, {
		"fire_interval": Marauder.FIRE_INTERVAL,
		"first_shot": Marauder.FIRST_SHOT_DELAY,
		"bullet_speed": Marauder.BULLET_SPEED,
		"special": "Sine sway ±50 px; fires an aimed 3-shot spread.",
		"strategy": "Three hits. Its spread is wide — dodge through the middle gap, not away from it.",
		"first_wave": 5,
	}))
	entries.append(_enemy_from_scene("phantom", "PHANTOM", "Advanced Fighters", PHANTOM_SCENE_PATH, {
		"fire_interval": Phantom.FIRE_INTERVAL,
		"first_shot": Phantom.FIRST_SHOT_DELAY,
		"bullet_speed": Phantom.BULLET_SPEED,
		"special": "Hovers and strafes ±40 px; fires an aimed 3-round burst.",
		"strategy": "Four hits — the toughest fighter. Burst fire means three aimed shots in a row: break line, then punish it.",
		"first_wave": 6,
	}))
	entries.append(_enemy_from_scene("carrier", "CARRIER", "Carriers", CARRIER_SCENE_PATH, {
		"fire_interval": -1.0,
		"first_shot": 0.0,
		"bullet_speed": -1.0,
		"special": "No direct fire. Slowly descends and launches 2 drones every 6 s. At most one carrier is ever active.",
		"strategy": "Ten hits. Kill it before its drones pile up — the drones it launches count toward the wave, so the field only clears once they are gone too.",
		"first_wave": 8,
	}))
	for boss_def in EnemyConfig.get_boss_defs():
		entries.append(_boss_entry(boss_def))
	if entries.filter(func(e: Dictionary) -> bool: return bool(e.get("boss", false))).is_empty():
		# Registry unreadable (missing/broken JSON): the Classic
		# fallback def keeps at least one boss entry visible instead
		# of an empty Bosses category.
		entries.append(_boss_entry(EnemyConfig._fallback_boss_def("classic")))
	entries.append(_asteroid_entry("asteroid_small", "SMALL ASTEROID", Asteroid.HP_SMALL, Asteroid.SCORE_SMALL, Asteroid.SPEED_SMALL, ASTEROID_SPRITE_SMALL))
	entries.append(_asteroid_entry("asteroid_medium", "MEDIUM ASTEROID", Asteroid.HP_MEDIUM, Asteroid.SCORE_MEDIUM, Asteroid.SPEED_MEDIUM, ASTEROID_SPRITE_MEDIUM))
	entries.append(_asteroid_entry("asteroid_large", "LARGE ASTEROID", Asteroid.HP_LARGE, Asteroid.SCORE_LARGE, Asteroid.SPEED_LARGE, ASTEROID_SPRITE_LARGE))
	return entries


## Read HP / score / speed / sprite off a live enemy scene.
static func _enemy_from_scene(id: String, display_name: String, category: String, scene_path: String, extra: Dictionary) -> Dictionary:
	var hp := 1
	var score := 0
	var speed := 0.0
	var sprite: Texture2D = null
	var packed := load(scene_path) as PackedScene
	if packed != null:
		var inst := packed.instantiate() as EnemyBase
		if inst != null:
			hp = inst.max_hp
			score = inst.score_value
			speed = inst.move_speed
			var ship_sprite := inst.get_node_or_null("Visual/ShipSprite") as Sprite2D
			if ship_sprite != null:
				sprite = ship_sprite.texture
			inst.free()
	var entry := {
		"id": id, "name": display_name, "category": category,
		"sprite": sprite, "hp": hp, "score": score, "speed": speed,
		"fire_interval": float(extra.get("fire_interval", -1.0)),
		"first_shot": float(extra.get("first_shot", 0.0)),
		"bullet_speed": float(extra.get("bullet_speed", -1.0)),
		"missile_speed": float(extra.get("missile_speed", -1.0)),
		"missile_every": int(extra.get("missile_every", 0)),
		"special": str(extra.get("special", "")),
		"strategy": str(extra.get("strategy", "")),
		"first_wave": int(extra.get("first_wave", 1)),
		"boss": false,
		"boss_extra": {},
	}
	return entry


## One entry per boss def (data/enemies.json). HP / score / wave /
## sprite come from the def itself; the phase descriptions are joined
## into boss_extra["detail"] for the card. The classic def is the
## wave-4 boss on NORMAL; later bosses add +20 HP per cycle repeat
## (see Boss.setup), times the difficulty multiplier.
static func _boss_entry(def: Dictionary) -> Dictionary:
	var hp := int(def.get("base_hp", Boss.BASE_HP))
	var sprite := load(str(def.get("sprite", BOSS_SPRITE_PATH))) as Texture2D
	if sprite == null:
		sprite = load(BOSS_SPRITE_PATH) as Texture2D
	var phase_lines: Array = []
	for p in def.get("phases", []):
		if p is Dictionary:
			phase_lines.append(str(p.get("description", "")))
	var detail := "Boss: %d HP at wave %d (× difficulty; +20 HP per cycle repeat after the 7-boss order). %s Weakness: None implemented." % [
		hp, int(def.get("wave", Spawner.FIRST_BOSS_WAVE)), " ".join(phase_lines),
	]
	return {
		"id": "boss_" + str(def.get("id", "classic")),
		"name": str(def.get("display_name", "BOSS")),
		"category": "Bosses",
		"sprite": sprite, "hp": hp, "score": int(def.get("score", 1000)), "speed": Boss.ENTER_SPEED,
		"fire_interval": float(def.get("burst_interval", Boss.BURST_INTERVAL)),
		"first_shot": 0.0,
		"bullet_speed": float(def.get("burst_speed", Boss.BURST_SPEED)),
		"missile_speed": float(def.get("spread_speed", -1.0)),
		"missile_every": 0,
		"special": str(def.get("special", "")),
		"strategy": str(def.get("strategy", "")),
		"first_wave": int(def.get("wave", Spawner.FIRST_BOSS_WAVE)),
		"boss": true,
		"boss_extra": {
			"burst_count": int(def.get("burst_count", Boss.BURST_COUNT)),
			"burst_interval_p2": float(def.get("burst_interval_p2", Boss.BURST_INTERVAL_P2)),
			"spread_interval": float(def.get("spread_interval", Boss.SPREAD_INTERVAL)),
			"spread_count": int(def.get("spread_count", Boss.SPREAD_COUNT)),
			"phase_count": int(def.get("phases", []).size()),
			"telegraph": float(def.get("telegraph", Boss.TELEGRAPH_TIME)),
			"hp_per_index": Boss.HP_PER_BOSS_INDEX,
			"weakness": "None implemented.",
			"detail": detail,
		},
	}


static func _asteroid_entry(id: String, display_name: String, hp: int, score: int, speed: float, sprite_path: String) -> Dictionary:
	return {
		"id": id, "name": display_name, "category": "Hazards",
		"sprite": load(sprite_path) as Texture2D, "hp": hp, "score": score, "speed": speed,
		"fire_interval": -1.0, "first_shot": 0.0, "bullet_speed": -1.0,
		"missile_speed": -1.0, "missile_every": 0,
		"special": "Drifts and tumbles down the screen. No weapons — the danger is the collision.",
		"strategy": "Shoot it or dodge it. Small ones die in 1 hit; the big ones take 5.",
		"first_wave": 1,
		"boss": false,
		"boss_extra": {},
	}


## The player's CURRENT weapon (selected ship + upgrades) — the
## database measures everything against this, and says so.
static func get_player_weapon() -> Dictionary:
	return {
		"damage": ProgressionManager.get_weapon_damage(),
		"fire_interval": ProgressionManager.get_fire_interval(),
		"ship_name": str(ProgressionManager.get_selected_ship_def().get("name", "?")),
		"laser_level": ProgressionManager.get_upgrade_level("laser_damage"),
		"fire_rate_level": ProgressionManager.get_upgrade_level("fire_rate"),
		"laser_max_level": laser_max_level(),
	}


## Bullet damage at a given laser_damage level, on the CURRENT ship:
## the same formula as ProgressionManager.get_weapon_damage() — 1
## base + laser levels + max(0, ship firepower − 3) — with the level
## supplied instead of read from the save file, so the card can show
## what each upgrade level buys. Ship firepower comes from the live
## selected-ship def; switching ships changes every number.
static func damage_at_laser_level(laser_level: int) -> int:
	var ship := ProgressionManager.get_selected_ship_def()
	return ProgressionManager.BASE_WEAPON_DAMAGE + laser_level + maxi(0, int(ship.get("firepower", 3)) - 3)


## Max laser_damage level from the real upgrade def (-1 when the def
## is missing, so the card says so instead of guessing a max).
static func laser_max_level() -> int:
	var def := ProgressionManager.get_upgrade_def("laser_damage")
	if def.is_empty():
		return -1
	return int(def.get("max_level", -1))


## Hits to destroy at the laser levels that matter: no upgrade (0),
## the player's current level, and the maxed level — de-duplicated,
## in ascending order. Each row: {laser_level, damage, hits}. When
## the max level is not in config, no maxed row is returned (the
## card says so rather than inventing one).
static func hits_by_laser_level(hp: int) -> Array[Dictionary]:
	var current := ProgressionManager.get_upgrade_level("laser_damage")
	var max_level := laser_max_level()
	var levels: Array[int] = [0]
	if current != 0:
		levels.append(current)
	if max_level > 0 and max_level != current and max_level != 0:
		levels.append(max_level)
	var rows: Array[Dictionary] = []
	for level in levels:
		var dmg := damage_at_laser_level(level)
		rows.append({"laser_level": level, "damage": dmg, "hits": hits_to_destroy(hp, dmg)})
	return rows


## Nova bombs to destroy: 1 for a normal enemy / asteroid (the bomb
## destroys anything in range outright); a boss needs ceil(hp / 10).
static func nova_bombs_to_destroy(hp: int, is_boss: bool) -> int:
	if not is_boss:
		return 1
	return hits_to_destroy(hp, BOMB_DAMAGE_BOSS)


## Ram damage: a normal enemy / asteroid is destroyed outright
## (999 = the take_hit value that kills anything); a boss takes 2.
## Either way the player loses 1 life on the ram.
static func ram_damage(is_boss: bool) -> int:
	return RAM_DAMAGE_BOSS if is_boss else 999


## Exact: whole shots needed at the current weapon damage.
static func hits_to_destroy(hp: int, damage: int) -> int:
	if damage <= 0:
		return -1
	return int(ceil(float(hp) / float(damage)))


## Estimate: time to fire the needed shots plus the last shot's
## travel over the assumed range. Labelled an estimate on the card
## — the enemy closes in, dodges and fires back, so real fights vary.
static func estimated_ttk(hp: int, damage: int, fire_interval: float) -> float:
	var hits := hits_to_destroy(hp, damage)
	if hits <= 0:
		return -1.0
	var travel := TTK_ASSUMED_RANGE_PX / PlayerBullet.SPEED
	return float(hits - 1) * fire_interval + travel


## Wave scaling note, from the spawner's own constants.
static func scaling_note() -> String:
	return "Wave 1 / NORMAL values. Enemies get tougher every wave: HP +%d%% per wave past 1, plus a compounding term that makes late-wave enemies much tougher (+1.2%% x (wave-1) squared), and speed +%d%% per wave past 1 (speed caps at +50%%), times the difficulty multiplier." % [
		int(Spawner.WAVE_HP_SCALE_PER_WAVE * 100.0),
		int(Spawner.WAVE_SPEED_SCALE_PER_WAVE * 100.0),
	]
