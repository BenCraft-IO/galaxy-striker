extends EnemyBase
class_name Boss
## Multi-phase boss — Phase 5, reworked for the Enemy Fleet phase
## (2026-12-09): ONE class, seven configs. setup(boss_id, boss_index)
## applies a def from data/enemies.json (via EnemyConfig) BEFORE
## add_child: sprite swap, base HP, score, phases and attacks.
## Boss order (encounter order): Classic, Overlord, Destroyer,
## Void Lord, Ravager, Eclipse, Omega; after wave 22 the order cycles
## (wave 25 = Classic again, tougher).
##
## HP = (def.base_hp + def.hp_per_cycle x cycle) x difficulty
## multiplier, where cycle = boss_index / 7. Enters from the top,
## hovers at y=260 (below the 132 px HUD top bar — the old y=150
## hid the boss behind the HUD, 2026-12-09 fix from Ben's
## screenshot). Base HPs ramp with expected player power
## (2026-12-17 rebalance, Ben: beginning EASY, gradually harder):
## Classic (wave 4) is ~55 s for a brand-new player, later
## first-cycle bosses grow toward Ben's 2-3 minute fights at
## mid-game power; hp_per_cycle keeps repeat cycles challenging
## for a near-maxed player. TTK math in PROGRESS.md. Per-boss
## values live in data/enemies.json.
## Phases are health-threshold triggered (def phases list, thresholds
## as fractions of max HP) with a visual transition (tint + banner /
## phase label + telegraph) and an attack change — never just a
## sprite swap. Phase changes emit phase_changed; the HUD shows name
## + HP bar + phase. Shots are requested via shoot_requested /
## missile_requested — Main routes them to the enemy-bullet pool; the
## Boss never touches pools directly. Summons go out on
## summon_requested — Main routes them through the spawner hook.
##
## Attack library (per-phase attack sets from the def):
##   radial — burst of N orbs in a full circle (with a 0.5 s
##     purple telegraph before each burst).
##   spiral — radial burst with a rotating offset (+30 deg per burst).
##   aimed_spread — N missiles aimed at the player in a fan.
##   aimed_stream — rapid aimed orbs: N shots a short gap apart.
##   summon — 2-3 drones via summon_requested.

signal boss_defeated(boss: Boss)
signal hp_changed(hp: int, max_hp: int)
signal phase_changed(new_phase: int)

const ENTER_SPEED: float = 120.0
const HOVER_Y: float = 260.0
## Classic defaults — also the EnemyConfig fallback def values, so
## the old boss still plays if data/enemies.json is missing.
const BURST_INTERVAL: float = 2.6
const BURST_INTERVAL_P2: float = 1.8
const BURST_COUNT: int = 16
const BURST_SPEED: float = 240.0
const BURST_SPEED_PER_INDEX: float = 10.0
const BASE_HP: int = 60
const HP_PER_BOSS_INDEX: int = 20
## Fallback cycle increment (only used if a boss def has no
## hp_per_cycle key — all 7 defs in data/enemies.json carry one).
const HP_PER_CYCLE: int = 60000
const PHASE2_HP_FRACTION: float = 0.5
const SPREAD_INTERVAL: float = 2.2
const SPREAD_COUNT: int = 5
const SPREAD_HALF_ANGLE: float = 0.35
const SPREAD_SPEED: float = 280.0
const SPIRAL_STEP_DEGREES: float = 30.0
const STREAM_DEFAULT_SHOTS: int = 6
const STREAM_DEFAULT_INTERVAL: float = 0.12
const STREAM_DEFAULT_EVERY: float = 2.8
const STREAM_DEFAULT_SPEED: float = 300.0
const SUMMON_DEFAULT_COUNT: int = 2
const SUMMON_DEFAULT_INTERVAL: float = 6.0
## A11 (2026-12-08): radial-burst telegraph — a pulsing purple
## starburst over the boss for the last 0.5 s before the burst fires,
## so the burst reads as an attack and not a surprise. Reuses the
## existing starburst texture; no new art.
const TELEGRAPH_TIME: float = 0.5
const TELEGRAPH_TEXTURE: Texture2D = preload("res://assets/explosions/starburst_purple.png")
## Fallback sprite (the old boss art) if a def sprite fails to load.
const FALLBACK_SPRITE_PATH := "res://assets/ships/bosses/boss_a2.png"

