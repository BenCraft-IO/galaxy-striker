extends Node
## GameManager — global game state, run data and signals.
## Phase 6: State.VICTORY (boss-wave clear) and GameManager.auto_fire
## (default true, from the save settings) — the player ship shoots on
## its own while auto-fire is on; the Settings screen toggles it.
## Phase 7: banked XP / player level with live level-ups (add_xp checks
## the ProgressionManager curve against banked + run XP and emits
## level_up; Main persists the new level and pays the coin reward), run
## kill counters for achievements.
## Life system (2026-12-08, cap raised 2026-12-09): every run starts
## with exactly STARTING_LIVES (5). The old difficulty/upgrade-scaled
## starting lives are retired; the extra-life power-ups are the only
## way to go above the starting lives, capped at MAX_LIVES (7) — HEAL
## restores a life up to the cap, and the LIFE (heart) power-up adds
## an extra life up to the cap.
##
## Wave/level mapping (Phase 5 decision): wave == level. One wave is one
## level; GameManager.get_level() returns the current wave. The spawner
## advances waves; the HUD (Phase 6) can use either name.

enum State { MENU, PLAYING, PAUSED, VICTORY, GAME_OVER }
enum Difficulty { EASY, NORMAL, HARD }
enum GraphicsQuality { LOW, MEDIUM, HIGH }

const GAME_VERSION := "0.1.0-phase9"
const GAME_NAME := "Galaxy Striker"
const MAX_LIVES := 7
const STARTING_LIVES := 5

# --- Wave-clear awards (single source of truth for Phase 7) ------------
# Awarded once per cleared wave: score 100 * wave, coins 10 + 5 * wave,
# XP 25 * wave. Boss defeat awards an extra flat bonus on top (the boss
# kill itself already awards its score_value).
const WAVE_CLEAR_SCORE_PER_WAVE := 100
const WAVE_CLEAR_COINS_BASE := 20
const WAVE_CLEAR_COINS_PER_WAVE := 10
const WAVE_CLEAR_XP_PER_WAVE := 25
const BOSS_DEFEAT_SCORE := 500
const BOSS_DEFEAT_COINS := 50
const BOSS_DEFEAT_XP := 100

signal state_changed(new_state: State)
signal score_changed(new_score: int)
signal coins_changed(new_coins: int)
signal xp_changed(new_xp: int)
signal lives_changed(new_lives: int)
signal wave_changed(new_wave: int)
signal difficulty_changed(new_difficulty: Difficulty)
signal level_up(new_level: int, coins_reward: int)
signal settings_changed(key: String)
signal language_changed(new_language: String)

var state: State = State.MENU
var score: int = 0
var coins: int = 0
var xp: int = 0
var lives: int = STARTING_LIVES
var wave: int = 1
var difficulty: Difficulty = Difficulty.NORMAL
var auto_fire: bool = true
# Phase 8 low quality (from settings.quality): no debris shards, no
# nebulae, halved screen shake. Set by Main._apply_saved_settings().
# UI workstream: replaced by graphics_quality (LOW/MEDIUM/HIGH);
# low_quality is kept as a derived mirror so every existing reader
# (Main, starfield, impact effects, smoke test) keeps working.
var low_quality: bool = false
var graphics_quality: GraphicsQuality = GraphicsQuality.HIGH
# UI workstream settings (persisted in save settings, applied by
# apply_settings_dict() at boot from UIManager, and live by the
# Settings screen). Consumption points that live outside the UI
# files are listed in the UI workstream report — see the wiring list.
var fps_preference: String = "60"  # "30" / "60" / "unlimited"
var vibration_enabled: bool = true
var screen_shake_enabled: bool = true
var show_damage_numbers: bool = true
var control_sensitivity: float = 1.0  # 0.5–1.5 multiplier
var left_handed: bool = false
var language: String = "en"  # "en" / "bn"
# Phase 7 progression (loaded from the save at boot by Main): banked XP
# and level survive across runs; run XP/xp is reset per run (reset_run).
var banked_xp: int = 0
var player_level: int = 1
var run_kills: int = 0
var run_boss_kills: int = 0


func _ready() -> void:
	print("[GameManager] %s v%s ready. State: MENU" % [GAME_NAME, GAME_VERSION])


# ------------------------------------------------------------- settings
# UI workstream: one place where every persisted setting is read,
# validated and applied. Called by UIManager at boot (it owns the
# loaded save) and by the Settings screen after a reset. Main's
# _apply_saved_settings() still applies difficulty / volumes /
# auto-fire / low_quality from the same save — the two paths agree
# because both read the same settings dictionary.

