extends Node
## SaveManager — local persistent save data for Galaxy Striker.
## Phase 1: file format (user://save_data.json), validation, defaults.
## No gameplay data is read or written yet — later phases call
## load_data() / save_data(). Corrupt or invalid saves are rejected
## and replaced with defaults; nothing is ever trusted blindly.
## Registered as an autoload in project.godot.

const SAVE_PATH := "user://save_data.json"
const SAVE_VERSION := 1

signal save_loaded(data: Dictionary)
signal save_written

## 6-ship roster (2026-12-09, SHIPS_PLAN.md §4): legacy ship ids from
## the old 4-ship roster map to new ids BY ROLE — what the player
## bought, not the price. Ownership migrates, coins do not move:
## nebula owners (paid 8000) keep orion (now 12000), solaris owners
## (paid 12000) keep celestia (now 20000). No extra charge, no refund.
const LEGACY_SHIP_IDS := {
	"striker_mk1": "aurora",
	"viper_mk2": "vulcan",
	"nebula_hawk": "orion",
	"solaris_prime": "celestia",
}
## The current roster — any id that is neither new nor legacy is
## dropped, never kept as a dead id.
const VALID_SHIP_IDS := ["aurora", "vulcan", "nyx", "orion", "zenith", "celestia"]


func default_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"player": {
			"xp": 0,
			"level": 1,
			# New players start with 500 coins (2026-12-09, Ben's
			# call — he asked 500 vs 1000 vs 2250, Ruhi picked 500):
			# buys 2-3 early upgrades (engine_boost 150, fire_rate
			# 180, hull_plating 200) so a new player can try the
			# shop right away; cannot buy a ship (cheapest is
			# Vulcan at 5000); and does not trip the 'millionaire'
			# achievement (coins >= 1000) on first launch. Fresh
			# saves only — existing saves keep their own coins.
			"coins": 500,
			"unlocked_ships": ["aurora"],
			"selected_ship": "aurora",
			"weapon_levels": {},
			"skins": ["default"],
			"selected_skin": "default",
			# Pilot Guide (2026-12-09, Job 2): false until the player
			# finishes the first-launch guide (SKIP or START GAME).
			# Old saves get this via _migrate_missing_keys().
			"pilot_guide_seen": false,
		},
		"stats": {
			"high_score": 0,
			"best_campaign_stage": 0,
			"total_kills": 0,
			"total_play_time_sec": 0,
			"games_played": 0,
			"bomb_bullets_cleared": 0,
		},
		"achievements": {},
		"settings": {
			"music_volume": 0.8,
			"sfx_volume": 0.8,
			"auto_fire": true,
			"vibration": true,
			"difficulty": "normal",
			# Phase 8: graphics quality — "high" (full effects) or
			# "low" (no debris/nebulae, halved shake) for low-end phones.
			# UI workstream: "medium" added (fewer effects than high,
			# more than low — see GameManager.get_effect_level()).
			"quality": "high",
			# UI workstream settings (all persisted, all applied —
			# see GameManager.apply_settings_dict()).
			"fps": "60",  # "30" / "60" / "unlimited"
			"screen_shake": true,
			"damage_numbers": true,
			"sensitivity": 1.0,  # control multiplier 0.5–1.5
			"handedness": "right",  # "right" / "left"
			"language": "en",  # "en" / "bn"
		},
	}