var phase: int = 1

var _boss_id: String = "classic"
var _boss_name: String = "CLASSIC"
var _boss_index: int = 0
var _def: Dictionary = {}
var _phases: Array = []
var _entering: bool = true
var _burst_timer: float = BURST_INTERVAL
var _burst_interval: float = BURST_INTERVAL
var _burst_count: int = BURST_COUNT
var _burst_speed: float = BURST_SPEED
var _burst_pattern: String = "radial"
var _spiral_angle: float = 0.0
var _spread_timer: float = SPREAD_INTERVAL
var _spread_interval: float = SPREAD_INTERVAL
var _spread_count: int = SPREAD_COUNT
var _spread_speed: float = SPREAD_SPEED
var _stream_timer: float = STREAM_DEFAULT_EVERY
var _stream_every: float = STREAM_DEFAULT_EVERY
var _stream_shots: int = STREAM_DEFAULT_SHOTS
var _stream_gap: float = STREAM_DEFAULT_INTERVAL
var _stream_speed: float = STREAM_DEFAULT_SPEED
var _stream_left: int = 0
var _stream_gap_timer: float = 0.0
var _summon_timer: float = SUMMON_DEFAULT_INTERVAL
var _summon_interval: float = SUMMON_DEFAULT_INTERVAL
var _summon_count: int = SUMMON_DEFAULT_COUNT
var _base_x: float = 0.0
var _initialized: bool = false
var _telegraph: Sprite2D = null
var _telegraph_active: bool = false
var _telegraph_pulse: float = 0.0


## Called by Main before add_child so _ready() sees the final max_hp
## and the swapped sprite (collision + flame fit to the new texture).
func setup(boss_id: String, boss_index: int) -> void:
	_boss_id = boss_id
	_boss_index = boss_index
	_def = EnemyConfig.get_boss_def(boss_id)
	_boss_name = str(_def.get("display_name", boss_id.to_upper()))
	_phases = _def.get("phases", [])
	if _phases.is_empty():
		_phases = EnemyConfig._fallback_boss_def(boss_id).get("phases", [])
	# Sprite swap: the scene ships with boss_a2; the def sprite
	# replaces it before _ready() fits collision/flame to it.
	var sprite_path := str(_def.get("sprite", FALLBACK_SPRITE_PATH))
	var sprite := load(sprite_path) as Texture2D
	if sprite == null:
		sprite = load(FALLBACK_SPRITE_PATH) as Texture2D
	if sprite != null:
		var ship_sprite := get_node_or_null("Visual/ShipSprite") as Sprite2D
		if ship_sprite != null:
			ship_sprite.texture = sprite
	# HP = (base_hp + hp_per_cycle x cycle) x difficulty
	# multiplier. cycle = boss_index / 7: after the 7-boss order
	# completes it repeats, tougher per cycle (per-boss
	# hp_per_cycle in the def — the old shared +40/cycle could
	# never keep repeat cycles near 150 s TTK, since the DPS a
	# player has at wave 25 is ~30x what they have at wave 4).
	var cycle := boss_index / 7
	var hp_per_cycle := int(_def.get("hp_per_cycle", HP_PER_CYCLE))
	var hp := float(int(_def.get("base_hp", BASE_HP)) + hp_per_cycle * cycle) * GameManager.get_enemy_hp_multiplier()
	max_hp = maxi(10, int(round(hp)))
	score_value = int(_def.get("score", 1000))
	_burst_count = int(_def.get("burst_count", BURST_COUNT))
	_burst_speed = float(_def.get("burst_speed", BURST_SPEED)) + BURST_SPEED_PER_INDEX * float(boss_index)
	_burst_interval = float(_def.get("burst_interval", BURST_INTERVAL))
	_spread_interval = float(_def.get("spread_interval", SPREAD_INTERVAL))
	_spread_count = int(_def.get("spread_count", SPREAD_COUNT))
	_spread_speed = float(_def.get("spread_speed", SPREAD_SPEED))
	_stream_shots = int(_def.get("stream_shots", STREAM_DEFAULT_SHOTS))
	_stream_gap = float(_def.get("stream_interval", STREAM_DEFAULT_INTERVAL))
	_stream_speed = float(_def.get("stream_speed", STREAM_DEFAULT_SPEED))
	_summon_count = int(_def.get("summon_count", SUMMON_DEFAULT_COUNT))
	_summon_interval = float(_def.get("summon_interval", SUMMON_DEFAULT_INTERVAL))
	_apply_phase(1, true)


