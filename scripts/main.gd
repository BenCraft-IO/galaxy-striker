extends Node2D
## Main bootstrap + game flow — Phase 7.
## Spawns the player on start, wires player signals, routes shooting to the
## projectile pools, runs the nova-bomb special, owns the spawner (enemies,
## asteroids, boss requests), and runs an optional headless smoke test
## (run with `-- --smoke`).
##
## Phase 6: the UIManager owns the HUD and all 12 menu screens. Main
## listens to its flow signals (play / resume / restart / quit to menu /
## continue) and drives game state through GameManager, including the
## new State.VICTORY on boss-wave clears. Wave banners go through the
## HUD; player hits and boss deaths shake the GameCamera; run stats
## (best score, best stage, games played, play time, coins, XP) are
## persisted to the save file on game over. Back / Esc handling: pause
## in gameplay, previous menu in menus, quit confirm on the main menu.
## Phase 7: real audio (menu/game music + SFX), XP level-ups with coin
## rewards, achievement unlock checks via AchievementTracker, and run
## stats persisted on mid-run quit as well as game over.
## Phase 8: pooled ImpactEffect explosions (ObjectPool, 16/48), Android
## lifecycle pause on app pause / focus loss, graphics quality toggle
## (low = no debris/nebulae, halved shake), a -- --perf profiling mode,
## and an extended smoke test (corrupted-save fallback, lifecycle
## pause, back button, HUD layout at any resolution, muted/low-quality
## run, explosion soak, 15 s long-run soak).

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const PLAYER_BULLET_SCENE: PackedScene = preload("res://scenes/projectiles/player_bullet.tscn")
const ENEMY_BULLET_SCENE: PackedScene = preload("res://scenes/projectiles/enemy_bullet.tscn")
const DRONE_SCENE: PackedScene = preload("res://scenes/enemies/drone.tscn")
const WEAVER_SCENE: PackedScene = preload("res://scenes/enemies/weaver.tscn")
const GUNNER_SCENE: PackedScene = preload("res://scenes/enemies/gunner.tscn")
const ASTEROID_SCENE: PackedScene = preload("res://scenes/enemies/asteroid.tscn")
const BOSS_SCENE: PackedScene = preload("res://scenes/bosses/boss.tscn")
const IMPACT_EFFECT_SCENE: PackedScene = preload("res://scenes/effects/impact_effect.tscn")
const POWERUP_SCENE: PackedScene = preload("res://scenes/effects/powerup.tscn")
const SMOKE_ARG := "--smoke"
const PERF_ARG := "--perf"
const SHOTS_ARG := "--shots"

const PLAYER_BULLET_POOL_SIZE: int = 24
const PLAYER_BULLET_POOL_MAX: int = 96
const ENEMY_BULLET_POOL_SIZE: int = 32
const ENEMY_BULLET_POOL_MAX: int = 128
# Phase 8: impact-effect pool. Peak concurrent effects in a heavy
# fight: auto-fire muzzle flashes (~1 alive) + bullet hits (~5) + a
# boss explosion (4 rings) — 16 preallocated covers it; 48 is the
# hard cap, with a standalone fallback past it (see _spawn_impact).
const IMPACT_POOL_SIZE: int = 16
const IMPACT_POOL_MAX: int = 48
# Sprite integration: pooled power-up drops (see _spawn_powerup).
# Drops are ~10-20% of kills, so at most a handful are alive at once;
# 8 preallocated covers a heavy fight, 24 is the hard cap, with a
# standalone fallback past it — so drops never grow the node count
# unboundedly (the long-run soak's residual check depends on this).
const POWERUP_POOL_SIZE: int = 8
const POWERUP_POOL_MAX: int = 24
# Settings wiring: floating damage numbers (see spawn_damage_number).
# A bullet hit shows one for 0.6 s; at max fire rate ~5 are alive at
# once, so 8 preallocated covers it, 32 is the hard cap.
const DAMAGE_NUMBER_SCENE: PackedScene = preload("res://scenes/effects/damage_number.tscn")
const DAMAGE_NUMBER_POOL_SIZE: int = 8
const DAMAGE_NUMBER_POOL_MAX: int = 32
const SPECIAL_COOLDOWN: float = 8.0
const BOMB_SHOCKWAVE_RADIUS: float = 320.0
const SHAKE_DECAY: float = 1.6
const SHAKE_MAX_OFFSET: float = 18.0

signal boss_hp_changed(hp: int, max_hp: int)
signal boss_phase_changed(new_phase: int)

@onready var joystick: VirtualJoystick = $CanvasLayer/VirtualJoystick
@onready var flash_rect: ColorRect = $CanvasLayer/FlashRect
@onready var game_camera: Camera2D = $GameCamera
@onready var ui_manager: UIManager = $UIManager

var player: PlayerShip = null

var _player_bullet_pool: ObjectPool = null
var _enemy_bullet_pool: ObjectPool = null
var _impact_pool: ObjectPool = null
var _powerup_pool: ObjectPool = null
var _damage_number_pool: ObjectPool = null
var _special_cooldown: float = 0.0
var _flash_alpha: float = 0.0
var _spawner: Spawner = null
var _asteroid: Asteroid = null
var _boss: Boss = null
var _boss_active: bool = false
var _shake_trauma: float = 0.0
var _run_elapsed: float = 0.0
var _last_boss_award: Dictionary = {}
# Phase 7: achievement tracking + run banking state.
var _achievements: AchievementTracker = null
var _hits_this_wave: bool = false
var _run_bombs_cleared: int = 0
var _total_bombs_cleared: int = 0
var _run_persisted: bool = false
# Device-feedback fix (2026-12-08): Android back-button debounce and
# touch-control visibility intent (see _handle_back() /
# _set_touch_controls_visible()).
const BACK_DEBOUNCE_MS: int = 250
var _last_back_ms: int = -10000
var _touch_controls_on: bool = false

# Screenshot mode (run with `-- --shots`, desktop/VM debug only):
# walks the main menu, ship select, hangar, settings, gameplay and
# pause menu, saving a PNG of each to res://screenshots/, then quits.
# Used to verify the sprite integration + menu redesign visually.
var _shots_active: bool = false
var _shots_timer: float = 0.0
var _shots_step: int = 0
var _shots_dir: String = "res://screenshots"

var _smoke_active: bool = false
var _smoke_timer: float = 0.0
var _smoke_step: int = 0
var _smoke_pos0: Vector2 = Vector2.ZERO
var _smoke_joy_pos0: Vector2 = Vector2.ZERO  # floating-joystick drag check
var _smoke_bullet: PlayerBullet = null
var _smoke_bullet_y: float = 0.0
var _smoke_bullet_tracked: bool = false
var _smoke_score0: int = 0
var _smoke_score1: int = 0
var _smoke_coins0: int = 0  # power-up collection check (step 8 -> 9)
var _smoke_coins1: int = 0
var _smoke_gunner: Gunner = null
var _smoke_final_score: int = 0
var _smoke_run_coins: int = 0
var _smoke_run_score: int = 0
var _smoke_nodes0: int = 0
var _smoke_soak_nodes0: int = 0
var _smoke_soak_nodes_mid: int = 0
var _smoke_soak_asteroids_mid: int = 0
var _smoke_soak_resid_mid: int = 0
# Bug-fix checks (2026-12-08): nova-bomb step (58 -> 59).
var _smoke_bomb_score0: int = 0
var _smoke_bomb_in: EnemyBase = null
var _smoke_bomb_out: EnemyBase = null
# P0 (2026-12-08, Ben's v3 playtest): live-bullet / live-contact
# regression state — boss live-bullet damage (84 -> 85), contact
# kamikaze (86 -> 87), gunner lane kill (88 -> 89).
var _smoke_boss_hp0: int = -1
var _smoke_contact_lives0: int = -1
var _smoke_contact_drone: EnemyBase = null
var _smoke_gunner2: EnemyBase = null

# Life-system regression state (steps 91 -> 100): one var per scenario
# that needs a before-value across steps.
var _smoke_life_score0: int = 0
var _smoke_life_enemies0: int = 0

# Phase 8 performance probe (run with `-- --perf`): heavy wave + boss
# with the real spawner, sampling fps / node counts / rendering info.
var _perf_active: bool = false
var _perf_started: bool = false
var _perf_quitting: bool = false
var _perf_timer: float = 0.0
var _perf_last_sample: float = 0.0
var _perf_frames: int = 0
var _perf_last_wall_ms: int = 0


func _ready() -> void:
	print("[Main] Galaxy Striker v%s — Phase 9 bootstrap." % GameManager.GAME_VERSION)
	# Device-feedback fix: Godot quits the app on Android back by
	# default (quit_on_go_back=true) — that IS the "back button
	# broken" bug Ben reported: back exited the game instead of
	# pausing. Disable it here (and in project.godot) so _notification
	# gets the go-back request and _handle_back() owns it.
	get_tree().set_quit_on_go_back(false)
	GameManager.set_state(GameManager.State.MENU)
	_achievements = AchievementTracker.new()
	_achievements.set_unlocked((SaveManager.load_data().get("achievements", {}) as Dictionary))
	_apply_saved_settings()
	_player_bullet_pool = ObjectPool.new()
	add_child(_player_bullet_pool)
	_player_bullet_pool.setup(PLAYER_BULLET_SCENE, PLAYER_BULLET_POOL_SIZE, PLAYER_BULLET_POOL_MAX)
	_enemy_bullet_pool = ObjectPool.new()
	add_child(_enemy_bullet_pool)
	_enemy_bullet_pool.setup(ENEMY_BULLET_SCENE, ENEMY_BULLET_POOL_SIZE, ENEMY_BULLET_POOL_MAX)
	# Phase 8: pooled impact effects (see _spawn_impact).
	_impact_pool = ObjectPool.new()
	add_child(_impact_pool)
	_impact_pool.setup(IMPACT_EFFECT_SCENE, IMPACT_POOL_SIZE, IMPACT_POOL_MAX)
	# Sprite integration: pooled power-up drops (see _spawn_powerup).
	_powerup_pool = ObjectPool.new()
	add_child(_powerup_pool)
	_powerup_pool.setup(POWERUP_SCENE, POWERUP_POOL_SIZE, POWERUP_POOL_MAX)
	# Settings wiring: pooled floating damage numbers.
	_damage_number_pool = ObjectPool.new()
	add_child(_damage_number_pool)
	_damage_number_pool.setup(DAMAGE_NUMBER_SCENE, DAMAGE_NUMBER_POOL_SIZE, DAMAGE_NUMBER_POOL_MAX)
	_spawner = Spawner.new()
	add_child(_spawner)
	_spawner.setup({"drone": DRONE_SCENE, "weaver": WEAVER_SCENE, "gunner": GUNNER_SCENE}, ASTEROID_SCENE, self)
	_spawner.enemy_spawned.connect(_on_enemy_spawned)
	_spawner.asteroid_spawned.connect(_on_asteroid_spawned)
	_spawner.request_boss.connect(_on_boss_requested)
	_spawner.wave_started.connect(_on_wave_started)
	_spawner.wave_cleared.connect(_on_wave_cleared)
	ui_manager.attach_main(self)
	ui_manager.play_requested.connect(_on_ui_play_requested)
	ui_manager.resume_requested.connect(_on_ui_resume_requested)
	ui_manager.restart_requested.connect(_on_ui_restart_requested)
	ui_manager.quit_to_menu_requested.connect(_on_ui_quit_to_menu_requested)
	ui_manager.continue_requested.connect(_on_ui_continue_requested)
	ui_manager.hud.pause_requested.connect(pause_game)
	GameManager.lives_changed.connect(_on_lives_changed)
	GameManager.score_changed.connect(_on_score_changed)
	GameManager.coins_changed.connect(_on_coins_changed)
	GameManager.level_up.connect(_on_level_up)
	if flash_rect != null:
		flash_rect.visible = false
	AudioManager.start_menu_music()
	# Device-feedback fix: boot is a menu — touch controls stay off
	# until a run starts (see _set_touch_controls_visible).
	_set_touch_controls_visible(false)
	# Phase 8: desktop window focus loss pauses the run too (the
	# Android app-pause path is _notification below).
	get_tree().root.focus_exited.connect(_on_window_focus_exited)
	_smoke_active = SMOKE_ARG in OS.get_cmdline_user_args()
	if _smoke_active:
		print("[SmokeTest] Smoke mode enabled.")
	_perf_active = PERF_ARG in OS.get_cmdline_user_args()
	if _perf_active:
		print("[Perf] Performance probe mode enabled (heavy wave + boss, 20 s).")
	_shots_active = SHOTS_ARG in OS.get_cmdline_user_args()
	if _shots_active:
		# UI review: allow a fresh shots dir, e.g.
		# `-- --shots --shots-dir=/tmp/screenshots-review-ui`,
		# so review shots never overwrite screenshots/ (or the
		# screenshots-1280/ / screenshots-2400/ sets).
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--shots-dir="):
				_shots_dir = arg.trim_prefix("--shots-dir=")
		print("[Shots] Screenshot mode enabled (saving to %s)." % _shots_dir)
		DirAccess.make_dir_recursive_absolute(_shots_dir)


## Load the saved settings into the managers at boot (and whenever the
## save is reloaded under the game — the smoke test uses this to refresh
## banked XP/level). Settings persist to the save file on every change
## (Phase 7), so boot simply applies what is on disk.
func _apply_saved_settings() -> void:
	var data := SaveManager.load_data()
	var settings: Dictionary = data.get("settings", {})
	match str(settings.get("difficulty", "normal")):
		"easy":
			GameManager.set_difficulty(GameManager.Difficulty.EASY)
		"hard":
			GameManager.set_difficulty(GameManager.Difficulty.HARD)
		_:
			GameManager.set_difficulty(GameManager.Difficulty.NORMAL)
	AudioManager.set_music_volume(float(settings.get("music_volume", 0.8)))
	AudioManager.set_sfx_volume(float(settings.get("sfx_volume", 0.8)))
	GameManager.auto_fire = bool(settings.get("auto_fire", true))
	GameManager.low_quality = str(settings.get("quality", "high")) == "low"
	# UI workstream: the rest of the settings (quality incl. MEDIUM,
	# FPS, vibration, screen shake, damage numbers, sensitivity,
	# handedness, language) apply through the GameManager accessor.
	GameManager.apply_settings_dict(settings)
	var player_data: Dictionary = data.get("player", {})
	GameManager.load_progression(int(player_data.get("xp", 0)), int(player_data.get("level", 1)))
	_total_bombs_cleared = int((data.get("stats", {}) as Dictionary).get("bomb_bullets_cleared", 0))
	_achievements.set_unlocked(data.get("achievements", {}) as Dictionary)


## Phase 8 Android lifecycle: the OS pauses the app when it goes to
## the background (incoming call, home button, app switch) and when it
## loses focus. Pause the run instead of letting it play on unseen —
## the player resumes from the pause menu. Resume is deliberately NOT
## automatic: the player taps Resume when they are ready.
## (Verified headlessly by the smoke test, which propagates the same
## notification the engine sends on a real device; no on-device claim.)
## Device-feedback fix (2026-12-08): the Android back button arrives
## here too, as NOTIFICATION_WM_GO_BACK_REQUEST — see _handle_back().
func _notification(what: int) -> void:
	if what == MainLoop.NOTIFICATION_APPLICATION_PAUSED or what == MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT:
		if GameManager.state == GameManager.State.PLAYING:
			pause_game()
			print("[Main] Paused on application pause / focus loss.")
	# Qualified form required: Node.NOTIFICATION_WM_GO_BACK_REQUEST
	# (= 1007 in Godot 4.3). The BARE name is a parse error in 4.3 —
	# the compiler resolves it against MainLoop, which only binds the
	# 2009–2018 application notifications — and the whole script then
	# fails to load. (Fixed Phase 9: the bare name hung the smoke
	# test because main.gd would not load.)
	if what == Node.NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_back()


func _on_window_focus_exited() -> void:
	if GameManager.state == GameManager.State.PLAYING:
		pause_game()
		print("[Main] Paused on window focus loss.")


## Device-feedback fix (2026-12-08): the Android back button.
## On a real Android device the back button does NOT generate a
## ui_cancel key event — the engine sends the go-back notification
## (Node.NOTIFICATION_WM_GO_BACK_REQUEST, = 1007 in Godot 4.3) — and
## by default the engine QUITS the app on it (quit_on_go_back=true),
## which is the actual bug Ben hit: back exited the game instead of
## pausing. _ready() disables the auto-quit, so the notification
## reaches _notification() and this handler owns it. Handle BOTH paths
## through this one debounced handler: a single physical press can
## surface as a key event (the "pause" action and ui_cancel are both
## bound to Esc) and/or the notification, and without the 250 ms guard
## the press would pause and instantly resume.
func _handle_back() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_back_ms < BACK_DEBOUNCE_MS:
		return
	_last_back_ms = now
	if GameManager.state == GameManager.State.PLAYING:
		pause_game()
	elif GameManager.state == GameManager.State.PAUSED:
		resume_game()
	else:
		ui_manager.go_back()


## Floating joystick (Ben's control change, 2026-12-08): the joystick
## Control is full-screen and draws nothing while idle, so it is
## visible during gameplay on touch AND desktop (mouse drag works too)
## and hidden on every menu. No touchscreen gate: the old gate hid it
## on desktop, but the floating joystick is invisible when idle, so
## there is nothing to hide.
func _set_touch_controls_visible(value: bool) -> void:
	_touch_controls_on = value
	if joystick != null:
		joystick.visible = value


## Smoke-test hook: the gameplay intent (true only while PLAYING),
## separate from the physical visibility, which also needs a
## touchscreen (headless runs have none).
func touch_controls_active() -> bool:
	return _touch_controls_on


func _process(delta: float) -> void:
	if GameManager.state == GameManager.State.PLAYING:
		_run_elapsed += delta
		if _special_cooldown > 0.0:
			_special_cooldown = maxf(0.0, _special_cooldown - delta)
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 2.2)
		if flash_rect != null:
			if _flash_alpha <= 0.0:
				flash_rect.visible = false
			else:
				flash_rect.modulate = Color(1.0, 1.0, 1.0, _flash_alpha)
	if _shake_trauma > 0.0:
		_shake_trauma = maxf(0.0, _shake_trauma - delta * SHAKE_DECAY)
		var strength := _shake_trauma * _shake_trauma * SHAKE_MAX_OFFSET
		if game_camera != null:
			game_camera.offset = Vector2(randf_range(-strength, strength), randf_range(-strength, strength))
	elif game_camera != null and game_camera.offset != Vector2.ZERO:
		game_camera.offset = Vector2.ZERO
	if _smoke_active:
		_run_smoke_test(delta)
	if _perf_active:
		_run_perf_mode(delta)
	if _shots_active:
		_run_shots_mode(delta)


func _unhandled_input(event: InputEvent) -> void:
	# P / Esc (the "pause" action) toggles pause in gameplay only.
	# Esc also matches ui_cancel, so the pause branch returns early
	# and one physical press is never handled twice (plus the debounce
	# in _handle_back guards the notification path).
	if event.is_action_pressed("pause"):
		if GameManager.state == GameManager.State.PLAYING or GameManager.state == GameManager.State.PAUSED:
			_handle_back()
		return
	# Android back button (and Esc outside gameplay) goes to the UI
	# manager: pause in gameplay, resume when paused, previous menu in
	# menus, quit confirm on the main menu, main menu from victory /
	# game over.
	if event.is_action_pressed("ui_cancel"):
		_handle_back()


func start_game(start_wave: int = 1) -> void:
	if GameManager.state == GameManager.State.PLAYING:
		return
	# Defence in depth (2026-12-08, UI workstream): a run must never
	# start frozen — if any path left the tree paused, starting a
	# fresh run clears it here.
	get_tree().paused = false
	GameManager.reset_run()
	GameManager.set_state(GameManager.State.PLAYING)
	_player_bullet_pool.release_all()
	_enemy_bullet_pool.release_all()
	_special_cooldown = 0.0
	_shake_trauma = 0.0
	if game_camera != null:
		game_camera.offset = Vector2.ZERO
	_run_elapsed = 0.0
	_last_boss_award = {}
	_hits_this_wave = false
	_run_bombs_cleared = 0
	_run_persisted = false
	AudioManager.start_game_music()
	_clear_boss()
	if player == null:
		player = PLAYER_SCENE.instantiate() as PlayerShip
		add_child(player)
		player.joystick = joystick
		# Floating joystick: give it the HUD so it can refuse presses
		# on the FIRE/BOMB/PAUSE button rects (defence in depth — the
		# buttons are above it and consume their touches first).
		joystick.hud = ui_manager.hud
		player.player_died.connect(_on_player_died)
		player.hit_taken.connect(_on_player_hit)
		player.shoot_requested.connect(_on_shoot_requested)
		player.special_requested.connect(_on_special_requested)
	player.reset_player(_player_spawn_position())
	ui_manager.hide_all_menus()
	ui_manager.show_hud(true)
	_set_touch_controls_visible(true)
	if start_wave > 1:
		_spawner.start_at_wave(start_wave)
	else:
		_spawner.reset()
		if not _smoke_active:
			_spawner.start()
	_spawn_smoke_asteroid()
	print("[Main] Game started at wave %d. Player spawned at %s." % [start_wave, player.global_position])


func _player_spawn_position() -> Vector2:
	# Bug fix 2026-12-08: spawn at the centre of the VISIBLE world
	# rect (camera-centred), not the visible size's centre — on a 2:1
	# phone the old position was 80 px right of the screen's centre.
	var rect := ViewportUtil.visible_world_rect(get_viewport())
	return Vector2(rect.get_center().x, rect.end.y - 100.0)


# ------------------------------------------------------------ pause / flow

func pause_game() -> void:
	if GameManager.state != GameManager.State.PLAYING:
		return
	GameManager.set_state(GameManager.State.PAUSED)
	get_tree().paused = true
	ui_manager.show_pause_menu()
	_set_touch_controls_visible(false)


## Keyboard / programmatic resume: ask the UI to resume; the
## resume_requested signal does the state work (see below), so the
## button path and the key path share one implementation.
func resume_game() -> void:
	if GameManager.state != GameManager.State.PAUSED:
		return
	ui_manager.request_resume()