func validate_data(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	# Godot 4.3's JSON.parse returns every number as float, so a save
	# file written by save_data() loads back with float values — numeric
	# fields must accept whole-number floats as well as ints, or every
	# persisted save would be rejected (found by the Phase 6 smoke test:
	# _persist_run_stats wrote a good file that load_data then refused).
	if not data.has("version") or not _is_whole_number(data["version"]):
		return false
	if int(data["version"]) != SAVE_VERSION:
		return false
	for key in ["player", "stats", "achievements", "settings"]:
		if not data.has(key) or not (data[key] is Dictionary):
			return false
	var player: Dictionary = data["player"]
	for key in ["xp", "level", "coins"]:
		if not player.has(key) or not _is_whole_number(player[key]):
			return false
	if int(player["xp"]) < 0 or int(player["level"]) < 1 or int(player["coins"]) < 0:
		return false
	if not player.has("unlocked_ships") or not (player["unlocked_ships"] is Array):
		return false
	if not player.has("selected_ship") or not (player["selected_ship"] is String):
		return false
	var stats: Dictionary = data["stats"]
	for key in ["high_score", "total_kills", "total_play_time_sec", "games_played"]:
		if not stats.has(key) or not _is_whole_number(stats[key]):
			return false
	if int(stats["high_score"]) < 0 or int(stats["total_kills"]) < 0:
		return false
	# bomb_bullets_cleared is a Phase 7 field: old saves lack it, so it
	# is optional here and _migrate_missing_keys() fills it in on load.
	if stats.has("bomb_bullets_cleared") and not _is_whole_number(stats["bomb_bullets_cleared"]):
		return false
	var settings: Dictionary = data["settings"]
	for key in ["music_volume", "sfx_volume"]:
		if not settings.has(key):
			return false
		var v = settings[key]
		if not (v is float or v is int):
			return false
		if float(v) < 0.0 or float(v) > 1.0:
			return false
	if not settings.has("difficulty") or not (settings["difficulty"] is String):
		return false
	if not settings["difficulty"] in ["easy", "normal", "hard"]:
		return false
	# Phase 8 quality: optional on old saves (_migrate_missing_keys
	# fills it), but a present value must be valid.
	if settings.has("quality"):
		if not (settings["quality"] is String) or not settings["quality"] in ["high", "medium", "low"]:
			return false
	# UI workstream settings: optional on old saves (migration fills
	# them), validated when present.
	if settings.has("fps"):
		if not (settings["fps"] is String) or not settings["fps"] in ["30", "60", "unlimited"]:
			return false
	for bool_key in ["vibration", "screen_shake", "damage_numbers"]:
		if settings.has(bool_key) and not (settings[bool_key] is bool):
			return false
	if settings.has("sensitivity"):
		var sens = settings["sensitivity"]
		if not (sens is float or sens is int) or float(sens) < 0.5 or float(sens) > 1.5:
			return false
	if settings.has("handedness"):
		if not (settings["handedness"] is String) or not settings["handedness"] in ["right", "left"]:
			return false
	if settings.has("language"):
		if not (settings["language"] is String) or not settings["language"] in ["en", "bn"]:
			return false
	return true


## A JSON number is an int, or a float with no fractional part.
static func _is_whole_number(value: Variant) -> bool:
	if value is int:
		return true
	if value is float:
		return is_equal_approx(value, floor(value))
	return false


## Convert the whole-number floats a JSON round-trip produces back to
## ints, so the rest of the code sees the types default_data() uses.
func _normalize_numbers(data: Dictionary) -> void:
	data["version"] = int(data["version"])
	var player: Dictionary = data["player"]
	for key in ["xp", "level", "coins"]:
		player[key] = int(player[key])
	var stats: Dictionary = data["stats"]
	for key in ["high_score", "best_campaign_stage", "total_kills", "total_play_time_sec", "games_played", "bomb_bullets_cleared"]:
		if stats.has(key):
			stats[key] = int(stats[key])


## Forward compatibility (Phase 7): fill any keys a save written by an
## older phase lacks, from the current defaults — an old save must never
## be rejected (and its progress lost) just because a new field exists.
## Also sanitises the free-form collections: weapon_levels must be a
## Dictionary of whole-number 0..10 levels, unlocked_ships an Array of
## Strings, achievements a Dictionary of bools; a bad collection is
## replaced with its default instead of failing the whole file.
func _migrate_missing_keys(data: Dictionary) -> void:
	var defaults := default_data()
	for section in ["player", "stats", "settings"]:
		var target: Dictionary = data.get(section, {})
		var source: Dictionary = defaults.get(section, {})
		for key in source:
			if not target.has(key):
				target[key] = source[key].duplicate() if source[key] is Dictionary or source[key] is Array else source[key]
		data[section] = target
	if not data.has("achievements") or not (data["achievements"] is Dictionary):
		data["achievements"] = {}
	_sanitize_collections(data)


func _sanitize_collections(data: Dictionary) -> void:
	var player: Dictionary = data.get("player", {})
	# weapon_levels: {upgrade_id: level 0..10} (hangar tracks went
	# from 5 to 10 levels, 2026-12-09 — the old 0..5 clamp silently
	# cut a level-10 track back to 5 on load, so a maxed track
	# looked buyable again).
	var levels = player.get("weapon_levels", {})
	if not (levels is Dictionary):
		levels = {}
	var clean_levels := {}
	for key in (levels as Dictionary):
		var value = (levels as Dictionary)[key]
		if _is_whole_number(value):
			clean_levels[str(key)] = clampi(int(value), 0, 10)
	player["weapon_levels"] = clean_levels
	# unlocked_ships: Array of Strings; aurora (the starter) must
	# always be there. Legacy ids from the old 4-ship roster are
	# migrated through LEGACY_SHIP_IDS (§4); unknown ids are dropped.
	var ships = player.get("unlocked_ships", [])
	if not (ships is Array):
		ships = []
	var clean_ships: Array = []
	for entry in ships:
		if entry is String and str(entry) != "":
			var ship_id := str(entry)
			if LEGACY_SHIP_IDS.has(ship_id):
				ship_id = str(LEGACY_SHIP_IDS[ship_id])
			if ship_id in VALID_SHIP_IDS and not ship_id in clean_ships:
				clean_ships.append(ship_id)
	if not "aurora" in clean_ships:
		clean_ships.append("aurora")
	player["unlocked_ships"] = clean_ships
	# selected_ship must be a String that is actually unlocked.
	# A legacy selection migrates the same way as the unlocked list.
	var selected := str(player.get("selected_ship", "aurora"))
	if LEGACY_SHIP_IDS.has(selected):
		selected = str(LEGACY_SHIP_IDS[selected])
	if not selected in clean_ships:
		selected = "aurora"
	player["selected_ship"] = selected
	# achievements: {achievement_id: bool}.
	var achievements = data.get("achievements", {})
	if not (achievements is Dictionary):
		achievements = {}
	var clean_achievements := {}
	for key in (achievements as Dictionary):
		clean_achievements[str(key)] = bool((achievements as Dictionary)[key])
	data["achievements"] = clean_achievements
	data["player"] = player


func load_data() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		var fresh := default_data()
		save_loaded.emit(fresh)
		return fresh
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("[SaveManager] Could not open save file, using defaults.")
		return default_data()
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	var err := json.parse(text)
	if err != OK:
		push_warning("[SaveManager] Save file is corrupt JSON, using defaults.")
		return default_data()
	var data = json.data
	if not (data is Dictionary) or not validate_data(data):
		push_warning("[SaveManager] Save data failed validation, using defaults.")
		return default_data()
	_normalize_numbers(data)
	_migrate_missing_keys(data)
	save_loaded.emit(data)
	return data


func save_data(data: Dictionary) -> bool:
	if not validate_data(data):
		push_error("[SaveManager] Refusing to write invalid save data.")
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("[SaveManager] Could not open save file for writing.")
		return false
	file.store_string(JSON.stringify(data))
	file.close()
	save_written.emit()
	return true


func reset_to_defaults() -> Dictionary:
	var fresh := default_data()
	save_data(fresh)
	return fresh
