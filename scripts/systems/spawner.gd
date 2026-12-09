extends Node
class_name Spawner
## Phase 5 spawner: discrete waves with budgets, breathers and bosses.
## Wave == level (see GameManager.get_level). Each wave spawns a fixed
## budget of enemies (8 + 2 per wave); when the budget is spent and the
## field is empty the wave is cleared, a bonus is awarded (Main), and a
## 4 s breather follows before the next wave starts with a banner.
## Boss waves: wave 4, then every 3rd wave (7, 10, 13, ...) — the boss
## replaces regular spawns for that wave. Enemy spawns pause while the
## boss is active (boss_active flag, set by Main).
##
## Difficulty scaling (all via GameManager): enemy HP x difficulty x
## (1 + 0.10 per wave past 1); enemy speed x (1 + 0.05 per wave past 1,
## capped at +50%); spawn interval x difficulty multiplier; asteroids
## pause during the breather like everything else.
##
## Enemies are wired by Main via the enemy_spawned signal (Main connects
## Gunner shoot_requested and destroyed handlers there); the spawner
## never touches the projectile pools.

signal enemy_spawned(enemy: EnemyBase)
signal asteroid_spawned(asteroid: Asteroid)
signal request_boss
signal wave_changed(new_wave: int)
signal wave_started(new_wave: int)
signal wave_cleared(cleared_wave: int)

const BREATHER_DURATION: float = 4.0
const FIRST_BOSS_WAVE: int = 4
const BOSS_WAVE_INTERVAL: int = 3
const ENEMY_INTERVAL_START: float = 1.6
const ENEMY_INTERVAL_MIN: float = 0.55
const ENEMY_INTERVAL_FALLOFF: float = 0.012
const ASTEROID_INTERVAL: float = 2.6
const MAX_ACTIVE_ENEMIES: int = 14
## Wave scaling (2026-12-09, Job 2): the Enemy Database reads these,
## so its scaling note and the spawner can never disagree. HP grows
## +18% per wave past 1 PLUS a quadratic term (+1.2% x (wave-1)^2,
## times the difficulty multiplier); speed grows +5% per wave past
## 1, capped at +50%. The quadratic term is what makes late enemies
## real bullet sponges: a flat linear scale cannot outrun the
## player's own damage growth (+1 laser damage every ~3 waves), so
## with a linear scale alone a wave-25 phantom still died in 3-4
## hits. With the quadratic term the hits-to-kill gradient is:
## wave 1 drone 1 / phantom 4, wave 10 drone 1 / phantom 4, wave 15
## drone 2 / phantom 5, wave 25 drone 2 / phantom 6, carrier 14.
## wave_hp_multiplier() is the single source of truth — the spawner
## and the smoke fleet test both call it.
const WAVE_HP_SCALE_PER_WAVE: float = 0.18
const WAVE_HP_SCALE_QUADRATIC: float = 0.012
const WAVE_SPEED_SCALE_PER_WAVE: float = 0.05
const WAVE_SPEED_SCALE_CAP: float = 10.0


## Enemy HP multiplier for a wave (before the difficulty
## multiplier): 1 + 0.18 x (wave-1) + 0.012 x (wave-1)^2.
static func wave_hp_multiplier(wave: int) -> float:
	var w := float(maxi(1, wave) - 1)
	return 1.0 + WAVE_HP_SCALE_PER_WAVE * w + WAVE_HP_SCALE_QUADRATIC * w * w
