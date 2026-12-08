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


func _start_wave(new_wave: int) -> void:
	_wave = new_wave
	_wave_started = true
	_breather = false
	_wave_budget = 0 if is_boss_wave(_wave) else 8 + 2 * (_wave - 1)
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
	_spawn_enemy_of_type(_pick_enemy_type())


func _spawn_enemy_of_type(type: String) -> EnemyBase:
	var scene: PackedScene = _scenes.get(type, null)
	if scene == null:
		return null
	var enemy := scene.instantiate() as EnemyBase
	# Scaling is applied BEFORE add_child: EnemyBase._ready() copies
	# max_hp into hp, so max_hp must already be final.
	var hp_mult := GameManager.get_enemy_hp_multiplier() * (1.0 + 0.10 * float(_wave - 1))
	var speed_mult := 1.0 + 0.05 * minf(float(_wave - 1), 10.0)
	enemy.max_hp = maxi(1, int(round(enemy.max_hp * hp_mult)))
	enemy.move_speed = enemy.move_speed * speed_mult
	_spawn_parent.add_child(enemy)
	# Bug fix 2026-12-08: spawn x inside the VISIBLE world rect
	# (camera-centred), not [60, visible_size - 60] — on a 2:1 phone
	# the old range put enemies up to 80 px past the right edge, where
	# they drifted down invisibly and could never be shot.
	var rect := ViewportUtil.visible_world_rect(_spawn_parent.get_viewport())
	enemy.global_position = Vector2(randf_range(rect.position.x + 60.0, rect.end.x - 60.0), -60.0)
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


func _pick_enemy_type() -> String:
	var roll := randf()
	if _wave <= 1:
		return "drone"
	if _wave == 2:
		return "weaver" if roll < 0.3 else "drone"
	return "gunner" if roll < 0.2 else ("weaver" if roll < 0.5 else "drone")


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