func _on_ui_play_requested(start_wave: int) -> void:
	start_game(start_wave)


func _on_ui_resume_requested() -> void:
	if GameManager.state != GameManager.State.PAUSED:
		return
	get_tree().paused = false
	GameManager.set_state(GameManager.State.PLAYING)
	_set_touch_controls_visible(true)


func _on_ui_restart_requested() -> void:
	get_tree().paused = false
	start_game(1)


func _on_ui_quit_to_menu_requested() -> void:
	get_tree().paused = false
	_player_bullet_pool.release_all()
	_enemy_bullet_pool.release_all()
	_spawner.stop()
	_spawner.clear_all()
	_clear_boss()
	if _asteroid != null and is_instance_valid(_asteroid):
		_asteroid.queue_free()
		_asteroid = null
	if player != null and is_instance_valid(player):
		player.visible = false
		player.set_physics_process(false)
		player.set_process(false)
	# Phase 7: quitting mid-run banks what the run earned (coins, XP,
	# best score/stage, play time) — a quit run is still a played run.
	# Guarded: game over already persisted this run, and the main-menu
	# button on the game-over screen routes through here too.
	if GameManager.state == GameManager.State.PLAYING or GameManager.state == GameManager.State.PAUSED or GameManager.state == GameManager.State.VICTORY:
		_persist_run_stats()
	AudioManager.start_menu_music()
	GameManager.set_state(GameManager.State.MENU)
	_set_touch_controls_visible(false)
	ui_manager.show_main_menu()


func _on_ui_continue_requested() -> void:
	# Victory continue: the spawner is mid-breather, frozen while the
	# state was VICTORY; back to PLAYING lets the breather finish and
	# the next wave start.
	if GameManager.state == GameManager.State.VICTORY:
		GameManager.set_state(GameManager.State.PLAYING)
		_set_touch_controls_visible(true)


func _on_player_died() -> void:
	GameManager.set_state(GameManager.State.GAME_OVER)
	_player_bullet_pool.release_all()
	_enemy_bullet_pool.release_all()
	_spawner.stop()
	_spawner.clear_all()
	if _asteroid != null and is_instance_valid(_asteroid):
		_asteroid.queue_free()
		_asteroid = null
	_clear_boss()
	var best := _persist_run_stats()
	AudioManager.play_game_over()
	AudioManager.start_menu_music()
	_set_touch_controls_visible(false)
	ui_manager.show_game_over(GameManager.score, best, GameManager.coins, GameManager.wave, GameManager.run_kills + GameManager.run_boss_kills)
	print("[Main] Game over. Score: %d (best %d), coins %d, wave %d, kills %d." % [GameManager.score, best, GameManager.coins, GameManager.wave, GameManager.run_kills + GameManager.run_boss_kills])


## Life system (2026-12-08): a non-fatal hit costs one life and the
## ship respawns. Explosion + hide immediately, then back at the
## starting position after a short delay with ~2 s of invulnerability
## (PlayerShip.finish_respawn). Score, coins, XP and wave are untouched.
## The delay timer respects pause (process_always=false), and the
## finish is re-checked: if the run ended while hidden (fatal hit,
## quit to menu), the ship stays down.
func _on_player_hit(lives_left: int) -> void:
	if GameManager.state != GameManager.State.PLAYING or lives_left <= 0:
		return
	if player == null or not is_instance_valid(player):
		return
	_spawn_impact(player.global_position, Color(1.0, 0.5, 0.2), 60.0, 0.4)
	player.begin_respawn()
	await get_tree().create_timer(0.9, false).timeout
	if GameManager.state == GameManager.State.PLAYING and GameManager.lives > 0 and player != null and is_instance_valid(player):
		player.finish_respawn()


## Persist the run into the save file (game over and mid-run quit).
## Reloads fresh save data first so in-memory edits are never persisted
## early. Banks coins and XP, updates best score/stage, games played,
## play time, total kills and bomb bullets cleared. Guarded against
## double-banking one run (game over + quit-to-menu can both fire).
## Returns the new best score.
func _persist_run_stats() -> int:
	if _run_persisted:
		var existing := SaveManager.load_data()
		return int((existing.get("stats", {}) as Dictionary).get("high_score", 0))
	_run_persisted = true
	var data := SaveManager.load_data()
	var stats: Dictionary = data.get("stats", {})
	var player_data: Dictionary = data.get("player", {})
	var best := maxi(int(stats.get("high_score", 0)), GameManager.score)
	stats["high_score"] = best
	stats["best_campaign_stage"] = maxi(int(stats.get("best_campaign_stage", 0)), GameManager.wave)
	stats["games_played"] = int(stats.get("games_played", 0)) + 1
	stats["total_play_time_sec"] = int(stats.get("total_play_time_sec", 0)) + int(_run_elapsed)
	stats["total_kills"] = int(stats.get("total_kills", 0)) + GameManager.run_kills
	stats["bomb_bullets_cleared"] = int(stats.get("bomb_bullets_cleared", 0)) + _run_bombs_cleared
	player_data["coins"] = int(player_data.get("coins", 0)) + GameManager.coins
	player_data["xp"] = int(player_data.get("xp", 0)) + GameManager.xp
	# Keep the live level math consistent: the banked total now includes
	# this run's XP, so the next run's add_xp() must see it too.
	GameManager.banked_xp = int(player_data["xp"])
	data["stats"] = stats
	data["player"] = player_data
	# Veteran achievement: 10 games played (checked when a run banks).
	_check_achievements(_achievements.on_games_played(int(stats["games_played"])), data)
	if SaveManager.save_data(data):
		ui_manager.reload_save_data()
	else:
		push_warning("[Main] Failed to persist run stats.")
	return best


## Persist newly unlocked achievements and announce them. When `data`
## is passed (banking path), the unlocks are written into that dict and
## saved by the caller; otherwise this loads, updates and saves the
## save file itself. The HUD banner only shows mid-run (on the game
## over / menu screens the unlock is still printed and listed).
func _check_achievements(new_ids: Array, data: Dictionary = {}) -> void:
	if new_ids.is_empty():
		return
	var save := data if not data.is_empty() else SaveManager.load_data()
	var unlocked: Dictionary = save.get("achievements", {})
	var names: Array = []
	for achievement_id in new_ids:
		unlocked[str(achievement_id)] = true
		names.append(_achievements.get_name(str(achievement_id)))
	save["achievements"] = unlocked
	if data.is_empty():
		if SaveManager.save_data(save):
			ui_manager.reload_save_data()
		else:
			push_warning("[Main] Failed to persist achievement unlock.")
	if GameManager.state == GameManager.State.PLAYING or GameManager.state == GameManager.State.VICTORY:
		show_banner("ACHIEVEMENT UNLOCKED — %s" % "  •  ".join(names), 3.0)
	print("[Main] Achievement unlocked: %s" % ", ".join(names))


## Phase 7 level-up: persist the new level and pay the coin reward into
## the banked coins immediately (not at game over — the reward is the
## player's even if they quit mid-run), then refresh the UI.
func _on_level_up(new_level: int, coins_reward: int) -> void:
	var data := SaveManager.load_data()
	var player_data: Dictionary = data.get("player", {})
	player_data["level"] = new_level
	player_data["coins"] = int(player_data.get("coins", 0)) + coins_reward
	data["player"] = player_data
	if SaveManager.save_data(data):
		ui_manager.reload_save_data()
	else:
		push_warning("[Main] Failed to persist level-up.")
	show_banner("LEVEL UP!  LVL %d  •  +%d COINS" % [new_level, coins_reward], 3.0)
	print("[Main] Level up! LVL %d, +%d coins." % [new_level, coins_reward])


func _on_score_changed(new_score: int) -> void:
	_check_achievements(_achievements.on_score(new_score))


func _on_coins_changed(new_coins: int) -> void:
	_check_achievements(_achievements.on_coins(new_coins))


func _on_shoot_requested(muzzle: Vector2) -> void:
	var bullet := _player_bullet_pool.get_object() as PlayerBullet
	if bullet == null:
		return
	# Phase 7: bullet damage comes from the loadout (laser_damage
	# levels + selected-ship firepower bonus).
	bullet.damage = ProgressionManager.get_weapon_damage()
	bullet.launch(muzzle)
	AudioManager.play_laser()
	# Device-feedback fix: firing must read at a glance. The old
	# muzzle flash (radius 12) was invisible at phone scale — a big
	# cyan burst with a white-hot core on every shot now.
	_spawn_impact(muzzle, Color(0.35, 0.9, 1.0), 30.0, 0.12)
	_spawn_impact(muzzle, Color(1.0, 1.0, 1.0), 16.0, 0.08)


func _on_special_requested() -> void:
	# Nova bomb (Phase 3 special): clears every enemy bullet on screen with
	# a full-screen flash and a shockwave ring. Cooldown is enforced here;
	# the HUD shows it (see special_cooldown_remaining()).
	# Bug fix 2026-12-08 (Ben's playtest: "bomb didn't effect anything
	# in our spaceship range"): the bomb used to ONLY clear bullets —
	# the shockwave radius was visuals-only and no enemy ever took
	# damage. Now it destroys every normal enemy and asteroid within
	# BOMB_SHOCKWAVE_RADIUS of the ship (through the normal take_hit
	# path, so score, explosions and power-up drops all flow as usual)
	# and deals heavy damage to a boss caught in the blast.
	if GameManager.state != GameManager.State.PLAYING:
		return
	if _special_cooldown > 0.0:
		return
	_special_cooldown = SPECIAL_COOLDOWN
	var cleared := _enemy_bullet_pool.active_count()
	_enemy_bullet_pool.release_all()
	# Phase 7: cleared bullets count toward the BOMB SQUAD achievement
	# (50 cumulative, persisted when the run banks).
	_run_bombs_cleared += cleared
	_total_bombs_cleared += cleared
	_check_achievements(_achievements.on_bombs_cleared(_total_bombs_cleared))
	if player != null and is_instance_valid(player):
		var origin := player.global_position
		for node in get_tree().get_nodes_in_group("enemies"):
			var enemy := node as EnemyBase
			if enemy == null or not is_instance_valid(enemy):
				continue
			if origin.distance_to(enemy.global_position) > BOMB_SHOCKWAVE_RADIUS:
				continue
			if enemy is Boss:
				(enemy as Boss).take_hit(10, enemy.global_position)
			else:
				enemy.take_hit(999, enemy.global_position)
		for node in get_tree().get_nodes_in_group("asteroids"):
			var asteroid := node as Asteroid
			if asteroid == null or not is_instance_valid(asteroid):
				continue
			if origin.distance_to(asteroid.global_position) <= BOMB_SHOCKWAVE_RADIUS:
				asteroid.take_hit(999, asteroid.global_position)
	AudioManager.play_explosion()
	_flash_alpha = 0.7
	if flash_rect != null:
		flash_rect.visible = true
		flash_rect.modulate = Color(1.0, 1.0, 1.0, _flash_alpha)
	if player != null:
		_spawn_impact(player.global_position, Color(0.35, 0.9, 1.0), BOMB_SHOCKWAVE_RADIUS, 0.5)
	print("[Main] Nova bomb! Cleared %d enemy bullets. Cooldown %.0f s." % [cleared, SPECIAL_COOLDOWN])


func special_cooldown_remaining() -> float:
	return _special_cooldown


func spawn_enemy_bullet(spawn_position: Vector2, travel_direction: Vector2, launch_speed: float = 320.0, kind: int = EnemyBullet.Kind.ORB) -> EnemyBullet:
	var bullet := _enemy_bullet_pool.get_object() as EnemyBullet
	if bullet == null:
		return null
	# Phase 5: enemy bullet speed scales with difficulty.
	bullet.launch(spawn_position, travel_direction, launch_speed * GameManager.get_enemy_bullet_speed_multiplier())
	bullet.set_kind(kind)
	return bullet


func _spawn_impact(pos: Vector2, color: Color, radius: float = 24.0, life: float = 0.18) -> void:
	# Phase 8: pooled first — the pool holds preallocated instances, so
	# a bullet storm no longer allocates and frees a Node2D per hit
	# (and the call is safe during physics callbacks: no add_child).
	# If the pool is exhausted (cap 48), fall back to the old
	# standalone path (auto-free) so an effect is never silently lost.
	if _impact_pool != null:
		var fx := _impact_pool.get_object() as ImpactEffect
		if fx != null:
			fx.launch(pos, color, radius, life)
			return
	var temp := ImpactEffect.new()
	temp.setup(pos, color, radius, life)
	call_deferred("add_child", temp)


## Phase 8: pool load for the smoke test / perf probe.
func get_impact_pool_stats() -> Dictionary:
	if _impact_pool == null:
		return {"active": 0, "free": 0}
	return {"active": _impact_pool.active_count(), "free": _impact_pool.free_count()}


## Big multi-ring explosion (boss deaths): several overlapping rings
## around the wreck; each ring spawns debris shards (Phase 6 effect).
func _spawn_explosion(pos: Vector2, color: Color) -> void:
	_spawn_impact(pos, color, 120.0, 0.5)
	_spawn_impact(pos + Vector2(60, -30), Color(0.85, 0.45, 1.0), 80.0, 0.45)
	_spawn_impact(pos + Vector2(-60, 30), Color(0.35, 0.9, 1.0), 80.0, 0.45)
	_spawn_impact(pos + Vector2(0, 50), Color(1.0, 0.7, 0.25), 90.0, 0.5)


## Camera shake (Phase 6): trauma 0..1, decays over time; the offset is
## trauma^2 * 18 px in a random direction each frame.
func add_shake(amount: float) -> void:
	# Settings wiring (UI workstream): the screen-shake toggle kills
	# shake entirely; quality scales it — LOW halves, MEDIUM takes
	# three quarters, HIGH is full.
	if not GameManager.screen_shake_enabled:
		return
	if GameManager.low_quality:
		amount *= 0.5
	elif GameManager.has_method("get_effect_level") and GameManager.get_effect_level() == 1:
		amount *= 0.75
	_shake_trauma = minf(1.0, _shake_trauma + amount)


func _on_lives_changed(new_lives: int) -> void:
	# A lost life shakes the camera — but not on the fatal hit (the
	# game-over screen follows) and not on run reset (lives_changed
	# also fires from reset_run while the state is not PLAYING).
	if GameManager.state == GameManager.State.PLAYING and new_lives > 0:
		add_shake(0.35)
	# Phase 7: any life lost this wave disqualifies UNTOUCHABLE. (A
	# shield absorb does not cost a life, so it does not count — the
	# shield did its job.)
	if GameManager.state == GameManager.State.PLAYING:
		_hits_this_wave = true


# ---------------------------------------------------------------- enemies

func _on_enemy_spawned(enemy: EnemyBase) -> void:
	enemy.destroyed.connect(_on_enemy_destroyed)
	# Bug fix 2026-12-08 (Ben's playtest: "the enemy ship didn't fire
	# a thing"): fire signals used to be connected for Gunners ONLY,
	# so the Drone/Weaver shots added in this fix would have been
	# emitted into the void. Every enemy type routes through the
	# enemy-bullet pool now (the signals live on EnemyBase).
	enemy.shoot_requested.connect(_on_enemy_shoot_requested)
	enemy.missile_requested.connect(_on_enemy_missile_requested)


func _on_enemy_destroyed(enemy: EnemyBase) -> void:
	var color := Color(1.0, 0.25, 0.65)
	if enemy is Weaver:
		color = Color(0.35, 0.9, 1.0)
	elif enemy is Gunner:
		color = Color(1.0, 0.7, 0.25)
	elif enemy is Boss:
		color = Color(0.85, 0.45, 1.0)
	_spawn_impact(enemy.global_position, color, 40.0, 0.25)
	# Sprite integration: power-up drops on death (drone 10%, weaver
	# 12%, gunner 20%, boss always). Bosses are excluded from the
	# kill counter below, not from drops.
	_try_powerup_drop(enemy)
	# Phase 7: kills feed the run counters (persisted on banking) and
	# the FIRST BLOOD achievement. Bosses are excluded — BOSS SLAYER
	# is checked in _on_boss_defeated.
	if not enemy is Boss:
		GameManager.run_kills += 1
		AudioManager.play_explosion()
		_check_achievements(_achievements.on_enemy_killed(GameManager.run_kills))


func _try_powerup_drop(enemy: EnemyBase) -> void:
	var chance := 0.10
	if enemy is Boss:
		chance = 1.0
	elif enemy is Gunner:
		chance = 0.20
	elif enemy is Weaver:
		chance = 0.12
	if randf() > chance:
		return
	_spawn_powerup(enemy.global_position)


func _spawn_powerup(spawn_position: Vector2) -> void:
	# Pooled first (like _spawn_impact) so drops never grow the node
	# count unboundedly; standalone fallback past the cap.
	var powerup: Powerup = null
	if _powerup_pool != null:
		powerup = _powerup_pool.get_object() as Powerup
	if powerup == null:
		powerup = POWERUP_SCENE.instantiate() as Powerup
		add_child(powerup)
		powerup.setup(randi_range(0, Powerup.TYPE_COUNT - 1), _clamp_powerup_pos(spawn_position))
		return
	# Clamp into the playfield with room to fall and be collected.
	powerup.launch(randi_range(0, Powerup.TYPE_COUNT - 1), _clamp_powerup_pos(spawn_position))


func _clamp_powerup_pos(spawn_position: Vector2) -> Vector2:
	# Bug fix 2026-12-08: clamp inside the visible world rect (was the
	# visible size as if (0, 0) were the screen's top-left corner).
	var rect := ViewportUtil.visible_world_rect(get_viewport())
	return Vector2(
		clampf(spawn_position.x, rect.position.x + 40.0, maxf(rect.position.x + 40.0, rect.end.x - 40.0)),
		clampf(spawn_position.y, rect.position.y + 40.0, maxf(rect.position.y + 40.0, rect.end.y - 160.0))
	)


## Pool load for the smoke test's residual-node check.
func get_powerup_pool_stats() -> Dictionary:
	if _powerup_pool == null:
		return {"active": 0, "free": 0}
	return {"active": _powerup_pool.active_count(), "free": _powerup_pool.free_count()}


## Settings wiring: floating damage numbers. Called by the player
## bullet on every hit; a no-op while the setting is off (and the
## pool stays idle). Pooled first, standalone fallback past the cap.
func spawn_damage_number(damage_amount: int, hit_position: Vector2) -> void:
	if not GameManager.show_damage_numbers:
		return
	var number: DamageNumber = null
	if _damage_number_pool != null:
		number = _damage_number_pool.get_object() as DamageNumber
	if number == null:
		number = DAMAGE_NUMBER_SCENE.instantiate() as DamageNumber
		add_child(number)
		number.launch(damage_amount, hit_position)
		return
	number.launch(damage_amount, hit_position)


## Pool load for the smoke test's residual-node check.
func get_damage_number_pool_stats() -> Dictionary:
	if _damage_number_pool == null:
		return {"active": 0, "free": 0}
	return {"active": _damage_number_pool.active_count(), "free": _damage_number_pool.free_count()}


func _on_enemy_shoot_requested(shoot_position: Vector2, direction: Vector2, speed: float) -> void:
	spawn_enemy_bullet(shoot_position, direction, speed)


func _on_enemy_missile_requested(shoot_position: Vector2, direction: Vector2, speed: float) -> void:
	spawn_enemy_bullet(shoot_position, direction, speed, EnemyBullet.Kind.MISSILE)


# --------------------------------------------------------------- asteroids

func _spawn_smoke_asteroid() -> void:
	# The bullet-provable target: one fixed medium asteroid at game start
	# (the Phase 3 dummy's role). The spawner keeps the field populated
	# afterwards; this one does not respawn.
	if GameManager.state != GameManager.State.PLAYING:
		return
	if _asteroid != null and is_instance_valid(_asteroid):
		return
	_asteroid = ASTEROID_SCENE.instantiate() as Asteroid
	add_child(_asteroid)
	# Bug fix 2026-12-08: centre of the visible world rect (was the
	# visible size's centre — 80 px off-centre on a 2:1 phone).
	var rect := ViewportUtil.visible_world_rect(get_viewport())
	_asteroid.global_position = Vector2(rect.get_center().x, rect.position.y + 180.0)
	_asteroid.setup(Asteroid.Size.MEDIUM, 0.0)
	_asteroid.destroyed.connect(_on_asteroid_destroyed)
	_asteroid.escaped.connect(_on_smoke_asteroid_escaped)


func _on_asteroid_spawned(asteroid: Asteroid) -> void:
	asteroid.destroyed.connect(_on_asteroid_destroyed)


func _on_asteroid_destroyed(asteroid: Asteroid) -> void:
	_spawn_impact(asteroid.global_position, Color(0.6, 0.45, 0.9), 48.0, 0.3)
	AudioManager.play_explosion()
	if asteroid == _asteroid:
		_asteroid = null


func _on_smoke_asteroid_escaped(_asteroid_node: Asteroid) -> void:
	_asteroid = null


# -------------------------------------------------------------------- boss

func _on_boss_requested() -> void:
	_spawn_boss()


func _spawn_boss() -> void:
	if _boss != null and is_instance_valid(_boss):
		return
	if GameManager.state != GameManager.State.PLAYING:
		return
	_boss = BOSS_SCENE.instantiate() as Boss
	# Boss #0 at wave 4, #1 at wave 7, #2 at wave 10, ... — setup() must
	# run before add_child so EnemyBase._ready() sees the final max_hp.
	var boss_index := maxi(0, (GameManager.wave - Spawner.FIRST_BOSS_WAVE) / Spawner.BOSS_WAVE_INTERVAL)
	_boss.setup(boss_index)
	add_child(_boss)
	# Bug fix 2026-12-08: centre x of the visible world rect (was the
	# visible size's centre — 80 px off-centre on a 2:1 phone).
	var rect := ViewportUtil.visible_world_rect(get_viewport())
	_boss.global_position = Vector2(rect.get_center().x, -140.0)
	_boss.destroyed.connect(_on_enemy_destroyed)
	_boss.shoot_requested.connect(_on_enemy_shoot_requested)
	_boss.missile_requested.connect(_on_enemy_missile_requested)
	_boss.boss_defeated.connect(_on_boss_defeated)
	_boss.hp_changed.connect(_on_boss_hp_changed)
	_boss.phase_changed.connect(_on_boss_phase_changed)
	_boss_active = true
	_spawner.boss_active = true
	AudioManager.play_boss_warning()
	show_banner("!! WARNING — CAPITAL SHIP !!", 2.5)
	print("[Main] Boss #%d spawned (wave %d, hp %d)." % [boss_index, GameManager.wave, _boss.max_hp])