func get_boss_id() -> String:
	return _boss_id


func get_boss_index() -> int:
	return _boss_index


func get_boss_name() -> String:
	return _boss_name


func get_phase_count() -> int:
	return _phases.size()


## Attack ids of the CURRENT phase (smoke test + debugging).
func get_active_attacks() -> Array:
	if phase >= 1 and phase <= _phases.size():
		var p: Dictionary = _phases[phase - 1]
		return Array(p.get("attacks", []))
	return []


func current_burst_interval() -> float:
	return _burst_interval


func take_hit(damage: int, hit_position: Vector2) -> void:
	if _dead:
		return
	super.take_hit(damage, hit_position)
	hp_changed.emit(hp, max_hp)
	if _dead:
		return
	# Walk the phase thresholds from the deepest phase up: the boss
	# enters the deepest phase whose threshold it has crossed.
	for i in range(_phases.size() - 1, 0, -1):
		var p: Dictionary = _phases[i]
		if phase < i + 1 and hp <= int(max_hp * float(p.get("threshold", 0.5))):
			_enter_phase(i + 1)
			break


func _enter_phase(new_phase: int) -> void:
	_apply_phase(new_phase, false)
	phase_changed.emit(new_phase)
	print("[Boss] %s — Phase %d! Attacks: %s" % [_boss_name, new_phase, ", ".join(get_active_attacks())])


## (Re)build the active attack slots from the def phase. On the
## first phase the timers start full; on a transition they are
## shortened so the new attacks announce themselves quickly.
func _apply_phase(new_phase: int, first: bool) -> void:
	phase = new_phase
	var attacks: Array = []
	if new_phase >= 1 and new_phase <= _phases.size():
		var p: Dictionary = _phases[new_phase - 1]
		attacks = p.get("attacks", [])
	_burst_pattern = "radial" if "radial" in attacks else ("spiral" if "spiral" in attacks else "")
	if new_phase > 1:
		_burst_interval = float(_def.get("burst_interval_p%d" % new_phase, _burst_interval))
	_burst_timer = _burst_interval if first else minf(_burst_timer, 0.6)
	_spread_timer = _spread_interval if first else 0.8
	_stream_every = float(_def.get("stream_every_p%d" % new_phase, _def.get("stream_every", STREAM_DEFAULT_EVERY)))
	_stream_timer = _stream_every if first else 1.0
	_summon_timer = _summon_interval if first else 2.0
	_stream_left = 0
	# Enraged tints on the Visual child only — EnemyBase hit-flash
	# drives the root modulate, so this is never overwritten by a
	# flash. Phase 2 red, phase 3 a deeper purple-red.
	if visual != null:
		if new_phase == 1:
			visual.modulate = Color.WHITE
		elif new_phase == 2:
			visual.modulate = Color(1.5, 0.55, 0.55)
		else:
			visual.modulate = Color(1.6, 0.45, 0.9)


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
		return
	var sway_freq := 0.5 + 0.2 * float(phase - 1)
	var sway_amp := 140.0 + 25.0 * float(phase - 1)
	global_position.x = _base_x + sin(_age * sway_freq) * sway_amp
	global_position.y = HOVER_Y + sin(_age * 0.8) * 20.0
	var attacks := get_active_attacks()
	if _burst_pattern != "":
		_burst_timer -= delta
		# A11: warn for the last TELEGRAPH_TIME seconds before the
		# radial/spiral burst fires.
		if _burst_timer <= TELEGRAPH_TIME and _burst_timer > 0.0:
			_start_telegraph()
		if _telegraph_active:
			_update_telegraph(delta)
		if _burst_timer <= 0.0:
			_burst_timer = _burst_interval
			_fire_burst()
	if "aimed_spread" in attacks:
		_spread_timer -= delta
		if _spread_timer <= 0.0:
			_spread_timer = _spread_interval
			_fire_aimed_spread()
	if "aimed_stream" in attacks:
		if _stream_left > 0:
			_stream_gap_timer -= delta
			if _stream_gap_timer <= 0.0:
				_stream_left -= 1
				_stream_gap_timer = _stream_gap
				_fire_stream_shot()
		else:
			_stream_timer -= delta
			if _stream_timer <= 0.0:
				_stream_timer = _stream_every
				_stream_left = _stream_shots
				_stream_gap_timer = 0.0
	if "summon" in attacks:
		_summon_timer -= delta
		if _summon_timer <= 0.0:
			_summon_timer = _summon_interval
			summon_requested.emit(_summon_count, global_position + Vector2(0, 60.0))