## Enemy Fleet (2026-12-09): wave-weighted picks (ENEMY_PLAN.md
## §10d). Each entry is [type, weight]; the pick rolls the table for
## the current wave band. Carrier is gated separately (wave 8+, max 1
## active) — its weight is 0 when the gate is closed.
const PICK_TABLE_W1: Array = [["drone", 100.0]]
const PICK_TABLE_W2: Array = [["drone", 50.0], ["weaver", 30.0], ["raider", 20.0]]
const PICK_TABLE_W3: Array = [["drone", 35.0], ["weaver", 30.0], ["raider", 20.0], ["viper", 15.0]]
const PICK_TABLE_W5: Array = [["drone", 10.0], ["weaver", 25.0], ["raider", 20.0], ["viper", 10.0], ["gunner", 20.0], ["interceptor", 10.0], ["bomber", 5.0]]
const PICK_TABLE_W6: Array = [["drone", 10.0], ["weaver", 20.0], ["raider", 15.0], ["viper", 10.0], ["gunner", 20.0], ["interceptor", 10.0], ["bomber", 10.0], ["marauder", 5.0]]
const PICK_TABLE_W8: Array = [["drone", 5.0], ["weaver", 15.0], ["raider", 15.0], ["viper", 10.0], ["gunner", 20.0], ["interceptor", 10.0], ["bomber", 10.0], ["marauder", 10.0], ["carrier", 5.0]]
const PICK_TABLE_W9: Array = [["drone", 5.0], ["weaver", 15.0], ["raider", 10.0], ["viper", 10.0], ["gunner", 20.0], ["interceptor", 10.0], ["bomber", 10.0], ["marauder", 10.0], ["phantom", 5.0], ["carrier", 5.0]]
const PICK_TABLE_W11: Array = [["drone", 5.0], ["weaver", 10.0], ["raider", 10.0], ["viper", 10.0], ["gunner", 20.0], ["interceptor", 10.0], ["bomber", 10.0], ["marauder", 10.0], ["phantom", 10.0], ["carrier", 5.0]]
const CARRIER_FIRST_WAVE: int = 8
const CARRIER_MAX_ACTIVE: int = 1
## Formations (2026-12-09): from wave 5, this fraction of spawn
## ticks spawns a formation batch instead of a single enemy (only if
## the remaining budget covers it). Every member counts against the
## budget and MAX_ACTIVE_ENEMIES.
const FORMATION_FIRST_WAVE: int = 5
const FORMATION_CHANCE: float = 0.25
## Formation layouts: relative offsets (px) from the formation
## centre, spawned at the top inside the visible rect. Member types
## are filled in at spawn time (spawn_formation picks one type per
## formation, or the fixed lists for mixed_advanced / drone_ring).
const FORMATION_OFFSETS: Dictionary = {
	"line": [Vector2(-90, 0), Vector2(0, 0), Vector2(90, 0)],
	"v": [Vector2(0, 40), Vector2(-80, -20), Vector2(80, -20), Vector2(-160, -80), Vector2(160, -80)],
	"diamond": [Vector2(0, -90), Vector2(-80, 0), Vector2(80, 0), Vector2(0, 90), Vector2(0, 0)],
	"surround": [Vector2(0, -100), Vector2(95, -31), Vector2(59, 81), Vector2(-59, 81), Vector2(-95, -31), Vector2(0, 0)],
	"twin-wing": [Vector2(-180, -40), Vector2(-120, 20), Vector2(-240, 20), Vector2(180, -40), Vector2(120, 20), Vector2(240, 20)],
	"drone_ring": [Vector2(0, -90), Vector2(78, -45), Vector2(78, 45), Vector2(0, 90), Vector2(-78, 45), Vector2(-78, -45)],
}
const FORMATION_KINDS: Array = ["line", "v", "diamond", "surround", "twin-wing", "drone_ring", "mixed_advanced", "boss_escort"]

var boss_active: bool = false

var _running: bool = false
var _elapsed: float = 0.0
var _wave: int = 1
var _wave_started: bool = false
var _breather: bool = false
var _breather_timer: float = 0.0
var _wave_budget: int = 0
var _spawned_this_wave: int = 0
var _spawns_done: bool = false
var _boss_requested: bool = false
var _boss_defeated_this_wave: bool = false
var _enemy_timer: float = 1.0
var _asteroid_timer: float = 1.2
var _scenes: Dictionary = {}
var _asteroid_scene: PackedScene = null
var _spawn_parent: Node = null
var _active_enemies: Array[EnemyBase] = []
var _active_asteroids: Array[Asteroid] = []


func setup(scenes: Dictionary, asteroid_scene: PackedScene, spawn_parent: Node) -> void:
	_scenes = scenes
	_asteroid_scene = asteroid_scene
	_spawn_parent = spawn_parent


func start() -> void:
	_running = true
	if not _wave_started:
		_start_wave(1)


func stop() -> void:
	_running = false


func reset() -> void:
	_elapsed = 0.0
	_wave = 1
	_wave_started = false
	_breather = false
	_breather_timer = 0.0
	_wave_budget = 0
	_spawned_this_wave = 0
	_spawns_done = false
	_boss_requested = false
	_boss_defeated_this_wave = false
	_enemy_timer = 1.0
	_asteroid_timer = 1.2
	GameManager.set_wave(1)