func _on_boss_defeated(boss: Boss) -> void:
	# Boss-defeat bonus (single place: GameManager.award_boss_defeat),
	# then tell the spawner so the wave can clear and the breather start.
	var award := GameManager.award_boss_defeat()
	_last_boss_award = award
	GameManager.run_kills += 1
	GameManager.run_boss_kills += 1
	_check_achievements(_achievements.on_boss_defeated(GameManager.run_boss_kills))
	AudioManager.play_boss_explosion()
	_spawner.notify_boss_defeated()
	_spawn_explosion(boss.global_position, Color(1.0, 0.25, 0.65))
	add_shake(1.0)
	_boss = null
	_boss_active = false
	_spawner.boss_active = false
	print("[Main] Boss defeated! Bonus +%d score, +%d coins, +%d XP. Score: %d" % [award["score"], award["coins"], award["xp"], GameManager.score])


func show_banner(text: String, duration: float = 2.0) -> void:
	if ui_manager != null and ui_manager.hud != null:
		ui_manager.hud.show_banner(text, duration)


func _on_wave_started(new_wave: int) -> void:
	# Phase 7: a fresh wave means no hits taken yet (UNTOUCHABLE) and
	# the SURVIVOR check for wave 10.
	_hits_this_wave = false
	_check_achievements(_achievements.on_wave_started(new_wave))
	if _spawner != null and _spawner.is_boss_wave(new_wave):
		show_banner("!! WARNING — CAPITAL SHIP !!", 2.5)
	else:
		show_banner("WAVE %d" % new_wave, 2.0)
	print("[Main] Wave %d started." % new_wave)


func _on_wave_cleared(cleared_wave: int) -> void:
	var award := GameManager.award_wave_clear(cleared_wave)
	# Phase 7: WAVE 3 SURVIVOR + UNTOUCHABLE (no hit taken this wave).
	_check_achievements(_achievements.on_wave_cleared(cleared_wave, _hits_this_wave))
	if _spawner != null and _spawner.is_boss_wave(cleared_wave):
		# Boss wave cleared: victory screen with both awards. The
		# spawner is mid-breather, frozen while VICTORY; CONTINUE
		# resumes PLAYING and the breather finishes the wave.
		GameManager.set_state(GameManager.State.VICTORY)
		AudioManager.play_victory()
		_set_touch_controls_visible(false)
		ui_manager.show_victory(award, _last_boss_award, cleared_wave)
		print("[Main] Boss wave %d cleared! Victory screen. Bonus +%d score, +%d coins, +%d XP." % [cleared_wave, award["score"], award["coins"], award["xp"]])
	else:
		show_banner("WAVE %d CLEARED!  +%d SCORE  +%d COINS" % [cleared_wave, award["score"], award["coins"]], 2.5)
		print("[Main] Wave %d cleared. Bonus +%d score, +%d coins, +%d XP." % [cleared_wave, award["score"], award["coins"], award["xp"]])


func _on_boss_hp_changed(hp: int, max_hp: int) -> void:
	# Forwarded for the HUD (boss HP bar).
	boss_hp_changed.emit(hp, max_hp)


func _on_boss_phase_changed(new_phase: int) -> void:
	# Forwarded for the HUD (phase indicator) + the enraged banner and
	# a shake so the phase change is impossible to miss.
	boss_phase_changed.emit(new_phase)
	show_banner("CAPITAL SHIP ENRAGED", 2.5)
	add_shake(0.4)


## Phase 6 HUD hooks: -1 when no boss is active.
func get_boss_hp() -> int:
	if _boss != null and is_instance_valid(_boss):
		return _boss.hp
	return -1


func get_boss_max_hp() -> int:
	if _boss != null and is_instance_valid(_boss):
		return _boss.max_hp
	return -1


func get_boss_phase() -> int:
	if _boss != null and is_instance_valid(_boss):
		return _boss.phase
	return 0


func _clear_boss() -> void:
	if _boss != null and is_instance_valid(_boss):
		_boss.queue_free()
	_boss = null
	_boss_active = false
	if _spawner != null:
		_spawner.boss_active = false


# ------------------------------------------------------------ debug spawns
# Smoke-test helpers: explicit spawns with the same wiring as the spawner.

func debug_spawn_drone(spawn_position: Vector2) -> Drone:
	var drone := DRONE_SCENE.instantiate() as Drone
	add_child(drone)
	drone.global_position = spawn_position
	_on_enemy_spawned(drone)
	return drone


func debug_spawn_gunner(spawn_position: Vector2) -> Gunner:
	var gunner := GUNNER_SCENE.instantiate() as Gunner
	add_child(gunner)
	gunner.global_position = spawn_position
	_on_enemy_spawned(gunner)
	return gunner


func debug_spawn_boss() -> Boss:
	_spawn_boss()
	return _boss


# ------------------------------------------------------------------- input

func _newest_player_bullet() -> PlayerBullet:
	# The active bullet with the largest y — the most recently fired,
	# still near the muzzle. (The oldest active bullet may already be
	# off the top of a short viewport.)
	var newest: PlayerBullet = null
	for b in _player_bullet_pool.get_active_objects():
		var bullet := b as PlayerBullet
		if bullet == null:
			continue
		if newest == null or bullet.global_position.y > newest.global_position.y:
			newest = bullet
	return newest


# ------------------------------------------------------------ perf probe
# Phase 8: `-- --perf` runs a 20 s heavy-load probe (boss wave 7 with
# the real spawner, lives raised so the run survives) and samples fps,
# node counts and RenderingServer info every 2 s. Headless runs report
# 0 draw calls (no renderer); run it under Xvfb for real GL numbers
# (software llvmpipe — still not a phone GPU, see PROGRESS.md).

func _run_perf_mode(delta: float) -> void:
	_perf_timer += delta
	_perf_frames += 1
	if not _perf_started and _perf_timer >= 0.3:
		_perf_started = true
		_perf_last_wall_ms = Time.get_ticks_msec()
		_perf_last_sample = _perf_timer
		start_game(7)
		GameManager.lives = 99
		print("[Perf] probe started: wave 7 boss wave, spawner live, lives 99")
		_debug_node_histogram()
		return
	if not _perf_started:
		return
	if _perf_timer - _perf_last_sample >= 2.0:
		var now_ms := Time.get_ticks_msec()
		var wall_s := float(now_ms - _perf_last_wall_ms) / 1000.0
		var fps := float(_perf_frames) / maxf(wall_s, 0.001)
		_perf_frames = 0
		_perf_last_wall_ms = now_ms
		_perf_last_sample = _perf_timer
		var rs := RenderingServer
		print("[Perf] t=%.1fs fps=%.1f nodes=%d draw_calls=%d objects=%d prims=%d tex_mem=%dKB buf_mem=%dKB enemies=%d pbullets=%d/%d ebullets=%d/%d impacts=%d/%d audio_players=%d state=%s" % [
			_perf_timer, fps, get_tree().get_node_count(),
			rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			rs.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1024,
			rs.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1024,
			_spawner.active_enemy_count(), _player_bullet_pool.active_count(), _player_bullet_pool.free_count(), _enemy_bullet_pool.active_count(), _enemy_bullet_pool.free_count(),
			int(get_impact_pool_stats()["active"]), int(get_impact_pool_stats()["free"]),
			AudioManager.get_child_count(),
			GameManager.state,
		])
	if _perf_timer >= 20.0:
		if not _perf_quitting:
			# Quit to menu first, then shut audio down, then quit on
			# the next frame: quitting straight out of a live run
			# lets auto-fire spawn a new laser player after the
			# shutdown, leaving "resources still in use at exit"
			# (same class of bug the smoke test's quit-to-menu step
			# fixed in Phase 8).
			_perf_quitting = true
			_debug_node_histogram()
			print("[Perf] probe done — quitting")
			ui_manager.request_quit_to_menu()
			AudioManager.shutdown_audio()
			return
		get_tree().quit()


## Phase 8 diagnostic: count live nodes by script file (top 12) so a
## slow node-count climb can be attributed to a concrete type instead
## of guessed at. Called at probe start and end.
func _debug_node_histogram() -> void:
	var counts := {}
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var key := n.get_class()
		var scr = n.get_script()
		if scr != null:
			key = str(scr.resource_path).get_file()
		counts[key] = int(counts.get(key, 0)) + 1
		for child in n.get_children():
			stack.append(child)
	var sorted_keys := counts.keys()
	sorted_keys.sort_custom(func(a: String, b: String) -> bool: return int(counts[a]) > int(counts[b]))
	var parts: Array[String] = []
	for k in sorted_keys.slice(0, 12):
		parts.append("%s=%d" % [k, int(counts[k])])
	print("[Perf] node histogram: %s" % ", ".join(parts))


# -------------------------------------------------------------- smoke test

## Floating-joystick smoke helpers: feed synthetic touch events
## straight into the joystick's _gui_input (the same path the viewport
## uses for real touches). Index 0, one finger.
func _joy_touch_press(pos: Vector2) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = pos
	ev.pressed = true
	joystick._gui_input(ev)