func apply_settings_dict(settings: Dictionary) -> void:
	set_graphics_quality(_quality_from_string(str(settings.get("quality", "high"))))
	set_fps_preference(str(settings.get("fps", "60")))
	vibration_enabled = bool(settings.get("vibration", true))
	screen_shake_enabled = bool(settings.get("screen_shake", true))
	show_damage_numbers = bool(settings.get("damage_numbers", true))
	control_sensitivity = clampf(float(settings.get("sensitivity", 1.0)), 0.5, 1.5)
	left_handed = str(settings.get("handedness", "right")) == "left"
	set_language(str(settings.get("language", "en")))


func set_graphics_quality(quality: GraphicsQuality) -> void:
	graphics_quality = quality
	low_quality = quality == GraphicsQuality.LOW
	settings_changed.emit("quality")


func _quality_from_string(value: String) -> GraphicsQuality:
	match value:
		"low":
			return GraphicsQuality.LOW
		"medium":
			return GraphicsQuality.MEDIUM
		_:
			return GraphicsQuality.HIGH


func get_quality_string() -> String:
	match graphics_quality:
		GraphicsQuality.LOW:
			return "low"
		GraphicsQuality.MEDIUM:
			return "medium"
		_:
			return "high"


## Effect budget for consumers: 0 = low (no debris/nebulae, halved
## shake), 1 = medium (debris capped, nebulae on, full shake),
## 2 = high (everything). Main/starfield/impact_effect read this
## (see the UI workstream wiring list in the final report).
func get_effect_level() -> int:
	match graphics_quality:
		GraphicsQuality.LOW:
			return 0
		GraphicsQuality.MEDIUM:
			return 1
		_:
			return 2


func set_fps_preference(value: String) -> void:
	if not value in ["30", "60", "unlimited"]:
		value = "60"
	fps_preference = value
	apply_fps()
	settings_changed.emit("fps")


## Fully wired here: Engine.max_fps is the consumption point and it
## lives in this function. 0 = no cap (Godot's unlimited value).
func apply_fps() -> void:
	match fps_preference:
		"30":
			Engine.max_fps = 30
		"60":
			Engine.max_fps = 60
		_:
			Engine.max_fps = 0


func set_language(new_language: String) -> void:
	if not new_language in ["en", "bn"]:
		new_language = "en"
	if new_language == language:
		return
	language = new_language
	language_changed.emit(language)
	settings_changed.emit("language")


func set_control_sensitivity(value: float) -> void:
	control_sensitivity = clampf(value, 0.5, 1.5)
	settings_changed.emit("sensitivity")


func set_left_handed(value: bool) -> void:
	left_handed = value
	settings_changed.emit("handedness")


func set_vibration_enabled(value: bool) -> void:
	vibration_enabled = value
	settings_changed.emit("vibration")


func set_screen_shake_enabled(value: bool) -> void:
	screen_shake_enabled = value
	settings_changed.emit("screen_shake")


func set_show_damage_numbers(value: bool) -> void:
	show_damage_numbers = value
	settings_changed.emit("damage_numbers")


## The one vibration call site gameplay code should use: honours the
## setting, so a disabled vibration never buzzes the phone.
func vibrate(duration_ms: int = 50) -> void:
	if not vibration_enabled:
		return
	Input.vibrate_handheld(duration_ms)


func set_state(new_state: State) -> void:
	if new_state == state:
		return
	state = new_state
	state_changed.emit(state)


func add_score(amount: int) -> void:
	score += amount
	score_changed.emit(score)


func add_coins(amount: int) -> void:
	coins += amount
	coins_changed.emit(coins)


func add_xp(amount: int) -> void:
	xp += amount
	xp_changed.emit(xp)
	# Phase 7 level-up: total XP (banked + this run) against the
	# ProgressionManager curve. Each level gained emits level_up once;
	# Main persists the level and pays the coin reward.
	var total := banked_xp + xp
	var target_level := ProgressionManager.level_for_xp(total)
	while player_level < target_level:
		player_level += 1
		level_up.emit(player_level, ProgressionManager.level_up_reward(player_level))


## Load the banked progression from the save file (called by Main at
## boot and whenever the save is reloaded under the game).
func load_progression(saved_banked_xp: int, saved_level: int) -> void:
	banked_xp = maxi(0, saved_banked_xp)
	player_level = maxi(1, saved_level)