func get_wave() -> int:
	return _wave


## Static so the Level Selection screen can mark boss waves without a
## running spawner instance (it only uses the wave constants).
static func is_boss_wave(w: int) -> bool:
	return w >= FIRST_BOSS_WAVE and (w - FIRST_BOSS_WAVE) % BOSS_WAVE_INTERVAL == 0


## Start the run at wave n (Level Selection). n must be >= 1; anything
## else is rejected with an error and the spawner stays stopped. Boss
## waves start with their boss (request_boss fires from _start_wave).
func start_at_wave(n: int) -> void:
	if n < 1:
		push_error("[Spawner] start_at_wave called with invalid wave %d (must be >= 1)." % n)
		return
	reset()
	_running = true
	_start_wave(n)


func is_breather() -> bool:
	return _breather


func active_enemy_count() -> int:
	return _active_enemies.size()


## Phase 8: live asteroid count (the smoke test's long-run soak uses
## it to separate the known asteroid population from real leaks).
func active_asteroid_count() -> int:
	return _active_asteroids.size()


func clear_all() -> void:
	for enemy in _active_enemies:
		if is_instance_valid(enemy):
			enemy.queue_free()
	_active_enemies.clear()
	for asteroid in _active_asteroids:
		if is_instance_valid(asteroid):
			asteroid.queue_free()
	_active_asteroids.clear()


## Called by Main when the boss of this wave is defeated. Marks the wave
## as spawn-complete so the normal clear check can fire.
func notify_boss_defeated() -> void:
	_boss_defeated_this_wave = true
	_spawns_done = true


## Smoke-test helper: finish the current wave instantly through the real
## clear path (marks the budget spent, removes live enemies) so the
## wave-clear award, breather and next-wave start can be verified
## without waiting ~25 s for a natural wave to drain.
func debug_advance_wave() -> void:
	_spawned_this_wave = _wave_budget
	_spawns_done = true
	for enemy in _active_enemies:
		if is_instance_valid(enemy):
			enemy.queue_free()
	_active_enemies.clear()


## Smoke-test helper: spawn one enemy of the given type through the
## same scaling path as _try_spawn_enemy (difficulty + wave scaling).
func debug_spawn_typed(type: String) -> EnemyBase:
	return _spawn_enemy_of_type(type)


## Smoke-test helper: how many carriers are currently active
## (the cap is 1 — see CARRIER_MAX_ACTIVE).
func active_carrier_count() -> int:
	var n := 0
	for enemy in _active_enemies:
		if enemy is Carrier:
			n += 1
	return n


## Enemy Fleet: spawn a formation batch at the top, inside the
## visible rect. Every member counts against the wave budget and
## MAX_ACTIVE_ENEMIES; if the budget or the cap runs out mid-batch,
## the rest is skipped (a partial formation is still a formation).
## Returns the enemies actually spawned. "mixed_advanced" and
## "boss_escort" build their member lists here; the other kinds use
## FORMATION_OFFSETS with one type (or drones for drone_ring).
func spawn_formation(kind: String, type: String = "") -> Array[EnemyBase]:
	var spawned: Array[EnemyBase] = []
	if _spawn_parent == null:
		return spawned
	var members: Array = []
	match kind:
		"mixed_advanced":
			members = [["gunner", Vector2(-120, -30)], ["marauder", Vector2(0, 30)], ["phantom", Vector2(120, -30)], ["gunner", Vector2(0, -70)]]
		"boss_escort":
			# Not spawned through the generic path: the escort count
			# depends on the boss index, so Main calls
			# spawn_boss_escort() at boss entry instead.
			push_error("[Spawner] spawn_formation('boss_escort') is not used — call spawn_boss_escort() instead.")
			return spawned
		"drone_ring":
			for offset in FORMATION_OFFSETS["drone_ring"]:
				members.append(["drone", offset])
		_:
			if not FORMATION_OFFSETS.has(kind):
				push_error("[Spawner] Unknown formation kind '%s'." % kind)
				return spawned
			var member_type := type if type != "" else _pick_enemy_type()
			# A formation is never a carrier batch: at most one
			# carrier is active, so a carrier pick degrades to a
			# gunner formation instead of a half-empty one.
			if member_type == "carrier":
				member_type = "gunner"
			for offset in FORMATION_OFFSETS[kind]:
				members.append([member_type, offset])
	var rect := ViewportUtil.visible_world_rect(_spawn_parent.get_viewport())
	var cx := randf_range(rect.position.x + 260.0, rect.end.x - 260.0)
	var cy := -60.0
	for member in members:
		if _spawned_this_wave >= _wave_budget:
			break
		if _active_enemies.size() >= MAX_ACTIVE_ENEMIES:
			break
		var member_type := str(member[0])
		if member_type == "carrier" and not _carrier_gate_open():
			continue
		var enemy := _spawn_enemy_at(member_type, Vector2(clampf(cx + (member[1] as Vector2).x, rect.position.x + 40.0, rect.end.x - 40.0), cy + (member[1] as Vector2).y))
		if enemy != null:
			spawned.append(enemy)
	return spawned


