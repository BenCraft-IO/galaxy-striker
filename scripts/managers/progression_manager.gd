extends Node
## ProgressionManager — shop economy, ship/upgrade purchases, XP curve
## and the gameplay stats those purchases change. Phase 7.
##
## NOTE: this script has NO class_name on purpose — it is registered as
## the "ProgressionManager" autoload in project.godot, and a class_name
## with the same name would hide the singleton (parse error). Other
## scripts reach it through the autoload name, including its static
## XP-curve helpers (ProgressionManager.level_for_xp(...)).
##
## All purchases go through here and are validated before anything is
## written — price, ownership, max level and coin balance are checked
## against the save file, never against a value the caller supplies.
## Nothing here trusts client-provided progression values: the save file
## is the only source of truth, and every write re-validates via
## SaveManager.save_data().
## Registered as an autoload in project.godot (after SaveManager).

# XP curve: total XP needed to reach level L is 50 * L * (L - 1)
# (L1: 0, L2: 100, L3: 300, L4: 600, L5: 1000, ...). Each level-up
# grants 50 * new_level coins, paid immediately at level-up time.
const XP_CURVE_FACTOR: int = 50
const LEVEL_UP_COINS_PER_LEVEL: int = 50

# Base ship values (Aurora is the reference: exactly the Phase 2
# numbers, so buying nothing changes nothing).
# Device-feedback fix (2026-12-08): 420 px/s felt sluggish on Ben's
# 2048 px wide phone (nearly 5 s to cross the screen) — 640 px/s
# crosses in ~3 s and the ship finally keeps up with the finger.
const BASE_WEAPON_DAMAGE: int = 1
const BASE_FIRE_INTERVAL: float = 0.15
const BASE_SHIP_SPEED: float = 640.0

var _upgrades: Dictionary = {}
var _ships: Dictionary = {}


func _ready() -> void:
	var upgrade_list: Array = _load_data_file("res://data/upgrades.json").get("upgrades", [])
	var ship_list: Array = _load_data_file("res://data/ships.json").get("ships", [])
	# Index by id for O(1) lookups.
	var by_id := {}
	for u in upgrade_list:
		by_id[str(u.get("id", ""))] = u
	_upgrades = by_id
	by_id = {}
	for s in ship_list:
		by_id[str(s.get("id", ""))] = s
	_ships = by_id
	print("[ProgressionManager] Loaded %d upgrade tracks, %d ships." % [_upgrades.size(), _ships.size()])