func _fire_burst() -> void:
	_end_telegraph()
	var count := _burst_count
	if _burst_pattern == "spiral":
		count = int(_def.get("spiral_count", 12))
		var step := deg_to_rad(float(_def.get("spiral_step_degrees", SPIRAL_STEP_DEGREES)))
		for i in count:
			var angle := TAU * float(i) / float(count) + _spiral_angle
			var direction := Vector2(cos(angle), sin(angle))
			shoot_requested.emit(global_position, direction, _burst_speed)
		_spiral_angle += step
		return
	for i in count:
		var angle := TAU * float(i) / float(count)
		var direction := Vector2(cos(angle), sin(angle))
		shoot_requested.emit(global_position, direction, _burst_speed)


## A11: telegraph lifecycle — created lazily (Boss has no _ready of
## its own; EnemyBase._ready must keep running untouched), shown for
## the last 0.5 s before a radial/spiral burst, hidden the moment it
## fires.
func _ensure_telegraph() -> void:
	if _telegraph != null:
		return
	_telegraph = Sprite2D.new()
	_telegraph.name = "Telegraph"
	_telegraph.texture = TELEGRAPH_TEXTURE
	_telegraph.z_index = 1
	_telegraph.visible = false
	visual.add_child(_telegraph)


func _start_telegraph() -> void:
	if _telegraph_active:
		return
	_ensure_telegraph()
	_telegraph_active = true
	_telegraph_pulse = 0.0
	_telegraph.visible = true


func _update_telegraph(delta: float) -> void:
	if _telegraph == null:
		return
	_telegraph_pulse += delta
	var pulse := 0.5 + 0.5 * sin(_telegraph_pulse * 18.0)
	var s := 2.7 + 0.5 * pulse
	_telegraph.scale = Vector2(s, s)
	_telegraph.modulate = Color(1.0, 1.0, 1.0, 0.3 + 0.25 * pulse)
	_telegraph.rotation += delta * 1.5


func _end_telegraph() -> void:
	_telegraph_active = false
	if _telegraph != null:
		_telegraph.visible = false


func _fire_aimed_spread() -> void:
	# Aimed spread: missiles (orange atlas rockets), slower and bigger
	# than the radial-burst orbs, so the spread reads as a distinct
	# boss attack.
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var from := global_position + Vector2(0, 40.0)
	var base_dir := (player.global_position - from).normalized()
	var half := float(_spread_count - 1) * 0.5
	for i in _spread_count:
		var offset := (float(i) - half) * (SPREAD_HALF_ANGLE * 2.0 / maxf(1.0, float(_spread_count - 1)))
		missile_requested.emit(from, base_dir.rotated(offset), _spread_speed)


func _fire_stream_shot() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var from := global_position + Vector2(0, 40.0)
	var direction := (player.global_position - from).normalized()
	shoot_requested.emit(from, direction, _stream_speed)


func _die() -> void:
	boss_defeated.emit(self)
	super._die()