## Enemy Fleet: spawn extra drones at a position WITHOUT spending wave
## budget — boss summons, boss escorts and carrier launches. Still
## respects MAX_ACTIVE_ENEMIES (the pool of live enemies never grows
## past the cap). The drones are tracked in _active_enemies, so the
## wave only clears once they are killed or escape.
## When boss_id is given, the drones wear that boss's own mini sprites
## (assets/enemies/bosses/<id>_mini_N.png, Ben's sheet, 2026-12-09) —
## the little planes under each boss on the sheet — cycling through the
## boss's minis. Otherwise they are the generic red drone.
func spawn_drones_at(count: int, centre: Vector2, boss_id: String = "") -> Array[EnemyBase]:
	var spawned: Array[EnemyBase] = []
	if _spawn_parent == null:
		return spawned
	var rect := ViewportUtil.visible_world_rect(_spawn_parent.get_viewport())
	var minis: Array[String] = []
	if boss_id != "":
		minis = boss_mini_paths(boss_id)
	for i in count:
		if _active_enemies.size() >= MAX_ACTIVE_ENEMIES:
			break
		var angle := TAU * float(i) / float(maxi(1, count))
		var pos := centre + Vector2(cos(angle), sin(angle)) * 70.0
		pos.x = clampf(pos.x, rect.position.x + 40.0, rect.end.x - 40.0)
		pos.y = clampf(pos.y, rect.position.y + 30.0, rect.end.y - 200.0)
		var tex := str(minis[i % minis.size()]) if not minis.is_empty() else ""
		var enemy := _spawn_extra_enemy("drone", pos, tex)
		if enemy != null:
			spawned.append(enemy)
	return spawned


## Boss escort: 2 + (boss_index % 3) drones around the boss entry
## point, spawned once at boss entry (not continuously). They wear
## the boss's own mini sprites (see spawn_drones_at).
func spawn_boss_escort(boss_id: String, boss_index: int, centre: Vector2) -> Array[EnemyBase]:
	return spawn_drones_at(2 + (boss_index % 3), centre, boss_id)


## The mini-sprite paths for a boss (Ben's sheet): the little planes
## shown under each boss, res://assets/enemies/bosses/<id>_mini_N.png.
## Returns only the files that actually exist (classic has 4, omega
## has 2, voidlord has 5, ...), so a boss with no minis yields [] and
## its escorts fall back to the generic drone.
static func boss_mini_paths(boss_id: String) -> Array[String]:
	var paths: Array[String] = []
	if boss_id.strip_edges() == "":
		return paths
	for n in range(1, 9):
		var path := "res://assets/enemies/bosses/%s_mini_%d.png" % [boss_id, n]
		if FileAccess.file_exists(path):
			paths.append(path)
		else:
			break
	return paths


func _start_wave(new_wave: int) -> void:
	_wave = new_wave
	_wave_started = true
	_breather = false
	_wave_budget = 0 if is_boss_wave(_wave) else 10 + 3 * (_wave - 1)
	_spawned_this_wave = 0
	_spawns_done = false
	_boss_requested = false
	_boss_defeated_this_wave = false
	_enemy_timer = 1.0
	_asteroid_timer = 1.2
	GameManager.set_wave(_wave)
	wave_changed.emit(_wave)
	wave_started.emit(_wave)
	if is_boss_wave(_wave):
		_boss_requested = true
		request_boss.emit()