## Total XP (banked + this run).
func get_total_xp() -> int:
	return banked_xp + xp


## Progress toward the next level: {"into": xp into this level,
## "needed": xp to reach the next level} — for the HUD XP display.
func get_xp_progress() -> Dictionary:
	var into: int = get_total_xp() - ProgressionManager.xp_needed_for_level(player_level)
	var needed: int = ProgressionManager.xp_needed_for_level(player_level + 1) - ProgressionManager.xp_needed_for_level(player_level)
	return {"into": into, "needed": needed}


func lose_life() -> void:
	lives = maxi(0, lives - 1)
	lives_changed.emit(lives)


func set_wave(new_wave: int) -> void:
	if new_wave == wave:
		return
	wave = new_wave
	wave_changed.emit(wave)


## Wave == level (Phase 5 mapping). The spawner owns wave progression;
## this is the canonical "current level" for the HUD and Phase 7.
func get_level() -> int:
	return wave


# ------------------------------------------------------------- difficulty

func set_difficulty(new_difficulty: Difficulty) -> void:
	if new_difficulty == difficulty:
		return
	difficulty = new_difficulty
	difficulty_changed.emit(difficulty)


func get_enemy_hp_multiplier() -> float:
	match difficulty:
		Difficulty.EASY:
			return 0.75
		Difficulty.HARD:
			return 1.25
		_:
			return 1.0


func get_enemy_bullet_speed_multiplier() -> float:
	match difficulty:
		Difficulty.EASY:
			return 0.8
		Difficulty.HARD:
			return 1.25
		_:
			return 1.0


func get_spawn_interval_multiplier() -> float:
	match difficulty:
		Difficulty.EASY:
			return 1.25
		Difficulty.HARD:
			return 0.8
		_:
			return 1.0


func get_starting_lives() -> int:
	# Life system (2026-12-08, Ben's brief, cap raised 2026-12-09):
	# every new game starts with EXACTLY STARTING_LIVES (5) — no
	# difficulty scaling, no upgrade bonus. The old rule (easy 4 /
	# normal 3 / hard 2 + hull_plating and ship-hull bonus lives) is
	# retired: difficulty still scales enemy HP / bullet speed /
	# spawn rate, and the extra-life power-ups (HEAL restores, LIFE
	# adds) are the only way to go above 5, capped at MAX_LIVES (7).
	# ProgressionManager.get_bonus_lives() is kept for compatibility
	# but no longer feeds starting lives (see the remaining-issue
	# note: the hull_plating shop text still promises +lives).
	return STARTING_LIVES


# ------------------------------------------------------ progression awards

## Awards for clearing a wave. Returns the amounts awarded so the caller
## (Main) can show them in the wave banner. Single place for Phase 7.
func award_wave_clear(cleared_wave: int) -> Dictionary:
	var amounts := {
		"score": WAVE_CLEAR_SCORE_PER_WAVE * cleared_wave,
		"coins": WAVE_CLEAR_COINS_BASE + WAVE_CLEAR_COINS_PER_WAVE * cleared_wave,
		"xp": WAVE_CLEAR_XP_PER_WAVE * cleared_wave,
	}
	add_score(amounts["score"])
	add_coins(amounts["coins"])
	add_xp(amounts["xp"])
	return amounts


## Extra flat bonus when a boss is defeated (on top of the boss kill
## score and the wave-clear award that follows). Tiered by boss
## index (ENEMY_PLAN.md §10c): +25% per tier, rounded — Classic
## (tier 0) is the old flat 500/50/100, Omega (tier 6) is
## 1250/125/250. Default tier 0 preserves the old values.
## Returns the amounts.
func award_boss_defeat(tier: int = 0) -> Dictionary:
	var mult := 1.0 + 0.25 * float(maxi(0, tier))
	var amounts := {
		"score": int(round(BOSS_DEFEAT_SCORE * mult)),
		"coins": int(round(BOSS_DEFEAT_COINS * mult)),
		"xp": int(round(BOSS_DEFEAT_XP * mult)),
	}
	add_score(amounts["score"])
	add_coins(amounts["coins"])
	add_xp(amounts["xp"])
	return amounts


func reset_run() -> void:
	score = 0
	coins = 0
	xp = 0
	run_kills = 0
	run_boss_kills = 0
	lives = get_starting_lives()
	lives_changed.emit(lives)
	wave = 1
	wave_changed.emit(wave)
	set_state(State.MENU)
