class_name AchievementTracker
extends RefCounted
## AchievementTracker — unlock logic for data/achievements.json. Phase 7.
## Pure evaluation: Main feeds it game events, it returns the ids that
## newly unlocked. It never touches the save file itself — Main persists
## the unlocked set (so unlocks and the save write stay in one place).
## Definitions come from the JSON file; unknown ids are never unlocked.

var definitions: Dictionary = {}
var unlocked: Dictionary = {}


func _init() -> void:
	definitions = {}
	var data := _load_json("res://data/achievements.json")
	for entry in data.get("achievements", []):
		definitions[str(entry.get("id", ""))] = entry


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("[AchievementTracker] Missing data file: %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		push_warning("[AchievementTracker] Bad JSON in %s" % path)
		return {}
	var data = json.data
	if data is Dictionary:
		return data
	return {}


## Replace the unlocked set (from the save file) — call after loading.
func set_unlocked(saved: Dictionary) -> void:
	unlocked = saved.duplicate()


## Mark `achievement_id` unlocked if it exists and is not already.
## Returns true only on a NEW unlock.
func _unlock(achievement_id: String) -> bool:
	if not definitions.has(achievement_id):
		return false
	if bool(unlocked.get(achievement_id, false)):
		return false
	unlocked[achievement_id] = true
	return true


func get_name(achievement_id: String) -> String:
	var def: Dictionary = definitions.get(achievement_id, {})
	return str(def.get("name", achievement_id))


## --- Event hooks. Each returns the ids newly unlocked by that event. ---

## An enemy ship was destroyed (bosses excluded — they have their own).
func on_enemy_killed(run_kills: int) -> Array:
	var newly: Array = []
	if run_kills >= 1 and _unlock("first_blood"):
		newly.append("first_blood")
	if run_kills >= 25 and _unlock("rampage"):
		newly.append("rampage")
	if run_kills >= 100 and _unlock("exterminator"):
		newly.append("exterminator")
	return newly


## A boss was defeated. `run_boss_kills` is the count this run.
func on_boss_defeated(run_boss_kills: int) -> Array:
	var newly: Array = []
	if _unlock("boss_slayer"):
		newly.append("boss_slayer")
	if run_boss_kills >= 3 and _unlock("legend"):
		newly.append("legend")
	if run_boss_kills >= 5 and _unlock("boss_hunter"):
		newly.append("boss_hunter")
	return newly


## A wave was cleared. `hits_taken` is true if the player lost a life
## (or a shield charge) during that wave.
func on_wave_cleared(cleared_wave: int, hits_taken: bool) -> Array:
	var newly: Array = []
	if cleared_wave >= 3 and _unlock("wave3_survivor"):
		newly.append("wave3_survivor")
	if cleared_wave >= 5 and _unlock("wave5_survivor"):
		newly.append("wave5_survivor")
	if not hits_taken and _unlock("untouchable"):
		newly.append("untouchable")
	return newly


## A wave started (wave == level).
func on_wave_started(wave: int) -> Array:
	var newly: Array = []
	if wave >= 10 and _unlock("survivor"):
		newly.append("survivor")
	if wave >= 20 and _unlock("deep_space"):
		newly.append("deep_space")
	return newly


## Run score reached `score` (checked on every score change).
func on_score(score: int) -> Array:
	var newly: Array = []
	if score >= 5000 and _unlock("sharpshooter"):
		newly.append("sharpshooter")
	if score >= 25000 and _unlock("high_scorer"):
		newly.append("high_scorer")
	if score >= 100000 and _unlock("score_legend"):
		newly.append("score_legend")
	return newly


## Run coins reached `coins` (checked on every coin change).
func on_coins(coins: int) -> Array:
	var newly: Array = []
	if coins >= 1000 and _unlock("millionaire"):
		newly.append("millionaire")
	if coins >= 5000 and _unlock("treasure_hunter"):
		newly.append("treasure_hunter")
	return newly


## Cumulative enemy bullets cleared by nova bombs (persisted total).
func on_bombs_cleared(total_cleared: int) -> Array:
	var newly: Array = []
	if total_cleared >= 50 and _unlock("bomb_squad"):
		newly.append("bomb_squad")
	return newly


## Games played (persisted total, checked when a run is banked).
func on_games_played(total_games: int) -> Array:
	var newly: Array = []
	if total_games >= 10 and _unlock("veteran"):
		newly.append("veteran")
	if total_games >= 25 and _unlock("dedicated_pilot"):
		newly.append("dedicated_pilot")
	if total_games >= 50 and _unlock("ace_pilot"):
		newly.append("ace_pilot")
	return newly