func _load_data_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("[ProgressionManager] Missing data file: %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		push_warning("[ProgressionManager] Bad JSON in %s" % path)
		return {}
	var data = json.data
	if data is Dictionary:
		return data
	return {}

# ------------------------------------------------------------------ XP curve

## Total XP required to reach `level` (level 1 needs 0).
static func xp_needed_for_level(level: int) -> int:
	if level <= 1:
		return 0
	return XP_CURVE_FACTOR * level * (level - 1)


## Player level for a banked+run XP total.
static func level_for_xp(total_xp: int) -> int:
	var level := 1
	while total_xp >= xp_needed_for_level(level + 1):
		level += 1
	return level


## Coins granted for reaching `new_level` (one grant per level gained).
static func level_up_reward(new_level: int) -> int:
	return LEVEL_UP_COINS_PER_LEVEL * new_level

# ------------------------------------------------------------ upgrade shop

func get_upgrade_def(upgrade_id: String) -> Dictionary:
	return _upgrades.get(upgrade_id, {}) as Dictionary


func get_upgrade_level(upgrade_id: String) -> int:
	var data := SaveManager.load_data()
	var levels: Dictionary = (data.get("player", {}) as Dictionary).get("weapon_levels", {})
	return int(levels.get(upgrade_id, 0))


## Cost of the next level, or -1 when the track is maxed / unknown.
func get_upgrade_cost(upgrade_id: String) -> int:
	var def := get_upgrade_def(upgrade_id)
	if def.is_empty():
		return -1
	var level := get_upgrade_level(upgrade_id)
	if level >= int(def.get("max_level", 0)):
		return -1
	return int(def.get("base_cost", 0)) + int(def.get("cost_per_level", 0)) * level


## Buy the next level of an upgrade track. Validates (unknown id, max
## level, coin balance) against the save file before writing anything.
## Returns {"ok": bool, "error": String, "level": int, "coins": int}.
func purchase_upgrade(upgrade_id: String) -> Dictionary:
	var def := get_upgrade_def(upgrade_id)
	if def.is_empty():
		return {"ok": false, "error": "unknown_upgrade", "level": 0, "coins": 0}
	var data := SaveManager.load_data()
	var player: Dictionary = data.get("player", {})
	var levels: Dictionary = player.get("weapon_levels", {})
	var level := int(levels.get(upgrade_id, 0))
	var max_level := int(def.get("max_level", 0))
	if level >= max_level:
		return {"ok": false, "error": "max_level", "level": level, "coins": int(player.get("coins", 0))}
	var cost := int(def.get("base_cost", 0)) + int(def.get("cost_per_level", 0)) * level
	var coins := int(player.get("coins", 0))
	if coins < cost:
		return {"ok": false, "error": "not_enough_coins", "level": level, "coins": coins}
	levels[upgrade_id] = level + 1
	player["weapon_levels"] = levels
	player["coins"] = coins - cost
	data["player"] = player
	if not SaveManager.save_data(data):
		return {"ok": false, "error": "save_failed", "level": level, "coins": coins}
	print("[ProgressionManager] Upgrade bought: %s -> LVL %d (%d coins)." % [upgrade_id, level + 1, cost])
	return {"ok": true, "error": "", "level": level + 1, "coins": coins - cost}

# -------------------------------------------------------------- ship shop

func get_ship_def(ship_id: String) -> Dictionary:
	return _ships.get(ship_id, {}) as Dictionary


func get_ship_cost(ship_id: String) -> int:
	var def := get_ship_def(ship_id)
	if def.is_empty():
		return -1
	if bool(def.get("unlocked", false)):
		return 0
	return int(def.get("cost", 0))


## Minimum player level required to buy/unlock a ship (0 = no gate).
## Celestia carries min_level 50 in ships.json (Ben's call, 2026-12-09):
## the last ship stays a real goal until the player reaches campaign
## level 50-60 — "level" here is the campaign level (best_campaign_stage,
## the same level the level-select screen shows), NOT the XP level. Even
## with the 20,000 coins in hand, a player below level 50 cannot buy it.
func get_ship_min_level(ship_id: String) -> int:
	var def := get_ship_def(ship_id)
	if def.is_empty():
		return 0
	return int(def.get("min_level", 0))


## The player's campaign level: the highest campaign stage ever
## reached (stats.best_campaign_stage). This is the level the
## ship level-gates (Celestia) and the level-100 reward measure.
func get_campaign_level() -> int:
	var data := SaveManager.load_data()
	return int((data.get("stats", {}) as Dictionary).get("best_campaign_stage", 0))


func is_ship_unlocked(ship_id: String) -> bool:
	var data := SaveManager.load_data()
	var unlocked: Array = (data.get("player", {}) as Dictionary).get("unlocked_ships", [])
	return ship_id in unlocked


## Buy a locked ship. Validates (unknown id, already owned, coin
## balance, level gate) against the save file before writing anything.
## The coin check runs first: a player who cannot afford the ship hears
## "not enough coins" (the existing smoke test expects that for
## Celestia at low coins); the level gate fires only once they can
## afford it — that is the real blocker for Celestia below level 50.
func purchase_ship(ship_id: String) -> Dictionary:
	var def := get_ship_def(ship_id)
	if def.is_empty():
		return {"ok": false, "error": "unknown_ship", "coins": 0}
	var data := SaveManager.load_data()
	var player: Dictionary = data.get("player", {})
	var unlocked: Array = player.get("unlocked_ships", [])
	if ship_id in unlocked:
		return {"ok": false, "error": "already_owned", "coins": int(player.get("coins", 0))}
	var cost := int(def.get("cost", 0))
	var coins := int(player.get("coins", 0))
	if coins < cost:
		return {"ok": false, "error": "not_enough_coins", "coins": coins}
	var min_level := get_ship_min_level(ship_id)
	if min_level > 0 and get_campaign_level() < min_level:
		return {"ok": false, "error": "level_locked", "coins": int(player.get("coins", 0))}
	unlocked.append(ship_id)
	player["unlocked_ships"] = unlocked
	player["coins"] = coins - cost
	data["player"] = player
	if not SaveManager.save_data(data):
		return {"ok": false, "error": "save_failed", "coins": coins}
	print("[ProgressionManager] Ship bought: %s (%d coins)." % [ship_id, cost])
	return {"ok": true, "error": "", "coins": coins - cost}


## Select an owned ship (persists immediately). Returns false when the
## ship is not owned — a locked ship can never become selected.
func select_ship(ship_id: String) -> bool:
	if not is_ship_unlocked(ship_id):
		return false
	var data := SaveManager.load_data()
	var player: Dictionary = data.get("player", {})
	player["selected_ship"] = ship_id
	data["player"] = player
	return SaveManager.save_data(data)


## Unlock a ship for FREE via rewarded ads (AdsManager, 2026-12-09):
## the player watched ads_needed ads instead of paying coins. Same
## validation as purchase_ship (unknown id, already owned, level gate)
## minus the coin check — no coins are ever spent here. Returns the same
## {"ok", "error", "coins"} shape as purchase_ship.
func unlock_ship_free(ship_id: String) -> Dictionary:
	var def := get_ship_def(ship_id)
	if def.is_empty():
		return {"ok": false, "error": "unknown_ship", "coins": 0}
	var data := SaveManager.load_data()
	var player: Dictionary = data.get("player", {})
	var unlocked: Array = player.get("unlocked_ships", [])
	if ship_id in unlocked:
		return {"ok": false, "error": "already_owned", "coins": int(player.get("coins", 0))}
	var min_level := get_ship_min_level(ship_id)
	if min_level > 0 and get_campaign_level() < min_level:
		return {"ok": false, "error": "level_locked", "coins": int(player.get("coins", 0))}
	unlocked.append(ship_id)
	player["unlocked_ships"] = unlocked
	data["player"] = player
	if not SaveManager.save_data(data):
		return {"ok": false, "error": "save_failed", "coins": int(player.get("coins", 0))}
	print("[ProgressionManager] Ship unlocked via ads: %s (0 coins)." % ship_id)
	return {"ok": true, "error": "", "coins": int(player.get("coins", 0))}


## Unlock a skin for FREE via rewarded ads (AdsManager, 2026-12-09).
## Skins live in player.skins (["default"] today); no skin shop UI
## exists yet, so this is the manager-level unlock the future shop
## (and ad-unlock buttons there) will call. Same shape as above.
func unlock_skin_free(skin_id: String) -> Dictionary:
	if skin_id.strip_edges() == "":
		return {"ok": false, "error": "unknown_skin", "coins": 0}
	var data := SaveManager.load_data()
	var player: Dictionary = data.get("player", {})
	var skins: Array = player.get("skins", ["default"])
	if skin_id in skins:
		return {"ok": false, "error": "already_owned", "coins": int(player.get("coins", 0))}
	skins.append(skin_id)
	player["skins"] = skins
	data["player"] = player
	if not SaveManager.save_data(data):
		return {"ok": false, "error": "save_failed", "coins": int(player.get("coins", 0))}
	print("[ProgressionManager] Skin unlocked via ads: %s (0 coins)." % skin_id)
	return {"ok": true, "error": "", "coins": int(player.get("coins", 0))}


func get_selected_ship_id() -> String:
	var data := SaveManager.load_data()
	return str((data.get("player", {}) as Dictionary).get("selected_ship", "aurora"))


func get_selected_ship_def() -> Dictionary:
	return get_ship_def(get_selected_ship_id())

# -------------------------------------------------- gameplay stat getters
# All read the save file, so a purchase mid-session applies on the next
# run (and on the next reset_player within a run — Main respawns the
# player per run, never mid-run).

## Bullet damage: 1 base + laser_damage levels + selected ship firepower
## bonus (firepower 3 is the baseline; each point above adds +1).
func get_weapon_damage() -> int:
	var damage := BASE_WEAPON_DAMAGE + get_upgrade_level("laser_damage")
	var ship := get_selected_ship_def()
	damage += maxi(0, int(ship.get("firepower", 3)) - 3)
	return damage


## Seconds between shots: -10% per fire_rate level (multiplicative),
## times the selected ship's fire_rate stat (SHIPS_PLAN.md §3: stat 3
## = 1.00x, 5 = 0.86x, 2 = 1.07x, 4 = 0.93x — same pattern as speed).
func get_fire_interval() -> float:
	var ship := get_selected_ship_def()
	var ship_mult := 1.0 - 0.07 * float(int(ship.get("fire_rate", 3)) - 3)
	return BASE_FIRE_INTERVAL * pow(0.9, float(get_upgrade_level("fire_rate"))) * ship_mult


## Ship speed: selected-ship multiplier (speed stat 3 = 1.0x, each point
## +/- 0.1x) times +8% per engine_boost level.
func get_ship_speed() -> float:
	var ship := get_selected_ship_def()
	var mult := 0.7 + 0.1 * float(int(ship.get("speed", 3)))
	mult *= 1.0 + 0.08 * float(get_upgrade_level("engine_boost"))
	return BASE_SHIP_SPEED * mult


## Bonus starting lives: +1 per hull_plating level, plus the selected
## ship's hull bonus (hull 3 is the baseline; each point above adds +1,
## each point below subtracts 1). May be negative — GameManager clamps
## the total starting lives to at least 1.
func get_bonus_lives() -> int:
	var bonus := get_upgrade_level("hull_plating")
	var ship := get_selected_ship_def()
	bonus += int(ship.get("hull", 3)) - 3
	return bonus


## Shield charges at run start: one per shield_capacity level, plus
## the selected ship's bonus_shield_charges (SHIPS_PLAN.md §3: only
## zenith's Ghost Field grants +1 — a free shield_capacity level for
## a 16000-coin ship). Each charge absorbs one hit (PlayerShip.take_hit).
func get_shield_charges() -> int:
	var ship := get_selected_ship_def()
	return get_upgrade_level("shield_capacity") + int(ship.get("bonus_shield_charges", 0))