func _clear_wave() -> void:
	_breather = true
	_breather_timer = BREATHER_DURATION
	wave_cleared.emit(_wave)


func _process(delta: float) -> void:
	if not _running:
		return
	if GameManager.state != GameManager.State.PLAYING:
		return
	if _breather:
		_breather_timer -= delta
		if _breather_timer <= 0.0:
			_start_wave(_wave + 1)
		return
	_elapsed += delta
	_enemy_timer -= delta
	if _enemy_timer <= 0.0:
		var base_interval := maxf(ENEMY_INTERVAL_MIN, ENEMY_INTERVAL_START - _elapsed * ENEMY_INTERVAL_FALLOFF)
		_enemy_timer = base_interval * GameManager.get_spawn_interval_multiplier()
		_try_spawn_enemy()
	_asteroid_timer -= delta
	if _asteroid_timer <= 0.0:
		_asteroid_timer = ASTEROID_INTERVAL
		_spawn_asteroid()
	if _spawns_done and _active_enemies.is_empty() and not boss_active:
		_clear_wave()


func _try_spawn_enemy() -> void:
	if boss_active:
		return
	if _spawned_this_wave >= _wave_budget:
		return
	if _active_enemies.size() >= MAX_ACTIVE_ENEMIES:
		return
	# Enemy Fleet: from wave 5, a quarter of spawn ticks launch a
	# formation batch instead of a single enemy (only if the
	# remaining budget covers at least 3 members).
	if _wave >= FORMATION_FIRST_WAVE and randf() < FORMATION_CHANCE and _wave_budget - _spawned_this_wave >= 3:
		# boss_escort is excluded here: it is spawned by Main at boss
		# entry (spawn_boss_escort), never by the spawn tick.
		var kinds := FORMATION_KINDS.duplicate()
		kinds.erase("boss_escort")
		spawn_formation(str(kinds[randi() % kinds.size()]))
		return
	_spawn_enemy_of_type(_pick_enemy_type())


func _spawn_enemy_of_type(type: String) -> EnemyBase:
	if type == "carrier" and not _carrier_gate_open():
		type = "gunner"
	var rect := ViewportUtil.visible_world_rect(_spawn_parent.get_viewport())
	var pos := Vector2(randf_range(rect.position.x + 60.0, rect.end.x - 60.0), -60.0)
	return _spawn_enemy_at(type, pos)


## Shared spawn: instantiate, apply difficulty + wave scaling BEFORE
## add_child (EnemyBase._ready copies max_hp into hp), place, track,
## wire signals. Counts against the wave budget.
func _spawn_enemy_at(type: String, pos: Vector2) -> EnemyBase:
	var scene: PackedScene = _scenes.get(type, null)
	if scene == null:
		return null
	var enemy := scene.instantiate() as EnemyBase
	# Scaling is applied BEFORE add_child: EnemyBase._ready() copies
	# max_hp into hp, so max_hp must already be final.
	var hp_mult := GameManager.get_enemy_hp_multiplier() * wave_hp_multiplier(_wave)
	var speed_mult := 1.0 + WAVE_SPEED_SCALE_PER_WAVE * minf(float(_wave - 1), WAVE_SPEED_SCALE_CAP)
	enemy.max_hp = maxi(1, int(round(enemy.max_hp * hp_mult)))
	enemy.move_speed = enemy.move_speed * speed_mult
	_spawn_parent.add_child(enemy)
	enemy.global_position = pos
	_active_enemies.append(enemy)
	_spawned_this_wave += 1
	if _spawned_this_wave >= _wave_budget:
		_spawns_done = true
	enemy.destroyed.connect(_on_enemy_destroyed)
	# Bug fix 2026-12-08: an enemy that drifts off the bottom must
	# leave the active list (escaped signal) — the old code just
	# freed it, so the wave could never clear afterwards.
	enemy.escaped.connect(_on_enemy_escaped)
	enemy_spawned.emit(enemy)
	return enemy