func _joy_touch_drag(pos: Vector2, from_pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = 0
	ev.position = pos
	ev.relative = pos - from_pos
	joystick._gui_input(ev)


func _joy_touch_release(pos: Vector2) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = pos
	ev.pressed = false
	joystick._gui_input(ev)


## Screenshot mode: walks the screens and saves a PNG of each.
## Each step waits ~0.8 s so the screen has rendered, then saves the
## viewport texture (the last rendered frame — no await needed).
## The gameplay shot spawns a drone, a gunner and a power-up so the
## sprites are all in frame; the spawner stays off (a real run would
## move the ship out of frame).
func _run_shots_mode(delta: float) -> void:
	_shots_timer += delta
	match _shots_step:
		0:
			if _shots_timer >= 0.8:
				_shots_save("00-splash.png")
				_shots_step = 1
		1:
			# The splash auto-advances after 1.6 s, so by 2.4 s the
			# main menu (logo + ship preview + buttons) is showing.
			if _shots_timer >= 2.4:
				_shots_save("01-main-menu.png")
				ui_manager.show_screen("ship_select")
				_shots_step = 2
		2:
			if _shots_timer >= 3.2:
				_shots_save("02-ship-select.png")
				ui_manager.show_screen("hangar")
				_shots_step = 3
		3:
			if _shots_timer >= 4.0:
				_shots_save("03-hangar.png")
				ui_manager.show_screen("settings")
				_shots_step = 4
		4:
			if _shots_timer >= 4.8:
				_shots_save("04-settings.png")
				ui_manager.show_main_menu()
				start_game()
				_shots_step = 5
		5:
			if _shots_timer >= 5.6:
				debug_spawn_drone(Vector2(300.0, 200.0))
				debug_spawn_gunner(Vector2(900.0, 220.0))
				_spawn_powerup(Vector2(420.0, 420.0))
				_shots_step = 6
		6:
			if _shots_timer >= 7.2:
				# Bug-fix shots: the gameplay frame shows the new enemy
				# fire (drone + gunner bullets in flight); the bomb is
				# triggered right after so the next frame catches the
				# flash + shockwave ring. The bomb clears enemy
				# bullets, so the two need separate frames.
				_shots_save("05-gameplay.png")
				if player != null and is_instance_valid(player):
					player.try_special()
				_shots_step = 7
		7:
			if _shots_timer >= 7.35:
				_shots_save("05b-bomb.png")
				pause_game()
				_shots_step = 8
		8:
			if _shots_timer >= 8.0:
				_shots_save("06-pause.png")
				print("[Shots] DONE — quitting")
				get_tree().quit()


func _shots_save(file_name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var path := _shots_dir + "/" + file_name
	var err := img.save_png(path)
	if err == OK:
		print("[Shots] saved %s (%dx%d)" % [path, img.get_width(), img.get_height()])
	else:
		print("[Shots] FAIL save %s (err %d)" % [path, err])


## UI-review layout check (2026-12-08): walk a menu screen's tree
## and report clipped buttons / vertically-wrapped labels. Returns ""
## when clean, else a human-readable failure string.
func _smoke_check_screen_layout(screen: MenuScreen, label: String) -> String:
	var vp := get_viewport().get_visible_rect()
	var panel := screen.get_panel_rect()
	if panel.size.x < 200.0 or panel.size.y < 40.0:
		return "%s: panel rect degenerate %s" % [label, panel]
	if panel.position.x < -1.0 or panel.position.y < -1.0 or panel.end.x > vp.size.x + 1.0 or panel.end.y > vp.size.y + 1.0:
		return "%s: panel outside viewport %s vs %s" % [label, panel, vp]
	var problems: Array[String] = []
	_walk_layout_controls(screen, panel, problems)
	if not problems.is_empty():
		return "%s: %s" % [label, " ; ".join(problems)]
	return ""


func _walk_layout_controls(node: Node, panel: Rect2, problems: Array[String]) -> void:
	# Buttons: check HORIZONTAL enclosure only. Menu content lives
	# in a ScrollContainer, so a button below the panel's bottom
	# edge is below the scroll fold — reachable by scrolling, not
	# clipped. (Checking vertical enclosure flagged every tall
	# screen: ship-select BUY buttons, hangar UPGRADE buttons,
	# settings OptionButtons and BACK all sit below the fold.)
	# A button sticking out sideways past the panel IS a real clip.
	for child in node.get_children():
		if child is Button:
			var b := child as Button
			if b.visible:
				var r := b.get_global_rect()
				if r.position.x < panel.position.x - 1.0 or r.end.x > panel.end.x + 1.0:
					problems.append("button '%s' clipped sideways %s vs panel %s" % [b.text, r, panel])
		elif child is Label:
			var l := child as Label
			if l.visible and l.autowrap_mode == TextServer.AUTOWRAP_OFF and l.get_line_count() > 1:
				problems.append("label '%s' wrapped to %d lines" % [l.text, l.get_line_count()])
		_walk_layout_controls(child, panel, problems)


func _run_smoke_test(delta: float) -> void:
	# Headless gameplay smoke test: spawn, move, shoot, bullet travel,
	# enemy-bullet hit, asteroid kill, drone kill, gunner fire, enemy
	# contact, boss spawn + hit, take hits, die, quit, plus the Phase 6
	# additions: HUD values, boss HP bar, pause/resume, difficulty via
	# the Settings UI, game-over screen + persisted stats; plus the
	# Phase 7 additions: level-up, upgrade purchase (valid + invalid +
	# maxed), bullet damage from the loadout, settings round-trip
	# through the save file, achievement unlocks, mid-run quit
	# persistence, ship purchase + selection.
	# Phase 8 additions: corrupted-save fallback (garbage + wrong
	# version), app-pause/focus-loss pause, back-button pause, HUD
	# layout inside the viewport at any resolution, muted run +
	# low-quality debris check, explosion-heavy soak, 15 s long-run
	# soak with node-count stability.
	# Device-feedback fixes (2026-12-08): the go-back notification
	# path, back-to-resume from pause, touch controls off on menus,
	# viewport-proportioned menu panels, one-line Hangar titles.
	# Runs only when the game is launched with `-- --smoke`.
	# NOTE: the spawner stays off in smoke mode (see start_game) so the
	# test is deterministic — spawns below are explicit debug spawns.
	_smoke_timer += delta
	match _smoke_step:
		0:
			if _smoke_timer >= 0.3:
				# Phase 7: reset the progression baseline so consecutive
				# smoke runs are identical — the save file persists
				# between runs, and without this the purchase/level
				# checks would see last run's upgrades and ships.
				var clean := SaveManager.load_data()
				var cp: Dictionary = clean.get("player", {})
				cp["xp"] = 0
				cp["coins"] = 0
				cp["level"] = 1
				cp["weapon_levels"] = {}
				cp["unlocked_ships"] = ["striker_mk1"]
				cp["selected_ship"] = "striker_mk1"
				clean["player"] = cp
				clean["achievements"] = {}
				# Sprite integration: pin the quality to high so the
				# fireball/decor checks below are deterministic (a
				# previous run's low-quality setting would hide them).
				var st: Dictionary = clean.get("settings", {})
				st["quality"] = "high"
				# P0 (2026-12-08): pin the difficulty too — the lives
				# and HP checks below assume NORMAL (5 lives, HP x1.0),
				# and a previous run's HARD save left in user:// made
				# them fail on a stale profile instead of real code.
				st["difficulty"] = "normal"
				clean["settings"] = st
				SaveManager.save_data(clean)
				# Phase 8 hardening: reset the in-memory tracker
				# explicitly. _apply_saved_settings() below does it
				# indirectly (it reloads achievements from the file),
				# but the smoke run must not depend on that indirection:
				# a stale in-memory unlock would make on_enemy_killed
				# return [] and the unlock would never be re-persisted
				# to the fresh save (one-off flake seen 2026-12-08).
				_achievements.set_unlocked({})
				_apply_saved_settings()
				ui_manager.reload_save_data()
				# Phase 9: export-config sanity — export_presets.cfg
				# must parse and describe a valid Android debug
				# (APK) preset and a release (AAB, unsigned until
				# Ben supplies his keystore) preset. Skipped on
				# Android itself: the file is editor-side and is
				# not shipped inside the APK.
				if OS.get_name() != "Android":
					var cfg := ConfigFile.new()
					var cfg_err := cfg.load("res://export_presets.cfg")
					var preset_ok := cfg_err == OK
					if preset_ok:
						preset_ok = preset_ok and String(cfg.get_value("preset.0", "platform", "")) == "Android"
						preset_ok = preset_ok and String(cfg.get_value("preset.0.options", "package/unique_name", "")) == "com.progben.galaxystriker"
						preset_ok = preset_ok and String(cfg.get_value("preset.0.options", "version/name", "")) == GameManager.GAME_VERSION
						preset_ok = preset_ok and int(cfg.get_value("preset.0.options", "gradle_build/export_format", -1)) == 0
						preset_ok = preset_ok and String(cfg.get_value("preset.1.options", "package/unique_name", "")) == "com.progben.galaxystriker"
						preset_ok = preset_ok and int(cfg.get_value("preset.1.options", "gradle_build/export_format", -1)) == 1
						preset_ok = preset_ok and bool(cfg.get_value("preset.1.options", "package/signed", true)) == false
					if preset_ok:
						print("[SmokeTest] PASS export presets valid (Android APK debug + AAB release unsigned, package com.progben.galaxystriker, version %s)" % GameManager.GAME_VERSION)
					else:
						print("[SmokeTest] FAIL export presets invalid (load err %d)" % cfg_err)
				start_game()
				if player != null and player.visible:
					print("[SmokeTest] PASS player spawned at %s" % player.global_position)
				else:
					print("[SmokeTest] FAIL player did not spawn")
				# Sprite integration: the player ship is a sprite for
				# the selected ship (not the old polygons) with an
				# animated flame sprite, and the starfield shows the
				# wave-1 theme background behind the stars.
				if player != null and player.ship_sprite.texture != null and player.flame is Sprite2D:
					print("[SmokeTest] PASS player ship sprite loaded (%s, %d x %d)" % [player.ship_sprite.texture.resource_path, player.ship_sprite.texture.get_width(), player.ship_sprite.texture.get_height()])
				else:
					print("[SmokeTest] FAIL player ship sprite missing")
				var starfield := $Starfield as Node2D
				if starfield != null and starfield.has_method("get_theme_texture") and starfield.get_theme_texture() != null and starfield.get_theme_index() == 0:
					print("[SmokeTest] PASS starfield theme background loaded (wave 1, %s)" % starfield.get_theme_texture().resource_path)
				else:
					print("[SmokeTest] FAIL starfield theme background missing")
				_smoke_pos0 = player.global_position
				_smoke_step = 1
		1:
			if _smoke_timer >= 0.8:
				player.debug_input_vector = Vector2(1.0, 0.0)
				# Asteroid presence is checked here (t=0.8 s): with
				# auto-fire on, bullets reach it at ~1.1 s on a real
				# 720 px tall screen (and ~1.9 s in the 1280 px tall
				# headless viewport), so by step 2 it may already be
				# dead on a real screen — check before it can die.
				if _asteroid != null and is_instance_valid(_asteroid):
					print("[SmokeTest] PASS target asteroid present at %s (hp %d)" % [_asteroid.global_position, _asteroid.hp])
				else:
					print("[SmokeTest] FAIL target asteroid missing")
				_smoke_step = 2
		2:
			if _smoke_timer >= 1.8:
				var moved := player.global_position.x - _smoke_pos0.x
				if moved > 50.0:
					print("[SmokeTest] PASS player moved right by %.1f px" % moved)
				else:
					print("[SmokeTest] FAIL player moved only %.1f px" % moved)
				player.debug_input_vector = Vector2.ZERO
				# Recentre under the asteroid so the fired bullets align
				# with it (the movement check above left the ship ~390 px
				# right). Viewport-centred, not a hardcoded 640: on a
				# 720 px wide phone the centre is x=360.
				player.velocity = Vector2.ZERO
				player.global_position = Vector2(get_viewport().get_visible_rect().size.x * 0.5, player.global_position.y)
				# Floating joystick (Ben's control change): quick tap
				# must not move the ship, a press on FIRE must not
				# spawn it, and a held drag must drive the ship.
				# The drag is straight DOWN so the ship stays under
				# the asteroid (its x must not change — the bullets
				# fired next step still have to hit it).
				var _vp2 := get_viewport().get_visible_rect().size
				var _tap_pos := Vector2(_vp2.x * 0.3, _vp2.y * 0.3)
				_joy_touch_press(_tap_pos)
				_joy_touch_release(_tap_pos)
				if joystick.get_output() == Vector2.ZERO and not joystick.is_active():
					print("[SmokeTest] PASS floating joystick ignores a quick tap (no output)")
				else:
					print("[SmokeTest] FAIL quick tap produced output %s / active %s" % [joystick.get_output(), joystick.is_active()])
				var _fire_rect := (ui_manager.hud.get_touch_button_rects()["fire"] as Rect2)
				_joy_touch_press(_fire_rect.get_center())
				if not joystick.is_active():
					print("[SmokeTest] PASS floating joystick does not spawn on FIRE button")
				else:
					print("[SmokeTest] FAIL joystick spawned on FIRE button")
				_joy_touch_release(_fire_rect.get_center())
				var _drag_from := Vector2(_vp2.x * 0.5, _vp2.y * 0.4)
				_joy_touch_press(_drag_from)
				_joy_touch_drag(_drag_from + Vector2(0, 60), _drag_from)
				var _joy_out := joystick.get_output()
				if joystick.is_active() and _joy_out.y > 0.5 and absf(_joy_out.x) < 0.1:
					print("[SmokeTest] PASS floating joystick drag down -> output %s" % _joy_out)
				else:
					print("[SmokeTest] FAIL floating joystick drag output %s (active %s)" % [_joy_out, joystick.is_active()])
				_smoke_joy_pos0 = player.global_position
				_smoke_step = 3
		3:
			if _smoke_timer >= 2.2:
				# Floating joystick: release hides it and zeroes the
				# output, and the ship must have followed the held
				# drag down (threshold 40 px — in a 720 px tall
				# viewport the bottom clamp caps the travel).
				var _vp3 := get_viewport().get_visible_rect().size
				_joy_touch_release(Vector2(_vp3.x * 0.5, _vp3.y * 0.4 + 60.0))
				if not joystick.is_active() and joystick.get_output() == Vector2.ZERO:
					print("[SmokeTest] PASS floating joystick hides on release (output zero)")
				else:
					print("[SmokeTest] FAIL joystick still active after release (output %s)" % joystick.get_output())
				var _joy_moved := player.global_position.y - _smoke_joy_pos0.y
				if _joy_moved > 40.0:
					print("[SmokeTest] PASS ship followed held drag down by %.1f px" % _joy_moved)
				else:
					print("[SmokeTest] FAIL ship moved only %.1f px under held drag" % _joy_moved)
				player.try_shoot()
				# Track the NEWEST bullet (largest y, just left the
				# muzzle): an older one may already have left the
				# screen on a short 720 px tall viewport, which made
				# the old "first active bullet" check fail there.
				_smoke_bullet = _newest_player_bullet()
				if _smoke_bullet != null:
					_smoke_bullet_y = _smoke_bullet.global_position.y
					_smoke_bullet_tracked = true
				else:
					_smoke_bullet_tracked = false
				_smoke_step = 4
		4:
			if _smoke_timer >= 2.45:
				player.try_shoot()
				if _smoke_bullet_tracked and _smoke_bullet != null and is_instance_valid(_smoke_bullet):
					if _smoke_bullet.global_position.y < _smoke_bullet_y - 40.0:
						print("[SmokeTest] PASS player bullet travelled up (y %.1f -> %.1f)" % [_smoke_bullet_y, _smoke_bullet.global_position.y])
					else:
						print("[SmokeTest] FAIL player bullet did not travel (y %.1f -> %.1f)" % [_smoke_bullet_y, _smoke_bullet.global_position.y])
				else:
					print("[SmokeTest] FAIL no player bullet spawned")
				_smoke_step = 5
		5:
			if _smoke_timer >= 2.7:
				player.try_shoot()
				var _orb := spawn_enemy_bullet(player.global_position + Vector2(0, -160), Vector2.DOWN, 600.0)
				# Sprite integration: the orb shows the purple orb
				# sprite; a missile shows the orange rocket sprite.
				if _orb != null and _orb.orb_sprite.visible and not _orb.missile_sprite.visible:
					print("[SmokeTest] PASS enemy orb bullet shows orb sprite")
				else:
					print("[SmokeTest] FAIL enemy orb bullet sprite wrong")
				var _missile := spawn_enemy_bullet(Vector2(100.0, 100.0), Vector2.DOWN, 300.0, EnemyBullet.Kind.MISSILE)
				if _missile != null and _missile.missile_sprite.visible and not _missile.orb_sprite.visible:
					print("[SmokeTest] PASS enemy missile bullet shows missile sprite")
				else:
					print("[SmokeTest] FAIL enemy missile bullet sprite wrong")
				_smoke_step = 6
		6:
			if _smoke_timer >= 3.2:
				if GameManager.lives == 4:
					print("[SmokeTest] PASS enemy bullet hit player (lives %d)" % GameManager.lives)
				else:
					print("[SmokeTest] FAIL enemy bullet did not hit player (lives %d)" % GameManager.lives)
				# Drone in the bullet lane, 480 px above the player
				# (viewport-relative: on a 720 px tall screen the
				# player is at y~620, so a hardcoded y=700 would be
				# BELOW the ship and bullets flying up could never
				# hit it).
				debug_spawn_drone(Vector2(get_viewport().get_visible_rect().size.x * 0.5, player.global_position.y - 480.0))
				_smoke_score0 = GameManager.score
				player.try_shoot()
				_smoke_step = 7
		7:
			if _smoke_timer >= 3.6:
				player.try_shoot()
				_smoke_step = 8
		8:
			if _smoke_timer >= 4.3:
				if GameManager.score >= _smoke_score0 + 100:
					print("[SmokeTest] PASS drone killed by bullets (score %d, was %d)" % [GameManager.score, _smoke_score0])
				else:
					print("[SmokeTest] FAIL drone not killed (score %d, was %d)" % [GameManager.score, _smoke_score0])
				# Spawn at y=260 (the Gunner's max hover height) so it is
				# already hovering and its first shot lands on a fixed
				# schedule — otherwise the random hover height makes the
				# check timing flaky.
				_smoke_gunner = debug_spawn_gunner(Vector2(200.0, 260.0))
				# Sprite integration: a coin power-up spawned on the
				# player is collected on the next physics frame, and
				# a radius-40 explosion stages a fireball sprite.
				_smoke_coins0 = GameManager.coins
				var _pu := POWERUP_SCENE.instantiate() as Powerup
				add_child(_pu)
				_pu.setup(Powerup.Type.COIN, player.global_position)
				if _pu.sprite.texture != null:
					print("[SmokeTest] PASS power-up sprite loaded (%s)" % _pu.sprite.texture.resource_path)
				else:
					print("[SmokeTest] FAIL power-up sprite missing")
				var _fx := _impact_pool.get_object() as ImpactEffect
				if _fx != null:
					_fx.launch(player.global_position + Vector2(200.0, 0.0), Color(1.0, 0.5, 0.0), 40.0, 0.25)
					if _fx.fireball.visible:
						print("[SmokeTest] PASS explosion stages a fireball sprite (radius 40)")
					else:
						print("[SmokeTest] FAIL explosion fireball not shown")
				else:
					print("[SmokeTest] FAIL impact pool empty for fireball check")
				# Settings wiring: damage numbers spawn when the
				# setting is on and are suppressed when it is off.
				GameManager.set_show_damage_numbers(true)
				spawn_damage_number(2, player.global_position)
				if int(get_damage_number_pool_stats()["active"]) > 0:
					print("[SmokeTest] PASS damage number spawns when the setting is on")
				else:
					print("[SmokeTest] FAIL damage number did not spawn")
				GameManager.set_show_damage_numbers(false)
				var _dmg_before := int(get_damage_number_pool_stats()["active"])
				spawn_damage_number(2, player.global_position)
				if int(get_damage_number_pool_stats()["active"]) == _dmg_before:
					print("[SmokeTest] PASS damage number suppressed when the setting is off")
				else:
					print("[SmokeTest] FAIL damage number spawned while the setting is off")
				GameManager.set_show_damage_numbers(true)
				_smoke_step = 9
		9:
			if _smoke_timer >= 5.6:
				if _enemy_bullet_pool.active_count() > 0:
					print("[SmokeTest] PASS gunner fired an enemy bullet (active %d)" % _enemy_bullet_pool.active_count())
				else:
					print("[SmokeTest] FAIL gunner did not fire (active %d)" % _enemy_bullet_pool.active_count())
				# Sprite integration: the coin power-up from step 8
				# must have been collected by the player (+50 coins).
				if GameManager.coins >= _smoke_coins0 + 50:
					print("[SmokeTest] PASS power-up collected (coins %d, was %d)" % [GameManager.coins, _smoke_coins0])
				else:
					print("[SmokeTest] FAIL power-up not collected (coins %d, was %d)" % [GameManager.coins, _smoke_coins0])
				if _smoke_gunner != null and is_instance_valid(_smoke_gunner):
					_smoke_gunner.queue_free()
					_smoke_gunner = null
				_enemy_bullet_pool.release_all()
				_smoke_step = 10
		10:
			if _smoke_timer >= 5.8:
				player.debug_clear_invulnerability()
				debug_spawn_drone(player.global_position)
				_smoke_step = 11
		11:
			if _smoke_timer >= 6.1:
				if GameManager.lives == 3:
					print("[SmokeTest] PASS enemy contact cost a life (lives %d)" % GameManager.lives)
				else:
					print("[SmokeTest] FAIL enemy contact did not cost a life (lives %d)" % GameManager.lives)
				debug_spawn_boss()
				_smoke_step = 12
		12:
			if _smoke_timer >= 6.6:
				if _boss != null and is_instance_valid(_boss):
					var hp_before := _boss.hp
					_boss.take_hit(1, _boss.global_position)
					if _boss != null and is_instance_valid(_boss):
						if _boss.hp == hp_before - 1:
							print("[SmokeTest] PASS boss spawned and took a hit (hp %d -> %d)" % [hp_before, _boss.hp])
						else:
							print("[SmokeTest] FAIL boss did not take the hit (hp %d)" % _boss.hp)
					else:
						print("[SmokeTest] FAIL boss died from a single hit (hp was %d)" % hp_before)
				else:
					print("[SmokeTest] FAIL boss did not spawn")
				_clear_boss()
				_enemy_bullet_pool.release_all()
				_smoke_step = 13
		13:
			if _smoke_timer >= 7.0:
				if GameManager.score >= 50:
					print("[SmokeTest] PASS target asteroid destroyed by bullets (score %d)" % GameManager.score)
				else:
					print("[SmokeTest] FAIL target asteroid not destroyed (score %d)" % GameManager.score)
				player.debug_clear_invulnerability()
				player.take_hit()
				print("[SmokeTest] lives after final hit: %d, state=%s" % [GameManager.lives, GameManager.state])
				_smoke_step = 14
		14:
			if _smoke_timer >= 7.4:
				# Soak check: restart and let the real spawner run briefly.
				# (start_game skips the spawner in smoke mode, so start it
				# explicitly here.) Enemies spawn at the top and drift down;
				# none can reach the player in this window.
				start_game()
				_spawner.start()
				print("[SmokeTest] spawner soak started (wave %d)" % GameManager.wave)
				_smoke_step = 15
		15:
			if _smoke_timer >= 10.5:
				if _spawner.active_enemy_count() > 0:
					print("[SmokeTest] PASS spawner spawned enemies (active %d, wave %d)" % [_spawner.active_enemy_count(), GameManager.wave])
				else:
					print("[SmokeTest] FAIL spawner spawned no enemies (wave %d)" % GameManager.wave)
				_smoke_step = 16
		16:
			if _smoke_timer >= 11.0:
				# Phase 5: wave/level sanity (wave == level), then drive
				# a real wave transition via debug_advance_wave — it uses
				# the same clear -> award -> breather -> next-wave path
				# as a natural wave drain (a natural wave 1 takes ~25 s,
				# and enemies would reach the player in that window).
				GameManager.set_wave(3)
				if GameManager.wave == 3 and GameManager.get_level() == 3:
					print("[SmokeTest] PASS wave/level sanity (wave 3 == level 3)")
				else:
					print("[SmokeTest] FAIL wave/level sanity (wave %d, level %d)" % [GameManager.wave, GameManager.get_level()])
				GameManager.set_wave(1)
				_smoke_score1 = GameManager.score
				_smoke_coins1 = GameManager.coins
				_spawner.debug_advance_wave()
				_smoke_step = 17
		17:
			if _smoke_timer >= 11.6:
				var expected_score := _smoke_score1 + 100
				var expected_coins := _smoke_coins1 + 15
				if GameManager.score >= expected_score and GameManager.coins >= expected_coins:
					print("[SmokeTest] PASS wave-clear bonus awarded (score %d, coins %d)" % [GameManager.score, GameManager.coins])
				else:
					print("[SmokeTest] FAIL wave-clear bonus (score %d, expected >= %d; coins %d, expected >= %d)" % [GameManager.score, expected_score, GameManager.coins, expected_coins])
				if ui_manager.hud.banner_visible() and "CLEARED" in ui_manager.hud.banner_text():
					print("[SmokeTest] PASS wave-clear banner shown: \"%s\"" % ui_manager.hud.banner_text())
				else:
					print("[SmokeTest] FAIL wave-clear banner not shown")
				_smoke_step = 18
		18:
			if _smoke_timer >= 16.0:
				# Breather is 4.0 s after the ~11.0 s clear, so wave 2
				# starts ~15.0 s and its 2.0 s banner is up until ~17.0 s.
				if GameManager.wave == 2 and _spawner.get_wave() == 2:
					print("[SmokeTest] PASS breather ended, wave 2 started")
				else:
					print("[SmokeTest] FAIL wave did not advance (GameManager %d, spawner %d)" % [GameManager.wave, _spawner.get_wave()])
				if ui_manager.hud.banner_visible() and "WAVE 2" in ui_manager.hud.banner_text():
					print("[SmokeTest] PASS wave banner shown: \"%s\"" % ui_manager.hud.banner_text())
				else:
					print("[SmokeTest] FAIL wave 2 banner not shown")
				_smoke_step = 19
		19:
			if _smoke_timer >= 16.5:
				GameManager.set_difficulty(GameManager.Difficulty.EASY)
				var easy_hp := GameManager.get_enemy_hp_multiplier()
				var easy_lives := GameManager.get_starting_lives()
				GameManager.set_difficulty(GameManager.Difficulty.HARD)
				var hard_hp := GameManager.get_enemy_hp_multiplier()
				var hard_bullet := GameManager.get_enemy_bullet_speed_multiplier()
				var hard_interval := GameManager.get_spawn_interval_multiplier()
				var hard_lives := GameManager.get_starting_lives()
				GameManager.set_difficulty(GameManager.Difficulty.NORMAL)
				if is_equal_approx(easy_hp, 0.75) and is_equal_approx(hard_hp, 1.25) and is_equal_approx(hard_bullet, 1.25) and is_equal_approx(hard_interval, 0.8) and easy_lives == 5 and hard_lives == 5:
					print("[SmokeTest] PASS difficulty multipliers (Easy HP x0.75/lives 5 fixed, Hard HP x1.25/bullet x1.25/interval x0.8/lives 5 fixed)")
				else:
					print("[SmokeTest] FAIL difficulty multipliers (easy_hp %.2f, hard_hp %.2f, hard_bullet %.2f, hard_interval %.2f, easy_lives %d, hard_lives %d)" % [easy_hp, hard_hp, hard_bullet, hard_interval, easy_lives, hard_lives])
				# Prove the spawn path actually applies the multiplier:
				# a Hard Weaver is 2 HP x 1.25 = 2.5 -> 3; an Easy one
				# is 2 x 0.75 = 1.5 -> 2. Killed via take_hit so the
				# spawner's active list stays consistent.
				GameManager.set_difficulty(GameManager.Difficulty.HARD)
				var hard_weaver := _spawner.debug_spawn_typed("weaver")
				GameManager.set_difficulty(GameManager.Difficulty.EASY)
				var easy_weaver := _spawner.debug_spawn_typed("weaver")
				GameManager.set_difficulty(GameManager.Difficulty.NORMAL)
				var hard_ok := hard_weaver != null and is_instance_valid(hard_weaver) and hard_weaver.hp == 3
				var easy_ok := easy_weaver != null and is_instance_valid(easy_weaver) and easy_weaver.hp == 2
				if hard_ok and easy_ok:
					print("[SmokeTest] PASS difficulty HP applied at spawn (Hard weaver hp 3, Easy weaver hp 2)")
				else:
					var hh := hard_weaver.hp if hard_weaver != null and is_instance_valid(hard_weaver) else -1
					var eh := easy_weaver.hp if easy_weaver != null and is_instance_valid(easy_weaver) else -1
					print("[SmokeTest] FAIL difficulty HP at spawn (Hard weaver hp %d, Easy weaver hp %d)" % [hh, eh])
				if hard_weaver != null and is_instance_valid(hard_weaver):
					hard_weaver.take_hit(99, hard_weaver.global_position)
				if easy_weaver != null and is_instance_valid(easy_weaver):
					easy_weaver.take_hit(99, easy_weaver.global_position)
				_smoke_step = 20
		20:
			if _smoke_timer >= 17.0:
				debug_spawn_boss()
				if _boss != null and is_instance_valid(_boss):
					if _boss.hp == 60 and _boss.phase == 1:
						print("[SmokeTest] PASS boss spawned (hp 60, phase 1)")
					else:
						print("[SmokeTest] FAIL boss spawn state (hp %d, phase %d)" % [_boss.hp, _boss.phase])
				else:
					print("[SmokeTest] FAIL boss did not spawn")
				_smoke_step = 21
		21:
			if _smoke_timer >= 17.4:
				if _boss != null and is_instance_valid(_boss):
					# 30 hits of 1 damage: 60 -> 30 (exactly 50%).
					for i in 30:
						if is_instance_valid(_boss):
							_boss.take_hit(1, _boss.global_position)
					if _boss != null and is_instance_valid(_boss):
						# hp <= 30, not == 30: auto-fire bullets already
						# in flight can land extra hits during the loop,
						# so the exact value varies — phase 2 at/below
						# 50% HP with the 1.8 s burst interval is the
						# behaviour under test.
						if _boss.phase == 2 and _boss.hp <= 30 and is_equal_approx(_boss.current_burst_interval(), 1.8):
							print("[SmokeTest] PASS boss phase 2 at 50%% HP (hp %d, burst interval 1.8, tint %s)" % [_boss.hp, _boss.visual.modulate])
						else:
							print("[SmokeTest] FAIL boss phase change (phase %d, hp %d, burst interval %.2f)" % [_boss.phase, _boss.hp, _boss.current_burst_interval()])
					else:
						print("[SmokeTest] FAIL boss died during phase-change hits")
				else:
					print("[SmokeTest] FAIL boss missing for phase test")
				_smoke_step = 22
		22:
			if _smoke_timer >= 21.0:
				# Boss entered (y -140 -> 150 at 120 px/s, ~2.4 s) and
				# the phase-2 spread fires 0.8 s after the phase change,
				# so by now both patterns must have produced bullets.
				if _enemy_bullet_pool.active_count() > 0:
					print("[SmokeTest] PASS phase-2 boss firing (enemy bullets active %d)" % _enemy_bullet_pool.active_count())
				else:
					print("[SmokeTest] FAIL phase-2 boss did not fire (active %d)" % _enemy_bullet_pool.active_count())
				_clear_boss()
				_enemy_bullet_pool.release_all()
				_smoke_step = 23
		23:
			if _smoke_timer >= 21.5:
				GameManager.set_difficulty(GameManager.Difficulty.NORMAL)
				_smoke_step = 24
		24:
			if _smoke_timer >= 22.0:
				# Phase 6: HUD values track GameManager live.
				ui_manager.hud.refresh_all()
				var hud := ui_manager.hud
				if hud.get_displayed_score() == GameManager.score and hud.get_displayed_coins() == GameManager.coins and hud.get_displayed_wave() == GameManager.wave and hud.get_displayed_lives() == GameManager.lives:
					print("[SmokeTest] PASS HUD values update (score %d, coins %d, wave %d, lives %d)" % [GameManager.score, GameManager.coins, GameManager.wave, GameManager.lives])
				else:
					print("[SmokeTest] FAIL HUD values (displayed score %d/coins %d/wave %d/lives %d vs GameManager %d/%d/%d/%d)" % [hud.get_displayed_score(), hud.get_displayed_coins(), hud.get_displayed_wave(), hud.get_displayed_lives(), GameManager.score, GameManager.coins, GameManager.wave, GameManager.lives])
				debug_spawn_boss()
				_smoke_step = 25
		25:
			if _smoke_timer >= 22.4:
				# Boss bar shows while a boss is alive and tracks HP.
				var hud := ui_manager.hud
				if hud.boss_bar_visible() and hud.get_boss_bar_value() > 0.0 and hud.get_boss_bar_value() <= hud.get_boss_bar_max() and hud.get_boss_bar_max() == 60.0:
					print("[SmokeTest] PASS boss HP bar shows and tracks (value %.0f / max %.0f)" % [hud.get_boss_bar_value(), hud.get_boss_bar_max()])
				else:
					print("[SmokeTest] FAIL boss HP bar (visible %s, value %.0f, max %.0f)" % [hud.boss_bar_visible(), hud.get_boss_bar_value(), hud.get_boss_bar_max()])
				_clear_boss()
				_smoke_step = 26
		26:
			if _smoke_timer >= 22.8:
				# Phase 6: pause/resume through the real Main methods.
				pause_game()
				var paused_ok := GameManager.state == GameManager.State.PAUSED and get_tree().paused and ui_manager.overlay_visible("pause")
				resume_game()
				var resumed_ok := GameManager.state == GameManager.State.PLAYING and not get_tree().paused and not ui_manager.overlay_visible("pause")
				if paused_ok and resumed_ok:
					print("[SmokeTest] PASS pause/resume works (pause menu shown, state PAUSED, tree paused, then resumed)")
				else:
					print("[SmokeTest] FAIL pause/resume (paused_ok %s, resumed_ok %s, state %s, tree.paused %s)" % [paused_ok, resumed_ok, GameManager.state, get_tree().paused])
				_smoke_step = 27
		27:
			if _smoke_timer >= 23.2:
				# Phase 6: difficulty selection through the real
				# Settings screen wiring (not the manager directly).
				var settings_screen := ui_manager.get_screen("settings") as SettingsScreen
				settings_screen.set_difficulty_option(GameManager.Difficulty.HARD)
				if GameManager.difficulty == GameManager.Difficulty.HARD and is_equal_approx(GameManager.get_enemy_hp_multiplier(), 1.25):
					print("[SmokeTest] PASS difficulty selection via Settings UI (HARD, HP x1.25)")
				else:
					print("[SmokeTest] FAIL difficulty selection via Settings UI (difficulty %s, HP x%.2f)" % [GameManager.difficulty, GameManager.get_enemy_hp_multiplier()])
				settings_screen.set_difficulty_option(GameManager.Difficulty.NORMAL)
				_smoke_step = 28
		28:
			if _smoke_timer >= 23.6:
				# Phase 6: game over through the real death path —
				# state, game-over screen, persisted best score.
				_smoke_final_score = GameManager.score
				player.debug_clear_invulnerability()
				player.take_hit()
				player.debug_clear_invulnerability()
				player.take_hit()
				player.debug_clear_invulnerability()
				player.take_hit()
				_smoke_step = 29
		29:
			if _smoke_timer >= 24.0:
				var saved := SaveManager.load_data()
				var saved_stats: Dictionary = saved.get("stats", {})
				if GameManager.state == GameManager.State.GAME_OVER and ui_manager.overlay_visible("game_over") and int(saved_stats.get("high_score", 0)) >= _smoke_final_score:
					print("[SmokeTest] PASS game over reached (state GAME_OVER, game-over screen shown, best score %d persisted)" % int(saved_stats.get("high_score", 0)))
				else:
					print("[SmokeTest] FAIL game over (state %s, overlay %s, saved best %d, final score %d)" % [GameManager.state, ui_manager.overlay_visible("game_over"), int(saved_stats.get("high_score", 0)), _smoke_final_score])
				_smoke_step = 30
		30:
			if _smoke_timer >= 24.5:
				GameManager.set_difficulty(GameManager.Difficulty.NORMAL)
				_smoke_step = 31
		31:
			if _smoke_timer >= 25.0:
				# Phase 6: boss-wave clear -> VICTORY screen. Start at
				# wave 4 (first boss wave) through the real Level
				# Selection path (start_at_wave).
				start_game(4)
				if _boss != null and is_instance_valid(_boss):
					print("[SmokeTest] boss wave 4 started (boss hp %d)" % _boss.hp)
				else:
					print("[SmokeTest] FAIL boss did not spawn on wave 4 start")
				_smoke_step = 32
		32:
			if _smoke_timer >= 25.5:
				if _boss != null and is_instance_valid(_boss):
					_boss.take_hit(999, _boss.global_position)
				_smoke_step = 33
		33:
			if _smoke_timer >= 26.0:
				if GameManager.state == GameManager.State.VICTORY and ui_manager.overlay_visible("victory"):
					print("[SmokeTest] PASS boss-wave clear shows victory screen (state VICTORY)")
				else:
					print("[SmokeTest] FAIL victory screen (state %s, overlay %s)" % [GameManager.state, ui_manager.overlay_visible("victory")])
				ui_manager.request_continue()
				_smoke_step = 34
		34:
			if _smoke_timer >= 26.5:
				if GameManager.state == GameManager.State.PLAYING and not ui_manager.overlay_visible("victory"):
					print("[SmokeTest] PASS victory continue resumes play (state PLAYING)")
				else:
					print("[SmokeTest] FAIL victory continue (state %s, overlay %s)" % [GameManager.state, ui_manager.overlay_visible("victory")])
				_smoke_step = 35
		35:
			if _smoke_timer >= 27.5:
				# Phase 7: level-up through the real add_xp path. Bank
				# 90 XP (level 1 needs 100), reset the run XP to 0 so
				# the total is deterministic, then earn 25 more:
				# 90 + 25 = 115 -> LVL 2, +100 coins (50 x level 2).
				var save := SaveManager.load_data()
				var p: Dictionary = save.get("player", {})
				p["xp"] = 90
				p["coins"] = 10000
				p["level"] = 1
				save["player"] = p
				SaveManager.save_data(save)
				_apply_saved_settings()
				GameManager.xp = 0
				GameManager.add_xp(25)
				var after := SaveManager.load_data()
				var ap: Dictionary = after.get("player", {})
				if GameManager.player_level == 2 and int(ap.get("level", 0)) == 2 and int(ap.get("coins", 0)) == 10100 and ui_manager.hud.get_displayed_level() == 2:
					print("[SmokeTest] PASS level-up (banked 90 + 25 XP -> LVL 2, +100 coins, HUD LVL 2)")
				else:
					print("[SmokeTest] FAIL level-up (GameManager LVL %d, saved LVL %d, saved coins %d, HUD LVL %d)" % [GameManager.player_level, int(ap.get("level", 0)), int(ap.get("coins", 0)), ui_manager.hud.get_displayed_level()])
				_smoke_step = 36
		36:
			if _smoke_timer >= 28.0:
				# Phase 7: a valid upgrade purchase (laser_damage LVL
				# 0 -> 1 for 250 coins) writes the level and deducts.
				var result := ProgressionManager.purchase_upgrade("laser_damage")
				var saved := SaveManager.load_data()
				var sp: Dictionary = saved.get("player", {})
				var levels: Dictionary = sp.get("weapon_levels", {})
				if bool(result.get("ok", false)) and int(levels.get("laser_damage", 0)) == 1 and int(sp.get("coins", 0)) == 9850:
					print("[SmokeTest] PASS upgrade purchase (laser_damage LVL 1, 250 coins, 9850 left)")
				else:
					print("[SmokeTest] FAIL upgrade purchase (ok %s, level %s, coins %s)" % [bool(result.get("ok", false)), int(levels.get("laser_damage", 0)), int(sp.get("coins", 0))])
				# Invalid purchase: no coins -> rejected, level unchanged.
				var save2 := SaveManager.load_data()
				(save2.get("player", {}) as Dictionary)["coins"] = 0
				SaveManager.save_data(save2)
				var bad := ProgressionManager.purchase_upgrade("laser_damage")
				var saved2 := SaveManager.load_data()
				var levels2: Dictionary = (saved2.get("player", {}) as Dictionary).get("weapon_levels", {})
				if not bool(bad.get("ok", false)) and str(bad.get("error", "")) == "not_enough_coins" and int(levels2.get("laser_damage", 0)) == 1:
					print("[SmokeTest] PASS invalid purchase rejected (not enough coins, level unchanged)")
				else:
					print("[SmokeTest] FAIL invalid purchase (ok %s, error %s, level %s)" % [bool(bad.get("ok", false)), str(bad.get("error", "")), int(levels2.get("laser_damage", 0))])
				# Max-level rejection: shield_capacity at max (3).
				var save3 := SaveManager.load_data()
				var p3: Dictionary = save3.get("player", {})
				(p3.get("weapon_levels", {}) as Dictionary)["shield_capacity"] = 3
				p3["coins"] = 10000
				save3["player"] = p3
				SaveManager.save_data(save3)
				var maxed := ProgressionManager.purchase_upgrade("shield_capacity")
				if not bool(maxed.get("ok", false)) and str(maxed.get("error", "")) == "max_level":
					print("[SmokeTest] PASS max-level purchase rejected")
				else:
					print("[SmokeTest] FAIL max-level purchase (ok %s, error %s)" % [bool(maxed.get("ok", false)), str(maxed.get("error", ""))])
				# Restore shield_capacity to 0 for a clean loadout.
				var save4 := SaveManager.load_data()
				((save4.get("player", {}) as Dictionary).get("weapon_levels", {}) as Dictionary)["shield_capacity"] = 0
				SaveManager.save_data(save4)
				_smoke_step = 37
		37:
			if _smoke_timer >= 29.0:
				# Phase 7: the loadout reaches gameplay — auto-fire has
				# spawned fresh bullets since the purchase, so at least
				# one active bullet must carry damage 2 (laser LVL 1).
				var found_damage2 := false
				for b in _player_bullet_pool.get_active_objects():
					if (b as PlayerBullet).damage == 2:
						found_damage2 = true
				if found_damage2:
					print("[SmokeTest] PASS bullet damage applies upgrade (damage 2 in flight)")
				else:
					print("[SmokeTest] FAIL bullet damage (no active bullet with damage 2)")
				# Settings round-trip through the real Settings UI and
				# the save file on disk.
				var settings_screen := ui_manager.get_screen("settings") as SettingsScreen
				settings_screen.set_difficulty_option(GameManager.Difficulty.HARD)
				settings_screen.set_music_volume_percent(50.0)
				var disk := SaveManager.load_data()
				var ds: Dictionary = disk.get("settings", {})
				if str(ds.get("difficulty", "")) == "hard" and is_equal_approx(float(ds.get("music_volume", 0.0)), 0.5):
					print("[SmokeTest] PASS settings persist to disk (difficulty hard, music 0.5)")
				else:
					print("[SmokeTest] FAIL settings round-trip (difficulty %s, music %s)" % [str(ds.get("difficulty", "")), str(ds.get("music_volume", ""))])
				settings_screen.set_difficulty_option(GameManager.Difficulty.NORMAL)
				settings_screen.set_music_volume_percent(80.0)
				_smoke_step = 38
		38:
			if _smoke_timer >= 29.5:
				# Phase 7: FIRST BLOOD (drone killed in step 8) and
				# BOSS SLAYER (boss killed in step 32) unlocked in the
				# save file.
				var saved := SaveManager.load_data()
				var unlocked: Dictionary = saved.get("achievements", {})
				if bool(unlocked.get("first_blood", false)) and bool(unlocked.get("boss_slayer", false)):
					print("[SmokeTest] PASS achievements unlocked (first_blood, boss_slayer)")
				else:
					print("[SmokeTest] FAIL achievements (first_blood %s, boss_slayer %s)" % [bool(unlocked.get("first_blood", false)), bool(unlocked.get("boss_slayer", false))])
				_smoke_step = 39
		39:
			if _smoke_timer >= 30.0:
				# Phase 7: quitting mid-run banks the run (coins, best
				# score) instead of dropping it.
				var before := SaveManager.load_data()
				var base_coins := int((before.get("player", {}) as Dictionary).get("coins", 0))
				var base_best := int((before.get("stats", {}) as Dictionary).get("high_score", 0))
				_smoke_run_coins = GameManager.coins + 25
				_smoke_run_score = GameManager.score + 100
				GameManager.add_coins(25)
				GameManager.add_score(100)
				ui_manager.request_quit_to_menu()
				var after := SaveManager.load_data()
				var ap: Dictionary = after.get("player", {})
				var ast: Dictionary = after.get("stats", {})
				if GameManager.state == GameManager.State.MENU and int(ap.get("coins", 0)) == base_coins + _smoke_run_coins and int(ast.get("high_score", 0)) >= maxi(base_best, _smoke_run_score):
					print("[SmokeTest] PASS mid-run quit persists (coins %d banked, best %d)" % [int(ap.get("coins", 0)), int(ast.get("high_score", 0))])
				else:
					print("[SmokeTest] FAIL mid-run quit persist (state %s, coins %d expected %d, best %d expected >= %d)" % [GameManager.state, int(ap.get("coins", 0)), base_coins + _smoke_run_coins, int(ast.get("high_score", 0)), maxi(base_best, _smoke_run_score)])
				_smoke_step = 40
		40:
			if _smoke_timer >= 30.5:
				# Phase 7: ship purchase (Viper MK-2, 5000 coins) with
				# exact deduction, plus the rejections: too expensive
				# and already owned. Select it, then restore the MK-1.
				var before := SaveManager.load_data()
				var before_coins := int((before.get("player", {}) as Dictionary).get("coins", 0))
				var result := ProgressionManager.purchase_ship("viper_mk2")
				var saved := SaveManager.load_data()
				var sp: Dictionary = saved.get("player", {})
				var unlocked: Array = sp.get("unlocked_ships", [])
				if bool(result.get("ok", false)) and "viper_mk2" in unlocked and int(sp.get("coins", 0)) == before_coins - 5000:
					print("[SmokeTest] PASS ship purchase (viper_mk2 unlocked, %d -> %d coins)" % [before_coins, int(sp.get("coins", 0))])
				else:
					print("[SmokeTest] FAIL ship purchase (ok %s, unlocked %s, coins %d expected %d)" % [bool(result.get("ok", false)), unlocked, int(sp.get("coins", 0)), before_coins - 5000])
				var too_expensive := ProgressionManager.purchase_ship("solaris_prime")
				var owned_again := ProgressionManager.purchase_ship("viper_mk2")
				if not bool(too_expensive.get("ok", false)) and str(too_expensive.get("error", "")) == "not_enough_coins" and not bool(owned_again.get("ok", false)) and str(owned_again.get("error", "")) == "already_owned":
					print("[SmokeTest] PASS ship purchase rejections (too expensive + already owned)")
				else:
					print("[SmokeTest] FAIL ship purchase rejections (expensive ok %s/%s, owned ok %s/%s)" % [bool(too_expensive.get("ok", false)), str(too_expensive.get("error", "")), bool(owned_again.get("ok", false)), str(owned_again.get("error", ""))])
				if ProgressionManager.select_ship("viper_mk2"):
					var sel := SaveManager.load_data()
					if str((sel.get("player", {}) as Dictionary).get("selected_ship", "")) == "viper_mk2":
						print("[SmokeTest] PASS ship select persists (viper_mk2)")
					else:
						print("[SmokeTest] FAIL ship select persist")
				else:
					print("[SmokeTest] FAIL ship select rejected")
				ProgressionManager.select_ship("striker_mk1")
				_smoke_step = 41
		41:
			if _smoke_timer >= 31.0:
				GameManager.set_difficulty(GameManager.Difficulty.NORMAL)
				_smoke_step = 42
		42:
			if _smoke_timer >= 31.3:
				# Phase 8 continues here (was the quit step before
				# Phase 8); the real quit is step 54 now.
				_smoke_step = 43
		43:
			if _smoke_timer >= 31.8:
				# Phase 8: a corrupted save falls back to defaults and
				# the game still boots. Garbage JSON first, then valid
				# JSON with a wrong version number.
				var bad := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.WRITE)
				bad.store_string("THIS IS NOT JSON {{{ garbage")
				bad.close()
				var garbage_loaded := SaveManager.load_data()
				var garbage_ok := int((garbage_loaded.get("player", {}) as Dictionary).get("coins", -1)) == 0 and int((garbage_loaded.get("player", {}) as Dictionary).get("level", -1)) == 1 and str((garbage_loaded.get("settings", {}) as Dictionary).get("difficulty", "")) == "normal"
				if garbage_ok:
					print("[SmokeTest] PASS corrupted save falls back to defaults (garbage JSON)")
				else:
					print("[SmokeTest] FAIL corrupted save did not fall back to defaults")
				var bad2 := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.WRITE)
				bad2.store_string('{"version": 99, "player": {}, "stats": {}, "achievements": {}, "settings": {}}')
				bad2.close()
				var wrongver := SaveManager.load_data()
				var wrongver_ok := int(wrongver.get("version", -1)) == 1 and int((wrongver.get("player", {}) as Dictionary).get("level", -1)) == 1
				if wrongver_ok:
					print("[SmokeTest] PASS wrong-version save falls back to defaults")
				else:
					print("[SmokeTest] FAIL wrong-version save did not fall back to defaults")
				# Restore a clean save and prove the game still boots.
				SaveManager.reset_to_defaults()
				_apply_saved_settings()
				ui_manager.reload_save_data()
				start_game()
				if player != null and player.visible and GameManager.state == GameManager.State.PLAYING:
					print("[SmokeTest] PASS game boots after corrupted save (player spawned, state PLAYING)")
				else:
					print("[SmokeTest] FAIL game did not boot after corrupted save (state %s)" % GameManager.state)
				_smoke_step = 44
		44:
			if _smoke_timer >= 32.3:
				# Phase 8: app pause / focus loss pauses the run (the
				# same notification path the OS uses on Android), and
				# the back button (ui_cancel) pauses too.
				get_tree().root.propagate_notification(MainLoop.NOTIFICATION_APPLICATION_PAUSED)
				var focus_ok := GameManager.state == GameManager.State.PAUSED and get_tree().paused and ui_manager.overlay_visible("pause")
				if focus_ok:
					print("[SmokeTest] PASS app pause/focus loss pauses the run (state PAUSED, tree paused, pause menu shown)")
				else:
					print("[SmokeTest] FAIL app pause did not pause (state %s, tree.paused %s)" % [GameManager.state, get_tree().paused])
				resume_game()
				var back_event := InputEventAction.new()
				back_event.action = "ui_cancel"
				back_event.pressed = true
				_unhandled_input(back_event)
				var back_ok := GameManager.state == GameManager.State.PAUSED and get_tree().paused
				if back_ok:
					print("[SmokeTest] PASS back button (ui_cancel) pauses the run")
				else:
					print("[SmokeTest] FAIL back button did not pause (state %s)" % GameManager.state)
				resume_game()
				if GameManager.state == GameManager.State.PLAYING:
					print("[SmokeTest] PASS resume after lifecycle pause works")
				else:
					print("[SmokeTest] FAIL resume after lifecycle pause (state %s)" % GameManager.state)
				_smoke_step = 45
		45:
			if _smoke_timer >= 32.8:
				# Device-feedback fix: the real Android back signal is
				# NOTIFICATION_WM_GO_BACK_REQUEST (a ui_cancel key
				# event never arrives on device) — it must pause too.
				# Qualified form required (bare name is a parse error in 4.3).
				_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
				var notif_ok := GameManager.state == GameManager.State.PAUSED and get_tree().paused
				if notif_ok:
					print("[SmokeTest] PASS back button (go-back notification) pauses the run")
				else:
					print("[SmokeTest] FAIL go-back notification did not pause (state %s)" % GameManager.state)
				resume_game()
				# Phase 8: HUD touch buttons + banner stay inside the
				# viewport at this run's resolution. Run the smoke test
				# with --resolution 720x1280 and 2048x1536 too — the
				# same step checks each size.
				var hud := ui_manager.hud
				hud.set_touch_buttons_visible(true)
				var vp := get_viewport().get_visible_rect()
				var rects := hud.get_touch_button_rects()
				var banner_rect := hud.get_banner_rect()
				print("[SmokeTest] layout debug: top bar %s, pause button %s" % [hud.get_top_bar_rect(), rects["pause"]])
				print("[SmokeTest] layout debug: %s" % hud.debug_top_bar())
				var layout_ok := true
				for key in rects:
					var r: Rect2 = rects[key]
					if not vp.grow(-4.0).encloses(r):
						layout_ok = false
						print("[SmokeTest] FAIL %s button outside viewport: %s vs %s" % [key, r, vp])
				if banner_rect.size.x > vp.size.x + 1.0:
					layout_ok = false
					print("[SmokeTest] FAIL banner wider than viewport: %.0f vs %.0f" % [banner_rect.size.x, vp.size.x])
				if layout_ok:
					print("[SmokeTest] PASS HUD layout inside viewport %s (fire %s, bomb %s, pause %s, banner w %.0f)" % [vp.size, rects["fire"], rects["bomb"], rects["pause"], banner_rect.size.x])
				else:
					print("[SmokeTest] FAIL HUD layout at viewport %s" % vp.size)
				_smoke_step = 46
		46:
			if _smoke_timer >= 33.3:
				# Device-feedback fix: back while PLAYING pauses (second
				# proof, 0.5 s after the notification test — past the
				# 250 ms debounce).
				var back_event2 := InputEventAction.new()
				back_event2.action = "ui_cancel"
				back_event2.pressed = true
				_unhandled_input(back_event2)
				var back2_ok := GameManager.state == GameManager.State.PAUSED and get_tree().paused
				if back2_ok:
					print("[SmokeTest] PASS back button (ui_cancel) pauses the run again")
				else:
					print("[SmokeTest] FAIL back button second pause (state %s)" % GameManager.state)
				resume_game()
				# Phase 8: the game still runs with music/SFX muted,
				# and low quality really drops the debris shards.
				var settings_screen := ui_manager.get_screen("settings") as SettingsScreen
				settings_screen.set_music_volume_percent(0.0)
				settings_screen.set_sfx_volume_percent(0.0)
				AudioManager.play_laser()
				AudioManager.play_explosion()
				AudioManager.play_boss_warning()
				var muted_ok := is_equal_approx(AudioManager.music_volume, 0.0) and is_equal_approx(AudioManager.sfx_volume, 0.0) and GameManager.state == GameManager.State.PLAYING
				if muted_ok:
					print("[SmokeTest] PASS game runs with music/SFX muted (volumes 0, state PLAYING)")
				else:
					print("[SmokeTest] FAIL muted run (music %.2f, sfx %.2f, state %s)" % [AudioManager.music_volume, AudioManager.sfx_volume, GameManager.state])
				settings_screen.set_quality_option(true)
				var big_fx := ImpactEffect.new()
				big_fx.setup(Vector2(640, 360), Color(1, 0.3, 0.6), 120.0, 0.5)
				var shards := big_fx.get_debris_count()
				big_fx.queue_free()
				if GameManager.low_quality and shards == 0:
					print("[SmokeTest] PASS low quality drops debris (0 shards on a radius-120 explosion)")
				else:
					print("[SmokeTest] FAIL low quality debris (low_quality %s, shards %d)" % [GameManager.low_quality, shards])
				settings_screen.set_quality_option(false)
				settings_screen.set_music_volume_percent(80.0)
				settings_screen.set_sfx_volume_percent(80.0)
				var restored := not GameManager.low_quality and is_equal_approx(AudioManager.music_volume, 0.8) and is_equal_approx(AudioManager.sfx_volume, 0.8)
				if restored:
					print("[SmokeTest] PASS quality/volumes restored to high / 0.8")
				else:
					print("[SmokeTest] FAIL restore after low-quality check (low %s, music %.2f, sfx %.2f)" % [GameManager.low_quality, AudioManager.music_volume, AudioManager.sfx_volume])
				# P0 (2026-12-08): audio watchdog — a dropped music stream
				# must restart on its own (Ben: "sound goes off").
				var music_before := AudioManager.is_music_playing()
				AudioManager.simulate_audio_dropout_for_test()
				var dropped := not AudioManager.is_music_playing()
				AudioManager.ensure_music_playing()
				var healed := AudioManager.is_music_playing()
				if music_before and dropped and healed:
					print("[SmokeTest] PASS audio watchdog restarts music after a dropout")
				else:
					print("[SmokeTest] FAIL audio watchdog (playing before %s, dropped %s, healed %s)" % [music_before, dropped, healed])
				_smoke_step = 47
		47:
			if _smoke_timer >= 34.0:
				# Device-feedback fix: back while PAUSED must resume —
				# the old code could not do this on device at all.
				pause_game()
				var back_event3 := InputEventAction.new()
				back_event3.action = "ui_cancel"
				back_event3.pressed = true
				_unhandled_input(back_event3)
				if GameManager.state == GameManager.State.PLAYING and not get_tree().paused:
					print("[SmokeTest] PASS back button resumes from pause")
				else:
					print("[SmokeTest] FAIL back button did not resume (state %s, tree.paused %s)" % [GameManager.state, get_tree().paused])
				# Phase 8: explosion-heavy soak — 60 impacts at once
				# plus 3 boss-size explosions (4 rings each = 12 more).
				# The pool caps at 48; anything past it uses the
				# standalone fallback, so 72 spawn calls are fine.
				_smoke_nodes0 = get_tree().get_node_count()
				var rng := RandomNumberGenerator.new()
				rng.seed = 777
				var vs := get_viewport().get_visible_rect().size
				for i in 60:
					_spawn_impact(Vector2(rng.randf_range(60, vs.x - 60), rng.randf_range(60, vs.y - 60)), Color(1, 0.4, 0.7), 24.0, 0.18)
				for i in 3:
					_spawn_explosion(Vector2(vs.x * 0.5, vs.y * 0.4 + i * 80), Color(1, 0.25, 0.65))
				var stats := get_impact_pool_stats()
				print("[SmokeTest] explosion soak spawned: pool active %d / free %d, nodes %d (baseline %d)" % [int(stats["active"]), int(stats["free"]), get_tree().get_node_count(), _smoke_nodes0])
				_smoke_step = 48
		48:
			if _smoke_timer >= 36.5:
				# All impacts live 0.5 s max, so by now every pooled
				# effect from the soak burst must be back in the pool.
				# Auto-fire is still running, so a few impacts may be
				# alive at any instant (a fresh muzzle flash / hit).
				# At low frame rates (software rendering at high
				# resolutions) two shots' muzzle flashes can overlap,
				# so up to 4 live impacts is normal there; what must
				# NOT happen is a stuck pool (active anywhere near
				# the 48 cap) or unbounded node growth past the cap.
				var stats2 := get_impact_pool_stats()
				var nodes_now := get_tree().get_node_count()
				# Sprite integration: each pooled impact is 3 nodes now
				# (root + Fireball + Smoke sprites), so the pool
				# expanding 16 -> 48 adds up to 96 nodes; the old +40
				# allowance was written for 1-node effects. The bound
				# is still a hard cap on growth — anything past it is
				# a real leak.
				if int(stats2["active"]) <= 4 and nodes_now <= _smoke_nodes0 + 110:
					print("[SmokeTest] PASS explosion soak drained (pool active %d / free %d, nodes %d vs baseline %d)" % [int(stats2["active"]), int(stats2["free"]), nodes_now, _smoke_nodes0])
				else:
					print("[SmokeTest] FAIL explosion soak did not drain (pool active %d, nodes %d vs baseline %d)" % [int(stats2["active"]), nodes_now, _smoke_nodes0])
				_smoke_step = 49
		49:
			if _smoke_timer >= 37.0:
				# Phase 8: long-run soak — boss wave 4 with the real
				# spawner, ~15 s of live combat. Lives are raised so
				# the run survives (the player is not being driven);
				# the point is node-count stability, not skill.
				ui_manager.request_quit_to_menu()
				start_game(4)
				GameManager.lives = 99
				_smoke_soak_nodes0 = get_tree().get_node_count()
				print("[Perf] soak start: nodes %d, wave %d, boss hp %d" % [_smoke_soak_nodes0, GameManager.wave, get_boss_hp()])
				_debug_node_histogram()
				_smoke_step = 50
		50:
			if _smoke_timer >= 42.0:
				print("[Perf] soak t+5s: nodes %d, asteroids %d, enemies %d, player bullets %d/%d, enemy bullets %d/%d, impacts %d/%d" % [get_tree().get_node_count(), _spawner.active_asteroid_count(), _spawner.active_enemy_count(), _player_bullet_pool.active_count(), _player_bullet_pool.active_count() + _player_bullet_pool.free_count(), _enemy_bullet_pool.active_count(), _enemy_bullet_pool.active_count() + _enemy_bullet_pool.free_count(), int(get_impact_pool_stats()["active"]), int(get_impact_pool_stats()["active"]) + int(get_impact_pool_stats()["free"])])
				_smoke_step = 51
		51:
			if _smoke_timer >= 47.0:
				_smoke_soak_nodes_mid = get_tree().get_node_count()
				_smoke_soak_asteroids_mid = _spawner.active_asteroid_count()
				# Residual nodes: everything except the counted
				# populations. Node counts per object (sprite
				# integration): asteroid x 4 (root + Visual +
				# RockSprite + Collision), player bullet x 3 (root
				# + Bolt + Collision), enemy bullet x 4 (root +
				# Orb + Missile + Collision), impact x 3 (root +
				# Fireball + Smoke), power-up x 3 (root + Sprite
				# + Collision). A leak would show up here; pool
				# expansion and asteroid drift do not.
				_smoke_soak_resid_mid = _smoke_soak_nodes_mid - _smoke_soak_asteroids_mid * 4 - (_player_bullet_pool.active_count() + _player_bullet_pool.free_count()) * 3 - (_enemy_bullet_pool.active_count() + _enemy_bullet_pool.free_count()) * 4 - (int(get_impact_pool_stats()["active"]) + int(get_impact_pool_stats()["free"])) * 3 - (int(get_powerup_pool_stats()["active"]) + int(get_powerup_pool_stats()["free"])) * 3 - (int(get_damage_number_pool_stats()["active"]) + int(get_damage_number_pool_stats()["free"]))
				print("[Perf] soak t+10s: nodes %d, asteroids %d, residual %d, enemies %d, player bullets %d, enemy bullets %d, impacts %d" % [_smoke_soak_nodes_mid, _smoke_soak_asteroids_mid, _smoke_soak_resid_mid, _spawner.active_enemy_count(), _player_bullet_pool.active_count(), _enemy_bullet_pool.active_count(), int(get_impact_pool_stats()["active"])])
				_smoke_step = 52
		52:
			if _smoke_timer >= 52.0:
				var nodes_end := get_tree().get_node_count()
				var asteroids_end := _spawner.active_asteroid_count()
				var soak_ok := GameManager.state == GameManager.State.PLAYING or GameManager.state == GameManager.State.VICTORY
				var resid_end := nodes_end - asteroids_end * 4 - (_player_bullet_pool.active_count() + _player_bullet_pool.free_count()) * 3 - (_enemy_bullet_pool.active_count() + _enemy_bullet_pool.free_count()) * 4 - (int(get_impact_pool_stats()["active"]) + int(get_impact_pool_stats()["free"])) * 3 - (int(get_powerup_pool_stats()["active"]) + int(get_powerup_pool_stats()["free"])) * 3 - (int(get_damage_number_pool_stats()["active"]) + int(get_damage_number_pool_stats()["free"]))
				print("[Perf] soak t+15s: nodes %d (start %d, t+10s %d), asteroids %d (t+10s %d), residual %d (t+10s %d), state %s" % [nodes_end, _smoke_soak_nodes0, _smoke_soak_nodes_mid, asteroids_end, _smoke_soak_asteroids_mid, resid_end, _smoke_soak_resid_mid, GameManager.state])
				# Stability = the residual (everything except asteroids
				# and the three pools) is flat between the t+10s and
				# t+15s samples, and every population stays under its
				# bound: asteroids under equilibrium (spawn 1/2.6 s x
				# max headless lifetime ~41 s ~= 16; ~9 on a 720 px
				# phone screen), pools under their caps (128 / 96 /
				# 48). The raw node count legitimately climbs during
				# a boss fight — asteroids accumulate toward
				# equilibrium and the enemy-bullet pool expands
				# toward its phase-2 peak (32 -> 39 in this run) —
				# so the raw count is the wrong thing to assert on.
				var pools_ok := (_enemy_bullet_pool.active_count() + _enemy_bullet_pool.free_count()) <= ENEMY_BULLET_POOL_MAX and (_player_bullet_pool.active_count() + _player_bullet_pool.free_count()) <= PLAYER_BULLET_POOL_MAX and (int(get_impact_pool_stats()["active"]) + int(get_impact_pool_stats()["free"])) <= IMPACT_POOL_MAX and (int(get_powerup_pool_stats()["active"]) + int(get_powerup_pool_stats()["free"])) <= POWERUP_POOL_MAX and (int(get_damage_number_pool_stats()["active"]) + int(get_damage_number_pool_stats()["free"])) <= DAMAGE_NUMBER_POOL_MAX
				_debug_node_histogram()
				if soak_ok and pools_ok and asteroids_end <= 16 and absi(resid_end - _smoke_soak_resid_mid) <= 10:
					print("[SmokeTest] PASS long-run soak stable (residual nodes %d vs %d at t+10s, asteroids %d, pools within caps, state %s)" % [resid_end, _smoke_soak_resid_mid, asteroids_end, GameManager.state])
				else:
					print("[SmokeTest] FAIL long-run soak (residual nodes %d vs %d at t+10s, asteroids %d, pools_ok %s, state %s)" % [resid_end, _smoke_soak_resid_mid, asteroids_end, pools_ok, GameManager.state])
				_smoke_step = 53
		53:
			if _smoke_timer >= 52.2:
				# Device-feedback fix: touch controls off on menus,
				# menu panels viewport-proportioned. Quit to the menu,
				# check the joystick intent is off and the main-menu
				# panel fills a sensible share of the viewport, then
				# open the Hangar (its titles are checked next step,
				# after a layout pass).
				ui_manager.request_quit_to_menu()
				if not touch_controls_active():
					print("[SmokeTest] PASS touch controls off on menus (joystick hidden on main menu)")
				else:
					print("[SmokeTest] FAIL touch controls still on after quit to menu")
				var vp53 := get_viewport().get_visible_rect()
				var menu_panel := (ui_manager.get_screen("main_menu") as MenuScreen).get_panel_rect()
				if menu_panel.size.x >= vp53.size.x * 0.35 and menu_panel.size.x <= vp53.size.x - 32.0 and menu_panel.size.y <= vp53.size.y:
					print("[SmokeTest] PASS main-menu panel viewport-proportioned (%.0f x %.0f in %.0f x %.0f)" % [menu_panel.size.x, menu_panel.size.y, vp53.size.x, vp53.size.y])
				else:
					print("[SmokeTest] FAIL main-menu panel size %s in viewport %s" % [menu_panel.size, vp53.size])
				ui_manager.show_screen("hangar")
				_smoke_step = 54
		54:
			if _smoke_timer >= 52.5:
				# Device-feedback fix: every Hangar upgrade title must
				# render on ONE line — the old HULL PLATING stacked one
				# letter per line. (Checked a step after opening the
				# Hangar so the labels have been laid out.)
				var vp54 := get_viewport().get_visible_rect()
				var hangar := ui_manager.get_screen("hangar") as HangarScreen
				var hangar_panel := hangar.get_panel_rect()
				var titles := hangar.get_upgrade_title_labels()
				var titles_ok := not titles.is_empty()
				for t in titles:
					if t.get_line_count() != 1:
						titles_ok = false
						print("[SmokeTest] FAIL hangar title wrapped to %d lines: '%s'" % [t.get_line_count(), t.text])
				var hangar_panel_ok := hangar_panel.size.x >= vp54.size.x * 0.35 and hangar_panel.size.x <= vp54.size.x - 32.0 and hangar_panel.size.y <= vp54.size.y
				if titles_ok and hangar_panel_ok:
					print("[SmokeTest] PASS hangar titles one line (%d titles), panel %.0f x %.0f in %.0f x %.0f" % [titles.size(), hangar_panel.size.x, hangar_panel.size.y, vp54.size.x, vp54.size.y])
				elif titles_ok:
					print("[SmokeTest] FAIL hangar panel size %s in viewport %s" % [hangar_panel.size, vp54.size])
				else:
					print("[SmokeTest] FAIL hangar titles not one line")
				ui_manager.show_main_menu()
				_smoke_step = 55
		55:
			if _smoke_timer >= 52.8:
				# Bug fix 2026-12-08 (1/3): the ship must stay inside
				# the VISIBLE world rect at every resolution — the old
				# clamp let it fly off the right edge on Ben's 2:1
				# phone. Fresh run, then drive hard down-right into
				# the corner (lives 99 so stray hits can't end it).
				start_game()
				GameManager.lives = 99
				player.debug_input_vector = Vector2(1.0, 1.0)
				_smoke_step = 56
		56:
			if _smoke_timer >= 54.4:
				var rect56 := ViewportUtil.visible_world_rect(get_viewport())
				var p56 := player.global_position
				if p56.x <= rect56.end.x - 36.0 + 2.0 and p56.y <= rect56.end.y - 36.0 + 2.0 and p56.x >= rect56.position.x + 36.0 - 2.0 and p56.y >= rect56.position.y + 36.0 - 2.0:
					print("[SmokeTest] PASS ship stays in bounds driving down-right (%s in %s)" % [p56, rect56])
				else:
					print("[SmokeTest] FAIL ship left the visible rect driving down-right (%s vs %s)" % [p56, rect56])
				player.debug_input_vector = Vector2(-1.0, -1.0)
				_smoke_step = 57
		57:
			if _smoke_timer >= 57.0:
				var rect57 := ViewportUtil.visible_world_rect(get_viewport())
				var p57 := player.global_position
				if p57.x <= rect57.end.x - 36.0 + 2.0 and p57.y <= rect57.end.y - 36.0 + 2.0 and p57.x >= rect57.position.x + 36.0 - 2.0 and p57.y >= rect57.position.y + 36.0 - 2.0:
					print("[SmokeTest] PASS ship stays in bounds driving up-left (%s in %s)" % [p57, rect57])
				else:
					print("[SmokeTest] FAIL ship left the visible rect driving up-left (%s vs %s)" % [p57, rect57])
				player.debug_input_vector = Vector2.ZERO
				player.velocity = Vector2.ZERO
				# Bug fix 2026-12-08 (2/3): non-gunner enemies must
				# fire. Park the ship centre-bottom, then spawn a
				# drone and a weaver off the ship's x-axis (auto-fire
				# bullets fly straight up from the ship, so centred
				# spawns would be shot before they could fire). Spawn
				# y is clamped to 60 so the fire timers start at once
				# (they only tick once the enemy is on screen, y > 20).
				player.global_position = Vector2(rect57.get_center().x, rect57.end.y - 100.0)
				var _fire_y := maxf(rect57.position.y + 200.0, 60.0)
				debug_spawn_drone(Vector2(rect57.get_center().x - 250.0, _fire_y))
				_spawner.debug_spawn_typed("weaver").global_position = Vector2(rect57.get_center().x + 250.0, _fire_y)
				_smoke_step = 58
		58:
			if _smoke_timer >= 59.0:
				# The drone's first shot is at 1.2 s, the weaver's at
				# 1.4 s — both bullets must still be in flight 2 s
				# after the spawn.
				if _enemy_bullet_pool.active_count() >= 2:
					print("[SmokeTest] PASS drone + weaver fired (enemy bullets active %d)" % _enemy_bullet_pool.active_count())
				else:
					print("[SmokeTest] FAIL drone/weaver did not fire (enemy bullets active %d)" % _enemy_bullet_pool.active_count())
				# Bug fix 2026-12-08 (3/3): the nova bomb must damage
				# enemies in range of the ship. One drone inside the
				# 320 px radius, one outside it, one medium asteroid
				# inside it — all off the ship's x-axis so auto-fire
				# can't kill them first.
				var origin := player.global_position
				_smoke_bomb_score0 = GameManager.score
				_smoke_bomb_in = debug_spawn_drone(origin + Vector2(150.0, -150.0))
				_smoke_bomb_out = debug_spawn_drone(origin + Vector2(250.0, -500.0))
				var _bomb_ast := ASTEROID_SCENE.instantiate() as Asteroid
				add_child(_bomb_ast)
				_bomb_ast.global_position = origin + Vector2(-150.0, -100.0)
				_bomb_ast.setup(Asteroid.Size.MEDIUM, 0.0)
				player.try_special()
				_smoke_step = 59
		59:
			if _smoke_timer >= 59.4:
				var in_dead := _smoke_bomb_in == null or not is_instance_valid(_smoke_bomb_in)
				var out_alive := _smoke_bomb_out != null and is_instance_valid(_smoke_bomb_out)
				# In-range drone (100) + medium asteroid (50) must
				# have scored; the fire-test drone/weaver may also
				# have been caught, so this is a lower bound only.
				if in_dead and out_alive and GameManager.score >= _smoke_bomb_score0 + 150:
					print("[SmokeTest] PASS nova bomb kills in range, spares out of range (score %d, was %d)" % [GameManager.score, _smoke_bomb_score0])
				else:
					print("[SmokeTest] FAIL nova bomb (in-range dead %s, out-of-range alive %s, score %d vs %d + 150)" % [in_dead, out_alive, GameManager.score, _smoke_bomb_score0])
				_smoke_bomb_in = null
				_smoke_bomb_out = null
				_smoke_step = 60
		60:
			if _smoke_timer >= 59.7:
				# (was step 55) Quit to the menu first: auto-fire would keep
				# spawning laser players after shutdown_audio and
				# leave "resources still in use at exit".
				ui_manager.request_quit_to_menu()
				GameManager.set_difficulty(GameManager.Difficulty.NORMAL)
				AudioManager.shutdown_audio()
				_smoke_step = 61
		61:
			if _smoke_timer >= 60.0:
				# One extra beat after shutdown_audio() so the audio
				# server drains before the engine sweeps resources.
				# P0/UI review 2026-12-08: the suite continues into
				# the appended real-control settings + sensitivity
				# checks (steps 62+) instead of quitting here; the
				# final appended step shuts audio down again and
				# quits.
				_smoke_step = 62
		62:
			if _smoke_timer >= 60.3:
				# P0 (2026-12-08): Ben's v3 playtest — "settings
				# changes have no effect". The old suite drove the
				# Settings screen only through its test hooks
				# (set_music_volume_percent etc.), which call the
				# handlers directly. These appended checks drive the
				# REAL controls — the actual HSlider / OptionButton /
				# CheckButton nodes — and verify the LIVE system
				# (bus volume, Engine.max_fps, GameManager, HUD)
				# AND the save file on disk.
				ui_manager.show_screen("settings")
				var settings_screen := ui_manager.get_screen("settings") as SettingsScreen
				# HSlider, real path: assigning value emits
				# value_changed, exactly as a drag does.
				settings_screen._music_slider.value = 20.0
				var music_db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))
				var disk62 := SaveManager.load_data()
				var ds62: Dictionary = disk62.get("settings", {})
				if is_equal_approx(AudioManager.music_volume, 0.2) and absf(music_db - linear_to_db(0.2)) < 0.5 and is_equal_approx(float(ds62.get("music_volume", -1.0)), 0.2):
					print("[SmokeTest] PASS real music slider -> live 0.2 (bus %.1f dB) + saved 0.2" % music_db)
				else:
					print("[SmokeTest] FAIL real music slider (live %.2f, bus %.1f dB, disk %s)" % [AudioManager.music_volume, music_db, str(ds62.get("music_volume", "?"))])
				settings_screen._sfx_slider.value = 30.0
				var sfx_db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX"))
				var disk62b := SaveManager.load_data()
				var ds62b: Dictionary = disk62b.get("settings", {})
				if is_equal_approx(AudioManager.sfx_volume, 0.3) and absf(sfx_db - linear_to_db(0.3)) < 0.5 and is_equal_approx(float(ds62b.get("sfx_volume", -1.0)), 0.3):
					print("[SmokeTest] PASS real SFX slider -> live 0.3 (bus %.1f dB) + saved 0.3" % sfx_db)
				else:
					print("[SmokeTest] FAIL real SFX slider (live %.2f, bus %.1f dB, disk %s)" % [AudioManager.sfx_volume, sfx_db, str(ds62b.get("sfx_volume", "?"))])
				settings_screen._sensitivity_slider.value = 0.5
				var disk62c := SaveManager.load_data()
				if is_equal_approx(GameManager.control_sensitivity, 0.5) and is_equal_approx(float((disk62c.get("settings", {}) as Dictionary).get("sensitivity", -1.0)), 0.5):
					print("[SmokeTest] PASS real sensitivity slider -> live 0.5x + saved 0.5")
				else:
					print("[SmokeTest] FAIL real sensitivity slider (live %.2f, disk %s)" % [GameManager.control_sensitivity, str((disk62c.get("settings", {}) as Dictionary).get("sensitivity", "?"))])
				_smoke_step = 63
		63:
			if _smoke_timer >= 60.6:
				var settings_screen := ui_manager.get_screen("settings") as SettingsScreen
				# OptionButton, real path: the popup sets `selected`
				# then emits item_selected — reproduce exactly that.
				settings_screen._difficulty_button.selected = 2
				settings_screen._difficulty_button.item_selected.emit(2)
				var disk63 := SaveManager.load_data()
				if GameManager.difficulty == GameManager.Difficulty.HARD and is_equal_approx(GameManager.get_enemy_hp_multiplier(), 1.25) and str((disk63.get("settings", {}) as Dictionary).get("difficulty", "")) == "hard":
					print("[SmokeTest] PASS real difficulty OptionButton -> HARD live + saved")
				else:
					print("[SmokeTest] FAIL real difficulty OptionButton (difficulty %s, HP x%.2f, disk %s)" % [GameManager.difficulty, GameManager.get_enemy_hp_multiplier(), str((disk63.get("settings", {}) as Dictionary).get("difficulty", "?"))])
				settings_screen._quality_button.selected = 2
				settings_screen._quality_button.item_selected.emit(2)
				var disk63b := SaveManager.load_data()
				if GameManager.graphics_quality == GameManager.GraphicsQuality.LOW and GameManager.low_quality and GameManager.get_effect_level() == 0 and str((disk63b.get("settings", {}) as Dictionary).get("quality", "")) == "low":
					print("[SmokeTest] PASS real quality OptionButton -> LOW live (effect 0) + saved")
				else:
					print("[SmokeTest] FAIL real quality OptionButton (quality %s, low %s, effect %d, disk %s)" % [GameManager.graphics_quality, GameManager.low_quality, GameManager.get_effect_level(), str((disk63b.get("settings", {}) as Dictionary).get("quality", "?"))])
				settings_screen._fps_button.selected = 0
				settings_screen._fps_button.item_selected.emit(0)
				var disk63c := SaveManager.load_data()
				if Engine.max_fps == 30 and str((disk63c.get("settings", {}) as Dictionary).get("fps", "")) == "30":
					print("[SmokeTest] PASS real FPS OptionButton -> 30 live (Engine.max_fps 30) + saved")
				else:
					print("[SmokeTest] FAIL real FPS OptionButton (max_fps %d, disk %s)" % [Engine.max_fps, str((disk63c.get("settings", {}) as Dictionary).get("fps", "?"))])
				ui_manager.hud.set_touch_buttons_visible(true)
				settings_screen._handedness_button.selected = 1
				settings_screen._handedness_button.item_selected.emit(1)
				var rects63 := ui_manager.hud.get_touch_button_rects()
				var disk63d := SaveManager.load_data()
				if GameManager.left_handed and (rects63["fire"] as Rect2).get_center().x < (rects63["bomb"] as Rect2).get_center().x and str((disk63d.get("settings", {}) as Dictionary).get("handedness", "")) == "left":
					print("[SmokeTest] PASS real handedness OptionButton -> LEFT live (FIRE x %.0f < BOMB x %.0f) + saved" % [(rects63["fire"] as Rect2).get_center().x, (rects63["bomb"] as Rect2).get_center().x])
				else:
					print("[SmokeTest] FAIL real handedness OptionButton (left %s, fire %s, bomb %s, disk %s)" % [GameManager.left_handed, rects63["fire"], rects63["bomb"], str((disk63d.get("settings", {}) as Dictionary).get("handedness", "?"))])
				settings_screen._language_button.selected = 1
				settings_screen._language_button.item_selected.emit(1)
				var mm63 := ui_manager.get_screen("main_menu") as MainMenuScreen
				var play_text63 := ((mm63._buttons["play"]) as Button).text
				var disk63e := SaveManager.load_data()
				if GameManager.language == "bn" and play_text63 == "খেলুন" and str((disk63e.get("settings", {}) as Dictionary).get("language", "")) == "bn":
					print("[SmokeTest] PASS real language OptionButton -> BN live (PLAY button 'খেলুন') + saved")
				else:
					print("[SmokeTest] FAIL real language OptionButton (lang %s, PLAY button '%s', disk %s)" % [GameManager.language, play_text63, str((disk63e.get("settings", {}) as Dictionary).get("language", "?"))])
				_smoke_step = 64
		64:
			if _smoke_timer >= 60.9:
				var settings_screen := ui_manager.get_screen("settings") as SettingsScreen
				# Quality back to HIGH first (step 63 left it LOW):
				# the shake amounts below are exact only at HIGH.
				settings_screen._quality_button.selected = 0
				settings_screen._quality_button.item_selected.emit(0)
				# CheckButton, real path: a tap toggles
				# button_pressed and emits toggled — assigning
				# button_pressed does exactly the same.
				settings_screen._auto_fire_check.button_pressed = false
				settings_screen._damage_check.button_pressed = false
				settings_screen._vibration_check.button_pressed = false
				settings_screen._shake_check.button_pressed = false
				var disk64 := SaveManager.load_data()
				var ds64: Dictionary = disk64.get("settings", {})
				var flags_off_ok := not GameManager.auto_fire and not GameManager.show_damage_numbers and not GameManager.vibration_enabled and not GameManager.screen_shake_enabled
				var disk_off_ok := not bool(ds64.get("auto_fire", true)) and not bool(ds64.get("damage_numbers", true)) and not bool(ds64.get("vibration", true)) and not bool(ds64.get("screen_shake", true))
				if flags_off_ok and disk_off_ok:
					print("[SmokeTest] PASS real checkbuttons -> auto-fire/damage/vibration/shake OFF live + saved")
				else:
					print("[SmokeTest] FAIL real checkbuttons off (auto %s, dmg %s, vib %s, shake %s; disk auto %s dmg %s vib %s shake %s)" % [GameManager.auto_fire, GameManager.show_damage_numbers, GameManager.vibration_enabled, GameManager.screen_shake_enabled, ds64.get("auto_fire", "?"), ds64.get("damage_numbers", "?"), ds64.get("vibration", "?"), ds64.get("screen_shake", "?")])
				# Damage numbers: suppressed while off, spawn while on.
				var dmg_before := int(get_damage_number_pool_stats()["active"])
				spawn_damage_number(2, player.global_position)
				if int(get_damage_number_pool_stats()["active"]) == dmg_before:
					print("[SmokeTest] PASS damage numbers suppressed via real checkbutton (off)")
				else:
					print("[SmokeTest] FAIL damage number spawned while the real checkbutton has it off")
				# Screen shake: add_shake is a no-op while off.
				_shake_trauma = 0.0
				add_shake(0.5)
				if is_equal_approx(_shake_trauma, 0.0):
					print("[SmokeTest] PASS screen shake off via real checkbutton (add_shake no-op)")
				else:
					print("[SmokeTest] FAIL screen shake still applied while off (trauma %.2f)" % _shake_trauma)
				# Vibration: headless cannot feel a buzz — this only
				# proves vibrate() honours the flag without crashing.
				GameManager.vibrate(50)
				print("[SmokeTest] PASS vibrate() no-crash while off (real buzz needs a device)")
				settings_screen._auto_fire_check.button_pressed = true
				settings_screen._damage_check.button_pressed = true
				settings_screen._vibration_check.button_pressed = true
				settings_screen._shake_check.button_pressed = true
				GameManager.vibrate(50)
				spawn_damage_number(2, player.global_position)
				_shake_trauma = 0.0
				add_shake(0.5)
				var disk64b := SaveManager.load_data()
				var ds64b: Dictionary = disk64b.get("settings", {})
				if GameManager.auto_fire and GameManager.show_damage_numbers and GameManager.vibration_enabled and GameManager.screen_shake_enabled and bool(ds64b.get("auto_fire", false)) and int(get_damage_number_pool_stats()["active"]) > dmg_before and is_equal_approx(_shake_trauma, 0.5):
					print("[SmokeTest] PASS real checkbuttons re-enabled (damage spawns, shake trauma 0.5, saved)")
				else:
					print("[SmokeTest] FAIL real checkbuttons re-enable (auto %s, dmg %s, vib %s, shake %s, dmg active %d, trauma %.2f)" % [GameManager.auto_fire, GameManager.show_damage_numbers, GameManager.vibration_enabled, GameManager.screen_shake_enabled, int(get_damage_number_pool_stats()["active"]), _shake_trauma])
				_smoke_step = 65
		65:
			if _smoke_timer >= 61.2:
				var settings_screen := ui_manager.get_screen("settings") as SettingsScreen
				settings_screen._quality_button.selected = 1
				settings_screen._quality_button.item_selected.emit(1)
				var med_fx := ImpactEffect.new()
				med_fx.setup(Vector2(640, 360), Color(1, 0.3, 0.6), 120.0, 0.5)
				var med_shards := med_fx.get_debris_count()
				var med_fire := med_fx.fireball.visible
				med_fx.queue_free()
				if GameManager.get_effect_level() == 1 and not GameManager.low_quality and med_shards == 4 and med_fire:
					print("[SmokeTest] PASS real quality OptionButton -> MEDIUM live (effect 1, debris capped at 4, fireball on)")
				else:
					print("[SmokeTest] FAIL real quality MEDIUM (effect %d, low %s, shards %d, fireball %s)" % [GameManager.get_effect_level(), GameManager.low_quality, med_shards, med_fire])
				settings_screen._quality_button.selected = 0
				settings_screen._quality_button.item_selected.emit(0)
				var high_fx := ImpactEffect.new()
				high_fx.setup(Vector2(640, 360), Color(1, 0.3, 0.6), 120.0, 0.5)
				var high_shards := high_fx.get_debris_count()
				var high_fire := high_fx.fireball.visible
				var high_smoke := high_fx.smoke.visible
				high_fx.queue_free()
				if GameManager.get_effect_level() == 2 and not GameManager.low_quality and high_shards == 12 and high_fire and high_smoke:
					print("[SmokeTest] PASS real quality OptionButton -> HIGH live (effect 2, 12 shards, fireball + smoke on)")
				else:
					print("[SmokeTest] FAIL real quality HIGH (effect %d, low %s, shards %d, fireball %s, smoke %s)" % [GameManager.get_effect_level(), GameManager.low_quality, high_shards, high_fire, high_smoke])
				_smoke_step = 66
		66:
			if _smoke_timer >= 61.5:
				var settings_screen := ui_manager.get_screen("settings") as SettingsScreen
				settings_screen._fps_button.selected = 2
				settings_screen._fps_button.item_selected.emit(2)
				if Engine.max_fps == 0:
					print("[SmokeTest] PASS real FPS OptionButton -> UNLIMITED live (Engine.max_fps 0)")
				else:
					print("[SmokeTest] FAIL real FPS UNLIMITED (max_fps %d)" % Engine.max_fps)
				settings_screen._fps_button.selected = 1
				settings_screen._fps_button.item_selected.emit(1)
				settings_screen._difficulty_button.selected = 1
				settings_screen._difficulty_button.item_selected.emit(1)
				settings_screen._handedness_button.selected = 0
				settings_screen._handedness_button.item_selected.emit(0)
				settings_screen._language_button.selected = 0
				settings_screen._language_button.item_selected.emit(0)
				var mm66 := ui_manager.get_screen("main_menu") as MainMenuScreen
				var play_text66 := ((mm66._buttons["play"]) as Button).text
				var rects66 := ui_manager.hud.get_touch_button_rects()
				var disk66 := SaveManager.load_data()
				var ds66: Dictionary = disk66.get("settings", {})
				if Engine.max_fps == 60 and GameManager.difficulty == GameManager.Difficulty.NORMAL and not GameManager.left_handed and (rects66["fire"] as Rect2).get_center().x > (rects66["bomb"] as Rect2).get_center().x and GameManager.language == "en" and play_text66 == "PLAY" and str(ds66.get("fps", "")) == "60" and str(ds66.get("language", "")) == "en" and str(ds66.get("handedness", "")) == "right":
					print("[SmokeTest] PASS real controls restore FPS 60 / NORMAL / RIGHT-handed / EN live + saved")
				else:
					print("[SmokeTest] FAIL real controls restore (max_fps %d, difficulty %s, left %s, fire %s, bomb %s, lang %s, PLAY '%s', disk fps %s lang %s hand %s)" % [Engine.max_fps, GameManager.difficulty, GameManager.left_handed, rects66["fire"], rects66["bomb"], GameManager.language, play_text66, str(ds66.get("fps", "?")), str(ds66.get("language", "?")), str(ds66.get("handedness", "?"))])
				_smoke_step = 67
		67:
			if _smoke_timer >= 61.8:
				# Pointer reachability: do real pointer events
				# actually reach the controls through the
				# ScrollContainer / dim / layers? Click the music
				# slider at 25% of its width (expect ~25) and click
				# the auto-fire check (expect it to toggle off).
				# Results are read next step, after the input flush.
				# NOTE: get_canvas_transform() is WRONG here — it
				# includes the game camera's +280 y offset, but the
				# UI lives in CanvasLayer 2, which the camera does
				# not move. GUI canvas units map to window pixels by
				# a plain scale (window size / visible rect size).
				var settings_screen := ui_manager.get_screen("settings") as SettingsScreen
				# GUI scale: window pixels per canvas unit. (NOT
				# DisplayServer.window_get_size — (0,0) headless —
				# and NOT get_canvas_transform, which includes the
				# game camera's +280 y offset; the camera does not
				# move CanvasLayer 2 UI.)
				var vp_px := Vector2(get_viewport().size)
				var vis := get_viewport().get_visible_rect().size
				var gui_scale := Vector2(vp_px.x / vis.x, vp_px.y / vis.y)
				print("[SmokeTest] pointer test: viewport px %s, visible rect %s, gui scale %s, canvas xform %s" % [vp_px, vis, gui_scale, get_viewport().get_canvas_transform()])
				var slider_rect := settings_screen._music_slider.get_global_rect()
				var click_pos := Vector2((slider_rect.position.x + slider_rect.size.x * 0.25) * gui_scale.x, slider_rect.get_center().y * gui_scale.y)
				var press := InputEventMouseButton.new()
				press.button_index = MOUSE_BUTTON_LEFT
				press.pressed = true
				press.position = click_pos
				get_viewport().push_input(press)
				var motion := InputEventMouseMotion.new()
				motion.position = click_pos
				motion.button_mask = MOUSE_BUTTON_MASK_LEFT
				get_viewport().push_input(motion)
				var release := InputEventMouseButton.new()
				release.button_index = MOUSE_BUTTON_LEFT
				release.pressed = false
				release.position = click_pos
				get_viewport().push_input(release)
				var check_rect := settings_screen._auto_fire_check.get_global_rect()
				var check_pos := Vector2(check_rect.get_center().x * gui_scale.x, check_rect.get_center().y * gui_scale.y)
				var press2 := InputEventMouseButton.new()
				press2.button_index = MOUSE_BUTTON_LEFT
				press2.pressed = true
				press2.position = check_pos
				get_viewport().push_input(press2)
				var release2 := InputEventMouseButton.new()
				release2.button_index = MOUSE_BUTTON_LEFT
				release2.pressed = false
				release2.position = check_pos
				get_viewport().push_input(release2)
				# Touch tap (the real device path — Ben is on a
				# phone): tap the damage-numbers check and expect
				# it to toggle off. NOTE: push_input() bypasses the
				# viewport's touch->mouse emulation (Godot 4 GUI
				# controls only ever see the emulated mouse event),
				# so a raw touch through push_input does nothing.
				# Input.parse_input_event() is the OS entry point
				# and DOES emulate — that is what a real tap does.
				var dmg_rect := settings_screen._damage_check.get_global_rect()
				var dmg_pos := Vector2(dmg_rect.get_center().x * gui_scale.x, dmg_rect.get_center().y * gui_scale.y)
				var touch_press := InputEventScreenTouch.new()
				touch_press.index = 0
				touch_press.pressed = true
				touch_press.position = dmg_pos
				Input.parse_input_event(touch_press)
				var touch_release := InputEventScreenTouch.new()
				touch_release.index = 0
				touch_release.pressed = false
				touch_release.position = dmg_pos
				Input.parse_input_event(touch_release)
				print("[SmokeTest] pointer test: clicked music slider at %s (rect %s) and auto-fire check at %s (rect %s); touch-tapped damage check at %s (rect %s)" % [click_pos, slider_rect, check_pos, check_rect, dmg_pos, dmg_rect])
				_smoke_step = 68
		68:
			if _smoke_timer >= 62.4:
				var settings_screen := ui_manager.get_screen("settings") as SettingsScreen
				var slider_val := settings_screen._music_slider.value
				if slider_val >= 22.0 and slider_val <= 28.0 and is_equal_approx(AudioManager.music_volume, slider_val / 100.0):
					print("[SmokeTest] PASS pointer click reaches the music slider (value %.0f, live volume %.2f)" % [slider_val, AudioManager.music_volume])
				else:
					print("[SmokeTest] FAIL pointer click did not move the music slider (value %.1f, live volume %.2f)" % [slider_val, AudioManager.music_volume])
				if not GameManager.auto_fire:
					print("[SmokeTest] PASS pointer click toggles the auto-fire check (now off)")
				else:
					print("[SmokeTest] FAIL pointer click did not toggle the auto-fire check (still on)")
				if not GameManager.show_damage_numbers:
					print("[SmokeTest] PASS touch tap toggles the damage-numbers check (now off)")
				else:
					print("[SmokeTest] FAIL touch tap did not toggle the damage-numbers check (still on)")
				settings_screen._music_slider.value = 80.0
				settings_screen._auto_fire_check.button_pressed = true
				settings_screen._damage_check.button_pressed = true
				# Reset-to-defaults through the REAL reset button
				# (two taps: arm, then confirm).
				settings_screen._reset_settings_button.pressed.emit()
				settings_screen._reset_settings_button.pressed.emit()
				var disk68 := SaveManager.load_data()
				var ds68: Dictionary = disk68.get("settings", {})
				if is_equal_approx(AudioManager.music_volume, 0.8) and is_equal_approx(AudioManager.sfx_volume, 0.8) and Engine.max_fps == 60 and GameManager.graphics_quality == GameManager.GraphicsQuality.HIGH and GameManager.language == "en" and is_equal_approx(GameManager.control_sensitivity, 1.0) and not GameManager.left_handed and GameManager.auto_fire and GameManager.difficulty == GameManager.Difficulty.NORMAL and str(ds68.get("fps", "")) == "60" and str(ds68.get("quality", "")) == "high" and str(ds68.get("language", "")) == "en":
					print("[SmokeTest] PASS real reset-settings button restores defaults live + saved")
				else:
					print("[SmokeTest] FAIL real reset-settings (music %.2f, sfx %.2f, fps %d, quality %s, lang %s, sens %.2f, left %s, auto %s, diff %s)" % [AudioManager.music_volume, AudioManager.sfx_volume, Engine.max_fps, GameManager.graphics_quality, GameManager.language, GameManager.control_sensitivity, GameManager.left_handed, GameManager.auto_fire, GameManager.difficulty])
				_smoke_step = 69
		69:
			if _smoke_timer >= 62.8:
				# A3 (2026-12-08): sensitivity must be applied ONCE.
				# The joystick must return its RAW output (player.gd
				# applies sensitivity for all input uniformly); at
				# 0.5x a 60 px drag (60/84 = 0.714 raw) must read
				# 0.714, not 0.357 (0.714 x 0.5, the old double bug).
				start_game()
				GameManager.lives = 99
				var settings_screen := ui_manager.get_screen("settings") as SettingsScreen
				settings_screen._sensitivity_slider.value = 0.5
				var _vp69 := get_viewport().get_visible_rect().size
				var _drag_from := Vector2(_vp69.x * 0.5, _vp69.y * 0.4)
				_joy_touch_press(_drag_from)
				_joy_touch_drag(_drag_from + Vector2(0, 60), _drag_from)
				var _joy_out69 := joystick.get_output()
				if joystick.is_active() and absf(_joy_out69.y - 60.0 / 84.0) < 0.05 and absf(_joy_out69.x) < 0.1:
					print("[SmokeTest] PASS joystick output is raw at 0.5x sensitivity (output %s, not sensitivity-squared)" % _joy_out69)
				else:
					print("[SmokeTest] FAIL joystick output at 0.5x sensitivity (output %s, expected ~(0, 0.714))" % _joy_out69)
				_joy_touch_release(_drag_from + Vector2(0, 60))
				# Player speed: a raw 1.0 input vector must move at
				# speed x 0.5 (single application, in player.gd).
				player.debug_input_vector = Vector2(1.0, 0.0)
				_smoke_step = 70
		70:
			if _smoke_timer >= 63.8:
				var expected70 := player.speed * 0.5
				if absf(player.velocity.x - expected70) < 40.0:
					print("[SmokeTest] PASS player speed is 0.5x at 0.5x sensitivity (velocity %.0f, expected %.0f)" % [player.velocity.x, expected70])
				else:
					print("[SmokeTest] FAIL player speed at 0.5x sensitivity (velocity %.0f, expected %.0f)" % [player.velocity.x, expected70])
				var settings_screen := ui_manager.get_screen("settings") as SettingsScreen
				settings_screen._sensitivity_slider.value = 1.5
				_smoke_step = 71
		71:
			if _smoke_timer >= 64.6:
				var expected71 := player.speed * 1.5
				if absf(player.velocity.x - expected71) < 60.0:
					print("[SmokeTest] PASS player speed is 1.5x at 1.5x sensitivity (velocity %.0f, expected %.0f)" % [player.velocity.x, expected71])
				else:
					print("[SmokeTest] FAIL player speed at 1.5x sensitivity (velocity %.0f, expected %.0f)" % [player.velocity.x, expected71])
				var settings_screen := ui_manager.get_screen("settings") as SettingsScreen
				settings_screen._sensitivity_slider.value = 1.0
				player.debug_input_vector = Vector2.ZERO
				player.velocity = Vector2.ZERO
				_smoke_step = 72
		72:
			if _smoke_timer >= 65.0:
				# Auto-fire behaviour through the REAL checkbutton:
				# off must stop all new bullets. Clear the pool
				# first: in a tall portrait world (2275 units) a
				# leftover bullet needs ~3 s to fly off-screen, so
				# without this the next step would see leftovers
				# and wrongly fail — any bullet active after the
				# clear can only be a new spawn.
				var settings_screen := ui_manager.get_screen("settings") as SettingsScreen
				settings_screen._auto_fire_check.button_pressed = false
				_player_bullet_pool.release_all()
				_smoke_step = 73
		73:
			if _smoke_timer >= 66.8:
				if _player_bullet_pool.active_count() == 0 and not GameManager.auto_fire:
					print("[SmokeTest] PASS auto-fire off via real checkbutton stops shooting (0 active bullets)")
				else:
					print("[SmokeTest] FAIL auto-fire off (active bullets %d, auto_fire %s)" % [_player_bullet_pool.active_count(), GameManager.auto_fire])
				var settings_screen := ui_manager.get_screen("settings") as SettingsScreen
				settings_screen._damage_check.button_pressed = false
				var dmg_before := int(get_damage_number_pool_stats()["active"])
				spawn_damage_number(2, player.global_position)
				var dmg_off_ok := int(get_damage_number_pool_stats()["active"]) == dmg_before
				settings_screen._damage_check.button_pressed = true
				spawn_damage_number(2, player.global_position)
				var dmg_on_ok := int(get_damage_number_pool_stats()["active"]) > dmg_before
				if dmg_off_ok and dmg_on_ok:
					print("[SmokeTest] PASS damage numbers off/on via real checkbutton during gameplay")
				else:
					print("[SmokeTest] FAIL damage numbers via real checkbutton in gameplay (off_ok %s, on_ok %s)" % [dmg_off_ok, dmg_on_ok])
				settings_screen._auto_fire_check.button_pressed = true
				_smoke_step = 74
		74:
			if _smoke_timer >= 67.4:
				if GameManager.auto_fire and _player_bullet_pool.active_count() > 0:
					print("[SmokeTest] PASS auto-fire on via real checkbutton resumes shooting (%d active bullets)" % _player_bullet_pool.active_count())
				else:
					print("[SmokeTest] FAIL auto-fire on (active bullets %d, auto_fire %s)" % [_player_bullet_pool.active_count(), GameManager.auto_fire])
				ui_manager.request_quit_to_menu()
				var settings_screen := ui_manager.get_screen("settings") as SettingsScreen
				settings_screen.reset_settings()
				_smoke_step = 75
		75:
			if _smoke_timer >= 67.8:
				# P0 repro (2026-12-08): settings opened from the
				# PAUSE menu, then BACK. Correct: BACK returns to
				# the pause overlay (run still paused, resumable).
				# Bug: the pause menu opens settings with no
				# return target, so BACK falls through to the main
				# menu with the tree STILL paused and state PAUSED
				# (no run banking, no unpause) — the next PLAY
				# starts a frozen game, which reads as "my settings
				# change did nothing".
				start_game()
				GameManager.lives = 99
				pause_game()
				var pause_screen := ui_manager.get_screen("pause") as PauseMenuScreen
				pause_screen._settings_button.pressed.emit()
				var settings_screen := ui_manager.get_screen("settings") as SettingsScreen
				settings_screen._fps_button.selected = 0
				settings_screen._fps_button.item_selected.emit(0)
				var fps_while_paused_ok := Engine.max_fps == 30
				settings_screen._back_button.pressed.emit()
				var back_ok := ui_manager.overlay_visible("pause") and GameManager.state == GameManager.State.PAUSED and get_tree().paused
				var main_menu_shown := (ui_manager.get_screen("main_menu") as MenuScreen).visible
				if fps_while_paused_ok and back_ok and not main_menu_shown:
					print("[SmokeTest] PASS settings from pause: FPS 30 applies while paused, BACK returns to pause overlay")
				else:
					print("[SmokeTest] FAIL settings from pause (fps30 %s, back_to_pause %s, main_menu_shown %s, state %s, tree.paused %s)" % [fps_while_paused_ok, back_ok, main_menu_shown, GameManager.state, get_tree().paused])
				# Clean up deterministically from either outcome.
				if ui_manager.overlay_visible("pause"):
					ui_manager.request_resume()
				ui_manager.request_quit_to_menu()
				settings_screen._fps_button.selected = 1
				settings_screen._fps_button.item_selected.emit(1)
				_smoke_step = 76
		76:
			if _smoke_timer >= 68.4:
				# UI review: the suite continues into the appended
				# layout checks (steps 77+); the final appended step
				# shuts audio down and quits.
				ui_manager.show_main_menu()
				_smoke_step = 77
		77:
			if _smoke_timer >= 68.8:
				# A1 layout: main-menu panel inside the viewport, no
				# clipped button, no vertically-wrapped label, and
				# the two-column layout exactly when aspect >= 1.9.
				var mm := ui_manager.get_screen("main_menu") as MainMenuScreen
				var vp77 := get_viewport().get_visible_rect().size
				var aspect77 := vp77.x / maxf(vp77.y, 1.0)
				var layout_err := _smoke_check_screen_layout(mm, "main menu")
				var two_col_ok := mm.is_two_column_layout() == (aspect77 >= 1.9)
				var col_ok := true
				if mm.is_two_column_layout():
					var logo_x := (mm._logo as TextureRect).get_global_rect().get_center().x
					for key in mm._buttons:
						if ((mm._buttons[key]) as Button).get_global_rect().get_center().x <= logo_x:
							col_ok = false
				else:
					var content_w := mm.content_box().size.x
					for key in mm._buttons:
						if ((mm._buttons[key]) as Button).size.x < content_w - 4.0:
							col_ok = false
				if layout_err == "" and two_col_ok and col_ok:
					print("[SmokeTest] PASS main-menu layout at %.0fx%.0f (aspect %.2f, two-column %s, panel %s)" % [vp77.x, vp77.y, aspect77, mm.is_two_column_layout(), mm.get_panel_rect()])
				else:
					print("[SmokeTest] FAIL main-menu layout (err '%s', two_col_ok %s aspect %.2f, col_ok %s)" % [layout_err, two_col_ok, aspect77, col_ok])
				ui_manager.show_screen("ship_select")
				_smoke_step = 78
		78:
			if _smoke_timer >= 69.2:
				# A5: ship-select cards share the grid width and no
				# description is clipped past its card edge.
				var ship_screen := ui_manager.get_screen("ship_select") as ShipSelectScreen
				var layout_err := _smoke_check_screen_layout(ship_screen, "ship select")
				var grid := ship_screen._cards_grid
				var cards_ok := grid != null and grid.get_child_count() >= 2
				var descs_ok := true
				var viper_desc_ok := false
				if grid != null:
					for card in grid.get_children():
						var card_rect := (card as PanelContainer).get_global_rect()
						if (card as PanelContainer).size.x < grid.size.x / 2.0 - 20.0:
							cards_ok = false
						for box_child in (card as PanelContainer).get_children():
							for w in (box_child as VBoxContainer).get_children():
								if w is Label and (w as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
									var lr := (w as Label).get_global_rect()
									if not card_rect.grow(1.0).encloses(lr):
										descs_ok = false
									if (w as Label).text == "Fast attack craft. High firepower, thin armour.":
										viper_desc_ok = true
				if layout_err == "" and cards_ok and descs_ok and viper_desc_ok:
					print("[SmokeTest] PASS ship-select layout (cards share grid width, Viper description inside its card, panel %s)" % ship_screen.get_panel_rect())
				else:
					print("[SmokeTest] FAIL ship-select layout (err '%s', cards_ok %s, descs_ok %s, viper_desc %s)" % [layout_err, cards_ok, descs_ok, viper_desc_ok])
				ui_manager.show_screen("hangar")
				_smoke_step = 79
		79:
			if _smoke_timer >= 69.6:
				# A1: hangar rows span the full content width.
				var hangar := ui_manager.get_screen("hangar") as HangarScreen
				var layout_err := _smoke_check_screen_layout(hangar, "hangar")
				var rows_ok := true
				var rows_seen := 0
				for row in hangar._rows_box.get_children():
					if row is PanelContainer:
						rows_seen += 1
						if (row as PanelContainer).size.x < hangar.content_box().size.x - 4.0:
							rows_ok = false
				if layout_err == "" and rows_ok and rows_seen >= 5:
					print("[SmokeTest] PASS hangar layout (%d rows full-width, panel %s)" % [rows_seen, hangar.get_panel_rect()])
				else:
					print("[SmokeTest] FAIL hangar layout (err '%s', rows_ok %s, rows %d)" % [layout_err, rows_ok, rows_seen])
				ui_manager.show_screen("settings")
				_smoke_step = 80
		80:
			if _smoke_timer >= 70.0:
				# A1: settings sliders span the full content width.
				var settings_screen := ui_manager.get_screen("settings") as SettingsScreen
				var layout_err := _smoke_check_screen_layout(settings_screen, "settings")
				var content_w := settings_screen.content_box().size.x
				var sliders_ok := settings_screen._music_slider.size.x >= content_w - 4.0 and settings_screen._sfx_slider.size.x >= content_w - 4.0 and settings_screen._sensitivity_slider.size.x >= content_w - 4.0
				if layout_err == "" and sliders_ok:
					print("[SmokeTest] PASS settings layout (sliders full-width %.0f px, panel %s)" % [settings_screen._music_slider.size.x, settings_screen.get_panel_rect()])
				else:
					print("[SmokeTest] FAIL settings layout (err '%s', sliders_ok %s, music slider %.0f vs content %.0f)" % [layout_err, sliders_ok, settings_screen._music_slider.size.x, content_w])
				ui_manager.show_screen("level_select")
				_smoke_step = 81
		81:
			if _smoke_timer >= 70.4:
				var level_screen := ui_manager.get_screen("level_select") as MenuScreen
				var layout_err := _smoke_check_screen_layout(level_screen, "level select")
				if layout_err == "":
					print("[SmokeTest] PASS level-select layout (panel %s)" % level_screen.get_panel_rect())
				else:
					print("[SmokeTest] FAIL level-select layout (err '%s')" % layout_err)
				ui_manager.show_screen("achievements")
				_smoke_step = 82
		82:
			if _smoke_timer >= 70.8:
				var ach_screen := ui_manager.get_screen("achievements") as MenuScreen
				var layout_err := _smoke_check_screen_layout(ach_screen, "achievements")
				if layout_err == "":
					print("[SmokeTest] PASS achievements layout (panel %s)" % ach_screen.get_panel_rect())
				else:
					print("[SmokeTest] FAIL achievements layout (err '%s')" % layout_err)
				ui_manager.show_screen("credits")
				_smoke_step = 83
		83:
			if _smoke_timer >= 71.2:
				var credits_screen := ui_manager.get_screen("credits") as MenuScreen
				var layout_err := _smoke_check_screen_layout(credits_screen, "credits")
				if layout_err == "":
					print("[SmokeTest] PASS credits layout (panel %s)" % credits_screen.get_panel_rect())
				else:
					print("[SmokeTest] FAIL credits layout (err '%s')" % layout_err)
				ui_manager.show_main_menu()
				_smoke_step = 84
		84:
			if _smoke_timer >= 71.6:
				# P0 (2026-12-08, Ben's v3 playtest: "enemy doesn't
				# die"): the old suite only ever hurt the boss with
				# DIRECT take_hit calls — never with live player
				# bullets. This check fires REAL pooled bullets at a
				# REAL boss and asserts its HP drops. The ship tracks
				# the boss's x every frame so auto-fire lands.
				start_game()
				GameManager.lives = 99
				debug_spawn_boss()
				if _boss != null and is_instance_valid(_boss):
					_smoke_boss_hp0 = _boss.hp
					print("[SmokeTest] boss live-bullet check started (hp %d)" % _smoke_boss_hp0)
				else:
					_smoke_boss_hp0 = -1
					print("[SmokeTest] FAIL boss did not spawn for live-bullet check")
				_smoke_step = 85
			elif _boss != null and is_instance_valid(_boss) and player != null and is_instance_valid(player):
				# Track the boss from the frame the step starts (the
				# boss only exists after the timer gate above).
				player.global_position.x = _boss.global_position.x
				player.debug_input_vector = Vector2.ZERO
		85:
			if _boss != null and is_instance_valid(_boss) and player != null and is_instance_valid(player):
				player.global_position.x = _boss.global_position.x
				player.debug_input_vector = Vector2.ZERO
			if _smoke_timer >= 75.6:
				if _smoke_boss_hp0 > 0 and _boss != null and is_instance_valid(_boss):
					if _boss.hp <= _smoke_boss_hp0 - 3:
						print("[SmokeTest] PASS boss takes live-bullet damage (hp %d -> %d, no direct take_hit)" % [_smoke_boss_hp0, _boss.hp])
					else:
						print("[SmokeTest] FAIL boss did not take live-bullet damage (hp %d -> %d)" % [_smoke_boss_hp0, _boss.hp])
				elif _smoke_boss_hp0 <= 0:
					print("[SmokeTest] FAIL boss live-bullet check had no baseline HP")
				else:
					print("[SmokeTest] FAIL boss gone before live-bullet check (hp was %d)" % _smoke_boss_hp0)
				_clear_boss()
				_smoke_step = 86
		86:
			if _smoke_timer >= 76.0:
				# P0 (2026-12-08, Ben's v3 playtest: "ships collide
				# but nothing happens"): a ram must hurt BOTH sides.
				# Auto-fire OFF for this check, so the only thing that
				# can kill the drone is the contact itself (kamikaze).
				_on_ui_quit_to_menu_requested()
				start_game()
				GameManager.lives = 3
				GameManager.auto_fire = false
				player.debug_clear_invulnerability()
				_smoke_contact_lives0 = GameManager.lives
				_smoke_contact_drone = debug_spawn_drone(player.global_position)
				_smoke_step = 87
		87:
			if _smoke_timer >= 76.6:
				var drone_dead := _smoke_contact_drone == null or not is_instance_valid(_smoke_contact_drone)
				if GameManager.lives == _smoke_contact_lives0 - 1 and drone_dead:
					print("[SmokeTest] PASS contact is two-sided (lives %d -> %d, rammed drone destroyed)" % [_smoke_contact_lives0, GameManager.lives])
				else:
					print("[SmokeTest] FAIL contact not two-sided (lives %d -> %d, drone dead %s)" % [_smoke_contact_lives0, GameManager.lives, drone_dead])
				GameManager.auto_fire = true
				_smoke_contact_drone = null
				_smoke_step = 88
		88:
			if _smoke_timer >= 77.0:
				# P0: the gunner is the worst dead-zone case (73 px
				# wide sprite, 26 px scene radius before the fix) —
				# prove live bullets kill it in its lane.
				player.debug_input_vector = Vector2.ZERO
				player.velocity = Vector2.ZERO
				_smoke_gunner2 = debug_spawn_gunner(player.global_position + Vector2(0, -300))
				_smoke_step = 89
		89:
			if _smoke_timer >= 80.0:
				var gunner_dead := _smoke_gunner2 == null or not is_instance_valid(_smoke_gunner2)
				if gunner_dead:
					print("[SmokeTest] PASS gunner killed by live bullets in its lane")
				else:
					print("[SmokeTest] FAIL gunner survived live bullets (hp %d)" % _smoke_gunner2.hp)
				_smoke_gunner2 = null
				_smoke_step = 91
		91:
			if _smoke_timer >= 80.8:
				# Life system (2026-12-08): clean slate for the
				# scenarios — stop the live spawner and clear every
				# stray bullet / asteroid / boss so only the scripted
				# hits can cost lives. Auto-fire off for determinism.
				_spawner.stop()
				_spawner.clear_all()
				_enemy_bullet_pool.release_all()
				if _asteroid != null and is_instance_valid(_asteroid):
					_asteroid.queue_free()
					_asteroid = null
				_clear_boss()
				GameManager.auto_fire = false
				GameManager.reset_run()
				GameManager.set_state(GameManager.State.PLAYING)
				player.reset_player(_player_spawn_position())
				# Scenario 1: a new game starts with exactly 5 lives.
				if GameManager.lives == 5 and GameManager.wave == 1 and GameManager.score == 0:
					print("[SmokeTest] PASS life system: new run starts with exactly 5 lives (wave 1, score 0)")
				else:
					print("[SmokeTest] FAIL life system start (lives %d, wave %d, score %d)" % [GameManager.lives, GameManager.wave, GameManager.score])
				_smoke_step = 92
		92:
			if _smoke_timer >= 81.2:
				# Scenario 2: one hit -> 4 remain, and the ship hides
				# for the respawn (hit_taken -> _on_player_hit).
				player.debug_clear_invulnerability()
				player.take_hit()
				if GameManager.lives == 4 and player.is_respawning() and not player.visible:
					print("[SmokeTest] PASS life system: one hit -> 4 lives, ship hidden for respawn")
				else:
					print("[SmokeTest] FAIL life system first hit (lives %d, respawning %s, visible %s)" % [GameManager.lives, player.is_respawning(), player.visible])
				_smoke_step = 93
		93:
			if _smoke_timer >= 82.6:
				# Scenario 4: respawn works — back at the starting
				# position, visible, invulnerable (~2 s).
				var back := player.visible and not player.is_respawning()
				var at_spawn := player.global_position.distance_to(_player_spawn_position()) < 5.0
				if back and at_spawn and player.is_invulnerable() and GameManager.lives == 4:
					print("[SmokeTest] PASS life system: respawn at start position with invulnerability (lives 4)")
				else:
					print("[SmokeTest] FAIL life system respawn (visible %s, respawning %s, at_spawn %s, invuln %s, lives %d)" % [player.visible, player.is_respawning(), at_spawn, player.is_invulnerable(), GameManager.lives])
				_smoke_step = 94
		94:
			if _smoke_timer >= 82.9:
				# Scenarios 5 + 6: invulnerability blocks damage, and
				# multiple rapid hits during it cannot remove
				# multiple lives.
				player.take_hit()
				player.take_hit()
				player.take_hit()
				if GameManager.lives == 4:
					print("[SmokeTest] PASS life system: 3 rapid hits during invulnerability cost 0 lives")
				else:
					print("[SmokeTest] FAIL life system invulnerability (lives %d after 3 rapid hits)" % GameManager.lives)
				_smoke_step = 95
		95:
			if _smoke_timer >= 83.3:
				# Scenario 3: another hit -> 3 remain.
				player.debug_clear_invulnerability()
				player.take_hit()
				if GameManager.lives == 3:
					print("[SmokeTest] PASS life system: second hit -> 3 lives remain")
				else:
					print("[SmokeTest] FAIL life system second hit (lives %d)" % GameManager.lives)
				_smoke_step = 96
		96:
			if _smoke_timer >= 84.6:
				# Scenario 7 (part 1): a real HEAL power-up dropped
				# on the player must be collected through the real
				# area path. (Respawn from step 95 finished ~84.2.)
				var heal := POWERUP_SCENE.instantiate() as Powerup
				add_child(heal)
				heal.setup(Powerup.Type.HEAL, player.global_position)
				_smoke_step = 97
		97:
			if _smoke_timer >= 85.0:
				# Scenario 7 (part 2): the HEAL restored one life.
				if GameManager.lives == 4:
					print("[SmokeTest] PASS life system: HEAL power-up collected, 3 -> 4 lives")
				else:
					print("[SmokeTest] FAIL life system HEAL collection (lives %d)" % GameManager.lives)
				# Scenario 8 (part 1): the cap is 5 — add_life past
				# the cap refuses and leaves lives at 5.
				var gained := player.add_life()
				var refused := not player.add_life()
				if gained and refused and GameManager.lives == 5:
					print("[SmokeTest] PASS life system: extra life caps at 5 (add_life refused past max)")
				else:
					print("[SmokeTest] FAIL life system max cap (gained %s, refused %s, lives %d)" % [gained, refused, GameManager.lives])
				# Scenario 8 (part 2): a HEAL collected at max lives
				# pays +100 score instead of a 6th life.
				_smoke_life_score0 = GameManager.score
				var heal_max := POWERUP_SCENE.instantiate() as Powerup
				add_child(heal_max)
				heal_max.setup(Powerup.Type.HEAL, player.global_position)
				_smoke_step = 98
		98:
			if _smoke_timer >= 85.4:
				if GameManager.lives == 5 and GameManager.score == _smoke_life_score0 + 100:
					print("[SmokeTest] PASS life system: HEAL at max lives pays +100 score, lives stay 5")
				else:
					print("[SmokeTest] FAIL life system HEAL at max (lives %d, score %d vs %d + 100)" % [GameManager.lives, GameManager.score, _smoke_life_score0])
				# Scenario 9: lose all 5 -> Game Over. Each hit is a
				# separate encounter: finish the respawn, clear the
				# invulnerability, then take the hit.
				for i in 5:
					player.finish_respawn()
					player.debug_clear_invulnerability()
					player.take_hit()
				if GameManager.lives == 0 and GameManager.state == GameManager.State.GAME_OVER:
					print("[SmokeTest] PASS life system: losing all 5 lives -> Game Over")
				else:
					print("[SmokeTest] FAIL life system game over (lives %d, state %s)" % [GameManager.lives, GameManager.state])
				_smoke_step = 99
		99:
			if _smoke_timer >= 85.8:
				# Scenario 10: restart starts a fresh run with 5
				# lives — no leaked lives, wave or score.
				start_game(1)
				if GameManager.lives == 5 and GameManager.wave == 1 and GameManager.score == 0 and player.visible and not player.is_respawning():
					print("[SmokeTest] PASS life system: restart starts a fresh run with 5 lives (wave 1, score 0)")
				else:
					print("[SmokeTest] FAIL life system restart (lives %d, wave %d, score %d, visible %s)" % [GameManager.lives, GameManager.wave, GameManager.score, player.visible])
				_smoke_step = 100
		100:
			if _smoke_timer >= 86.2:
				# Scenario 11: pause/resume changes nothing — no
				# lives lost, no enemies spawned by resuming.
				var lives_before := GameManager.lives
				_smoke_life_enemies0 = _spawner.active_enemy_count()
				pause_game()
				var paused_ok := GameManager.state == GameManager.State.PAUSED and get_tree().paused and GameManager.lives == lives_before
				resume_game()
				var resumed_ok := GameManager.state == GameManager.State.PLAYING and not get_tree().paused and GameManager.lives == lives_before and _spawner.active_enemy_count() == _smoke_life_enemies0 and player.visible
				GameManager.auto_fire = true
				if paused_ok and resumed_ok:
					print("[SmokeTest] PASS life system: pause/resume keeps 5 lives, no duplicate spawns")
				else:
					print("[SmokeTest] FAIL life system pause/resume (paused_ok %s, resumed_ok %s, lives %d)" % [paused_ok, resumed_ok, GameManager.lives])
				_smoke_step = 101
		101:
			if _smoke_timer >= 87.0:
				AudioManager.shutdown_audio()
				print("[SmokeTest] DONE — quitting")
				get_tree().quit()
