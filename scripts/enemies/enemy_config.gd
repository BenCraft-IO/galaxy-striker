class_name EnemyConfig
## Enemy roster registry loader (2026-12-09, Enemy Fleet phase).
## Reads res://data/enemies.json once and caches it. The JSON is
## IDENTITY only (names, categories, scene/sprite paths, first waves,
## boss defs) — gameplay numbers stay in the scenes/classes, so the
## Database never duplicates a stat. Boss defs are the exception: one
## Boss class applies a def in setup(boss_id, boss_index).
## If the file is missing or broken, the classic-boss fallback def
## below keeps the game playable (the old behaviour: 60 HP, radial
## bursts, aimed spread below half health).

const REGISTRY_PATH := "res://data/enemies.json"
const FALLBACK_BOSS_ID := "classic"

static var _registry: Dictionary = {}
static var _loaded: bool = false


static func get_registry() -> Dictionary:
	if not _loaded:
		_loaded = true
		var file := FileAccess.open(REGISTRY_PATH, FileAccess.READ)
		if file == null:
			push_error("[EnemyConfig] Could not open %s; using fallback boss def." % REGISTRY_PATH)
			_registry = {}
			return _registry
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary:
			_registry = parsed
		else:
			push_error("[EnemyConfig] %s did not parse as a Dictionary; using fallback boss def." % REGISTRY_PATH)
			_registry = {}
	return _registry


static func get_boss_order() -> Array:
	var order: Array = []
	for boss in get_registry().get("bosses", []):
		if boss is Dictionary:
			order.append(str(boss.get("id", "")))
	if order.is_empty():
		order = [FALLBACK_BOSS_ID]
	return order


static func get_boss_def(boss_id: String) -> Dictionary:
	for boss in get_registry().get("bosses", []):
		if boss is Dictionary and str(boss.get("id", "")) == boss_id:
			return boss
	return _fallback_boss_def(boss_id)


static func boss_id_for_wave(wave: int) -> String:
	var order := get_boss_order()
	if not Spawner.is_boss_wave(wave):
		return ""
	var boss_index := maxi(0, (wave - Spawner.FIRST_BOSS_WAVE) / Spawner.BOSS_WAVE_INTERVAL)
	return str(order[boss_index % order.size()])


static func boss_index_for_wave(wave: int) -> int:
	if not Spawner.is_boss_wave(wave):
		return -1
	return maxi(0, (wave - Spawner.FIRST_BOSS_WAVE) / Spawner.BOSS_WAVE_INTERVAL)


static func get_enemy_def(enemy_id: String) -> Dictionary:
	for enemy in get_registry().get("enemies", []):
		if enemy is Dictionary and str(enemy.get("id", "")) == enemy_id:
			return enemy
	return {}


static func get_enemy_defs() -> Array:
	return get_registry().get("enemies", [])


static func get_boss_defs() -> Array:
	return get_registry().get("bosses", [])


## The old boss, exactly as it played before this phase: 60 base HP,
## radial bursts of 16, aimed 5-missile spread below half health.
static func _fallback_boss_def(boss_id: String) -> Dictionary:
	return {
		"id": boss_id,
		"name": "Classic",
		"display_name": "CLASSIC",
		"wave": Spawner.FIRST_BOSS_WAVE,
		"base_hp": Boss.BASE_HP,
		"score": 1000,
		"sprite": "res://assets/ships/bosses/boss_a2.png",
		"burst_count": Boss.BURST_COUNT,
		"burst_interval": Boss.BURST_INTERVAL,
		"burst_interval_p2": Boss.BURST_INTERVAL_P2,
		"burst_speed": Boss.BURST_SPEED,
		"spread_count": Boss.SPREAD_COUNT,
		"spread_interval": Boss.SPREAD_INTERVAL,
		"spread_speed": Boss.SPREAD_SPEED,
		"telegraph": Boss.TELEGRAPH_TIME,
		"special": "The original capital ship.",
		"strategy": "Keep moving sideways through the gaps in each radial burst.",
		"phases": [
			{"threshold": 1.0, "attacks": ["radial"], "description": "Phase 1: 16-bullet radial bursts every 2.6 s."},
			{"threshold": 0.5, "attacks": ["radial", "aimed_spread"], "description": "Phase 2 (below 50% health): bursts every 1.8 s plus a 5-missile aimed spread every 2.2 s."},
		],
	}