## Extra spawn (boss summons, escorts, carrier launches): same
## scaling and wiring as _spawn_enemy_at, but does NOT spend wave
## budget — these enemies are on top of the wave.
## texture_path (optional): swap the ShipSprite texture before
## add_child, so EnemyBase._ready() fits the collision to the new
## sprite. Used for boss minis (spawn_drones_at with a boss_id).
func _spawn_extra_enemy(type: String, pos: Vector2, texture_path: String = "") -> EnemyBase:
	var scene: PackedScene = _scenes.get(type, null)
	if scene == null:
		return null
	var enemy := scene.instantiate() as EnemyBase
	if texture_path != "":
		var sprite := enemy.get_node_or_null("Visual/ShipSprite") as Sprite2D
		var tex := load(texture_path) as Texture2D
		if sprite != null and tex != null:
			sprite.texture = tex
	var hp_mult := GameManager.get_enemy_hp_multiplier() * wave_hp_multiplier(_wave)
	var speed_mult := 1.0 + WAVE_SPEED_SCALE_PER_WAVE * minf(float(_wave - 1), WAVE_SPEED_SCALE_CAP)
	enemy.max_hp = maxi(1, int(round(enemy.max_hp * hp_mult)))
	enemy.move_speed = enemy.move_speed * speed_mult
	_spawn_parent.add_child(enemy)
	enemy.global_position = pos
	_active_enemies.append(enemy)
	enemy.destroyed.connect(_on_enemy_destroyed)
	enemy.escaped.connect(_on_enemy_escaped)
	enemy_spawned.emit(enemy)
	return enemy


## Carrier gate: wave 8+, at most CARRIER_MAX_ACTIVE alive.
func _carrier_gate_open() -> bool:
	return _wave >= CARRIER_FIRST_WAVE and active_carrier_count() < CARRIER_MAX_ACTIVE


func _pick_enemy_type() -> String:
	var table: Array = PICK_TABLE_W1
	if _wave == 2:
		table = PICK_TABLE_W2
	elif _wave == 3:
		table = PICK_TABLE_W3
	elif _wave == 5:
		table = PICK_TABLE_W5
	elif _wave == 6:
		table = PICK_TABLE_W6
	elif _wave == 8:
		table = PICK_TABLE_W8
	elif _wave == 9:
		table = PICK_TABLE_W9
	elif _wave >= 11:
		table = PICK_TABLE_W11
	# Waves 4, 7, 10, ... are boss waves (no regular spawns); the
	# table for them is never used, but fall back to W5's mix.
	elif _wave >= 4:
		table = PICK_TABLE_W5
	var total := 0.0
	for entry in table:
		var weight := float(entry[1])
		if str(entry[0]) == "carrier" and not _carrier_gate_open():
			weight = 0.0
		total += weight
	var roll := randf() * total
	for entry in table:
		var weight := float(entry[1])
		if str(entry[0]) == "carrier" and not _carrier_gate_open():
			weight = 0.0
		roll -= weight
		if roll <= 0.0:
			return str(entry[0])
	return "drone"


func _spawn_asteroid() -> void:
	if _asteroid_scene == null:
		return
	var asteroid := _asteroid_scene.instantiate() as Asteroid
	_spawn_parent.add_child(asteroid)
	# Bug fix 2026-12-08: same visible-world-rect spawn range as
	# enemies (see _spawn_enemy_of_type).
	var rect := ViewportUtil.visible_world_rect(_spawn_parent.get_viewport())
	asteroid.global_position = Vector2(randf_range(rect.position.x + 60.0, rect.end.x - 60.0), -80.0)
	var roll := randf()
	var asteroid_size := Asteroid.Size.SMALL if roll < 0.4 else (Asteroid.Size.LARGE if roll > 0.8 else Asteroid.Size.MEDIUM)
	asteroid.setup(asteroid_size)
	_active_asteroids.append(asteroid)
	asteroid.destroyed.connect(_on_asteroid_destroyed)
	asteroid.escaped.connect(_on_asteroid_escaped)
	asteroid_spawned.emit(asteroid)


func _on_enemy_destroyed(enemy: EnemyBase) -> void:
	_active_enemies.erase(enemy)


func _on_enemy_escaped(enemy: EnemyBase) -> void:
	_active_enemies.erase(enemy)


func _on_asteroid_destroyed(asteroid: Asteroid) -> void:
	_active_asteroids.erase(asteroid)


func _on_asteroid_escaped(asteroid: Asteroid) -> void:
	_active_asteroids.erase(asteroid)
