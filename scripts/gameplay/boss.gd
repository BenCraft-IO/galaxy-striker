extends EnemyBase
class_name Boss
## Multi-phase boss — Phase 5. Large capital ship on layer 7 ("Boss").
## Enters from the top, hovers, fires radial bullet bursts. Two phases:
##   Phase 1 (HP > 50%): radial bursts of 16 bullets every 2.6 s.
##   Phase 2 (HP <= 50%): bursts speed up (1.8 s) AND aimed 5-bullet
##   spreads at the player every 2.2 s; hover drift gets faster and the
##   hull tints red (visual.modulate — the hit-flash uses the root
##   modulate, so the two never fight). Phase 6 reads boss HP through
##   Main.get_boss_hp() / get_boss_max_hp() and the hp_changed signal.
## Stats are set by setup(boss_index) BEFORE add_child (EnemyBase._ready
## copies max_hp into hp): base 60 HP + 20 per boss index (wave 4 = #0,
## wave 7 = #1, ...), times the difficulty HP multiplier. Shots are
## requested via shoot_requested — Main routes them to the enemy-bullet
## pool; the Boss never touches pools directly.

signal boss_defeated(boss: Boss)
signal hp_changed(hp: int, max_hp: int)
signal phase_changed(new_phase: int)

const ENTER_SPEED: float = 120.0
const HOVER_Y: float = 150.0
const BURST_INTERVAL: float = 2.6
const BURST_INTERVAL_P2: float = 1.8
const BURST_COUNT: int = 16
const BURST_SPEED: float = 240.0
const BURST_SPEED_PER_INDEX: float = 10.0
const BASE_HP: int = 60
const HP_PER_BOSS_INDEX: int = 20
const PHASE2_HP_FRACTION: float = 0.5
const SPREAD_INTERVAL: float = 2.2
const SPREAD_COUNT: int = 5
const SPREAD_HALF_ANGLE: float = 0.35
const SPREAD_SPEED: float = 280.0

var phase: int = 1

var _entering: bool = true
var _burst_timer: float = BURST_INTERVAL
var _burst_interval: float = BURST_INTERVAL
var _burst_speed: float = BURST_SPEED
var _spread_timer: float = SPREAD_INTERVAL
var _base_x: float = 0.0
var _initialized: bool = false


## Called by Main before add_child so _ready() sees the final max_hp.
func setup(boss_index: int) -> void:
	var hp := float(BASE_HP + HP_PER_BOSS_INDEX * boss_index) * GameManager.get_enemy_hp_multiplier()
	max_hp = maxi(10, int(round(hp)))
	_burst_speed = BURST_SPEED + BURST_SPEED_PER_INDEX * float(boss_index)


func current_burst_interval() -> float:
	return _burst_interval


func take_hit(damage: int, hit_position: Vector2) -> void:
	if _dead:
		return
	super.take_hit(damage, hit_position)
	hp_changed.emit(hp, max_hp)
	if not _dead and phase == 1 and hp <= int(max_hp * PHASE2_HP_FRACTION):
		_enter_phase_2()


func _enter_phase_2() -> void:
	phase = 2
	_burst_interval = BURST_INTERVAL_P2
	_burst_timer = minf(_burst_timer, 0.6)
	_spread_timer = 0.8
	# Enraged tint on the Visual child only — EnemyBase hit-flash drives
	# the root modulate, so this is never overwritten by a flash.
	visual.modulate = Color(1.5, 0.55, 0.55)
	phase_changed.emit(2)
	print("[Boss] Phase 2 — enraged! Faster bursts + aimed spreads.")


func _move(delta: float) -> void:
	if not _initialized:
		# Captured lazily: Main sets global_position after add_child.
		_base_x = global_position.x
		_initialized = true
	if _entering:
		global_position.y += ENTER_SPEED * delta
		if global_position.y >= HOVER_Y:
			global_position.y = HOVER_Y
			_entering = false
	else:
		var sway_freq := 0.5 if phase == 1 else 0.9
		var sway_amp := 140.0 if phase == 1 else 190.0
		global_position.x = _base_x + sin(_age * sway_freq) * sway_amp
		global_position.y = HOVER_Y + sin(_age * 0.8) * 20.0
		_burst_timer -= delta
		if _burst_timer <= 0.0:
			_burst_timer = _burst_interval
			_fire_radial_burst()
		if phase == 2:
			_spread_timer -= delta
			if _spread_timer <= 0.0:
				_spread_timer = SPREAD_INTERVAL
				_fire_aimed_spread()


func _fire_radial_burst() -> void:
	for i in BURST_COUNT:
		var angle := TAU * float(i) / float(BURST_COUNT)
		var direction := Vector2(cos(angle), sin(angle))
		shoot_requested.emit(global_position, direction, _burst_speed)


func _fire_aimed_spread() -> void:
	# Phase 2 aimed spread: missiles (orange atlas rockets), slower
	# and bigger than the radial-burst orbs, so the spread reads as a
	# distinct boss attack.
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var from := global_position + Vector2(0, 40.0)
	var base_dir := (player.global_position - from).normalized()
	var half := float(SPREAD_COUNT - 1) * 0.5
	for i in SPREAD_COUNT:
		var offset := (float(i) - half) * (SPREAD_HALF_ANGLE * 2.0 / maxf(1.0, float(SPREAD_COUNT - 1)))
		missile_requested.emit(from, base_dir.rotated(offset), SPREAD_SPEED)


func _die() -> void:
	boss_defeated.emit(self)
	super._die()
