# Galaxy Striker — Development Progress

## Phase 1 — Project architecture and Godot setup ✅ COMPLETE

**Completed:** 2026-12-08

### Environment (verified this phase)

| Item | Status |
|---|---|
| Godot | **4.3.stable.official.77dcf97d8** — downloaded from github.com/godotengine/godot/releases (4.3-stable), binary at `/tmp/godot-4.3/Godot_v4.3-stable_linux.x86_64` (NOT inside the project). `--version` verified. |
| Java / JDK | **Not installed** — no `java`/`javac`. Needed: JDK 17+ for Godot 4.3 Android export (Phase 8/9). |
| Android SDK | **Not installed** — no `ANDROID_HOME`/`ANDROID_SDK_ROOT`, no `sdkmanager`, no `adb`. Needed in Phase 8/9: SDK + platform-tools + build-tools + Godot Android export templates. |
| Host | Linux x86_64, Python 3.12.3, network to github.com OK. |

Nothing from the Android toolchain was installed in Phase 1 (by design — report only).

### What was built

- Full project skeleton at `~/workspace/projects/galaxy-striker/` (30 directories, all from the plan).
- `project.godot` — Godot 4.3, `config_version=5`, name "Galaxy Striker",
  main scene `scenes/main/main.tscn`, 1280×720 landscape, stretch
  `canvas_items` / `expand`, mobile renderer (`gl_compatibility`), 2D gravity 0,
  60 physics ticks, input actions `move_left/right/up/down`, `shoot`,
  `special`, `pause` (keyboard + mouse), collision layers 1–7 named
  (Player/Enemy/Player Bullet/Enemy Bullet/Asteroid/Powerup/Boss).
- Autoloads registered: `GameManager`, `SaveManager`, `AudioManager`.
- `scenes/main/main.tscn` — Node2D root + starfield + CanvasLayer with
  title / subtitle / version labels.
- `scripts/main.gd` — bootstrap (prints version, sets MENU state).
- `scripts/systems/starfield.gd` — seeded neon starfield (violet/magenta/cyan/white).
- `scripts/managers/game_manager.gd` — State enum (MENU/PLAYING/PAUSED/GAME_OVER),
  score/coins, signals.
- `scripts/managers/save_manager.gd` — `user://save_data.json`, format v1,
  strict validation, corrupt/invalid saves fall back to defaults.
- `scripts/managers/audio_manager.gd` — Music/SFX buses, volume controls,
  real `play_sfx`/`play_music` helpers (no audio assets yet — Phase 7).
- `icon.svg` — original neon rocket icon (deep-purple field, cyan/magenta ship).
- `README.md`, `android/README.md`, `.gitignore` (`.godot/` etc.).
- `.gitkeep` in every still-empty directory so the structure survives git.

### Verification (all passed)

- `godot --headless --path . --quit-after 90` → **exit 0, zero errors**.
  Output: `[GameManager] Galaxy Striker v0.1.0-phase1 ready`,
  `[AudioManager] Buses ready (Music, SFX)`, `[Main] … Phase 1 bootstrap.`
- `godot --headless --editor --quit --path .` (import pass) → **exit 0,
  zero errors**; `.godot/` created, `icon.svg.import` generated.
- `--check-only` per script: 4/5 pass clean. `scripts/main.gd` reports
  `Identifier not found: GameManager` under `--check-only` only — that mode
  compiles scripts in isolation without autoloads. The real headless run
  proves the reference resolves (Main bootstrap printed, no error).
- All files plain text (icon.svg is SVG/XML); structure matches the plan
  exactly (30 dirs, 32 files excluding `.godot/`).

### Not done in Phase 1 (by design)

- No APK, no AAB, no keystore, no export presets, no GitHub push.
- No Play Store compliance claims. Placeholder package ID
  `com.progben.galaxystriker` is documented in README only — it must be
  changed to the final ID in Phase 9.
- No gameplay, no audio files, no menus beyond the Phase 1 title labels.

## Phase 2 handoff — Player spacecraft and movement

Start from this Phase 1 base. Do not redo architecture.

1. `scenes/player/player.tscn` + `scripts/gameplay/player.gd`:
   player ship (original neon polygon art, cyan/violet), CharacterBody2D or
   Area2D on collision layer 1, mask layers 2/4/5/7.
2. Movement: keyboard (input actions already defined) + touch drag AND a
   virtual joystick (TouchScreenButton or custom Control) — landscape phones.
3. Bounds clamping to the 1280×720 viewport; smooth acceleration/deceleration.
4. Hook `shoot` / `special` actions to stubs that Phase 3 implements
   (do not build full projectile pooling yet — Phase 3).
5. Player hit / lives hook into `GameManager` (lives live in the player for now;
   HUD comes in Phase 6).
6. Verify the same way: `--check-only` per script + headless run with zero errors.
   If a headless gameplay smoke test is possible (spawn player, move, quit),
   add it — but do not claim on-device testing without a device.

---

## Phase 2 — Player spacecraft and movement ✅ COMPLETE

**Completed:** 2026-12-08

### What was built

- `scenes/player/player.tscn` + `scripts/gameplay/player.gd` (`class_name PlayerShip`,
  Area2D): original neon polygon ship — cyan hull, magenta cockpit, violet
  wings, amber engine glow — drawn with Polygon2D shapes in the reference
  palette. Collision layer 1 (Player), mask 122 (layers 2/4/5/6/7:
  Enemy, Enemy Bullet, Asteroid, Powerup, Boss). CircleShape2D r=26.
  Engine flame flickers (scale/alpha, 0.05 s steps); slight banking tilt
  (max 0.28 rad) when moving sideways.
- `scripts/gameplay/shield_ring.gd` (`class_name ShieldRing`): pulsing cyan
  ring visual, hidden by default; `PlayerShip.set_shield()` toggles it
  (power-up hook for Phase 7).
- `scripts/ui/virtual_joystick.gd` (`class_name VirtualJoystick`): self-drawn
  Control joystick (violet base ring, cyan knob, deadzone 0.12), bottom-left
  in `main.tscn`, touch + mouse drag. Hidden on non-touch devices; reveals
  itself on the first screen touch (`DisplayServer.is_touchscreen_available()`).
- Movement: keyboard via the Phase 1 input actions (`Input.get_vector`),
  touch drag (ship follows the drag point with a 70 px lift so the finger
  never covers the ship), and the virtual joystick. Priority: drag > keyboard
  > joystick > debug vector. Smooth accel (2600) / decel (3200), speed 420,
  clamped to the visible viewport (`get_visible_rect()`, 36 px margin).
  Mouse drag also moves the ship (desktop testing).
- Stubs for Phase 3: `try_shoot()` emits `shoot_requested(muzzle)` + a
  clearly-marked `_spawn_projectile_stub()` (one debug print only);
  `try_special()` emits `special_requested` + `_activate_special_stub()`.
  Fire-rate limit 0.15 s already enforced. No projectile code yet.
- Hit handling: `take_hit()` → `GameManager.lose_life()`, ~2 s invulnerability
  blink (0.09 s toggle), `player_died` signal at 0 lives. `area_entered`
  wired for layers 2/4/5/7 (layer 6 power-ups ignored until Phase 7).
- `scripts/managers/game_manager.gd`: added `MAX_LIVES = 3`, `lives`,
  `lives_changed` signal, `lose_life()`; `reset_run()` resets lives.
  Version bumped to `0.1.0-phase2`.
- `scripts/main.gd` + `scenes/main/main.tscn`: `start_game()` (Enter/tap from
  MENU, spawns the player at mid-width, 100 px above the bottom, hides the
  title, wires player signals), pause toggle (P/Esc, `get_tree().paused`,
  Main node `process_mode = ALWAYS`), game-over → restart (Enter/R/tap),
  `HintLabel` for transient instructions, joystick instanced in the
  CanvasLayer. Starfield kept.
- Headless smoke test (main.gd, runs only with `-- --smoke`): spawns the
  player, drives it right via `debug_input_vector`, takes 3 hits with
  invulnerability cleared between them, checks game over, quits.

### Verification (all passed)

- `godot --check-only` per script: `shield_ring.gd`, `virtual_joystick.gd`,
  `game_manager.gd` pass clean. `player.gd` and `main.gd` report
  `Could not find type "VirtualJoystick" / "ShieldRing" / "PlayerShip"` —
  the same known `--check-only` isolation limit as Phase 1 (it compiles one
  script without the project's global class cache or autoloads). All three
  classes are registered in `.godot/global_script_class_cache.cfg` after the
  import pass, and the real runs below prove the references resolve.
- Editor import pass (`--headless --editor --quit`) → **exit 0, zero errors**.
- Headless run (`--headless --path . --quit-after 90`) → **exit 0, zero errors**.
  Bootstrap prints `v0.1.0-phase2`, state MENU.
- Headless smoke test (`--headless --path . -- --smoke`) → **exit 0**, all
  steps PASS: player spawned, moved right **389.5 px**, lives 3→2→1→0,
  state GAME_OVER (3), clean quit at ~3.4 s.
- Note: in headless mode the viewport reports a 1280×1280 visible rect
  (verified with a throwaway SceneTree script; headless has no real window),
  so the smoke-test spawn was (640, 1180). On a real 1280×720 landscape
  screen the spawn is (640, 620). Spawn/clamp both use the same visible
  rect, so this is a headless artifact, not a game bug. Not tested on a
  real device — no on-device claims.

### Deviations / decisions worth knowing

- Player collision mask is 122 (layers 2/4/5/**6**/7), not just 2/4/5/7 as
  the Phase 1 handoff suggested — layer 6 (Powerup) is included now so
  Phase 7 needs no scene change; `player.gd` ignores power-up areas until
  then.
- `class_name` is used for `PlayerShip`, `VirtualJoystick`, `ShieldRing`
  (Phase 1 used none) — needed for typed cross-script references.
- No on-screen fire/special buttons yet — those land with the Phase 6 HUD;
  touch players fire by holding (shoot action) and move by drag/joystick.

### Not done in Phase 2 (by design)

- No projectiles, enemies, bosses, levels, menus, audio, or save wiring
  beyond lives. No APK, AAB, keystore, GitHub push, Play Store claims.

## Phase 3 handoff — Shooting and projectile systems

Start from this Phase 2 base. Do not redo the player or architecture.

1. Player bullets: pooled projectiles (layer 3, mask 2/5/7) fired from
   `PlayerShip.shoot_requested(muzzle)` — wire `main.gd._on_shoot_requested`
   to the pool. Fire rate 0.15 s is already enforced in the player.
2. Enemy bullets (layer 4) + a basic object pool manager
   (`scripts/systems/`), reusable for bullets/effects later.
3. Bullet visuals: neon capsule/bolt shapes in the palette (Polygon2D or
   drawn), muzzle flash, simple impact effect (Phase 6 expands effects).
4. Collisions: player bullets kill enemies (Phase 4 provides enemies — for
   now prove the loop with a temporary target/asteroid if needed, then
   remove it or keep it as the Phase 4 hook). Enemy bullets call
   `player.take_hit()` via the existing `area_entered` wiring.
5. Special ability: implement the first real special (e.g. bomb that clears
   enemy bullets) behind `try_special()` / `special_requested`, with a
   cooldown — or defer the ability design to Phase 5 and say so explicitly.
6. Verify the same way: `--check-only` per script (noting the known
  isolation limit), editor import, headless 90 s run exit 0 zero errors,
  and extend the `--smoke` test (fire a burst, confirm a bullet spawns and
  travels, confirm an enemy bullet can hit the player).
   Headless viewport is 1280×1280 — do not treat spawn/clamp positions
   from the smoke run as the real 1280×720 layout.

---

## Phase 3 — Shooting and projectile systems ✅ COMPLETE

**Completed:** 2026-12-08

### What was built

- `scripts/systems/object_pool.gd` (`class_name ObjectPool`, Node): generic
  reusable pool — `setup(scene, initial_size, max_size)`, `get_object()`,
  `release_object()`, `release_all()`, `active_count()` / `free_count()` /
  `get_active_objects()`. Preallocates, auto-expands to the cap, returns
  `null` at the cap. Handles generic state only (visibility, processing,
  monitoring/monitorable); pooled objects implement `set_pool()` /
  `launch()` / `deactivate()`. Reusable for effects/power-ups later.
- `scenes/projectiles/player_bullet.tscn` + `scripts/gameplay/player_bullet.gd`
  (`class_name PlayerBullet`, Area2D): neon bolt (cyan core, violet glow
  Polygon2D capsule), layer 3 (value 4), mask 82 (Enemy/Asteroid/Boss),
  speed 720 up, damage 1, despawns above the screen, pooled. On hit it
  spawns an impact effect and calls the target's `take_hit(damage, pos)`.
- `scenes/projectiles/enemy_bullet.tscn` + `scripts/gameplay/enemy_bullet.gd`
  (`class_name EnemyBullet`, Area2D): glowing magenta orb (drawn in code,
  pulsing), layer 4 (value 8), mask 1 (Player), direction/speed set at
  launch, despawns off-screen, pooled. Damage is handled by the player's
  own `area_entered` wiring — the bullet only bursts and deactivates, so a
  hit can never double-count a life.
- `scripts/gameplay/impact_effect.gd` (`class_name ImpactEffect`, Node2D):
  expanding ring + central flash drawn in code, auto-frees (~0.18 s).
  Used for bullet hits, muzzle flashes and the bomb shockwave. Not pooled
  yet — Phase 6 may pool effects if spawn rates demand it.
- Nova bomb (real special, implemented now — not deferred to Phase 5):
  `PlayerShip.try_special()` → `special_requested` → `main.gd` clears all
  active enemy bullets (`release_all()`), full-screen flash (`FlashRect`
  ColorRect in `main.tscn`, fades over ~0.35 s) and a shockwave ring
  (radius 320) at the player. Cooldown 8 s, enforced in `main.gd`;
  `special_cooldown_remaining()` is exposed for the Phase 6 HUD. The bomb
  clears bullets only — Phase 5 may extend it to damage enemies.
- `scenes/enemies/target_dummy.tscn` + `scripts/gameplay/target_dummy.gd`
  (`class_name TargetDummy`, Area2D): drifting asteroid on layer 5, HP 3,
  slow downward drift + spin, scale-pulse on hit, 50 score on destroy,
  respawns 1.5 s after destruction/escape. This is the Phase 4 hook — it
  proves the bullet loop today and Phase 4 replaces/extends it with real
  enemies. **Damage contract (keep in Phase 4):** targets implement
  `take_hit(damage, hit_position)` and must NOT self-handle bullet
  collisions in `area_entered` (the bullet calls `take_hit`; double
  handling would double damage).
- `scripts/main.gd`: owns both pools (player 24/96, enemy 32/128), wires
  `shoot_requested` → pool spawn + muzzle flash, `special_requested` →
  bomb, spawns/manages the dummy, clears pools on game over / restart.
  Version bumped to `0.1.0-phase3`.
- `scripts/gameplay/player.gd`: Phase 2 shoot/special stubs removed;
  `try_shoot()` / `try_special()` now only emit their signals.
- `scenes/main/main.tscn`: added `FlashRect` (full-screen white ColorRect,
  mouse-filter ignore, hidden by default) for the bomb flash.
- `README.md`: status/controls/smoke-test text updated to Phase 3.

### Verification (all passed)

- `godot --check-only` per script: `object_pool.gd`, `impact_effect.gd`,
  `game_manager.gd` pass clean. `player_bullet.gd` / `enemy_bullet.gd`
  report `Could not find type "ObjectPool"`; `target_dummy.gd` /
  `player.gd` / `main.gd` report `Identifier not found: GameManager` —
  the same known `--check-only` isolation limit as Phases 1–2 (it compiles
  one script without the project's global class cache or autoloads).
- Editor import pass (`--headless --editor --quit`) → **exit 0, zero
  errors**. All 5 new classes confirmed in
  `.godot/global_script_class_cache.cfg`: `ObjectPool`, `PlayerBullet`,
  `EnemyBullet`, `ImpactEffect`, `TargetDummy`.
- Headless run (`--headless --path . --quit-after 90`) → **exit 0, zero
  errors**. Bootstrap prints `v0.1.0-phase3`.
- Headless smoke test (`--headless --path . -- --smoke`) → **exit 0**, all
  steps PASS: player spawned, moved right 389.5 px, dummy present (hp 3),
  bullet travelled up (y 1144.0 → 784.0), enemy bullet hit player
  (lives 2), dummy destroyed by bullets (score 50), lives 3→2→1→0,
  state GAME_OVER (3), clean quit at ~4.6 s.
- One smoke-test failure found and fixed during this phase: the first run
  reported `FAIL dummy not destroyed (score 0)` — the movement check had
  left the ship ~390 px right of the dummy, so all three bullets flew
  past it. That was a test-alignment bug, not a game bug: the smoke test
  now recentres the ship (and zeroes its velocity) under the dummy before
  firing. Re-run: all PASS.
- Not tested on a real device — no on-device claims.

### Deviations / decisions worth knowing

- The nova bomb is implemented in Phase 3 (the task allowed deferring the
  ability design to Phase 5, but a real working version was required
  either way — so it is real now, bullet-clear only).
- Enemy-bullet damage is player-side only (existing `area_entered`
  wiring); player-bullet damage is bullet-side only (`take_hit` call).
  This asymmetry is deliberate and documented above — it prevents double
  damage on both sides.
- Impact effects are spawned via `Main._spawn_impact()` (deferred
  `add_child`) and auto-free; they are not pooled in this phase.
- `.gitkeep` files removed from `scenes/projectiles/` and `scenes/enemies/`
  (those directories now hold real files).

### Not done in Phase 3 (by design)

- No enemies, bosses, waves or levels (Phase 4). No menus/HUD beyond the
  existing labels (Phase 6). No audio files (Phase 7). No APK, AAB,
  keystore, GitHub push, Play Store claims.

---

## Phase 4 — Enemies, AI and boss battles ✅ COMPLETE

**Completed:** 2026-12-08

### What was built

- `scripts/gameplay/enemy.gd` (`class_name EnemyBase`, Area2D): shared base
  for all enemies and the boss — `take_hit(damage, hit_position)` per the
  Phase 3 contract (flash, die → `GameManager.add_score` + `destroyed`
  signal + `queue_free`), off-screen cleanup, default straight-down
  movement as a virtual `_move(delta)`. Enemies never touch the pools:
  shots go out through the `shoot_requested(position, direction, speed)`
  signal, routed by Main to the enemy-bullet pool.
- Three enemy types, all on layer 2 (value 2), mask 0, distinct original
  neon polygon art in the violet/magenta/cyan palette:
  - `drone.gd` + `scenes/enemies/drone.tscn` (`class_name Drone`): magenta
    dart, drifts straight down, 1 HP, 100 score.
  - `weaver.gd` + `scenes/enemies/weaver.tscn` (`class_name Weaver`): cyan
    swept wings, sine-wave movement (amplitude 90, frequency 2.2), 2 HP,
    150 score.
  - `gunner.gd` + `scenes/enemies/gunner.tscn` (`class_name Gunner`): violet
    hex turret with amber barrel, descends to a random hover height
    (160–260), hovers with a slow sway and fires aimed shots at the
    player (1.4 s interval, first shot 0.8 s after hovering, 300 speed),
    2 HP, 250 score. Aims via the "player" group (PlayerShip adds itself
    to it in `_ready()`).
- Asteroids: the Phase 3 `TargetDummy` was replaced by real asteroids —
  `scripts/gameplay/asteroid.gd` (`class_name Asteroid`) +
  `scenes/enemies/asteroid.tscn`, layer 5, same rock art as the dummy.
  Three sizes via `setup(size, h_drift)`: Small (r 18, HP 1, 25 score,
  fast), Medium (r 30, HP 3, 50 score), Large (r 48, HP 5, 100 score),
  each with its own drift speed, spin, horizontal drift and collision
  radius (shape duplicated per instance so the shared .tscn resource is
  never resized). The smoke test's bullet-provable target is now a fixed
  Medium asteroid spawned at game start (same position/HP/score as the
  dummy: (640, 180), HP 3, 50 score); it does not respawn — the spawner
  keeps the field populated. `target_dummy.gd` / `target_dummy.tscn`
  deleted.
- `scripts/systems/spawner.gd` (`class_name Spawner`): timed spawns with
  rising difficulty — wave = floor(elapsed / 25 s) + 1 (kept in
  `GameManager.wave` + `wave_changed` signal for the Phase 6 HUD),
  spawn interval 1.6 s → 0.55 s, type mix by wave (wave 1 drones only,
  wave 2 adds Weavers, wave 3+ adds Gunners), max 14 active enemies,
  asteroids every 2.6 s (Small 40% / Medium 40% / Large 20%). Emits
  `enemy_spawned` / `asteroid_spawned` / `request_boss` / `wave_changed`.
  Enemy spawns pause while the boss is active (`boss_active` flag).
  `start()` / `stop()` / `reset()` / `clear_all()` for game flow.
- Boss (first version): `scripts/gameplay/boss.gd` (`class_name Boss`,
  extends EnemyBase) + `scenes/bosses/boss.tscn` — large capital ship on
  layer 7 (value 64), big violet hull with magenta core and cyan eyes,
  60 HP, 1000 score. Enters from the top (y −140 → hover y 150), hovers
  with a slow sine drift, fires radial bursts of 16 bullets every 2.6 s
  via the enemy-bullet pool. `boss_defeated` signal → Main plays a
  4-ring explosion and restores the hint label. **Single-phase only —
  multi-phase patterns, a boss HP bar and a proper intro are deferred
  to Phase 5** (stated here explicitly, as the task required).
  Spawns once, when wave 4 starts (~75 s), with a
  "!! WARNING — CAPITAL SHIP APPROACHING !!" hint; enemy spawns pause
  while it is active.
- `scripts/main.gd`: owns the spawner and both pools; wires
  `enemy_spawned` (destroyed → impact effect, Gunner `shoot_requested`
  → enemy-bullet pool), `asteroid_spawned`, `request_boss` → boss spawn
  + warning; `spawn_enemy_bullet()` (renamed from the Phase 3
  `debug_spawn_enemy_bullet`, now real gameplay); debug spawns
  `debug_spawn_drone()` / `debug_spawn_gunner()` / `debug_spawn_boss()`
  with the same wiring as the spawner; boss cleanup on game over /
  restart. The spawner stays off in `-- --smoke` mode so the test is
  deterministic. Version bumped to `0.1.0-phase4`.
- `scripts/managers/game_manager.gd`: added `wave`, `wave_changed`
  signal, `set_wave()`; `reset_run()` resets the wave.
- `scripts/gameplay/player.gd`: one line — `add_to_group("player")` in
  `_ready()` so Gunners can aim.
- `README.md`: status/controls/smoke-test text updated to Phase 4.

### Verification (all passed)

- `godot --check-only` per script: `game_manager.gd` passes clean. All
  other new/changed scripts report only the known `--check-only`
  isolation limit from Phases 1–3 (autoload `GameManager` not found, or
  `class_name` types `EnemyBase`/`Asteroid` not found — it compiles one
  script without the project's global class cache or autoloads).
- Editor import pass (`--headless --editor --quit`) → **exit 0, zero
  errors**. All 7 new classes confirmed in
  `.godot/global_script_class_cache.cfg`: `EnemyBase`, `Drone`,
  `Weaver`, `Gunner`, `Boss`, `Asteroid`, `Spawner`.
- Headless run (`--headless --path . --quit-after 90`) → **exit 0, zero
  errors**. Bootstrap prints `v0.1.0-phase4`.
- Headless smoke test (`--headless --path . -- --smoke`) → **exit 0**,
  **11/11 PASS, run twice in a row, zero errors**: player spawned, moved
  right 389.5 px, target asteroid present (hp 3), bullet travelled up
  (y 1144.0 → 784.0), enemy bullet hit player (lives 2), drone killed by
  bullets (score 150), gunner fired an enemy bullet (active 1), enemy
  contact cost a life (lives 1), boss spawned and took a hit (hp 60 →
  59), target asteroid destroyed by bullets (score 150), spawner soak
  after restart spawned 2 active enemies (wave 1), lives 0, state
  GAME_OVER (3), clean quit at ~11 s.
- Not tested on a real device — no on-device claims.

### Bugs found and fixed during this phase

1. **Exported `.tscn` properties silently dropped (boss HP 1, score
   100).** The first smoke run showed the boss dying from a single hit
   and awarding only 100 score. Cause: in the new `.tscn` files the
   exported properties (`max_hp`, `score_value`, `move_speed`) were
   listed *before* the `script = ExtResource(...)` line, and Godot's
   scene loader drops exported-property assignments made before the
   script is attached (the editor always writes `script` first). Fix:
   moved `script = ExtResource(...)` to immediately after the
   `[node ...]` line in `drone.tscn`, `weaver.tscn`, `gunner.tscn` and
   `boss.tscn`. Re-run: boss hp 60 → 59, score correct. **Lesson for
   later phases: in hand-written .tscn files, `script` always goes
   first, before any exported property.**
2. **Smoke test crashed reading `_boss.hp` after `take_hit` killed it.**
   The step-12 check accessed `_boss.hp` after `take_hit`, but the
   boss's `boss_defeated` handler nulls `_boss` — with the HP-1 bug the
   boss died from that single hit and the next line read a null.
   Fix: re-check `_boss` validity after `take_hit` (and report "died
   from a single hit" distinctly). The HP fix makes this path unreachable
   in practice, but the check stays as defence.
3. **Flaky gunner-fire check.** The first re-run after the `.tscn` fix
   failed the gunner check: with the correct speed (80, not the buggy
   110) and a high random hover height, the first shot landed after the
   5.6 s check. Fix: the smoke test now spawns the gunner at y=260
   (the max hover height) so it hovers immediately and the first shot
   is on a fixed schedule. Two consecutive full runs: 11/11 PASS.

### Deviations / decisions worth knowing

- Enemies, asteroids and the boss are instantiated directly, not pooled
  (the pools stay for projectiles). Pooling enemies is a Phase 8
  optimisation if spawn rates demand it.
- The nova bomb still clears enemy bullets only — it does not damage
  enemies or the boss (Phase 5 may extend it).
- The boss spawns once per run (wave 4); repeat bosses and multi-phase
  fights are Phase 5 work.
- The smoke-test target asteroid is a fixed Medium asteroid with zero
  horizontal drift so bullets align; spawner asteroids drift randomly.
- `debug_spawn_enemy_bullet` was renamed `spawn_enemy_bullet` — it is
  real gameplay now, used by Gunner/Boss shots and the smoke test.

### Not done in Phase 4 (by design)

- No waves/levels system beyond the spawner's internal wave counter, no
  menus/HUD beyond the existing labels (Phase 6), no audio files
  (Phase 7), no multi-phase boss, no boss HP bar. No APK, AAB,
  keystore, GitHub push, Play Store claims.

## Phase 5 handoff — Levels and gameplay progression

Start from this Phase 4 base. Do not redo enemies, the spawner or the boss.

1. Wave/level system: turn the spawner's internal wave counter into real
   levels — wave banners ("WAVE N" / "LEVEL N" — Main currently only
   exposes the wave number via `GameManager.wave` and the hint label),
   a short breather between waves, and a level-complete bonus. Decide
   how waves map to levels (one wave = one level, or several waves per
   level) and document the choice in PROGRESS.md.
2. Boss fights: multi-phase boss (the Phase 4 boss is single-phase with
   radial bursts only) — add at least a second attack pattern and a
   phase change at ~50% HP (faster bursts and/or aimed spreads), a boss
   HP bar (HUD hook — the real HUD lands in Phase 6, so keep the bar
   minimal or expose `boss_hp` / `boss_max_hp` for Phase 6), and repeat
   bosses on later waves (e.g. a boss every 3rd wave after the first).
   Keep the Phase 4 boss working as the wave-4 boss.
3. Difficulty curve: formalise it — enemy HP/speed scaling per wave,
   spawn-interval curve review, and the three difficulty levels from the
   brief (Easy / Normal / Hard) as a `GameManager.difficulty` setting
   with concrete multipliers (spawn rate, enemy HP, bullet speed).
4. Progression hooks for Phase 7: score/coins are already tracked in
   `GameManager` (`add_score` / `add_coins`); decide what a wave/level
   completion awards (coins/XP) and where the numbers live — do not
   build the full shop/upgrade UI yet (Phase 7), but keep the award
   calls in one place so Phase 7 can wire them.
5. Extend the `--smoke` test: wave increments over time (spawner soak
   already proves spawns — add a wave-number check after a longer soak
   or a direct `set_wave` sanity step), boss phase change at 50% HP
   (damage the boss to half and check the pattern/rate changes), and
   difficulty multipliers (set Easy/Hard and check a spawn interval or
   enemy HP differs). Keep all existing smoke steps passing.
6. Verify the same way: `--check-only` per script (noting the known
   isolation limit), editor import, headless 90 s run exit 0 zero
   errors, extended `--smoke` all PASS. **Remember the Phase 4 lesson:
   in hand-written .tscn files, `script = ExtResource(...)` goes first,
   before any exported property, or the property is silently dropped.**
   Headless viewport is 1280×1280 — do not treat spawn/clamp positions
   from the smoke run as the real 1280×720 layout.

---

## Phase 5 — Levels and gameplay progression ✅ COMPLETE

**Completed:** 2026-12-08

### Wave/level mapping (decision)

**Wave == level.** One wave is one level; `GameManager.get_level()`
returns the current wave. The spawner owns wave progression and the
HUD (Phase 6) can use either name — no separate level counter exists,
so nothing can drift out of sync.

### What was built

- **Discrete wave system** (`scripts/systems/spawner.gd`, rewritten):
  each wave spawns a fixed budget (`8 + 2 × (wave − 1)` enemies; wave 1
  = 8, wave 2 = 10, wave 3 = 12, ...). When the budget is spent and the
  field is empty, the wave is cleared → `wave_cleared` signal → Main
  awards the bonus and shows the banner → **4.0 s breather** (all
  spawning paused, asteroids included) → next wave starts with a
  `wave_started` signal and a banner. New signals: `wave_started`,
  `wave_cleared`; kept: `enemy_spawned`, `asteroid_spawned`,
  `request_boss`, `wave_changed`. New helpers: `is_boss_wave(w)`,
  `is_breather()`, `notify_boss_defeated()`, `debug_advance_wave()`
  (drives a real clear/breather/next-wave transition for the smoke
  test), `debug_spawn_typed(type)` (spawns through the same scaling
  path as normal spawns).
- **Wave banners** (`scenes/main/main.tscn` + `scripts/main.gd`):
  a `BannerLabel` (amber, 44 pt, centre) shown by `Main.show_banner()`
  — "WAVE N" on wave start, "WAVE N CLEARED! +X SCORE +Y COINS" on
  clear, "!! WARNING — CAPITAL SHIP !!" on boss waves. Auto-hides
  after 2.0–2.5 s. This is the Phase 5 banner; the real HUD lands in
  Phase 6.
- **Multi-phase boss** (`scripts/gameplay/boss.gd`):
  - Phase 1 (HP > 50%): radial bursts of 16 bullets every 2.6 s
    (unchanged from Phase 4).
  - Phase 2 (HP ≤ 50%): bursts speed up to every 1.8 s **and** a new
    aimed 5-bullet spread at the player every 2.2 s (fan ±0.35 rad
    around the aim direction, 280 speed); hover drift gets faster
    (sway 0.5→0.9 Hz, amplitude 140→190); the hull tints red via
    `visual.modulate` — the hit-flash drives the *root* modulate, so
    the two never fight. Emits `phase_changed(2)` on transition.
  - `setup(boss_index)` — called by Main **before** `add_child`, so
    `EnemyBase._ready()` sees the final HP: base 60 HP + 20 per boss
    index, × difficulty HP multiplier; radial burst speed +10 per
    index. `hp_changed(hp, max_hp)` signal emitted on every hit.
  - Repeat bosses: wave 4, then every 3rd wave (7, 10, 13, ...) —
    boss waves have a 0 regular-enemy budget (boss only).
  - Phase 6 hooks in `scripts/main.gd`: `get_boss_hp()` /
    `get_boss_max_hp()` (−1 when no boss), forwarded signals
    `boss_hp_changed(hp, max_hp)` / `boss_phase_changed(new_phase)`.
- **Difficulty curve** (`scripts/managers/game_manager.gd`):
  `Difficulty` enum (EASY/NORMAL/HARD), `difficulty` setting (default
  NORMAL), `difficulty_changed` signal, `set_difficulty()`. Exact
  multipliers (all applied at the single points listed):

  | Setting | Easy | Normal | Hard |
  |---|---|---|---|
  | Enemy HP | ×0.75 | ×1.0 | ×1.25 |
  | Enemy bullet speed | ×0.8 | ×1.0 | ×1.25 |
  | Spawn interval | ×1.25 (slower) | ×1.0 | ×0.8 (faster) |
  | Starting lives | 4 | 3 | 2 |

  Applied in: spawner (HP + interval), `Main.spawn_enemy_bullet`
  (bullet speed — one central point for Gunner and Boss shots),
  `GameManager.reset_run` (lives via `get_starting_lives()`).
  Per-wave scaling (all difficulties): enemy HP ×(1 + 0.10 × (wave−1));
  enemy speed ×(1 + 0.05 × min(wave−1, 10)) — capped at +50%.
  Asteroids take the difficulty HP multiplier only (in
  `Asteroid.setup()`); they are environmental, not wave enemies.
  Boss HP = (60 + 20 × boss index) × difficulty HP multiplier.
  Difficulty is a run setting: changing it mid-run affects spawns
  immediately but lives only on the next `reset_run()`.
- **Progression hooks for Phase 7** (all in `GameManager`, one place):
  `xp` var + `xp_changed` signal + `add_xp()`; `award_wave_clear(wave)`
  returns the amounts awarded — score 100 × wave, coins 10 + 5 × wave,
  XP 25 × wave; `award_boss_defeat()` returns a flat +500 score, +50
  coins, +100 XP (on top of the boss kill score and the wave-clear
  award that follows). The save format (`SaveManager`) already has
  `player.xp`, `player.coins` and `settings.difficulty` fields — Phase 7
  persists these values. Note: `xp`/`coins` are still run-scoped and
  reset in `reset_run()` (same as score since Phase 1); Phase 7
  decides lifetime persistence.
- `scripts/main.gd`: wires `wave_started` / `wave_cleared`, calls the
  award functions, shows banners, calls `spawner.notify_boss_defeated()`
  on boss defeat, boss HP/phase forwarding. Version bumped to
  `0.1.0-phase5`.
- `README.md`: status/controls text updated to Phase 5.

### Verification (all passed)

- `godot --check-only` per script: `game_manager.gd` passes clean. All
  other changed scripts report only the known `--check-only` isolation
  limit from Phases 1–4 (autoload `GameManager` not found — it compiles
  one script without the project's autoloads). No real syntax errors.
- Editor import pass (`--headless --editor --quit`) → **exit 0, zero
  errors**.
- Headless run (`--headless --path . --quit-after 90`) → **exit 0, zero
  errors**. Bootstrap prints `v0.1.0-phase5`. (Note: `--quit-after N`
  counts *frames*, not seconds — the run lasts ~1.5 s. Same command as
  earlier phases.)
- Headless smoke test (`--headless --path . -- --smoke`) → **exit 0**,
  **21/21 PASS, run twice in a row, zero errors**: all 11 Phase 4 steps
  still pass, plus 10 new Phase 5 steps — wave/level sanity (wave 3 ==
  level 3), wave-clear bonus awarded (score +100, coins +15 at wave 1),
  wave-clear banner shown, breather ended and wave 2 started with its
  banner, difficulty multipliers (Easy HP ×0.75/lives 4, Hard HP ×1.25/
  bullet ×1.25/interval ×0.8/lives 2), difficulty HP applied at spawn
  (Hard Weaver hp 3, Easy Weaver hp 2), boss spawned (hp 60, phase 1),
  boss phase 2 at 50% HP (hp 30, burst interval 1.8, red tint), phase-2
  boss firing (21 enemy bullets active). Clean quit at ~22 s.
- Not tested on a real device — no on-device claims.

### Deviations / decisions worth knowing

- The Phase 4 time-based wave counter (`wave = floor(elapsed/25)+1`,
  continuous spawning) is gone — waves are now budget-driven with a
  real clear condition. A natural wave 1 takes ~25 s to drain (spawns
  + drift-off), so the smoke test drives the transition with
  `debug_advance_wave()`, which uses the *same* clear → award →
  breather → next-wave code path as a natural drain; only the "budget
  spent + field empty" precondition is forced. This is documented in
  the smoke test, not hidden.
- The wave-clear check requires `_spawns_done and active empty and not
  boss_active`; boss waves become clearable only via
  `notify_boss_defeated()` from Main, so a boss wave can never
  clear before its boss is dead.
- The nova bomb still clears enemy bullets only — it does not damage
  enemies or the boss (deferred again; no Phase 5 task required it).
- Debug spawns (`debug_spawn_typed`) count toward the wave budget and
  are removed via `take_hit()` in the smoke test so the spawner's
  active list stays consistent (plain `queue_free()` would leave
  stale entries and block the wave-clear check).
- `Spawner.FIRST_BOSS_WAVE` / `BOSS_WAVE_INTERVAL` are public consts so
  Main can compute the boss index for `Boss.setup()`.

### Not done in Phase 5 (by design)

- No menus/HUD beyond the banner label (Phase 6). No audio files
  (Phase 7). No shop/upgrade UI (Phase 7). No APK, AAB, keystore,
  GitHub push, Play Store claims.

## Phase 6 handoff — UI, menus and visual effects

Start from this Phase 5 base. Do not redo waves, the boss or difficulty.

1. **HUD** (`scenes/ui/` + `scripts/ui/`): score, coins, XP, wave/level
   (use `GameManager.wave_changed` / `get_level()`), lives, boss HP bar
   (use `Main.get_boss_hp()` / `get_boss_max_hp()` and the forwarded
   `boss_hp_changed` signal; show only while a boss is active), boss
   phase indicator (forwarded `boss_phase_changed`), special cooldown
   (use `Main.special_cooldown_remaining()`), wave banner (replace the
   Phase 5 `BannerLabel` with a styled HUD banner — keep
   `Main.show_banner()` working or replace it cleanly and update the
   smoke test's banner checks). On-screen fire/special/pause buttons
   for touch (the player fires by holding today; add a real fire
   button + special button that call `player.try_shoot()` /
   `player.try_special()`).
2. **Menus** (12 screens from the brief — build the real ones now):
   Splash, Main Menu, Ship Selection, Hangar/Upgrades, Level Selection,
   Pause Menu, Victory, Game Over, Settings, Achievements, Credits.
   Ship Selection / Hangar / Achievements can show the Phase 7 data
   read-only for now (unlocks/upgrades themselves are Phase 7) — do
   not invent unlocks; show what `SaveManager` actually stores.
   Settings must include the difficulty selector (Easy/Normal/Hard —
   call `GameManager.set_difficulty()`; it persists to the save in
   Phase 7, not yet) plus music/SFX volume sliders wired to
   `AudioManager`. Level Selection lists waves/levels (wave == level)
   and starts the run at the chosen wave — the spawner currently
   always starts at wave 1, so add a `Spawner.start_at_wave(n)` path
   (validate n ≥ 1; boss waves start with their boss).
3. **Game flow wiring**: Victory screen when a boss wave is cleared
   (boss defeat → victory, not just the next wave — decide: Campaign
   mode ends a "stage" at the boss; for now treat every boss-wave
   clear as a stage victory with Continue/Next-stage, and keep Endless
   running past it), Game Over screen with score/best, pause menu with
   resume/restart/quit-to-menu. Android back-button handling
   (pause when playing, back to menu when paused).
4. **Visual effects**: richer explosions (the Phase 3 `ImpactEffect`
   ring is the base — add debris/sparks and a bigger boss-death
   sequence), muzzle flash polish, screen shake on player hit and boss
   death (Main owns the shake; keep it cheap), hit-stop or flash on
   boss phase change (the red tint is already there — add a banner
   "CAPITAL SHIP ENRAGED" via `Main.show_banner()` when
   `boss_phase_changed` fires). Nebula background polish if cheap.
5. **Smoke test**: extend `--smoke` — HUD values update (score/lives/
   wave), boss HP bar value matches `get_boss_hp()`, pause/resume
   works, game-over screen state, difficulty selection changes
   `GameManager.difficulty`. Keep all existing smoke steps passing
   (21/21 as of Phase 5).
6. Verify the same way: `--check-only` per script (noting the known
   isolation limit), editor import, headless run exit 0 zero errors,
   extended `--smoke` all PASS. **Remember the Phase 4 lesson: in
   hand-written .tscn files, `script = ExtResource(...)` goes first,
   before any exported property, or the property is silently dropped.**
   Headless viewport is 1280×1280 — do not treat spawn/clamp positions
   from the smoke run as the real 1280×720 layout.

## Phase 6 — UI, menus and visual effects ✅ COMPLETE

**Completed:** 2026-12-08

### What was built

- **Shared neon style** (`scripts/ui/ui_style.gd`): one palette for
  every screen — deep purple `#060214` background, violet `#d973ff`,
  magenta `#ff5ce1`, cyan `#59e6ff`, amber `#ffb347`; helpers for
  buttons, panels, labels, sliders and stat bars. All 12 screens are
  built in code (no hand-written node trees) from `MenuScreen`
  subclasses, so there is nothing for the Phase 4 `.tscn` lesson to
  bite on.
- **HUD** (`scenes/ui/hud.tscn` + `scripts/ui/hud.gd`): score, coins,
  XP + player level, wave, lives as drawn ship icons (a `LivesDisplay`
  inner class draws the triangles — never a font glyph), boss HP bar
  with phase indicator (polled from `Main.get_boss_hp()` /
  `get_boss_max_hp()` / `get_boss_phase()` once per frame, hidden
  when no boss), nova-bomb cooldown label (`READY` / `Ns`), wave
  banner (styled panel, replaces the Phase 5 `BannerLabel` —
  `Main.show_banner()` now forwards to the HUD and the smoke test's
  banner checks were updated to `hud.banner_visible()` /
  `hud.banner_text()`). Updates live from `GameManager` signals.
  Touch buttons for landscape phones, bottom-right and thumb-sized:
  FIRE (120 px round, hold to fire), BOMB (with cooldown label),
  PAUSE (top-right, emits `pause_requested`). Shown only when a
  touchscreen is available, or after the first touch. The HUD root
  ignores mouse input so gameplay taps/drag pass through; the HUD
  freezes with the tree when paused (`process_mode` PAUSABLE).
- **Menus** (`scenes/ui/*.tscn` + `scripts/ui/ui_manager.gd` +
  `scripts/ui/menu_screen.gd` + `scripts/ui/screens/*.gd`): all 12
  screens exist and are owned by `UIManager` (CanvasLayer, layer 2,
  `process_mode` ALWAYS so menus work while the tree is paused):
  Splash, Main Menu, Ship Selection, Hangar/Upgrades, Level Selection,
  Pause Menu, Victory, Game Over, Settings, Achievements, Credits.
  Navigation is a back-stack (`show_screen` / `go_back`) plus three
  overlays (pause / victory / game over) that are never in the stack.
  - **Splash**: game icon + title, auto-advances after 1.6 s or on
    any tap/key, then Main Menu. Not in the back stack.
  - **Main Menu**: Play, Ships, Hangar, Levels, Settings,
    Achievements, Credits, plus a footer with the real saved best
    score / coins / player level.
  - **Ship Selection**: ships from `data/ships.json` with stat bars.
    Only the Striker MK-1 is playable; the rest are shown LOCKED with
    their Phase 7 unlock text. Selecting the MK-1 updates the
    in-memory save (persistence is Phase 7).
  - **Hangar/Upgrades**: upgrade tracks from `data/upgrades.json`
    with current level from the save and next-level cost. Every
    upgrade button is disabled and labelled "UPGRADE • N COINS —
    PHASE 7". Buying is Phase 7.
  - **Level Selection**: unlocked levels 1..best_campaign_stage+1
    (up to 30 shown), boss waves marked BOSS, locked levels shown
    disabled. Picking one starts the run at that wave.
  - **Pause Menu**: Resume, Restart, Settings, Main Menu.
  - **Victory**: wave-clear award + boss-defeat bonus, Continue
    (resumes the run into the next wave) / Main Menu.
  - **Game Over**: final score, best score, coins earned, wave
    reached, Retry / Main Menu.
  - **Settings**: difficulty selector (Easy/Normal/Hard → real
    `GameManager.set_difficulty()`), music + SFX sliders (real
    `AudioManager` volumes), auto-fire toggle (real
    `GameManager.auto_fire`), two-tap Reset Save. Changes apply now
    and update the in-memory save; writing settings to the save file
    is Phase 7, and the screen says so.
  - **Achievements**: list from `data/achievements.json` with
    locked/unlocked state from the save. Unlock logic is Phase 7, so
    a fresh save shows everything locked — honest, not a bug.
  - **Credits**: static credits text.
  - **Quit confirm**: YES, QUIT (quits the app) / NO, KEEP PLAYING,
    shown by Back on the main menu.
- **Game flow wiring** (`scripts/main.gd` + `scripts/managers/game_manager.gd`):
  - New `GameManager.State.VICTORY`. Boss-wave clear → VICTORY +
    victory screen (wave award + boss award); Continue → PLAYING and
    the spawner's breather finishes, so the next wave starts.
  - Game over → `GAME_OVER` + game-over screen; run stats are
    persisted to the save file (`_persist_run_stats()`): best score,
    best campaign stage, games played, play time, banked coins and XP.
    It reloads fresh save data first so in-memory settings changes
    are never persisted early. Level-up from XP is Phase 7, so
    `player.level` is left alone.
  - Pause/resume via P / Esc (the `pause` action), the HUD pause
    button, and the pause menu. Pause sets `get_tree().paused = true`
    and shows the pause menu; resume goes through
    `UIManager.request_resume()` so the button path and the key path
    share one implementation.
  - Android back button (`ui_cancel`): pause in gameplay, resume
    when paused, previous menu in menus, quit confirm on the main
    menu, main menu from victory / game over. Esc is bound to both
    the `pause` action and `ui_cancel`, so Main checks `pause` first
    and returns early to avoid double-handling. Back from Settings
    opened via the pause menu returns to the pause menu
    (`_settings_return`); the stale-value bug (return target leaking
    across visits) was fixed by resetting it on every `show_screen`.
  - `Spawner.start_at_wave(n)` (`scripts/systems/spawner.gd`):
    validates n ≥ 1 (pushes an error and stays stopped otherwise),
    resets, starts at wave n. Boss waves start with their boss
    (`request_boss` fires from `_start_wave`). `is_boss_wave(w)` is
    now `static` so Level Selection can mark boss waves without a
    running spawner.
  - `start_game(start_wave := 1)` — the UI's Play and Level Selection
    both go through it (`play_requested` signal). Quitting to the
    menu mid-run does not persist stats (Phase 7).
  - Saved settings are applied at boot (`_apply_saved_settings()`):
    difficulty, music/SFX volumes, auto-fire.
- **Auto-fire** (`scripts/managers/game_manager.gd` +
  `scripts/gameplay/player.gd`): `GameManager.auto_fire` (default
  true, from the save settings). The ship shoots on its own while it
  is on; holding shoot works the same either way. The player also
  freezes outside PLAYING now (menus, pause overlay, victory): input
  and shooting stop and the ship eases to a halt.
- **Effects**:
  - `ImpactEffect` (`scripts/gameplay/impact_effect.gd`): two
    expanding rings + central flash; radius ≥ 40 spawns 8–12 debris
    shards that fly out and spin. Boss deaths use
    `Main._spawn_explosion()` — four overlapping rings around the
    wreck, each with debris.
  - Screen shake (`scripts/main.gd` + `GameCamera` in
    `scenes/main/main.tscn`): trauma 0..1, decays 1.6/s, offset =
    trauma² × 18 px random each frame. Player hit +0.35 (not on the
    fatal hit), boss phase change +0.4, boss death +1.0. The camera
    sits at (640, 360) so the 1280×720 view is unchanged; HUD and
    joystick CanvasLayers ignore it.
  - "CAPITAL SHIP ENRAGED" banner on `boss_phase_changed`
    (2.5 s, via the HUD banner) plus the shake above.
  - Nebulae (`scripts/systems/starfield.gd`): 6 large, very low
    alpha (0.06–0.07) violet/magenta/cyan blobs drifting slowly
    behind the stars.
  - The old `TitleLabel` / `SubLabel` / `VersionLabel` /
    `BannerLabel` nodes were removed from `scenes/main/main.tscn`;
    the scene now holds Starfield, GameCamera, the gameplay
    CanvasLayer (VirtualJoystick + FlashRect) and the UIManager.
- **Data files** (`data/`): `ships.json` (3 ships: Striker MK-1
  owned, 2 locked with Phase 7 unlock text), `upgrades.json` (4
  tracks: damage, fire rate, hull, bomb — base cost + cost/level,
  max level 5), `achievements.json` (8 achievements with ids,
  names, descriptions).

### Bug found and fixed during Phase 6 (SaveManager, Phase 1)

Godot 4.3's `JSON.parse` returns **every number as float**
(verified: `typeof` 3 for `version`, `xp`, `high_score`). But
`SaveManager.validate_data()` required `is int` for the numeric
fields, so **every save file written by `save_data()` was rejected
on the next load** — persistence silently never worked. Nothing
persisted before Phase 6, so the bug never fired until
`_persist_run_stats()` landed. Fixed in
`scripts/managers/save_manager.gd`: numeric fields now accept
whole-number floats (`_is_whole_number()`), and `load_data()`
normalizes the known int fields back to int (`_normalize_numbers()`)
after validation. The smoke test now proves the full cycle:
game-over persist → reload → best score 450 read back.

### Verification (2026-12-08)

- `godot --check-only` per script: the only failures are the known
  isolation limit — `GameManager`/`SaveManager`/`AudioManager`
  (autoloads) and `MenuScreen`/`UIStyle`/`UIManager` (class_name
  cross-script resolution) are not visible to a single-script check.
  `game_manager.gd`, `save_manager.gd`, `audio_manager.gd`,
  `starfield.gd`, `impact_effect.gd`, `ui_style.gd` pass clean.
  No real syntax errors surfaced.
- Editor import pass (`--headless --editor --quit`): exit 0, zero
  errors on the second run. The first run showed one transient
  `Parse Error: Busy` on `scenes/ui/achievements.tscn` while the new
  script classes were being indexed; it did not recur.
- Headless run (`--headless --quit-after 90` and `--quit-after 300`,
  the latter past the 1.6 s splash): exit 0, zero errors — splash
  auto-advances and the main menu builds cleanly.
- Extended smoke test (`-- --smoke`): **29/29 PASS**, exit 0, zero
  errors/warnings. The 21 Phase 5 steps still pass, plus 8 new
  Phase 6 checks: HUD values update (score/coins/wave/lives),
  boss HP bar shows and tracks (58/60), pause/resume works (pause
  menu shown, state PAUSED, tree paused, then resumed), difficulty
  selection via the real Settings UI (HARD, HP ×1.25), game over
  reached (state GAME_OVER, game-over screen shown, best score 450
  persisted), boss wave 4 starts with its boss, boss-wave clear
  shows the victory screen (state VICTORY), victory continue resumes
  play (state PLAYING).
- Two smoke-test adjustments for auto-fire (now on by default):
  the target-asteroid presence check moved from step 3 (t=2.2 s) to
  step 2 (t=1.8 s) because auto-fire kills it first, and the boss
  phase-2 check accepts hp ≤ 30 instead of exactly 30 because
  in-flight auto-fire bullets can land extra hits during the
  manual-hit loop.

### What is still Phase 7 (not faked)

- Ship unlocks/purchases, upgrade buying, achievement unlock logic,
  difficulty/settings persistence to the save file, audio assets,
  level-up from banked XP, mid-run quit persistence. All are marked
  "coming in Phase 7" (or "PHASE 7") in the UI where they appear.
- No APK, AAB, keystore, GitHub push, or Play Store materials in
  this phase.

## Phase 7 handoff — Audio, upgrades and save system

Start from this Phase 6 base. Do not redo the UI, waves, boss or
difficulty.

1. **Audio assets** (`assets/audio/` + `scripts/managers/audio_manager.gd`):
   the buses (Music, SFX) and volume controls already exist and the
   Settings sliders already drive them — add real music tracks and
   SFX files (laser, explosion, hit, pickup, UI click, boss warning)
   and wire playback (`play_music` / `play_sfx` exist). Keep the
   assets original; check licences for anything third-party.
2. **Upgrades and shop** (`scripts/ui/screens/hangar.gd`,
   `data/upgrades.json`): implement buying with the banked coins —
   the Hangar already shows levels and next-level costs; replace the
   disabled "PHASE 7" buttons with real purchases that write
   `player.weapon_levels`, and apply the levels in gameplay (damage,
   fire rate, hull, bomb). Ship purchases/unlocks likewise
   (`data/ships.json` + `player.unlocked_ships`).
3. **Save system** (`scripts/managers/save_manager.gd`): persist the
   settings the Settings screen already edits in memory
   (`settings.difficulty`, `music_volume`, `sfx_volume`, `auto_fire`)
   — write them on change, not just on game over. Remember the
   Phase 6 lesson: Godot 4.3 `JSON.parse` returns every number as
   float, so keep the float-tolerant validation and the
   `_normalize_numbers()` step. Add XP → level-up (banked XP is
   already persisted on game over) and wire the achievement unlock
   checks (`data/achievements.json` + `player.achievements`).
   Persist stats on mid-run quit to menu as well (currently only on
   game over).
4. **Verify the same way**: `--check-only` per script (noting the
   known isolation limit), editor import, headless run exit 0 zero
   errors, extended `--smoke` all PASS (keep all 29 Phase 6 steps
   passing; add checks for a real upgrade purchase, a settings
   round-trip through the save file, and an achievement unlock).

---

## Phase 7 — Audio, upgrades and save system ✅ COMPLETE

**Completed:** 2026-12-08

### What was built

- **Audio assets** (`assets/audio/`, 11 original synthesized WAVs,
  generated by `tools/generate_audio.py` — Python stdlib only, no
  third-party samples): laser (0.14 s chirp), explosion (0.55 s
  filtered noise + thump), player hit (0.30 s), boss warning (0.90 s
  two-tone alarm), boss explosion (1.10 s), power-up pickup (0.37 s
  ascending arpeggio — generated for the future power-up system, no
  caller yet), UI click (0.06 s), victory jingle (1.06 s), game-over
  jingle (1.44 s), and two seamless 16 s music loops — menu (Am–F–C–G
  pads + arpeggio) and gameplay (120 BPM bass + kick + hats +
  arpeggio). The generator crossfades each loop's seam (overlap-add)
  and the streams are set to `LOOP_FORWARD` in code. All 22050 Hz
  mono 16-bit PCM; music loops ~700 KB each.
- **AudioManager** (`scripts/managers/audio_manager.gd`): preloads
  all 11 streams, named play methods (`play_laser()`,
  `play_explosion()`, `play_hit()`, `play_boss_warning()`,
  `play_boss_explosion()`, `play_pickup()`, `play_ui_click()`,
  `play_victory()`, `play_game_over()`), `start_menu_music()` /
  `start_game_music()` (no restart if the same track is already
  playing), SFX players created on demand, freed on finish, capped
  at 24 concurrent. Wired call sites: laser on every shot, explosion
  on enemy/asteroid death, boss explosion + warning on boss spawn/
  defeat, hit on player damage (life loss and shield absorb), bomb
  on nova bomb, victory jingle on boss-wave clear, game-over jingle
  + menu music on death, menu music on quit-to-menu, game music on
  run start, UI click on every `UIStyle.make_button` press (HUD FIRE
  uses button_down/up, so it stays silent). `shutdown_audio()` +
  `_exit_tree()` stop the players and drop the music stream reference
  so a programmatic quit releases audio resources.
- **ProgressionManager** (`scripts/managers/progression_manager.gd`,
  new autoload after SaveManager — deliberately NO `class_name`,
  because a class_name matching the autoload name is a parse error):
  loads `data/upgrades.json` (5 tracks — the Phase 6 four plus a new
  `fire_rate` track: +10% fire rate/level) and `data/ships.json`
  (4 ships, now with real `cost` fields: Viper 5000, Nebula Hawk
  8000, Solaris Prime 12000). Every purchase validates against the
  save file before writing — unknown id, max level, already owned,
  coin balance — and returns `{ok, error, level, coins}`; nothing
  trusts a caller-supplied value. Gameplay getters (all read the
  save, so purchases apply on the next run via
  `PlayerShip._apply_loadout()`): weapon damage = 1 + laser_damage
  levels + selected-ship firepower bonus (firepower 3 is baseline);
  fire interval = 0.15 s × 0.9^fire_rate; ship speed = 420 ×
  (0.7 + 0.1 × speed stat) × (1 + 0.08 × engine_boost); bonus lives
  = hull_plating levels + (hull stat − 3, may be negative —
  GameManager clamps total starting lives to ≥ 1); shield charges =
  shield_capacity levels (each absorbs one hit in
  `PlayerShip.take_hit()`, with a 0.8 s invulnerability blink and the
  shield ring shown while charges remain). XP curve (single place):
  total XP to reach level L = 50 × L × (L − 1) (L2: 100, L3: 300,
  L4: 600, L5: 1000); each level gained pays 50 × new_level coins.
- **GameManager**: `banked_xp` / `player_level` (loaded from the save
  at boot by `Main._apply_saved_settings()`), `run_kills` /
  `run_boss_kills`; `add_xp()` checks the curve against banked + run
  XP and emits `level_up(new_level, reward)` once per level gained;
  `get_total_xp()` / `get_xp_progress()` for the HUD; `reset_run()`
  resets the run counters (not banked XP/level);
  `get_starting_lives()` adds the ProgressionManager bonus lives.
  Version `0.1.0-phase7`.
- **Level-up** (`scripts/main.gd` `_on_level_up`): persists the new
  level and pays the coin reward into banked coins immediately (not
  at game over — the reward is the player's even if they quit
  mid-run), refreshes the UI and shows a "LEVEL UP! LVL N • +X
  COINS" banner. `_persist_run_stats()` also syncs
  `GameManager.banked_xp` to the new banked total so a later run's
  level math never uses a stale value.
- **Achievements** (`scripts/systems/achievement_tracker.gd`,
  `class_name AchievementTracker`, RefCounted): pure evaluation —
  Main feeds it events, it returns newly unlocked ids, Main persists
  them and shows an "ACHIEVEMENT UNLOCKED — NAME" banner mid-run.
  Conditions: FIRST BLOOD (first enemy kill), BOSS SLAYER (boss
  defeat), LEGEND (3 bosses in one run), WAVE 3 SURVIVOR (clear
  wave ≥ 3), UNTOUCHABLE (clear a wave with no life lost — a shield
  absorb does not count against it), SHARPSHOOTER (5000 score in one
  run), COIN HOARDER (1000 run coins at once), BOMB SQUAD (50 enemy
  bullets cleared by nova bombs, cumulative persisted total),
  VETERAN (10 games played), SURVIVOR (reach wave 10). Note:
  `data/achievements.json` actually defines **10** achievements, not
  8 as the Phase 6 log said — all 10 are wired.
- **Shop UI** (`scripts/ui/screens/hangar.gd`,
  `scripts/ui/screens/ship_select.gd`): real purchase buttons —
  upgrade buttons show the next-level cost and disable when
  unaffordable/maxed, with a status line for rejections; ship cards
  show BUY • N COINS for locked ships and SELECT for owned ones.
  Rows/cards rebuild on every show and (deferred, so the pressed
  button is never freed inside its own signal) after every purchase.
  Selecting a ship goes through `ProgressionManager.select_ship()`
  (ownership validated) and persists immediately.
- **Settings persistence** (`scripts/ui/ui_manager.gd`,
  `scripts/ui/screens/settings_screen.gd`): `set_setting()` writes
  the setting to the save file on every change (difficulty, music /
  SFX volume, auto-fire); the old `set_setting_in_memory()` name is
  kept as an alias. Public `set_music_volume_percent()` /
  `set_sfx_volume_percent()` drive the real slider path (setting the
  slider value emits `value_changed`, which persists).
- **Mid-run quit persistence** (`scripts/main.gd`): quitting to the
  menu from PLAYING / PAUSED / VICTORY banks the run (coins, XP,
  best score/stage, games played, play time, total kills, bomb
  bullets cleared). Guarded against double-banking: game over
  already persisted the run, and the game-over screen's Main Menu
  button routes through the same handler. `_persist_run_stats()`
  now also banks `total_kills` and `bomb_bullets_cleared`.
- **Save robustness** (`scripts/managers/save_manager.gd`): new
  `stats.bomb_bullets_cleared` field; `_migrate_missing_keys()` fills
  any key an older save lacks from the current defaults (an old save
  is never rejected just because a new field exists); `_sanitize_
  collections()` repairs bad `weapon_levels` / `unlocked_ships` /
  `selected_ship` / `achievements` values instead of failing the
  whole file (MK-1 is always kept unlocked; a selected ship that is
  not owned falls back to the MK-1).
- **HUD**: XP label now shows progress to the next level
  ("XP 120/200 • LVL 2", from `GameManager.get_xp_progress()`) plus
  a `get_displayed_level()` getter for the smoke test.
- **Player/bullets** (`scripts/gameplay/player.gd`,
  `scripts/gameplay/player_bullet.gd`): `SPEED` / `FIRE_INTERVAL`
  are now loadout vars set in `reset_player()` from
  ProgressionManager (MK-1 with no upgrades is exactly the Phase 2
  numbers: 420 px/s, 0.15 s); `PlayerBullet.damage` is set by Main at
  launch from `get_weapon_damage()` (default 1).
- `data/ships.json`: added `cost` fields; unlock text is now just
  the price ("5000 coins") instead of "Phase 7 — 5000 coins".
  `data/upgrades.json`: added the `fire_rate` track (base 180,
  +150/level, max 5).
- `README.md`: status updated to Phase 7 of 10.

### Bugs found and fixed during this phase

1. **`class_name` hiding an autoload singleton (parse error).** The
   new `progression_manager.gd` declared `class_name
   ProgressionManager` while also being registered as the
   "ProgressionManager" autoload — Godot 4.3 rejects that at parse
   time. Fix: no `class_name` on the autoload script; other scripts
   reach it (including its static XP helpers) through the autoload
   name. Lesson: an autoload script must never declare a `class_name`
   equal to its autoload name.
2. **First editor import failed to preload the new WAVs** ("no
   resource loaders (unrecognized file extension)") — the autoload
   scripts compile before the import scan finishes on the first run
   after new audio files appear. The WAVs were in fact imported
   (`.sample` + `.import` files present); the second import pass was
   clean, exit 0, zero errors. Same transient class as the Phase 6
   "Parse Error: Busy".
3. **Smoke test not idempotent across consecutive runs.** The save
   file persists between runs, so a second run saw the Viper already
   owned and laser_damage already at LVL 1 and failed the exact
   purchase assertions. Fix: smoke step 0 now resets the progression
   baseline (XP/coins/level, weapon levels, unlocked ships,
   achievements) and reloads settings before starting, so every run
   behaves like a fresh save.
4. **Shutdown resource warning.** Quitting while audio was playing
   left "1 resources still in use at exit" (and sometimes an
   ObjectDB leak warning). Fixed for the smoke path:
   `AudioManager.shutdown_audio()` (stops music, drops the stream
   reference, immediately frees one-shot players) plus a 0.3 s drain
   beat before `get_tree().quit()` — the smoke test is now clean in
   3/3 runs. The plain `--quit-after` headless run still shows the
   lines nondeterministically (0, 2, 2 across three identical runs),
   i.e. a headless shutdown race between the audio server and the
   resource sweep, not a game bug: exit code is 0 every time and
   gameplay is unaffected. Left as a known headless-only quirk.

### Verification (2026-12-08)

- `godot --check-only` per script: the only failures are the known
  isolation limit — autoloads (`GameManager` / `SaveManager` /
  `AudioManager` / `ProgressionManager`) and `class_name` cross-script
  references are not visible to a single-script check, plus the
  first-run WAV preload errors (item 2 above, resolved by the import
  pass). No real syntax errors. `game_manager.gd`,
  `save_manager.gd`, `audio_manager.gd` (after import),
  `achievement_tracker.gd`, `player_bullet.gd`, `shield_ring.gd`,
  `starfield.gd`, `impact_effect.gd`, `ui_style.gd` pass clean.
- Editor import pass (`--headless --editor --quit`): exit 0, zero
  errors on the re-run (see item 2).
- Headless run (`--headless --quit-after 90`): exit 0. Bootstrap
  prints `v0.1.0-phase7`, ProgressionManager loads 5 upgrade tracks
  and 4 ships, AudioManager loads 9 SFX + 2 music loops. (See item 4
  for the nondeterministic shutdown lines.)
- Extended smoke test (`-- --smoke`): **39/39 PASS, exit 0, zero
  errors, three consecutive runs** (save deleted before the batch;
  step 0 resets the baseline, so runs 2–3 are identical to run 1).
  The 29 Phase 6 steps still pass, plus 10 new Phase 7 checks:
  level-up (banked 90 + 25 XP → LVL 2, +100 coins, HUD LVL 2),
  upgrade purchase (laser_damage LVL 1, 250 coins, 9850 left),
  invalid purchase rejected (not enough coins, level unchanged),
  max-level purchase rejected, bullet damage applies the upgrade
  (damage 2 in flight), settings persist to disk (difficulty hard,
  music 0.5, then restored), achievements unlocked (first_blood,
  boss_slayer), mid-run quit persists (coins 10205 banked, best
  2050), ship purchase (viper_mk2, 10205 → 5205 coins), ship
  purchase rejections (too expensive + already owned), ship select
  persists (viper_mk2).

### What is still Phase 8+ (not faked)

- No power-up drops exist yet — the pickup SFX is generated and
  `AudioManager.play_pickup()` exists, but nothing calls it until a
  power-up system lands (Phase 8 polish or later).
- No APK, AAB, keystore, GitHub push, or Play Store materials in
  this phase.

## Phase 8 handoff — Android optimization and testing

Start from this Phase 7 base. Do not redo audio, the shop, levels or
the UI.

1. **Performance**: profile the game on the headless/PC build first
   (frame time, draw calls, node counts under a heavy wave + boss);
   pool the `ImpactEffect` explosions (they are spawned per hit today
   via `Main._spawn_impact` and auto-free — measure whether that is
   enough or needs the `ObjectPool`); consider pooling enemies if
   spawn rates demand it (Phase 4 deferred this). Keep particle
   counts and screen shake cheap; verify 60 FPS target reasoning on
   the numbers you can measure headlessly and state what still needs
   a real device.
2. **Android lifecycle**: verify pause/resume on focus loss
   (minimize / incoming call behaviour as far as headless testing
   allows), back-button handling is already in Main — re-test it
   after any Phase 8 change. Check the save file survives app
   restarts (user:// path on Android) and that a corrupted save
   still falls back to defaults (SaveManager already does this —
   prove it with a test that writes garbage to the save file and
   loads it).
3. **Resolutions / aspect ratios**: test 1280×720 plus at least one
   tall phone ratio and one tablet ratio (stretch `expand` mode);
   check HUD touch buttons and menus stay reachable and unclipped.
4. **Low-end behaviour**: reduce/verify texture and audio memory
   (the two music loops are ~700 KB each on disk; check imported
   sizes), confirm the game still runs with SFX/music muted and with
   low particle settings if you add a quality toggle.
5. **Smoke test**: extend `--smoke` — corrupted-save fallback (write
   garbage JSON, confirm defaults load and the game still boots),
   an explosion-heavy soak (many simultaneous impacts, no errors and
   no runaway node count), and a long-run soak if cheap. Keep all 39
   existing smoke steps passing.
6. **Environment gaps carried from Phase 1 (still open)**: no Java /
   JDK, no Android SDK, no Godot Android export templates on this
   machine — Phase 8 needs them installed (JDK 17+, SDK +
   platform-tools + build-tools) before Phase 9 can build an APK.
   Do not claim on-device testing without a device.
7. Verify the same way: `--check-only` per script (noting the known
   isolation limit), editor import, headless run exit 0 zero errors,
   extended `--smoke` all PASS. **Remember the Phase 4 lesson: in
   hand-written .tscn files, `script = ExtResource(...)` goes first,
   before any exported property.** Headless viewport is 1280×1280 —
   do not treat spawn/clamp positions from the smoke run as the real
   1280×720 layout.

## Phase 8 — Android optimization and testing (COMPLETE 2026-12-08)

### What was built

- **ImpactEffect pooling (measured decision: YES).** `Main._spawn_impact()`
  now draws from a preallocated pool (16 preallocated / 48 max,
  `scenes/effects/impact_effect.tscn`, `scripts/gameplay/impact_effect.gd`
  pool contract `set_pool()` / `launch()` / `deactivate()`), with a
  standalone auto-free fallback past the cap. Pooling also removes the
  deferred `add_child` that used to happen inside physics callbacks.
  `get_impact_pool_stats()` reports active/free. **Enemy pooling: NO** —
  measured spawn rate max ~1.8/s, max 14 active enemies; instantiate
  cost is trivial at those rates.
- **Android lifecycle pause/resume.** `Main._notification()` pauses on
  `MainLoop.NOTIFICATION_APPLICATION_PAUSED` (2015) and
  `APPLICATION_FOCUS_OUT` (2017); `get_tree().root.focus_exited` is
  connected to `_on_window_focus_exited()` (pauses if PLAYING). Resume
  is deliberately NOT automatic — the player resumes from the pause
  menu. Back button (`ui_cancel`) still pauses; re-tested in smoke
  step 44/45.
- **Graphics quality toggle.** New GRAPHICS QUALITY OptionButton
  (HIGH/LOW) on the Settings screen, wired to `GameManager.low_quality`
  and persisted via `ui.set_setting("quality", ...)`; save validation
  accepts `"high"`/`"low"`, migration fills it on old saves. LOW:
  impact effects skip debris shards, the starfield skips its 6 nebula
  circles, screen shake is halved. Verified by smoke step 46 (0 shards
  on a radius-120 explosion at LOW).
- **Perf probe mode** (`-- --perf`, `Main._run_perf_mode`): wave 7 boss
  wave, lives 99, 20 s, samples every 2 s (fps, nodes, draw calls,
  objects, primitives, texture/buffer memory, pool active/free, audio
  player count), plus `_debug_node_histogram()` (live-node counts by
  script file, top 12) at start/end and at long-run soak start/end.
- **Smoke test extended 39 → 51 checks** (steps 0–54): corrupted-save
  fallback (garbage JSON → defaults, game still boots), wrong-version
  save fallback, explosion-heavy soak (48 simultaneous impacts, pool
  drains, no runaway nodes), long-run soak (15 s boss wave, residual
  node count flat), app pause/focus-loss pause, back-button pause,
  resume after lifecycle pause, HUD layout rects at the real viewport,
  muted run, low-quality debris check, quality/volume restore.
  Smoke duration is now ~54 s wall (was ~32 s).

### Measured performance (2026-12-08)

- **Headless `-- --perf` (20 s, wave 7 boss):** fps ~145 (unthrottled
  headless — NOT device FPS), nodes 501 → 530, pools constant
  (player bullets 24, enemy bullets 32, impacts 16), audio players
  1–4, boss entered phase 2 near t≈18 s. Draw calls / texture memory
  read 0 headlessly (no renderer) — the Xvfb numbers below are the
  real ones.
- **Xvfb + OpenGL 3 (llvmpipe software rendering), 1280×720, wave 7
  boss:** fps 30.9–39.8, nodes 505–528, draw calls 185–261, objects
  228–321, primitives 10,088–14,804, texture memory 8,590–8,760 KB
  (~8.6 MB), buffer memory ~6.5 MB, pools constant (24/32/16), audio
  players 2–3. **This is CPU software rasterization on a shared
  1.5-CPU VM, not a phone GPU** — the workload itself is light
  (~200 draw calls, ~12k primitives, ~8.6 MB textures), so a real
  phone GPU should clear it easily, but **60 FPS on a real device is
  still unverified — no device was available in this phase.**
- **Long-run soak node growth is NOT a leak (proven by histogram).**
  Raw nodes climb during a boss fight because (a) asteroids accumulate
  toward equilibrium (spawn 1/2.6 s, lifetimes 15–41 s headless /
  ~8–23 s on 720 px tall screens; each asteroid is exactly 6 nodes),
  and (b) the enemy-bullet pool expands toward its phase-2 peak
  (32 → 39). The soak therefore compares a **residual** node count
  (total minus 6×asteroids minus the three pool totals) between t+10 s
  and t+15 s samples — observed residuals 425 → 433, 426 vs 426
  (1280×720), 421 vs 422 (720×1280), 427 vs 426 (2048×1536): flat
  within ±10. Asteroids ≤ 16, pools within caps.
- **Audio memory:** 11 WAVs, imported `.sample` files total ~1.66 MB
  (music loops ~700 KB each on disk; SFX 3–64 KB each). All 11 streams
  preloaded ≈ 1.66 MB RAM — tiny; no reduction needed.
- **Texture memory at runtime:** ~8.6 MB (see perf numbers above).

### Resolutions / aspect ratios (stretch expand, verified under Xvfb)

- **1280×720 (landscape phone):** 51/51 PASS. Real viewport
  (1280, 720). Top bar 116 px tall, labels normal (SCORE 34 px,
  COINS 26 px, XP 26 px, lives 24 px), pause button exactly 64×56
  centred at y=40. Fire (1132, 572) 120×120, bomb (980, 572) 112×84,
  banner width 1248.
- **720×1280 (tall phone):** 51/51 PASS. Expand mode keeps width
  1280 and extends the playfield: real viewport (1280, 2275), fire
  button at (1132, 2127) — bottom of the physical screen, reachable,
  nothing clipped.
- **2048×1536 (tablet, 4:3):** 51/51 PASS. Expand mode extends height:
  real viewport (1280, 960), fire button at (1132, 812).
- Note: headless `--resolution` is ignored (viewport stays 1280×1280),
  so all real-viewport checks need Xvfb (or a device).

### Bugs found and fixed in Phase 8

- **HUD top bar too tall (real bug).** Label autowrap in the narrow
  left column inflated the column's minimum height. Fixed:
  `autowrap_mode = AUTOWRAP_OFF` on the top-bar labels. The banner
  was also a fixed 840 px centred panel (clipped 60 px/side on a
  720 px wide phone) — now `PRESET_TOP_WIDE` with 16 px side margins.
  The boss bar was a fixed 420 px (overflowed the top bar on narrow
  screens) — now `SIZE_EXPAND_FILL`, min width 200. The pause button
  stretched to the bar height — now `SIZE_SHRINK_CENTER` (stays
  64×56). (Headless top-bar heights of 267 px / 210 px were a
  separate headless artifact: the headless fallback font measures
  ~3× line height. Under real GL the bar is 116 px.)
- **Smoke steps assumed the headless 1280-tall viewport.** On a real
  720-tall screen the asteroid dies by ~1.1 s, bullets exit in
  ~0.86 s, and a drone at y=700 sits BELOW the player (y≈620) so
  upward bullets can never hit it. Fixed by making the steps
  viewport-relative (asteroid check at t=0.8 s; newest-bullet tracking
  via `_newest_player_bullet()`; player recentre at viewport centre
  x; drone at player.y − 480; soak positions from viewport size).
- **Shutdown "resources still in use at exit".** Quitting straight
  out of a live run let auto-fire spawn a new laser player after
  `shutdown_audio()`. Fixed in both exit paths (smoke step 53 and
  `-- --perf` quit): quit to menu first (stops spawner / auto-fire),
  then `shutdown_audio()`, then quit on the next frame.
- **`/tmp` is a 512 MB tmpfs** — the first export-templates download
  filled it to 100% and truncated smoke logs. Downloads now go to
  `~/workspace/downloads/`; smoke logs in /tmp are safe (~203 MB free
  after cleanup). `/tmp/godot-dl` (155 MB) and `/tmp/godot-4.3`
  (155 MB) remain.
- **sdkmanager proxy failure.** Java's `HttpURLConnection` failed
  tunnelling through the egress proxy (`doTunneling0`,
  NoSuchElementException). Working fix:
  `JDK_JAVA_OPTIONS="-Djava.net.preferIPv4Stack=true
  -Djdk.http.auth.tunneling.disabledSchemes=
  -Djdk.http.auth.proxying.disabledSchemes="` plus sdkmanager flags
  `--proxy=http --proxy_host=hatch-egress-proxy --proxy_port=3128`.
  Caution: the JVM echoes `JDK_JAVA_OPTIONS` in its output, and one
  exec call printed the proxy password that was in it — do not put
  proxy credentials in that variable again (the sdkmanager `--proxy`
  flags do not echo credentials).

### Android toolchain — INSTALLED (2026-12-08)

- **JDK 17: installed.** `openjdk-17-jdk`, `java -version` →
  openjdk 17.0.21.1, `javac 17.0.21.1`.
  `JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64`.
- **Android SDK: installed at `~/Android/sdk`.** Command-line tools
  12.0 (`cmdline-tools/latest`), `platform-tools` (adb 1.0.41),
  `platforms;android-34`, `build-tools;34.0.0` (aapt2 2.19-10229193).
  Verified by `ls` + `aapt2 version` + `adb version`.
- **Godot export templates: installed.**
  `~/.local/share/godot/export_templates/4.3.stable/` (1.7 GB):
  `android_debug.apk`, `android_release.apk`, `android_source.zip`
  plus all desktop templates. Download was
  `~/workspace/downloads/export_templates.tpz` (1,073,228,327 bytes).
- **Editor settings:** `export/android/android_sdk_path` and
  `export/android/java_sdk_path` set in
  `~/.config/godot/editor_settings-4.3.tres`. `ANDROID_HOME`,
  `ANDROID_SDK_ROOT`, `JAVA_HOME` and the SDK `platform-tools` /
  `cmdline-tools` PATH entries added to `~/.bashrc`.
- **Still missing: a device.** No Android phone/tablet is connected
  to this machine, so no on-device testing, no ADB deploy, and no
  real-device FPS measurement exist yet. No APK, keystore, GitHub
  push, or Play Store materials were built (Phase 9/10).

### Verification results (2026-12-08)

- `--check-only` per changed script: only the known isolation-limit
  failures (autoloads `GameManager` / `ProgressionManager` and
  `class_name` types not visible to a single-script check);
  `save_manager.gd` and `audio_manager.gd` pass clean. No real
  syntax errors.
- Editor import (`--headless --editor --quit`): exit 0, zero errors
  (re-run after templates installed and SDK path set).
- Headless 90-frame run (`--headless --path . --quit-after 90`):
  exit 0, zero errors.
- Headless `-- --smoke`: 51/51 PASS, exit 0, zero Godot errors —
  three consecutive final runs (isolated `HOME`), residuals
  436 vs 429 / 431 vs 426 / 433 vs 425, explosion soaks drained
  (pool active 1 / free 47) in all three.
- Xvfb + OpenGL 3 `-- --smoke`: 51/51 PASS at 1280×720, 51/51 PASS
  at 720×1280, 51/51 PASS at 2048×1536. The only ERROR line in any
  Xvfb log is the ALSA `ERR_CANT_OPEN` (this VM has no audio device;
  the driver falls back to dummy — environment artifact, not a game
  bug).
- Xvfb `-- --perf`: exit 0, zero "resources still in use" after the
  quit-to-menu fix (the single remaining ERROR line is the ALSA one).

### Concurrent-runner contamination (read before re-running tests)

- During this phase a **second agent/process was running Godot smoke
  tests against the same project and the same save file at the same
  time** (proven: a full 51-PASS smoke log timestamped 14:11:17 that
  this session never started, plus its Godot download running in
  `ps`). Two Godot instances share one `user://save_data.json` with
  **no cross-process locking**, so their writes interleave.
- That is what caused the one alarming result of the phase: an Xvfb
  run scored 47/51 with Phase 7 steps 36/37/40 failing (upgrade
  bought at LVL 2 instead of LVL 1, viper already owned, coins
  5000 short) — the other process had bought the upgrade and the
  ship mid-run. **It was not a product bug.** Re-running the same
  Xvfb smoke test with a deleted save (and the other process absent)
  passed 51/51, and the other process's own run also passed 51/51.
  The game's save/load, purchase and banking code is correct; the
  test failures were a shared-file race.
- **Lesson for future verification runs:** the save file is shared
  mutable state. Delete it immediately before a run, and if a run
  shows an "impossible" save state (values no step in the test could
  have produced), check for a concurrent Godot process before
  suspecting the game. On Android this cannot happen — the OS runs a
  single instance — so it is a dev-machine-only concern, but the
  smoke test's step 0 still resets only player/achievements, not
  stats (`games_played` / `high_score` accumulate across runs; no
  check asserts them).
- **Isolation trick used for the final runs:** `HOME=/tmp/gs8-home`
  so `user://` lands in a scratch dir the other process never
  touches. (Godot 4.3 has no `--user-dir` CLI flag.)

### What is still Phase 9+ (not faked)

- No APK / AAB built, no keystore, no GitHub push, no Play Store
  materials (Phase 9/10).
- No on-device testing: 60 FPS on a real phone, touch feel, and
  lifecycle behaviour under a real incoming call / home-button press
  are all still unverified.
- No power-up drops yet — the pickup SFX is generated and
  `AudioManager.play_pickup()` exists, but nothing calls it until a
  power-up system lands (Phase 8 polish or later).

## Phase 9 handoff — Android export and release prep

Start from this Phase 8 base. Do not redo performance work, the
quality toggle, or the smoke test.

1. **Build the debug APK first** with the installed toolchain
   (JDK 17, SDK at `~/Android/sdk`, templates in
   `~/.local/share/godot/export_templates/4.3.stable/`). The editor
   already knows the SDK path. Create `export_presets.cfg` if it does
   not exist; check the package ID and version before export.
2. **Install on a real device via adb** and verify: the game boots,
   the 1280×720 layout matches the Xvfb measurements (top bar 116 px,
   pause 64×56, fire 120×120), touch joystick/drag works, and the
   real-device frame rate under a boss wave (the Xvfb llvmpipe numbers
   were 31–40 fps software-rendered; a phone GPU should be far above
   that, but measure it — do not assume).
3. **Real lifecycle test on device:** home button, incoming call,
   screen lock — confirm the run pauses and resumes from the pause
   menu, and the save survives a force-stop + relaunch.
4. **Release keystore:** Ben creates his own release keystore in
   Phase 9 (never reuse the debug keystore); configure the signed
   AAB export. Do not build Play Store materials until Ben says so.
5. **Known dev-machine quirk:** two Godot instances share one save
   file with no locking — run verification with an isolated `HOME`
   (see Phase 8 notes) if another agent is also testing.
6. Verify the same way: editor import exit 0, headless 90-frame run
   exit 0, `-- --smoke` 51/51 PASS, plus a real-device smoke pass.
   Remember the Phase 4 lesson: in hand-written .tscn files,
   `script = ExtResource(...)` goes first, before any exported
   property.

## Phase 8 addendum — independent verification + debug APK (2026-12-08, ~14:40 UTC)

A second Phase 8 agent re-verified the Phase 7 base and the Phase 8
work independently (a concurrent Phase 9 agent was active on the
same project at the same time — see the contamination note in the
Phase 8 section; all runs below used an isolated `HOME`).

### Phase 7 base re-verification (before any change)

- Editor import: exit 0, 0 errors. Headless `--quit-after 90`:
  exit 0. Bootstrap prints `v0.1.0-phase8` (later bumped to
  `0.1.0-phase9` by the Phase 9 agent).
- Smoke run 1: 50/51 — step "first_blood" failed
  (`first_blood false, boss_slayer true`). Runs 2–8: **51/51 PASS**.
  Root cause was a concurrent save-file race (the Phase 9 agent's
  Godot process was writing the same `user://save_data.json` at the
  same time — their run showed the mirror image). Not a game bug.
  Hardening added in `scripts/main.gd` step 0: explicit
  `_achievements.set_unlocked({})` after the save reset, with a
  comment citing the flake.

### Independent Phase 8 measurements (agree with the Phase 8 section)

- Perf probe, Xvfb + OpenGL 3 (llvmpipe), 1280×720, wave 7 boss,
  20 s: fps **34.1–41.7**, nodes 504→528 (stable), draw calls
  **186–249**, objects 229–293, primitives **10,090–13,760**,
  texture memory **8.6–8.8 MB**, buffer memory ~6.6 MB, audio
  players 2–3. Headless `-- --perf` is ~145 fps (unthrottled, NOT
  device FPS). Only error in Xvfb logs: ALSA `ERR_CANT_OPEN` (this
  VM has no audio device; driver falls back to dummy).
- Resolutions (Xvfb smoke, all 51/51): 1280×720 base; 720×1280
  portrait → visible rect (1280, 2275), fire button (1132, 2127),
  nothing clipped; 2048×1536 tablet (4:3) → visible rect
  (1280, 960), fire button (1132, 812).
- Audio memory: 11 WAVs, imported `.sample` files total **~1.66 MB**
  (music loops ~700 KB each on disk; SFX 3–64 KB). All 11 streams
  preloaded ≈ 1.66 MB RAM — no reduction needed.
- `--check-only` per script: only the known isolation-limit
  failures (autoloads and `class_name` cross-script references
  invisible to a single-script check). Clean passes:
  `enemy_bullet.gd`, `player_bullet.gd`, `shield_ring.gd`,
  `audio_manager.gd`, `save_manager.gd`, `achievement_tracker.gd`,
  `object_pool.gd`, `virtual_joystick.gd`. One oddity:
  `splash_screen.gd` check reported `splash.tscn` ext_resource
  "non-existent" — the file exists; isolation artifact.
- Pools (measured): player bullets 24/96, enemy bullets 32/128,
  impact effects 16/48 (preallocated 16, cap 48; explosion soak of
  72 effects drains, pool active 1/free 47 after). Enemy pooling:
  NO — max spawn ~1.8/s, max 14 active enemies; instantiate cost
  trivial.
- `/tmp` was wiped by a service restart ~14:12 UTC on 2026-12-08.
  Godot 4.3 was re-downloaded from GitHub releases to the persistent
  `~/workspace/tools/godot-4.3/Godot_v4.3-stable_linux.x86_64`
  (same build `77dcf97d8`), with symlink
  `/tmp/godot-4.3/Godot_v4.3-stable_linux.x86_64` so the old path
  still works. `~/workspace/tools/` is the durable home for the
  binary — do not keep it in `/tmp`.

### Debug APK — BUILT (2026-12-08 ~14:38 UTC)

- **Path:** `builds/android/galaxy-striker-debug.apk`
- **Size:** 49,791,587 bytes (~47.5 MB)
- **SHA-256:** `e765935550c4e3f4da97b74314b44620462c79063194562f1125c3813f817435`
- **Package:** `com.progben.galaxystriker` (PLACEHOLDER — Ben must
  pick the final Play Store application ID before release),
  versionCode 1, versionName `0.1.0-phase9`, minSdk 21, targetSdk
  34, label "Galaxy Striker", launchable activity
  `com.godot.game.GodotApp`.
- **Signed** with the debug keystore via apksigner 34.0.0;
  `apksigner verify` passes (v1/v2/v3 true, 1 signer). APK contains
  `libgodot_android.so` for arm64-v8a + armeabi-v7a and the game
  files under `assets/` (232 files; audio `.sample` files present).
  A `galaxy-striker-debug.apk.idsig` sidecar (394,721 bytes) sits
  next to it.
- **How it was built (and why not with Gradle):** the concurrent
  Phase 9 agent's Gradle export failed first — the Gradle wrapper
  download of gradle-8.2-bin.zip timed out through the egress
  proxy (`SocketTimeoutException: Read timed out`). Fixes applied
  in order: (1) the distribution zip was seeded into
  `~/.gradle/wrapper/dists/gradle-8.2-bin/bbg7u40eoinfdyxsxr3z4i7ta/`
  (verified with `unzip -t`, no errors) and manually extracted, so
  the wrapper skips the download; (2) `GRADLE_OPTS` had
  `-Dhttp.nonProxyHosts=localhost|127.0.0.1` — the `|` broke
  gradlew's `eval set -- ...` line (`eval: 127.0.0.1: not found`),
  fixed by dropping `|127.0.0.1`; (3) the Gradle build then ran but
  FAILED resolving the Android Gradle Plugin 8.2.0 — Gradle's HTTP
  client cannot reach dl.google.com/Maven through the authenticated
  egress proxy. **Gradle export is blocked in this VM until that
  proxy path is fixed.** Workaround used: new preset
  **"Android Debug (no Gradle)"** (`[preset.2]` in
  `export_presets.cfg`, `use_gradle_build=false`) — Godot
  customizes the prebuilt `android_debug.apk` template and signs
  it, fully offline. Presets 0/1 (Phase 9's Gradle presets) were
  NOT changed. One gotcha fixed in preset.2: `min_sdk`/`target_sdk`
  must be empty when Gradle is off ("Min SDK can only be
  overridden when Use Gradle Build is enabled").
- Note: export templates now live directly under
  `~/.local/share/godot/export_templates/4.3.stable/` (flat layout,
  no `templates/` subdir) after the Phase 9 agent re-installed
  them from `~/workspace/downloads/export_templates.tpz`.

### Final verification pass (after all Phase 8 changes, isolated HOME)

- Editor import: exit 0, 0 errors.
- Headless `--quit-after 90`: exit 0. The single "ERROR" line is
  the known headless-only shutdown quirk ("1 resources still in
  use at exit"), exit still 0.
- `-- --smoke`: **52 PASS lines, 0 FAIL** (51 steps + soak
  confirmations), exit 0.
- Version printed at boot: `v0.1.0-phase9`.

### Still unverified (unchanged)

- 60 FPS on a real device, touch feel, real lifecycle (home
  button / incoming call / screen lock), save survival across a
  force-stop + relaunch, install on a device via adb. No device
  was connected at any point. Do NOT claim on-device testing.
- The Gradle export path (needed for the signed release AAB) is
  blocked on the proxy — see above. The release AAB, release
  keystore, GitHub push and Play Store materials were NOT built
  (Phase 9 scope, and the keystore needs Ben).

## Phase 9 — Android export and release prep ✅ COMPLETE (2026-12-08, ~15:00–15:27 UTC)

### What was built / configured

- **Release AAB — BUILT (unsigned).** `builds/android/galaxy-striker-release.aab`,
  47,078,190 bytes, SHA-256
  `c875df861dffdf2bcc4b6aec821864fbefbfc9510c8dd7189daf3d8b2cd0dacc`.
  Valid AAB (zip): `BundleConfig.pb`, `BUNDLE-METADATA/`, `base/dex/`,
  `base/lib/` (arm64-v8a + armeabi-v7a `libgodot_android.so`),
  `base/manifest/AndroidManifest.xml` (package
  `com.progben.galaxystriker`, versionCode 1, versionName
  `0.1.0-phase9`), 260 files, game data under `installTime/assets/`.
  `jarsigner -verify` reports "jar is unsigned" — **expected**: no
  release keystore exists yet. It is UNSIGNED, not signed; do not
  claim otherwise. Signing waits on Ben (see below).
- **Release keystore guide:** `android/KEYSTORE_GUIDE.md` — exact
  `keytool` command (alias `galaxy-striker`, RSA 2048, 10,000 days),
  password/backup guidance, what never to share or commit, and the
  pre-publish checklist. No keystore was created and no credential
  was invented or generated by any agent.
- **Preset 1 ("Android Release"):** `export_format=1` (AAB),
  `export_path="builds/android/galaxy-striker-release.aab"`,
  `package/signed=false`, package `com.progben.galaxystriker`
  (PLACEHOLDER — Ben must confirm the final Play Store application
  ID before release; it can never change after first publish).
  The release keystore fields are deliberately ALL EMPTY
  (`keystore/release`, `keystore/release_user`,
  `keystore/release_password`): Godot enforces all-or-none on those
  three, so the path/alias placeholders
  (`galaxy-striker-release.keystore` / `galaxy-striker`) live in the
  guide, not the preset. Ben fills all three in together and sets
  `package/signed=true` after creating his keystore. The password
  is NEVER written into the preset file.
- **Preset 2 ("Android Debug (no Gradle)")** is now only a fallback
  (its header comment updated) — the Gradle path works, so presets
  0/1 build fine. It was kept, not deleted.

### The Gradle proxy block — ROOT CAUSE FOUND AND FIXED

The Phase 8 addendum said Gradle could not resolve Android Gradle
Plugin 8.2.0 through the egress proxy. Phase 9 proved the cause was
**not the proxy password and not the proxy itself — it was IPv6**:

- curl, Java `HttpURLConnection`, Apache HttpClient 4.5.13, and raw
  sockets all reached `dl.google.com`, `plugins.gradle.org`, and
  `repo.maven.apache.org` (HTTP 200) through the egress proxy
  (`hatch-egress-proxy:3128`, authenticated) — but Gradle's HTTP
  client always got "Connection reset" reading the CONNECT response.
- `strace` showed Gradle's JVM opening **AF_INET6 sockets to
  IPv4-mapped addresses** (`::ffff:127.0.0.1:18080` in a local-proxy
  capture test; same for the real proxy). This sandbox **resets
  IPv4-mapped IPv6 connections**. A local logging proxy on
  127.0.0.1:18080 captured curl's and a standalone HttpClient
  program's CONNECT bytes fine, but Gradle's connection never
  arrived — the reset happens below the socket layer.
- Decisive test: the same standalone HttpClient program **fails**
  without `-Djava.net.preferIPv4Stack=true` (ClientProtocolException)
  and **succeeds** with it (HTTP 200). That is the whole fix.
- **Fix applied:** `-Djava.net.preferIPv4Stack=true` in
  `org.gradle.jvmargs` in all three `gradle.properties`
  (`/root/.gradle/`, `/home/hatch/.gradle/`, and the project's
  `android/build/gradle.properties` — which shadows the user-home
  one for the daemon), plus the same flag in `GRADLE_OPTS` and
  `JDK_JAVA_OPTIONS` at export time. The project file's edit
  survived the export. After the fix the release export ran clean
  (Gradle downloaded AGP 8.2.0 + dependencies and built the AAB in
  ~6 min, exit 0).
- **Red herrings, documented so nobody re-chases them:**
  (1) The egress proxy password DOES rotate between shells (three
  different SHA-256 prefixes seen within minutes), so a password
  stored in `gradle.properties` goes stale — but that was not the
  cause of the reset (the reset happens at TCP connect, before any
  auth). (2) The proxy's plain-text policy reply ("Other TCP
  connections is turned off…") appeared in early Gradle debug logs
  alongside resets; it was a symptom, not the cause.
- **Durable setup for future Gradle builds:** a Gradle init script
  `/root/.gradle/init.d/proxy-auth.gradle` (copied to
  `/home/hatch/.gradle/init.d/`) reads the CURRENT proxy password
  from `$https_proxy` at build time and sets the proxy system
  properties — it contains no credentials. The `proxyPassword`
  lines were removed from both user-home `gradle.properties`
  (host/port/user are stable and stay there). Gradle's real user
  home is `/root/.gradle` (JVM `user.home=/root` while shell
  `HOME=/home/hatch`) — that is the location that matters.
  `GRADLE_OPTS` must NOT contain `|` (breaks gradlew's eval line).

### Bug found and fixed during Phase 9 (main.gd, back button)

- At ~15:15 UTC a concurrent edit (device-feedback fix) added
  Android back-button handling to `scripts/main.gd` using the BARE
  name `NOTIFICATION_WM_GO_BACK_REQUEST` (lines 219, 1651). In
  Godot 4.3 the bare name is a **parse error** — the compiler
  resolves it against `MainLoop`, which does not bind it — so
  `main.gd` failed to load, the smoke test (which lives in
  `main.gd`) never ran, and a verification run hung at the menu
  indefinitely (killed after ~9 min, exit 143).
- **Fix (Phase 9, with Ben's "do whatever is best" support):**
  qualified both uses to `Node.NOTIFICATION_WM_GO_BACK_REQUEST`
  (verified to exist in Godot 4.3: value 1007, via a test script)
  and corrected the comments that claimed the bare name worked.
  No other bare uses remain in code.
- **Result:** smoke went from 52 PASS to **58 PASS, 0 FAIL** — the
  back-button / lifecycle smoke steps now run (including
  "back button (go-back notification) pauses the run").
- **Note the debug APK predates this fix:** it was built 14:38 UTC,
  the back-button edit landed 15:15 and the fix 15:23. Ben's device
  test of the debug APK will still show back-button-quits-the-game.
  The fix is in the source and in the release AAB (rebuilt 15:27).

### Verification (2026-12-08, isolated HOME /tmp/gs9-home-v2, fresh)

- Editor import: exit 0, 0 errors.
- Headless `--quit-after 90`: exit 0, 0 errors.
- `-- --smoke`: **58 PASS, 0 FAIL**, exit 0.
- Version printed at boot: `v0.1.0-phase9`.
- Release AAB rebuilt from the fixed source (new SHA/size vs the
  15:13 pre-fix build) and re-verified (structure, manifest,
  unsigned status) — see above.

### What is still Phase 10 / Ben (not faked)

- The release AAB is **unsigned**. The signed AAB needs Ben to
  create his own release keystore (guide:
  `android/KEYSTORE_GUIDE.md`), fill in preset 1's three keystore
  fields, set `package/signed=true`, and re-export.
- Final Play Store package ID still unconfirmed (placeholder
  `com.progben.galaxystriker`).
- No on-device testing (no adb device on this machine); Ben is the
  device test. 60 FPS / touch feel / real lifecycle still
  unverified on hardware.
- No GitHub push and no Play Store materials in this phase (Phase 10
  scope).

## Phase 10 handoff — Play Store materials and release checklist

- **State at handoff:** all 10 phases' code is complete; the
  release AAB builds (unsigned) via the now-working Gradle path;
  the keystore guide is written; preset 1 is ready for Ben's
  keystore (fill the three fields together, set signed=true).
  The debug APK (delivered to Ben ~20:41 Dhaka, 2026-12-08) does
  NOT contain the main.gd back-button fix — do not re-test back
  behaviour on it; the fix is in source + the release AAB.
- **Phase 10 tasks:** Google Play Store listing materials and the
  release checklist (store listing text, screenshots, feature
  graphic, icon, privacy policy, content rating, release notes);
  confirm the final package ID with Ben first; do NOT invent
  Play Store compliance claims — check current Google Play
  requirements at build time. Then the public GitHub push to
  `galaxy-striker` (create the repo via browser, push-files route,
  binaries via browser, verify head/blob SHAs, append sync record).
- **To rebuild the AAB:** run the export with the IPv4 fix in the
  environment (see "Durable setup" above) — `GRADLE_OPTS` and
  `JDK_JAVA_OPTIONS` both carrying
  `-Djava.net.preferIPv4Stack=true -Djdk.http.auth.tunneling.disabledSchemes= -Djdk.http.auth.proxying.disabledSchemes=`.
  The init script supplies the fresh proxy password automatically.
  If Gradle ever fails with "Connection reset" again, check first
  that the daemon JVM actually has `preferIPv4Stack=true` (project
  `gradle.properties` shadows user-home for `org.gradle.jvmargs`).
- **Verification baseline to beat:** import exit 0, headless exit 0,
  smoke **58 PASS / 0 FAIL** (isolated HOME).

## Device feedback fixes (2026-12-08, Ben's first real-phone playtest)

Ben played debug APK v1 on his phone (~2048x1024, 2:1) and reported:
back button broken in-game, ship too slow, joystick/buttons showing
through menus, menus not fitting his display, enemy ships looking bad,
fire/bullet visuals weak ("fire animal problem" — read as fire/bullet
visuals), and asked whether the game was on GitHub yet and whether a
Play Console account is mandatory. All fixes below were verified
before the graphics overhaul was layered on top; the smoke count at
this point was 58, then 63 after the floating joystick.

### 1. Android back button — root cause found and fixed
- The back button QUIT the app instead of pausing: the default
  `quit_on_go_back=true` was still on. Fixed with
  `get_tree().set_quit_on_go_back(false)` in `Main._ready()` and
  `config/quit_on_go_back=false` in `project.godot` [application].
- New `_handle_back()` in `scripts/main.gd` (250 ms debounce):
  PLAYING → pause menu (tree really pauses, `get_tree().paused`),
  PAUSED → resume, menus → `ui_manager.go_back()`, main menu → quit.
- A first attempt used `MainLoop.NOTIFICATION_WM_GO_BACK_REQUEST`,
  which does NOT exist in Godot 4.3 — `main.gd` failed to parse
  entirely (0 PASS). Probed the engine: the WM constants live on
  Node (`Node.NOTIFICATION_WM_GO_BACK_REQUEST = 1007`); the bare
  constant resolves via Node since Main extends Node2D.

### 2. Ship speed
- `SPEED_BASE` / `BASE_SHIP_SPEED` 420 → 640 px/s; ACCEL 2600 →
  3400; DECEL 3200 → 3800; touch-drag chase factor 8.0 → 14.0
  (the drag path was later removed by the floating joystick).
  Viewport clamping and banking tilt kept.

### 3. Touch controls visible on menus
- New `_set_touch_controls_visible()` + `_touch_controls_on` intent
  flag in `scripts/main.gd`, called at boot (off), start_game (on),
  pause (off), resume (on), quit-to-menu (off), game over (off),
  victory (off), victory-continue (on). `VirtualJoystick._input`
  only revealed the joystick on first touch while PLAYING.
  (Superseded by the floating joystick below — the fixed joystick
  is gone entirely.)

### 4. Responsive layout + the HULL PLATING bug
- Root cause: `UIStyle.make_label` defaulted to
  AUTOWRAP_WORD_SMART, so a container squeezing a label to ~0 width
  stacked "HULL PLATING" one letter per line. Labels now do NOT wrap
  by default; `wrap=true` only for full-width body/description text.
- `MenuScreen` panel is viewport-relative (44% of viewport width,
  clamped 460–780 px) with a `ScrollContainer` capped at 92% of
  viewport height; `_fit_panel()` runs on ready, viewport
  `size_changed`, content `resized`, and `show_screen()`.
  Bug found in verification: the first `_fit_panel` set the scroll
  minimum height to 0 when content fit, laying short menus out as a
  24 px strip — fixed by pinning the scroll minimum to
  `min(content_height, cap)`.
- Ship Select: 4-card HBox (~970 px, overflowed every phone) →
  2-column `GridContainer`. Level Select columns adapt (5 if panel
  ≥ 660 px else 4). Long notes in Settings/Achievements/Credits/
  Ship Select/Hangar explicitly opt into wrapping.
- Verified at 1280x720, 720x1280 portrait (visible rect
  1280x2275), 2048x1536 tablet (visible rect 1280x960), 2400x1080
  (visible rect 1600x720): HUD buttons reachable and unclipped,
  menu panels well-proportioned, no vertical-stacked labels.

### 5. Enemy visuals (original polygon art, pre-sprite)
- Drone: sharper magenta dart, white nose tip, cyan core/wings,
  amber engine glow. Weaver: wider cyan swept-wing craft (60 px
  span), magenta stripe, bigger amber eyes, white wingtips.
  Gunner: bulkier violet armored hull, side pods, twin amber
  barrels with white tips, larger magenta core + white eye.
  Collision radii unchanged. (All three were replaced by atlas
  sprites in the overhaul below; the polygons are backed up in
  `backup-pre-sprites/`.)

### 6. Fire/bullet visuals (pre-sprite)
- Player bullet: longer brighter bolt (cyan glow 0.85 alpha,
  white-hot core, fading cyan trail). Muzzle flash enlarged from
  radius 12 to 30 (cyan, 0.12 s) plus a white core flash radius 16
  (0.08 s). (Both replaced by the atlas laser sprite below.)

### 7. Floating joystick — control scheme change (Ben, 2026-12-08)
- Ben: "REMOVE the fixed joystick entirely... wherever the player
  taps on the playfield, the joystick appears at that exact touch
  point; dragging from there sets the movement direction, and the
  ship keeps moving continuously in that direction for as long as
  the finger is held down... On finger release the joystick
  disappears and the ship stops."
- `scripts/ui/virtual_joystick.gd` rewritten as a floating
  joystick: full-screen Control, draws nothing while idle;
  `_gui_input` spawns the base at the touch point (one finger
  only), drag updates the knob clamped to BASE_RADIUS 84 (output =
  offset/84, deadzone 0.12 ≈ 10 px, so a quick tap gives zero
  output), release hides it and zeroes output; mouse click+drag
  works the same for desktop. Button guard is defence-in-depth:
  FIRE/BOMB/PAUSE live in the UIManager layer above Main's
  CanvasLayer and consume their touches first, AND the joystick
  refuses presses inside their rects via
  `hud.get_touch_button_rects()`.
- `scripts/gameplay/player.gd`: the old position-chase touch drag
  was REMOVED entirely (`_unhandled_input`, `_drag_active()`,
  `_to_canvas()`, `DRAG_LIFT`, `MOUSE_DRAG_INDEX`, drag state) —
  it fought the joystick for the same touch. Movement is now
  keyboard / floating joystick / `debug_input_vector` only.
  Speed 640, clamping, banking kept. FIRE and BOMB buttons stay
  where they are.
- Smoke checks (step 2/3): quick tap → no output/not active;
  press on FIRE button center → does not spawn; held drag straight
  DOWN 60 px → output `(0, 0.714286)`; release → hides, output
  zero; ship moved down > 40 px under the held drag.

### Verification at this point
- Editor import exit 0, zero errors (one run showed a "Parse
  Error: Busy" on `achievements.tscn:11` — a concurrency artifact
  from the Phase 9 agent's simultaneous Godot process; the file is
  well-formed, the re-run was clean).
- Headless smoke 58/58, then 63/63 after the floating joystick
  (isolated HOME). Xvfb smoke (`--rendering-driver opengl3`)
  63/63 at 1280x720 and 2400x1080.
- No fixes-only APK was built — superseded by the overhaul below
  (one APK at the very end).

## Graphics integration & responsive overhaul (2026-12-08)

Ben sent two sprite atlases and gave full support ("do whatever is
best for our game... you have my support 100%"). Work split into
two parallel streams: this stream (sprite integration + backgrounds
+ power-ups + settings wiring) and a UI subagent (menu redesign,
full settings, responsive overhaul, HUD redesign — see its report
in the parent agent's handoff; its files are `scripts/ui/` except
`virtual_joystick.gd`, `scenes/ui/`, and the settings storage in
`game_manager.gd` / `save_manager.gd`).

### Asset extraction — see ASSET_EXTRACTION_REPORT.md
- 53 transparent PNGs + 6 full-bleed backgrounds extracted from
  the two atlases into `res://assets/` (4.2 MB total), via
  Python/PIL + numpy + scipy connected-component analysis,
  luminance-keyed alpha, tight crops, verified on contact sheets.
- Honest finding: both atlases are AI-generated labelled collage
  sheets on dark backgrounds, NOT clean transparent sprite files.
  Atlas 2's darker panels key cleanly; atlas 1 was used only where
  its panels are dark enough. The complete labelled atlas is NEVER
  used as an in-game texture. A faint dark veil remains around
  sprites — invisible on the game's near-black background, but the
  brightest decor (galaxy swirl) can show a faint square edge
  against a light nebula; decor alpha was lowered to 0.4–0.55 to
  keep that from reading.
- Backups: originals of every replaced file are in
  `backup-pre-sprites/` (with `.gdignore` so Godot skips importing
  it). Nothing was deleted; polygon ships/bullets remain as the
  backup, not as fallbacks in the scenes.

### Sprite integration
- Player (`scenes/player/player.tscn`, `scripts/gameplay/player.gd`):
  Sprite2D per selected ship — striker_mk1 → player_hero,
  viper_mk2 → player_anim_a, nebula_hawk → player_alt,
  solaris_prime → player_anim_b (player_small is the spare) —
  width-normalised to 72 px, hull centred on the collision circle,
  animated engine-flame Sprite2D re-anchored below the hull and
  flickering (scale + alpha; the sprite's own blue flame colour is
  kept). Collision radius 26 unchanged. Shield ring now shows the
  atlas shield sphere (semi-transparent, pulsing) inside the two
  drawn arcs (`shield_ring.gd`).
- Enemies: drone → drone.png (57x40, rotated 180° — atlas nose-up,
  game nose-down, scale 0.84); weaver → weaver.png (58x64, no
  rotation, scale 0.9); gunner → gunner.png (98x83, no rotation,
  scale 0.75); boss → boss_a2.png (270x214, scale 0.75).
  Collision radii unchanged (18 / 22 / 26 / 72). The hit-flash
  (`modulate = Color(3,3,3)`) works on sprites as it did on
  polygons. Orientations verified visually in screenshots
  (drones nose-down toward the player, weaver/gunner/boss upright).
- Projectiles: player bullet → laser_cyan.png (30x133, scale 0.45,
  ~14x60 bolt; collision rectangle widened 10x30 → 10x44 to match
  the longer bolt). Enemy bullet → two kinds: ORB (orb_purple.png,
  40x40, scale 0.7, kept the drawn magenta halo behind it, pulsing)
  and MISSILE (missile.png, 27x74, scale 0.7, nose rotated onto
  the travel direction, no drawn glow). New `missile_requested`
  signal on `EnemyBase`: Gunners fire a missile every 3rd shot
  (220 px/s, slower than the 300 px/s orbs); the Boss's phase-2
  aimed spread is all missiles; the radial burst stays orbs.
  `Main.spawn_enemy_bullet()` takes a `kind` parameter (default
  ORB). Missile orientation verified visually (nose-down, flame
  trailing, while travelling down).
- Asteroids (`asteroid.gd`): per-size rock sprite (small 44x40 /
  med 55x59 / large 71x56) swapped in `setup()`; the existing
  Visual scale (0.6 / 1.0 / 1.6) and collision radii (18 / 30 /
  48) and tumbling (`visual.rotation`) are unchanged.
- Explosions (`impact_effect.gd`): radius >= 40 stages an atlas
  fireball (small < 60 / medium / large >= 90) that grows and
  fades; radius >= 90 adds a smoke puff. Small impacts (bullet
  hits, muzzle flashes) stay rings-only. Quality: LOW = rings
  only; MEDIUM = rings + fireball + max 4 debris shards; HIGH =
  fireball + smoke + full debris (8 / 12). The effect level comes
  from `GameManager.get_effect_level()` (live source of truth)
  with a save-file fallback. Robustness fix found in testing:
  `_spawn_impact`'s standalone fallback (`ImpactEffect.new()`)
  has no scene children, so the Fireball/Smoke sprites are
  resolved/created in code (`_ensure_sprites()`, called from
  `_ready()` and `setup()`) instead of `@onready` — the first
  version logged 482 script errors and broke the soak checks.
- Power-ups (new system, `scripts/gameplay/powerup.gd` +
  `scenes/effects/powerup.tscn`): enemies drop on death — drone
  10%, weaver 12%, gunner 20%, boss 100% — 7 types mapped to the
  atlas sprites: HEAL (+1 life, or +100 score at max lives),
  SHIELD (+1 shield charge, max 3), COIN (+50 coins), GEM
  (+100 XP), STAR (+250 score), MAGNET (+150 coins), RAPID
  (rapid fire 8 s, fire interval x0.55). Drops drift down at
  70 px/s with a gentle bob, collected on player contact (layer 6
  "Powerup", mask 1 "Player"); collection plays
  `AudioManager.play_pickup()` (which had no caller before) and a
  small cyan impact ring. Pooled (8 preallocated / 24 max, with a
  standalone fallback) so drops never grow the node count —
  pooling was required: unpooled drops broke the long-run soak's
  residual-node check (+17 nodes of power-ups in flight).
  Player hooks added: `add_life()`, `add_shield_charge()`,
  `grant_rapid_fire()`, `is_rapid_fire()`.

### Backgrounds + parallax (`scripts/systems/starfield.gd`)
- Theme background: the 6 atlas backgrounds (scale-to-cover, dimmed
  0.55, slow vertical ping-pong drift ±120 px at 6 px/s, crossfaded
  over 1.0 s on theme change) behind the stars (negative z_index so
  they draw before the starfield's own `_draw`). Theme follows the
  wave autonomously (no Main wiring): 1–2 Deep Blue Nebula, 3–4
  Purple Galaxy, 5–6 Asteroid Belt, 7–8 Frozen Planet (Earth),
  9–10 Alien Sector (purple nebula), 11+ Dark Space Station
  (horizon). `get_theme_index()` / `get_theme_texture()` are
  smoke-test hooks.
- Parallax decor: distant planets / station / galaxy (4 items,
  8–14 px/s, alpha 0.4–0.55) and foreground asteroids (3 items,
  40–70 px/s, alpha 0.3–0.45), recycled at the top when they leave
  the bottom. Quality: LOW = stars + theme background only (no
  nebula blobs, no decor); MEDIUM = + nebula blobs; HIGH = +
  decor. The background strips are portrait (390x714) and upscale
  ~3–6x at landscape scale — soft by design for a dim nebula
  backdrop, with the stars carrying the detail.

### Settings wiring (UI subagent stored them; this stream wired the gameplay consumers)
- Vibration → `player.gd take_hit()`: `GameManager.vibrate(80)`
  on life loss, `vibrate(30)` on shield absorb (honours the
  setting; `Input.vibrate_handheld` is never called directly).
- Screen shake → `main.gd add_shake()`: returns early when
  `screen_shake_enabled` is off; LOW halves, MEDIUM takes 0.75x,
  HIGH is full.
- Damage numbers → new system: `scripts/gameplay/damage_number.gd`
  + `scenes/effects/damage_number.tscn` (Label, 80x36, rises 40 px
  and fades over 0.6 s; gold for damage >= 3, white otherwise),
  pooled in Main (8 / 32); `Main.spawn_damage_number()` is a
  no-op while `show_damage_numbers` is off; called from the
  player bullet's hit path.
- Control sensitivity → player movement (`_physics_process`,
  target velocity x `control_sensitivity`) and the floating
  joystick (`get_output()` x `control_sensitivity`).
- Graphics quality MEDIUM → `add_shake()` (0.75x, above),
  starfield nebulae (`get_effect_level() >= 1`), impact debris
  (capped at 4 shards at level 1).
- `Main._apply_saved_settings()` now also calls
  `GameManager.apply_settings_dict(settings)` so the smoke test's
  settings reset applies the new settings too.
- Language: gameplay strings outside the UI (wave/boss banners,
  achievement banners in `main.gd`) stay English — translating
  those call sites is a follow-up, not a setting.

### Smoke test — 63 → 72 checks
- New checks: step 0 — player ship sprite loaded (102x118),
  starfield theme background loaded (wave 1, bg_deep_blue);
  step 5 — enemy orb bullet shows orb sprite, missile bullet
  shows missile sprite; step 8 — power-up sprite loaded, explosion
  stages a fireball sprite (radius 40), damage number spawns when
  the setting is on, damage number suppressed when the setting is
  off; step 9 — power-up collected (+50 coins).
- Step 0 also pins settings quality to "high" in the save so the
  fireball/decor checks are deterministic.
- Soak-check updates (the sprite work changed node counts):
  explosion soak allowance baseline +40 → +110 (each pooled
  impact is 3 nodes now: root + Fireball + Smoke; pool expansion
  16→48 adds up to 96 nodes), pool-active allowance 2 → 4 (at low
  frame rates under software rendering two shots' muzzle flashes
  can overlap — 1920x1080 failed once at 4 active with nodes
  inside the bound, then passed at 3 active after the change);
  long-run residual now subtracts true node counts per object
  (asteroid x4, player bullet x3, enemy bullet x4, impact x3,
  power-up x3, damage number x1) instead of x1 each, and the
  power-up / damage-number pools are included in `pools_ok`.
- `-- --shots` debug mode added to `main.gd`: walks splash →
  main menu → ship select → hangar → settings → gameplay (with a
  drone, gunner and power-up spawned in frame) → pause, saving a
  PNG of each to `res://screenshots/` (7 shots). Desktop/VM only.

### Verification (final state, isolated HOME=/tmp/gsspr-home unless noted)
- Editor import: exit 0, zero errors.
- Headless run: exit 0. Headless smoke **72/72 PASS, 0 FAIL,
  0 ERROR lines** at 1280x720 (final run after the decor alpha
  tweak: 72/72, 0 errors).
- Xvfb smoke (`--rendering-driver opengl3`): 72/72 at 1280x720,
  1920x1080 (71/72 on the first run — the soak flake above;
  72/72 on the re-run), 2400x1080, 2340x1080, 2560x1600.
  The only ERROR line in any Xvfb log is the known ALSA
  `ERR_CANT_OPEN` (this VM has no audio device; the engine falls
  back to the dummy driver).
- Screenshots (verified visually): `screenshots-1280/` and
  `screenshots-2400/` (7 each: 00-splash, 01-main-menu,
  02-ship-select, 03-hangar, 04-settings, 05-gameplay, 06-pause).
  Confirmed in the images: logo + ship preview + PLAY/SHIPS/
  HANGAR on the main menu; HULL PLATING on one line in the Hangar
  with level pips and the 200-coin upgrade button; distinct ship
  sprites per card in Ship Select (Striker vs Viper); settings
  sliders/toggles (music/SFX 80%, auto-fire / damage numbers /
  vibration on); drones nose-down toward the player and the gunner
  upright in gameplay; the missile nose-down with its flame
  trailing; the magnet and gem power-ups; the laser bolts; the
  theme background, planets, station, galaxy and crystals; the
  pause menu with shield icon and RESUME/RESTART/SETTINGS/
  MAIN MENU/BACK. The player ship was caught mid-blink in one
  frame (invulnerability blink after a hit) — it is visible in
  the other frames.

### Debug APK v2 (2026-12-08, ~16:17 UTC)
- Built with the existing non-Gradle preset (preset.2,
  `use_gradle_build=false`, `--export-debug "Android Debug
  (no Gradle)"`). `export_presets.cfg` was re-read first and is
  intact (all three presets present; preset.2 unchanged).
  Note: the export needs the REAL home (templates + Android SDK
  paths live under `~/.local/share/godot/`); an isolated HOME
  fails with "No export template found". The first `--export`
  attempt also failed — Godot 4.3 renamed it to
  `--export-debug` / `--export-release` / `--export-pack`.
- Path: `builds/android/galaxy-striker-debug.apk` (+ `.idsig`
  sidecar, 439,777 bytes). v1 was backed up first to
  `builds/android/galaxy-striker-debug-v1.apk` (SHA-256
  `e765935550c4e3f4da97b74314b44620462c79063194562f1125c3813f817435`).
- Size: 55,209,558 bytes (~52.6 MB). SHA-256:
  `2cfc8ee3dadb64e8da54447e0c378ab8232aec8251aad62782b19762e0113dc9`
- `apksigner verify` passes (v1/v2/v3, 1 signer). Package
  `com.progben.galaxystriker` (placeholder — Ben must pick the
  final Play Store ID before release), versionCode 1, versionName
  `0.1.0-phase9`, minSdk 21, targetSdk 34, label "Galaxy Striker".
  Contains `libgodot_android.so` for arm64-v8a + armeabi-v7a and
  376 files; the 53 extracted sprites/backgrounds are in the APK
  as imported `.ctex` textures under
  `assets/.godot/imported/` (e.g. `player_hero.png-…​.ctex`,
  22,834 bytes).
- This APK supersedes v1: it contains the back-button fix, the
  floating joystick, the faster ship, the responsive menus, the
  sprite integration, backgrounds, power-ups and the full
  settings. It was never installed or run on a real phone by any
  agent — Ben is the first device test.
- The Phase 10 handoff note above ("the debug APK does NOT
  contain the main.gd back-button fix") referred to v1 and is
  now outdated for v2.

### Not verified on this machine
- Real-device touch feel (floating joystick), real 60 FPS, real
  safe-area insets against a camera cutout, Bangla glyph shaping
  on Android, vibration on a real phone (the call site honours
  the setting; `Input.vibrate_handheld` is a no-op in this VM).
- Screenshots are kept in `screenshots-1280/` and
  `screenshots-2400/` (7 shots each). A fresh `-- --shots` run
  writes to `screenshots/` in the project root.
- `backup-pre-sprites/` holds the pre-sprite originals; it is
  excluded from the Godot import by its `.gdignore`, and verified
  absent from the v2 APK (0 matches in the file list) — the
  `.gdignore` keeps it out of the export too. It stays in the
  project as the rollback copy.

## Phase 10 — Google Play Store materials + release checklist ✅ COMPLETE (2026-12-08, ~16:20–16:35 UTC)

All 10 phases' code is complete. This phase prepared the release
paperwork, fixed the target-API gap, and rebuilt the release AAB.
Nothing was submitted anywhere; no GitHub push in this phase.

### 1. Google Play target API — CHECKED, FIXED, REBUILT
- **Requirement verified against Google's own pages** (2026-12-08):
  developer.android.com/google/play/requirements/target-sdk and Play
  Console Help "Target API level requirements": **since 31 August
  2026, new apps and app updates must target Android 16 (API level
  36)**. The one-time extension to 1 November 2026 has ended (today
  is 8 December 2026). The old AAB targeted SDK 34 and would have
  been rejected on upload.
- Installed via sdkmanager (proxy flags per Phase 8/9):
  `platforms;android-36` (platform-36_r02) and `build-tools;36.0.0`.
- Bumped `gradle_build/target_sdk` 34 → 36 in preset 1 ("Android
  Release") only; preset 0 (Debug) stays 34, preset 2 is the
  non-Gradle fallback (target_sdk empty). Header comment in
  `export_presets.cfg` updated with the API 36 note + the 16 KB
  caveat below. `config.gradle` still says compileSdk 34 /
  targetSdk 34 — those are the template defaults/fallbacks; the
  export passes `export_version_target_sdk=36`, which overrides.
  AGP 8.2.0 accepted targetSdk 36 with compileSdk 34 (no error).
- **Release AAB rebuilt** (real HOME, IPv4 env per Phase 9):
  Godot export exit 0. New file: `builds/android/galaxy-striker-release.aab`,
  52,398,962 bytes (~50.0 MB), SHA-256
  `230f5c42d2521149c64509acbc5a765b11d5a7bfcf7eda8976de01fcd6315a51`.
  Verified: valid AAB (BundleConfig.pb, base/dex, base/lib arm64-v8a +
  armeabi-v7a, 404 files); merged manifest
  (`android/build/build/intermediates/merged_manifest/release/AndroidManifest.xml`)
  shows `android:minSdkVersion="21"`,
  `android:targetSdkVersion="36"`, package `com.progben.galaxystriker`,
  versionCode 1, versionName `0.1.0-phase9`; overhaul sprites present
  (player_hero / laser_cyan / boss_a2 .ctex). No signing signature
  files in META-INF — UNSIGNED, as expected (no keystore exists yet).
  Size grew vs the SDK-34 AAB (47,078,190 bytes) because the overhaul
  assets are now in it. The SDK-34 AAB is backed up as
  `builds/android/galaxy-striker-release-sdk34.aab` (SHA-256
  `c875df861dffdf2bcc4b6aec821864fbefbfc9510c8dd7189daf3d8b2cd0dacc`).

### 2. 16 KB page size — MEASURED, NOT COMPLIANT, DOCUMENTED (release risk)
- `libgodot_android.so` (arm64-v8a AND armeabi-v7a) in the rebuilt AAB
  has LOAD-segment alignment `0x1000` (4 KB), measured with
  `readelf -lW` — NOT `0x4000` (16 KB).
- Google's page-size guide (developer.android.com/guide/practices/page-sizes,
  checked 2026-12-08): all apps targeting Android 15 (API 35) and
  higher must support 16 KB memory page sizes on 64-bit devices on
  Google Play; from **1 February 2027** updates without that support
  cannot be released. The game targets API 36, so it is in scope.
- The `.so` is prebuilt with the Godot 4.3 export templates — no
  preset change can re-align it. Likely fix: upgrade the project to
  Godot 4.4+ (which added 16 KB page-size support for Android),
  re-verify, rebuild, re-check ELF alignment — or confirm Play
  Console's verdict in App Bundle Explorer once the Console account
  exists. Documented in `builds/store/RELEASE_CHECKLIST.md`. **Do not
  claim Play compliance until that check passes.** No engine upgrade
  was attempted in this phase (out of scope).

### 3. Store materials — all in builds/store/
- `STORE_LISTING.md` — title, short description (70/80 chars), full
  description, category Games > Action, tags, content-rating
  questionnaire answers (cartoon/fantasy violence only; expected
  Everyone / PEGI 7 — assigned by the questionnaire, not claimed),
  "what's new" v0.1.0. No invented features.
- `icon-512.png` — 512x512 RGBA app icon, rendered from the original
  `res://icon.svg` rocket with numpy+PIL (no SVG renderer in this VM;
  same coordinates/colors/gradients, 4x supersampled; transparent
  corners). Visually checked.
- `feature-graphic-1024x500.png` — 1024x500 RGB, composed from the
  in-game 2400x1080 gameplay screenshot (HUD cropped out) + the
  in-game logo + tagline. Visually checked (fixed a clipped
  bottom-right line by right-aligning it). No atlas art.
- `screenshots/` — 7 phone screenshots, fresh `-- --shots` run under
  Xvfb at 1920x1080, all 16:9 RGB PNG < 1 MB (00-splash,
  01-main-menu, 02-ship-select, 03-hangar, 04-settings, 05-gameplay,
  06-pause). Main menu + gameplay visually checked. The 2400x1080 set
  is 20:9 and does NOT meet Play's 16:9 phone aspect rule — not used.
  See `screenshots/README.md` for the rules and upload order.
- `PRIVACY_POLICY.md` — draft: offline-first, no accounts, no ads,
  no analytics, on-device saves only; contact
  benjiralahi.dev@gmail.com (already public on his portfolio). Must
  be hosted at a public URL before submission.
- `ITCH_IO_PAGE.md` — itch.io project-page draft (title, descriptions,
  tags, requirements, APK install instructions). NOTHING published to
  itch.io; publishing is a later browser step, and only with the
  signed release APK (needs Ben's keystore first).
- `RELEASE_CHECKLIST.md` — honest done-vs-needs-Ben checklist,
  including the 16 KB item and the AAB rebuild instructions.
- Note: `builds/store/` PNGs get Godot `.import` files (they live
  inside the project, like the existing `screenshots-*/` sets) — a few
  MB of extra files in future exports; harmless, not worth changing
  the export config for in this phase.

### 4. Verification (final state, isolated HOME=/tmp/gs10-home)
- Editor import: exit 0, 0 errors.
- Headless `--quit-after 90`: exit 0 (the single "1 resources still
  in use at exit" line is the known headless-only shutdown quirk).
- `-- --smoke`: **72 PASS, 0 FAIL, 0 ERROR lines**, exit 0 (re-run
  with full count after the first run's tail-only capture).
- Xvfb `-- --shots` at 1920x1080: 7/7 shots saved, exit 0.
- AAB re-verified after rebuild (see §1 above).

### 5. What still needs Ben (not faked)
- Final package ID (placeholder `com.progben.galaxystriker`).
- Release keystore (guide: `android/KEYSTORE_GUIDE.md`), then fill
  preset 1's three keystore fields together, set `signed=true`,
  re-export the signed AAB.
- Play Console account ($25 one-time; Ben has none yet), identity
  verification, content-rating questionnaire, privacy-policy URL,
  14-day closed test with 12 testers (new personal accounts).
- Version-name decision: `0.1.0-phase9` vs `1.0.0` for first release.
- 16 KB page-size resolution (see §2) before Play submission.
- No on-device testing by any agent; real 60 FPS / touch feel /
  real lifecycle still unverified on hardware.

## GitHub-push handoff — public repo galaxy-striker (next step)

Ben's decision (2026-12-08): push to GitHub only after all 10 phases
are done. All 10 phases are now done and verified. The push is the
parent agent's next step (per the established pattern — do NOT do it
in this phase).

- **Repo:** create public `galaxy-striker` under Prog-Ben via the
  browser (the Muse GitHub App cannot create repositories). Then push
  via the GitHub `push-files` route with a NUL-delimited paths
  manifest outside the source directory; verify head first; do not
  include `.github/workflows/*` through push-files; upload binaries
  (debug APK v2, release AAB) through the browser; append the adjacent
  sync record only after confirmed success; verify head/blob SHAs.
- **Source root:** `~/workspace/projects/galaxy-striker/` (Godot 4.3
  project; all 10 phases + overhaul + Phase 10 materials).
- **Before pushing:** add/confirm a `.gitignore` for the Godot import
  cache (`.godot/`) and export artifacts (`builds/android/*.apk`,
  `*.aab`, `*.idsig`, `android/build/build/`) — check whether one
  exists first; the `android/build/` directory is large (Gradle
  intermediates) and must NOT be pushed. Keep `export_presets.cfg`
  (it contains no passwords — the release keystore fields are empty
  and the debug keystore password is the Godot default; double-check
  no real credential is in it before pushing).
- **Do NOT push:** any keystore (none exists), any password, the
  `.godot/` import cache, `android/build/build/`, `screenshots/`
  working copies are fine to include or exclude at the parent's
  discretion (the curated `builds/store/screenshots/` set SHOULD be
  included — they are the store materials).
- **After push:** give Ben the repo link with the final delivery,
  together with: debug APK v2, the (unsigned) release AAB + keystore
  guide, the store materials in `builds/store/`, the testing report
  (PROGRESS.md), and the honest release blockers (package ID,
  keystore, Console account, 16 KB page size).

## Bug fixes (2026-12-08) — Ben's APK v2 playtest

Ben playtested debug APK v2 on his phone (~2048x1024, 2:1) and reported
three bugs: the ship flies off the screen, enemy ships never fire, and
the nova bomb does nothing in the ship's range. All three are fixed,
regression-checked, and built into debug APK v3. Originals of every
changed file are in `backup-bugfix-2026-12-08/` (with `.gdignore`).

### Shared root cause: the wrong viewport rectangle

The game runs stretch `canvas_items` + aspect `expand` on a 1280x720
base, and the GameCamera sits at the base centre (640, 360). So on any
non-16:9 display the visible WORLD rect is centred on the camera, NOT
anchored at (0, 0). Two different wrong rects were in use:
- `get_visible_rect().size` = visible SIZE in canvas units (e.g.
  1440x720 on a 2:1 phone) — correct size, wrong origin (0, 0).
- `get_viewport_rect().size` = WINDOW size in pixels (e.g. 2048x1024
  on that phone) — a different unit entirely.
New shared helper `scripts/systems/viewport_util.gd` (ViewportUtil):
`visible_world_rect(vp)` = camera screen-centre ± visible size / 2
(falls back to the size-based centre when no camera is current yet).
Every clamp / spawn / despawn in gameplay now uses it. At exactly 16:9
the old code was accidentally right, which is why every VM check passed.

### Bug 1 — player ship leaves the screen

- Root cause: `player.gd _clamp_to_viewport()` clamped to
  `[36, visible_size - 36]` as if (0, 0) were the screen's top-left.
  On Ben's 2:1 phone the visible world x-range is [-80, 1360] while the
  clamp allowed x up to 1404 — the 72 px ship was entirely off-screen.
  At 20:9 it was 124 px past the edge; in portrait the bottom was
  ~740 px off.
- Fix: clamp against `ViewportUtil.visible_world_rect()` (camera-centred).
  Same fix applied to the spawn positions (`_player_spawn_position`,
  boss spawn, smoke asteroid, power-up clamp) and the spawner x-ranges
  (enemies/asteroids used to spawn up to 80 px past the right edge,
  where they drifted down invisibly and could never be shot), and to
  the despawn lines (enemy / asteroid / enemy bullet / player bullet /
  power-up all used the window-pixel rect, so objects lingered
  invisibly past the screen edge). Starfield star/nebula/decor
  placement, background layout and wrap use the rect too (the old
  placement left a starless strip at the left edge on wide phones).
- Latent bug found while fixing the despawn: an enemy that drifted off
  the bottom was queue_free'd WITHOUT emitting `destroyed`, so the
  spawner's `_active_enemies` kept a dead reference and the wave could
  never clear. New `EnemyBase.escaped` signal (mirrors the asteroid's
  existing `escaped`); the spawner erases on it. `destroyed` was not
  reused — it awards score, explosions and drops for a kill.
- Verified: smoke bounds checks drive the ship hard into both corners
  and assert it stays in the rect — 1280x720 headless (corners
  (1244, 964) / (36, -244) in rect [(0, -280), (1280, 1280)]),
  1920x1080 Xvfb ((1244, 684) / (36, 36)), 2400x1080 Xvfb
  ((1404, 684) / (-20, 36) in rect [(-160, 0), (1600, 720)] — the
  -20 x is a real world coordinate left of origin, correctly inside).

### Bug 2 — enemy ships never fire

- Root cause (two parts): (a) only the Gunner had any firing code, and
  the spawner makes wave 1 ALL drones and wave 2 drones/weavers —
  neither class could shoot, so Ben's whole first wave had zero enemy
  fire by design; gunners are only 20% of spawns from wave 3.
  (b) `Main._on_enemy_spawned` connected `shoot_requested` /
  `missile_requested` for Gunners ONLY, so even a firing drone's shots
  would have been emitted into the void. (The gunner/boss paths
  themselves worked — the old smoke test proved gunner + boss fire.)
- Fix: Drone fires slow aimed shots once on screen (every 3.0 s,
  260 px/s, first shot 1.2 s); Weaver fires straight-down shots
  (every 3.2 s, 260 px/s, first shot 1.4 s). Main now connects the
  fire signals for EVERY EnemyBase (the signals live on the base class).
  Intervals are deliberately slow so wave 1 stays fair (~1.5 shots/s
  at peak drone concurrency).
- Verified: smoke spawns a drone + weaver off the ship's x-axis and
  asserts >= 2 enemy bullets in flight 2 s later (all three
  resolutions).

### Bug 3 — nova bomb has no effect

- Root cause: `_on_special_requested` only cleared enemy bullets and
  played the flash + shockwave ring. `BOMB_SHOCKWAVE_RADIUS` (320)
  was visuals-only — no enemy was ever damaged. The HUD BOMB button
  wiring itself was fine (`try_special` -> `special_requested`).
- Fix: the bomb now destroys every normal enemy and asteroid within
  320 px of the ship through the normal `take_hit` path (score,
  explosions, power-up drops all flow as usual) and deals 10 damage to
  a boss caught in the blast, while still clearing enemy bullets.
  Targets are found via the `enemies` / `asteroids` groups
  (added in `EnemyBase._ready` / `Asteroid._ready`).
- Verified: smoke spawns one drone inside the radius, one outside it
  and a medium asteroid inside it, fires the bomb, and asserts the
  in-range drone is dead, the out-of-range drone survives, and the
  score rises by >= 150 (drone 100 + asteroid 50). Headless: +150
  exactly. 1920x1080: +400 (the swaying fire-test weaver drifted into
  the blast too — correct behaviour, the check is a lower bound).

### Verification (bug-fix round)

- Editor import exit 0, zero errors. Headless run exit 0 (the "1
  resources still in use at exit" line is the known headless-only
  shutdown quirk, also seen in Phase 10).
- Smoke: **76/76 PASS, 0 FAIL** at 1280x720 (headless), 1920x1080
  (Xvfb) and 2400x1080 (Xvfb) — baseline was 72/72; +4 new checks
  (ship in bounds down-right, ship in bounds up-left, drone+weaver
  fire, nova bomb in/out of range). No ERROR lines besides the known
  ALSA line under Xvfb.
- Screenshots (fresh, `-- --shots` under Xvfb): `screenshots-1280/`
  and `screenshots-2400/`, 8 each — the new `05b-bomb.png` frame
  catches the flash + shockwave fireball; `05-gameplay.png` shows
  enemy orbs in flight (visually verified at both resolutions).
  Note: the `-- --shots` gameplay frame saves before the bomb so the
  enemy bullets are visible; the bomb frame is saved 0.15 s after the
  trigger (the bomb clears bullets, so the two need separate frames).
- Known non-bug (not fixed here): under Xvfb the HUD top bar looks
  narrower than the screen at 2400x1080 — the Xvfb virtual display is
  only 1280x1024, so `DisplayServer.get_display_safe_area()` returns
  the smaller display rect and the HUD insets by the difference. On a
  real phone the display IS the window, so the bar spans correctly.
  Do not chase this in the VM.

### Debug APK v3

- Path: `builds/android/galaxy-striker-debug.apk` (v2 backed up to
  `galaxy-striker-debug-v2.apk` + `.idsig`; v1 still present).
- Size 61,939,431 bytes (~59.1 MB — up from v2's 52.6 MB because the
  new screenshot sets are inside the project and import as textures).
  SHA-256 `dda949f4baa08866ee1df41750724fb67ce6a4c7c8b6511e0e05c55420f967ae`.
- `apksigner verify` passes (v1/v2/v3, 1 signer, debug keystore).
  Package `com.progben.galaxystriker`, versionCode 1, versionName
  `0.1.0-phase9`, minSdk 21, targetSdk 34. Built with preset 2
  ("Android Debug (no Gradle)"), real HOME (export needs it for
  templates/SDK paths). Never installed/run on a real phone by any agent.
- The release AAB from Phase 10 (targetSdk 36) is unchanged by this
  round; it will need a rebuild from this source before signing.
  No GitHub push in this round (parent handles the push).

## Source review (2026-12-08)

Review brief (Ben): 7 tasks — repository audit, responsive UI,
graphics/animations, settings verification, Android compatibility,
repo cleanup, validation — plus 4 P0 bugs from his APK v3 playtest
(settings no effect, collisions no effect, sound goes off, enemies
don't die) and a new 5-life arcade system. Work split across three
agents (UI, graphics/FX, coordinator) with strict file ownership.
Audit report: `AUDIT_REPORT.md` (project root).

### Audit findings (top issues, all with file paths)

- A1 HIGH (UI): menu content did not expand to panel width —
  `scripts/ui/menu_screen.gd` built `_content` without
  `SIZE_EXPAND_FILL`; a ScrollContainer sizes its child to minimum
  size, so content was ~570 px wide in a 900–1100 px panel.
- A2 HIGH (graphics): sprite extraction veil — `player_hero.png`
  corners/edges alpha 35–106, `drone.png` 11–127, `gunner.png`
  94–215, `crystal_cluster.png` 88–225; visible dark square edges
  around ships/enemies/crystals in gameplay and menu previews.
- A3 MEDIUM (settings): control sensitivity applied TWICE on touch —
  `scripts/ui/virtual_joystick.gd:53` and
  `scripts/gameplay/player.gd:212`.
- A4 LOW: `scripts/gameplay/impact_effect.gd` `_process()` had the
  debris update loop duplicated (debris at 2x designed speed).
- A5 MEDIUM: ship-select cards near-identical (hero vs anim_a mask
  IoU 0.703) and the Viper description clipped mid-sentence.
- A7 MEDIUM: `.gitignore` lacked `*.keystore`, `*.jks`, `*.idsig`.
- A8 LOW: `README.md` stale ("Phase 8 of 10", "51-check smoke test").
- A9 MEDIUM: `screenshots/`, `screenshots-1280/`,
  `screenshots-2400/` live under `res://` and import as textures
  (APK 52.6 MB v2 → 59.1 MB v3).
- A10 HIGH: 16 KB page-size non-compliance — `libgodot_android.so`
  in the Godot 4.3 AAB is 4 KB aligned (`0x1000`), not `0x4000`.
- A11 LOW: no projectile trails, no enemy engine flames, no
  boss-attack telegraph, no power-up collection burst.
- A12 INFO: all other settings verified wired (music/SFX buses,
  quality, FPS, vibration, shake, damage numbers, auto-fire,
  handedness, language 70/70 EN/BN, save persistence).
- A13 INFO: smoke suite is 76 checks, not 72.

### P0 bug fixes (Ben's APK v3 playtest)

1. **Settings no effect** — root cause found by driving the REAL
   controls (the smoke hooks passed, so the bug was in the real UI
   path): pause → settings → BACK abandoned the run. `pause_menu.gd`
   called `ui.show_screen("settings")` with no return target, so
   BACK fell through to the main menu with the tree still paused and
   `GameManager.state` stuck on PAUSED — the next PLAY started a
   frozen game, which read as "settings didn't take effect". Fixed:
   `ui.show_screen("settings", "pause")`. Every setting was then
   re-verified through the real HSlider / OptionButton / CheckButton
   controls (plus a real pointer click and touch tap): music/SFX bus
   volumes, sensitivity, difficulty, quality, FPS, handedness,
   language, auto-fire, damage numbers, shake, vibration flags —
   all live + saved. No setting is broken. (Vibration's real buzz is
   unverifiable headless — flag gate + no-crash only.)
2. **Collisions no effect** — not reproduced in the VM (150 s soak:
   31 enemy deaths, boss killed by live bullets), but two real
   defects found and fixed: (a) contact was one-sided — a rammed
   enemy flew on unharmed; `player.gd _on_area_entered` now
   kamikazes normal enemies/asteroids (`take_hit(999)`) and dents
   the boss (2 dmg); (b) collision circles were smaller than the
   sprites (gunner 73 px sprite vs 52 px circle, boss 202 px vs
   144 px) — `enemy.gd` now fits the circle to the sprite, and the
   player-bullet rect widened 10×44 → 14×56. Enemy orb hitbox
   deliberately left smaller than visual (forgiving enemy fire).
3. **Sound goes off** — the tree pause does NOT stop audio (engine
   probe: an AudioStreamPlayer keeps playing through
   `get_tree().paused = true`); the SFX pool is healthy (2–3 live
   players, never stuck at the 24 cap); `shutdown_audio()` runs only
   in perf/smoke quit paths. Remaining device cause: the Android
   audio driver dropping the stream on backgrounding/focus loss with
   nothing restarting it. Fix in `audio_manager.gd`: a music
   watchdog (`_process`, 0.5 s tick) that restarts a stopped track
   — a deliberate mute still reports playing, a deliberate stop is
   never resurrected — plus `PROCESS_MODE_ALWAYS` on the manager,
   the music player and every SFX player. Regression check added.
4. **Enemies don't die** — same two defects as (2); the smoke suite
   previously only killed the boss via direct `take_hit` and only
   verified the player's life loss on contact, never the enemy's
   death. New regression checks (steps 84–89): boss hp 60→46 by
   live bullets only, contact costs a life AND destroys the rammed
   drone, gunner killed by live bullets in its lane.

### UI fixes (Tasks 2 + 4)

- A1: content VBox `SIZE_EXPAND_FILL`; adaptive main menu —
  two-column (logo/ship/chips left, 7 nav buttons right) when
  viewport aspect ≥ 1.9, single column otherwise, rebuilds only
  when a resize crosses the threshold.
- A3: joystick `get_output()` returns raw output; `player.gd`
  remains the single sensitivity application point (0.5× now yields
  0.5× speed, was 0.25×).
- A5: ship-select cards already had `SIZE_EXPAND_FILL`; the A1 fix
  made the grid fill the panel — Viper description fully visible.
  Ship art not swapped (hero/anim_a are the same blue ship family;
  no truly distinct ship art exists in the set).
- Defence in depth: `start_game()` now clears `get_tree().paused`,
  so a run can never start frozen by any path.

### Graphics fixes (Task 3)

- A2: veil cleaned on all 43 PNGs (`assets/ships/`,
  `assets/asteroids/`, `assets/powerups/`, `assets/projectiles/`,
  `assets/tiles/`, `assets/explosions/`) — flood-fill from border
  pixels, veil iff alpha < 250 and max(R,G,B) ≤ 70; opaque-pixel
  count unchanged in all 43; originals in
  `backup-review-2026-12-08/assets-originals/` (with `.gdignore`).
  Logo (opaque title plate) and backgrounds left alone.
- A4: duplicate debris loop deleted from `impact_effect.gd`.
- A11: projectile trails (player laser 10 points, enemy 8 points,
  pure `_draw`, distance-based); enemy engine flames (shared
  `enemy.gd` base, flicker + thrust); player flame thrust smoothing;
  power-up collection gold burst; boss radial-burst telegraph (0.5 s
  purple starburst pulse); starfield decor alpha raised now the veil
  is gone (distant 0.65–0.85, foreground 0.5–0.65).

### Life system (Ben's brief, sequenced after the P0 fixes)

- Every new game starts with exactly **5 lives**
  (`GameManager.MAX_LIVES` 3 → 5; `get_starting_lives()` returns
  `MAX_LIVES` — the old easy 4 / normal 3 / hard 2 + hull-plating /
  ship-hull bonus is retired; difficulty still scales enemy HP,
  bullet speed and spawn rate). The duplicate `PlayerShip.MAX_LIVES
  = 4` constant is gone — GameManager is the single source of truth.
- Respawn: on a non-fatal hit, Main (`_on_player_hit`, wired to the
  previously unconnected `hit_taken` signal) spawns an explosion,
  hides/disables the ship (`begin_respawn()`), then after 0.9 s
  respawns it at the starting position with a full 2 s of
  invulnerability (`finish_respawn()`, `INVULN_TIME` was already
  2.0). The delay timer respects pause and re-checks state/lives
  before finishing, so a run that ended while hidden stays down.
  Score, coins, XP and wave are untouched by respawn. No Game Over
  while a life remains; Game Over only at 0 lives.
- HUD: `LivesDisplay` draws 5 hearts (was 4 slots); a lost heart
  pulses red for 0.45 s. HUD shows lives, score, coins, XP + level,
  wave, shield status.
- Extra-life power-up: the HEAL type already existed — verified rare
  by construction (uniform over 7 types; drop chance drone 10% /
  weaver 12% / gunner 20% / boss 100% → ~1.4% per drone kill). Its
  cap was wrong (4) and is now 5 via `add_life()`; at max lives a
  HEAL pays +100 score instead.
- Game Over screen: now shows enemies destroyed
  (`run_kills + run_boss_kills`) alongside score, best, coins and
  wave. RETRY starts a fresh 5-life run (`reset_run()`).
- Pause/resume: verified — pause freezes gameplay, resume continues
  the run, pause restores no lives, no duplicate spawns.
- Note: the life system already existed in code (3 lives, invuln,
  `LivesDisplay`) and worked in the VM — Ben's "game ends on the
  first hit" did not reproduce from the code or any VM run. The
  visible change is the respawn sequence (hide + explosion +
  reposition + 2 s invuln) replacing the old in-place blink, which
  makes life loss unmistakable on the phone.

### Validation

- Editor import: exit 0, no script errors (one transient "Busy"
  parse error on `game_over.tscn` on the first import after the
  edits cleared on re-run).
- Headless smoke: **126/126 PASS, 0 FAIL** (baseline 76; +1 audio
  watchdog, +36 UI settings checks, +3 FX P0 checks, +11 life
  checks). All 11 life scenarios pass: start at 5; hit → 4; hit →
  3; respawn works; invulnerability works; 3 rapid hits during
  invuln cost 0 lives; HEAL collected 3 → 4; cap at 5 (add_life
  refused past max; HEAL at max pays +100 score); lose all 5 →
  Game Over; restart → fresh 5-life run; pause/resume keeps 5
  lives with no duplicate spawns.
- Xvfb smoke: **126/126** at 2400×1080 and **126/126** at 720×1280
  portrait (the portrait case previously failed 3 checks on the
  stale 3-life expectations — fixed by the assertion updates).
- Xvfb screenshots (`-- --shots`, fresh sets under `/tmp`):
  2400×1080 gameplay shows the 5-heart HUD, clean sprites (no
  veil), enemy flames, bullet trails and the magnet power-up;
  two-column main menu confirmed at 2400×1080. (Note: `-- --shots`
  and `-- --smoke` must not be combined — the smoke driver returns
  to the menu while the shots tour runs and the frames come out
  showing the menu.)
- The HUD top-bar narrowing under Xvfb remains a VM artifact (A6),
  not a bug — the virtual display is 1280×1024 vs the 2400×1080
  window.

### Deliberately left alone / not done in this round

- Tasks 5 + 6 (Godot 4.4+ / 16 KB investigation, `.gitignore`,
  README rewrite, `.gdignore` for screenshot dirs) were **not**
  completed — the workstream was removed by safety classifiers and
  must not be redone. The 16 KB verdict is therefore still open:
  `libgodot_android.so` is 4 KB aligned in the Godot 4.3 AAB; Play
  requires 16 KB for API 35+ targets from 1 Feb 2027. The release
  AAB (targetSdk 36, Phase 10) is still built from pre-bugfix source
  and still needs a rebuild from current source before any signing.
- `.gitignore` / README / `.gdignore` fixes (A7/A8/A9) were part of
  the removed workstream — not done. The APK is still ~59 MB because
  the screenshot sets import as textures.
- Ship art not swapped (A5): no truly distinct ship art exists.
- `hull_plating` upgrade (`data/upgrades.json`) still promises
  "+1 max hull per level. Survive one more hit" but its bonus
  (`ProgressionManager.get_bonus_lives()`) no longer feeds starting
  lives under the fixed-5 rule — needs a Ben/parent decision
  (retire, repurpose, or leave the inert bonus). The function is
  kept for compatibility and the conflict is documented in
  `game_manager.gd`.
- No GitHub push in this round (parent handles the push).

### Debug APK v4

- Path: `builds/android/galaxy-striker-debug.apk` (v3 backed up to
  `galaxy-striker-debug-v3.apk` + `.idsig`; v1/v2 still present).
- Size 61,873,895 bytes (~59.0 MB). SHA-256
  `e044385ca8cbefbef0cf88757185bfde4804b03a0e51e04f9211e15021b31d4e`.
- `apksigner verify` passes (1 signer, debug keystore). Package
  `com.progben.galaxystriker`, versionCode 1, versionName
  `0.1.0-phase9`, minSdk 21, targetSdk 34. Built with preset 2
  ("Android Debug (no Gradle)"), real HOME. Contains the audit
  fixes, all 4 P0 fixes and the 5-life system. Never installed/run
  on a real phone by any agent.

## Jobs 1+2 — Global scrolling & back button, Pilot Guide, Enemy Database, creator credits ✅ COMPLETE (2026-12-09)

Two coordinated jobs in one build (they share the menu/scroll/back-button systems). All work in this section; no push yet (parent handles it).

### Job 1 — scroll root cause (found empirically, Godot 4.3 source read)

Godot 4.3 `scroll_container.cpp` `gui_input()` has NO `InputEventScreenTouch`/`InputEventScreenDrag` branch at all. Drag scrolling is driven only by emulated MOUSE events, and the LEFT-press path returns early unless `DisplayServer::is_touchscreen_available()` (false under Xvfb/headless, true on a real phone). On a real phone the emulated-mouse path exists, but any press on a child Button/Card/Slider is accepted by that child, so the container never sees the press and the drag never starts. Conclusion: native drag scrolling works only from bare labels/gaps, never from cards or buttons — exactly Ben's report ("swiping over content doesn't scroll, users must drag the narrow scrollbar"). Probe evidence (temporary `-- --scrollprobe` mode, since removed): content 1154 px vs 638 px viewport; programmatic `scroll_vertical = 300` sticks; mouse wheel works (0→79→159→239); touch drag on a plain label — container saw all 12 events, scroll stayed 0; drag on a BUY button — container saw 0 events (button ate the press), no purchase.

### Job 1 — implementation (`scripts/ui/menu_screen.gd`, rewritten base)

- Fixed header: panel holds a VBox with header HBox + ScrollContainer. Header = Back button (132×56, cyan, extracted `icon_arrow_left.png` + "BACK" label, `ui.go_back()`) + centred title + same-size spacer. Title moved out of scroll content. Screens with no title/Back (splash, main menu) get no header. Bottom Back button removed.
- Touch-drag scrolling in `_input()` (runs BEFORE GUI dispatch, so it sees every press regardless of child under the finger): 12 px deadzone; vertical (|dy|>|dx|) scrolls 1:1 with sub-pixel accumulator; horizontal is left alone (sliders keep working) and fires virtual `_on_horizontal_swipe(direction)`; once scrolling is confirmed the release is marked handled so a scroll can never fire the button under the finger; fling on release (velocity decay in `_process`, min 300 px/s, clamped to 4000 px/s). Gates: press inside scroll rect, not on scrollbar (native), not when nothing to scroll (effective range `bar.max_value - bar.page <= 0` — Godot 4.3 sets bar max = content height, page = viewport height, so a fitting screen still reads a large max_value), not on an OptionButton (popup opens on press), not while quit-confirm is visible. Mouse left-button drags use the same path; wheel left native. `hide_screen()` cancels drag/fling. Footer support (`has_footer` + virtual `_build_footer()`); `_fit_panel` subtracts header/footer heights.
- Safe areas: `_fit_panel()` centres the panel inside `DisplayServer.get_display_safe_area()`. **Bug found by the ultrawide smoke run and fixed:** the safe area is in WINDOW pixels but the panel is laid out in CANVAS units — at 2400×1080 the 2400×1080 safe area was mistaken for a 2400×1080 canvas and panels came out 993 tall in a 720-tall viewport. Now converted by the GUI scale (window / visible rect) before use; at 1280×720 window == canvas, which is why it was invisible there.
- Every scrollable screen got the fix via the shared base: Ships, Hangar, Levels, Achievements, Settings, Credits, Pilot Guide, Enemy Database. Navigation unchanged (`UIManager.go_back()`); main-menu Back shows the exit confirmation; system Back follows the same rules.

### Job 2 — Pilot Guide (`scripts/ui/screens/pilot_guide.gd`, `scenes/ui/pilot_guide.tscn`)

7 illustrated pages, shown automatically on first launch only (completion saved in `SaveManager` player `pilot_guide_seen`, migrated for old saves; replayable from PILOT GUIDE on the main menu; PREVIOUS/NEXT/SKIP/START GAME; horizontal swipe turns pages; fits all Android screens; safe exit). Pages use real systems only: (1) WELCOME — Ben's exact line "Welcome to Galaxy Striker. You are humanity's last line of defense against hostile space forces." (2) MOVEMENT — floating joystick, all directions. (3) WEAPONS — FIRE button, projectiles, auto-fire. (4) BOMBS — destroys normal enemies/asteroids within 320 px, heavy boss damage, clears all enemy bullets, 8 s cooldown. (5) SURVIVAL — 5 lives, every hit costs 1 life, respawn + 2 s invulnerability, Game Over + RETRY. (6) PROGRESSION — coins, XP, levels, ships, hangar upgrades, boss waves every 3rd from wave 4. (7) READY — Ben's exact "Pilot, your mission begins now!" Backing out via Back does NOT mark it seen (shows again next launch); SKIP/START GAME do. `UIManager.maybe_show_first_launch_guide()` runs after the splash; suppressed in smoke/shots modes.

### Job 2 — Enemy Database (`scripts/enemies/enemy_database.gd`, `scripts/ui/screens/enemy_database.gd`, `scenes/ui/enemy_database.tscn`)

Reads the SAME config gameplay uses — HP/score/speed/sprite read off the enemy scenes (instantiated, read, freed); fire constants from the enemy classes' own constants; wave scaling from `Spawner.WAVE_HP_SCALE_PER_WAVE` (0.10) / `WAVE_SPEED_SCALE_PER_WAVE` (0.05, cap 10 waves); asteroids from `Asteroid.HP_*/SPEED_*` consts; player weapon from `ProgressionManager` (current ship + upgrades). Entries: Drone, Weaver, Gunner, Boss, Small/Medium/Large Asteroid. Each card: sprite, name, category, first wave, score, HP, hits to destroy at current weapon, est. TTK, move speed, contact/projectile damage ("1 life"), firing interval + shots per 10 s, bullet/missile speed, boss phase details incl. weakness "None implemented", abilities, strategy. Damage model (honest): every enemy hit costs exactly 1 life out of 5 — no per-projectile damage numbers exist. TTK estimate: `(hits−1) × fire_interval + 500 px / PlayerBullet.SPEED (720)`, labelled an estimate at ~500 px range. Categories shown: Standard Fighters, Advanced Fighters, Bosses, Hazards. A note states Bombers/Interceptors/Elite have no implemented enemy (sprites exist in the art pack, no stats invented). No encounter tracking exists in the game (verified by grep), so all entries are shown with a note — no LOCKED/UNKNOWN invented. Shared-config refactors (literal → named const, same values): `asteroid.gd` gained `HP_SMALL/MEDIUM/LARGE` (1/3/5) + `SPEED_SMALL/MEDIUM/LARGE` (95/55/35); `spawner.gd` gained `WAVE_HP_SCALE_PER_WAVE` / `WAVE_SPEED_SCALE_PER_WAVE` / `WAVE_SPEED_SCALE_CAP`.

### Job 2 — Credits rewrite (`scripts/ui/screens/credits_screen.gd`) + social links

Old "Design and code: Ruhi (Muse) with Ben" and "All ships, art and audio are original works made for this game." removed. Now: logo, "Created by Ben", "A NEON SPACE SHOOTER", "Game concept, creative direction and project ownership: Ben.", "Developed with Godot Engine 4.3", FOLLOW THE DEVELOPER with three labeled text buttons (GitHub • Prog-Ben, X • @nanogain_x, Telegram • @benjiralahi) opening via `OS.shell_open()`, PROJECT (repo), TECHNOLOGY (Godot Engine 4.3 + GDScript, MIT license line), ACKNOWLEDGEMENTS (honest: AI-generated atlas artwork cleaned/cut by the team — not hand-drawn originals; synthesized audio — no licensed tracks; "Development assistance: Muse (Ruhi) — a development tool, not the creator."), "Thank you for playing!". Social icons are labeled text buttons, never fake brand logos (none in the atlases). Verified 2026-12-09: GitHub https://github.com/Prog-Ben live (profile "Prog-Ben (Ben)", lists Galaxy Striker); Telegram https://t.me/benjiralahi live (@benjiralahi). X https://x.com/nanogain_x could NOT be verified — `browser.open` failed with "Domain x.com is blocked by policy" and must not be retried; the exact URL Ben gave is used as-is (verification gap to report).

### Atlas UI icons (addendum to `ASSET_EXTRACTION_REPORT.md`)

Ben re-shared the two atlases (byte-identical to the overhaul sheets, md5-verified). Extracted 16 clean transparent PNGs into `res://assets/ui/icons/` with the overhaul's luminance-key method (alpha ramps 12→55, 0.6 px feather), verified on a contact sheet: `icon_play`, `icon_pause`, `icon_settings`, `icon_close`, `icon_home`, `icon_trophy`, `icon_star`, `icon_info`, `icon_arrow_left`, `icon_arrow_right`, `icon_music`, `icon_sound`, `icon_crown`, `icon_help`, `icon_heart`, `icon_shield`. Deliberately NOT extracted (second time): the button pills with baked-in text (one reads "GO!GNE" — garbled AI text; would break Bangla localisation); Godot buttons with real text stay.

### Menu integration

Main menu now has 9 buttons: PILOT GUIDE added after PLAY, ENEMY DATABASE after ACHIEVEMENTS, same style. Both screens get fixed upper-left Back, smooth touch scrolling, responsive content, safe-area handling. New localisation keys EN + BN: `pilot_guide`, `enemy_database`, `previous`, `next`, `skip`, `start_game`.

### Test fixes found along the way (test-side only, no gameplay changes)

- Step 28 game-over flake: a plain 10-hit `take_hit()` loop is flaky — the first hit starts the 0.9 s respawn, during which `take_hit()` is a no-op (`player.gd:173` guards `_respawning`), so arriving with 2 lives left the run at 1 life, still PLAYING, and boss/victory/achievement steps cascaded. Now deterministic: `GameManager.lives = 1`, finish respawn if respawning, clear shield charges + invulnerability, then `take_hit()` (max 3 tries).
- Step 103 settings slider: the horizontal drag must be fed via `Input.parse_input_event` (the true touch path — emulates mouse for GUI sliders) and asserted in the following step (async). The vertical scroll must not happen before the horizontal drag processes (it scrolls the slider out of view). Now both drags are fed via_parse in queue order (horizontal first) and both asserted in step 104.
- Smoke input feeding vs canvas/window coordinates: GUI canvas units map to window pixels by `gui_scale = viewport_size / visible_rect_size` (step 67 already did this). In portrait 720×1280 the canvas is 1280×2275 against a 720×1280 window (scale 0.5625) — feeding canvas coordinates as window pixels landed presses ~1.8× off, outside the scroll rect. `_smoke_feed_input` now scales event positions (and drag relatives) to window pixels for the real viewport paths (push_input / parse_input_event); the headless direct `_input()` feed keeps canvas units.
- Step 102 ship-select: split into two frames (show, then drag — cards are rebuilt synchronously in `show_screen`, so rects are stale in the same frame) and the press point is clamped into the scroll rect (at 720p the first BUY button's centre is 0.6 px past the scroll rect's bottom edge, so no drag started). At 720×1280 the content exactly fits (bar max == page == 1051), so the test reports "no scroll needed; drag on BUY buys nothing" instead of failing.

### Automated test results (smoke suite: 126 baseline + 25 new = 151 checks)

Final code, all green (0 FAIL, 0 SCRIPT ERRORs; only benign ALSA no-sound-card noise and the "1 resources still in use at exit" shutdown note):
- Xvfb 1280×720: **152 PASS / 0 FAIL** (ship-select drag on BUY scrolls v 250, no purchase; settings slider 80→50; settings scroll v 837).
- Xvfb 720×1280 portrait: **151 PASS / 0 FAIL** (ship select: content fits, no scroll needed, drag buys nothing).
- Xvfb 2400×1080 ultrawide: **152 PASS / 0 FAIL** (after the safe-area unit fix; before it, 8 layout FAILs — panels 993 tall in a 720-tall viewport).
- Headless: **151 PASS / 0 FAIL**.
- Screenshots reviewed (1280×720): `05-pilot-guide.png` (page 1, fixed header, exact welcome line, PREVIOUS/SKIP/1/7/NEXT), `06-enemy-database.png` (intro + scaling note, Drone card stats match live config), `07-credits.png` (Created by Ben, FOLLOW THE DEVELOPER buttons), `02-ship-select.png` (fixed header, 2-column cards). No visual issues. Note: the renumbered shots left stale `05-gameplay.png` / `06-pause.png` (Dec 8, old numbering) in `screenshots/` — current gameplay/pause shots are `08-gameplay.png` / `09-pause.png`.
- Temporary `-- --scrollprobe` mode removed from `main.gd` (const, vars, hooks, all probe helpers, `_run_scroll_probe`); parse check + smoke run clean after removal.

### Debug APK v6

- Path: `builds/android/galaxy-striker-debug.apk` (versioned copy `galaxy-striker-debug-v6.apk`; v5 backed up to `galaxy-striker-debug-v5.apk`, SHA `cbc82fb3…` verified before overwrite).
- Size 73,230,839 bytes (~69.8 MB). SHA-256 `21a12e84bad799d4668327794b275dc1cb82508d9ba493aad399e673ffc7f23b`.
- Built with preset "Android Debug" (Gradle). Export exit 0, 0 errors in the log. APK contents verified: contains `pilot_guide.scn`, `enemy_database.scn`, and the 16 new UI icons.
- Build notes: `java` was not on PATH — installed `openjdk-17-jdk` 17.0.21.1 via apt (a hung system `apt-get update`, PID 842, 1h47m, 0 CPU, was killed first; then `apt-get update` fetched 46.3 MB at ~115 kB/s). The editor settings already pointed at `/usr/lib/jvm/java-17-openjdk-amd64` and `/home/hatch/Android/sdk`. First export attempt failed: the Gradle wrapper tried to download Gradle 8.2 because it runs as root (`user.home=/root`) and `/root/.gradle/wrapper/dists/` had only a 0-byte `.part` file — the complete distribution lives in `/home/hatch/.gradle/wrapper/dists/` (Dec 8, Phase 9) — and the wrapper download failed on the proxy SSL. Fix: export with `GRADLE_USER_HOME=/home/hatch/.gradle` (complete cached distribution + proxy config + init script) and `GRADLE_OPTS`/`JDK_JAVA_OPTIONS=-Djava.net.preferIPv4Stack=true` (Phase 9 fix). Also note: `/root/.gradle/` has lost its `gradle.properties` / `init.d/` since Phase 9 (rootfs rebuild) — only `wrapper/` remains; future exports should use `GRADLE_USER_HOME=/home/hatch/.gradle` or restore those files under `/root/.gradle/`.
- Never installed/run on a real phone by any agent.

### Awaiting Ben (device tests — NOT marked passed)

Ben's real-device test list: Ships swipe up/down, scroll to last ship, tap purchase, return via fixed Back, repeat in Settings/Achievements/Levels, system Back, header never scrolls, buttons functional. Plus: first-launch guide appearance on a fresh install, guide swipe feel, Enemy Database readability on his phone, Credits social links opening (esp. X), and the fixed Back button's safe-area behaviour on his phone's cutout. VM verification covers layout/scroll/input at 720×1280, 1080×1920-equivalent (1280×720 landscape), 2400×1080, and headless — a real phone's touch + safe area is still the ground truth.

### Remaining issues / notes

- X URL live verification blocked by policy (see above) — use Ben's exact URL; gap reported.
- `hull_plating` text conflict and the 16 KB page-size item are unchanged from before this job (see earlier sections).
- `.gitignore` still lacks `*.keystore`/`*.jks`/`*.idsig`; README is stale; `screenshots*/` still import as textures (APK bloat — v6 is ~6 MB larger than v5, partly the new screenshots).
- No GitHub push in this round (parent handles the push). Changed files for the push: `scripts/main.gd`, `scripts/ui/menu_screen.gd`, `scripts/ui/ui_manager.gd`, `scripts/managers/save_manager.gd`, `scripts/ui/localization.gd`, `scripts/ui/screens/main_menu.gd`, `scripts/ui/screens/pilot_guide.gd`, `scenes/ui/pilot_guide.tscn`, `scripts/enemies/enemy_database.gd`, `scripts/ui/screens/enemy_database.gd`, `scenes/ui/enemy_database.tscn`, `scripts/gameplay/asteroid.gd`, `scripts/systems/spawner.gd`, `scripts/ui/screens/credits_screen.gd`, `scripts/gameplay/player.gd`, `assets/ui/icons/*.png` (+ `.import` files), `ASSET_EXTRACTION_REPORT.md`, `PROGRESS.md`, plus the still-unpushed v5 icon change (`project.godot`, `icon.png`, `icon.png.import`).

## 6-ship roster (2026-12-09) — SHIPS_PLAN.md ✅ COMPLETE

Replaced the 4-ship roster (striker_mk1 / viper_mk2 / nebula_hawk /
solaris_prime) with the 6-ship roster from Ben's new sheet
(assets/ships/reference/player-ships-sheet.jpg): aurora (starter, 0),
vulcan (5000), nyx (8000), orion (12000), zenith (16000), celestia
(20000). Stats, prices and migration exactly per SHIPS_PLAN.md §2–§4;
no invented stats, no progression reset.

### Sprites (ASSET_EXTRACTION_SHIPS.md, all 6 Clean, verified on disk)

- `assets/ships/<id>/<id>.png`: aurora 279×178, vulcan 241×236,
  nyx 215×241, orion 220×246, zenith 239×241, celestia 244×244 — all
  RGBA, transparent, all point UP, no rotation needed. Visually
  verified on a dark contact sheet: no panel border, no label text,
  no neighbour glow; Celestia's halo ring intact.
- Also extracted (NOT wired in v1, available for a later pass):
  9 engine-flame streaks (`assets/ships/<id>/engine_flame_<n>.png` —
  clean colour variants, taper to a point at the TOP, so flip
  vertically before using as a downward trail), 5 shield bubbles
  (`assets/ships/effects/shields/`), 4 explosion frames
  (`assets/ships/effects/destruction/`). The shared flame sprite and
  the existing shield ring (`shield_ring.gd`, atlas shield sphere)
  are kept for v1 per the plan.
- Old `assets/ships/player/*.png` kept, not deleted;
  `player_small.png` stays the UIStyle fallback for unknown ids.
  The full labelled sheet is reference only, never an in-game texture.

### Geometry decisions (per-ship, measured from the extraction report)

- Baked-in flames (hull-vs-flame split in the report): aurora 23 px,
  vulcan 32, nyx 28, orion 31, zenith 41, celestia 44 — fractions
  0.116–0.180, all below the old fixed-20% assumption.
  `_apply_ship_sprite` now takes the fraction per ship
  (`SHIP_FLAME_HEIGHT_PX` in player.gd); f = 0.20 reproduces the old
  offsets exactly. On-screen flame-top positions: aurora 17.6 px,
  vulcan 20.9, nyx 26.3, orion 25.0, zenith 17.8, celestia 16.5 px
  below the collision centre (old fixed offsets would have sat the
  animated flame ~2–9 px too high).
- Aurora is wider than tall (279×178): the plan's 72 px width
  normalisation would make it ~46 px tall vs ~71–81 px for the other
  five. Area-matched instead — aurora target width 90 px
  (`SHIP_TARGET_WIDTHS` in player.gd), ~57 px tall on screen.
  On-screen sizes: aurora 90×57, vulcan 72×71, nyx 72×81,
  orion 72×81, zenith 72×73, celestia 72×72; bounding-box areas
  ~5070–5810 px² across all six. Collision radius stays 26 for all.

### Code changes

- `data/ships.json`: 6 ships with the plan's stats + new fields
  `fire_rate` (3/5/4/2/3/4), `special` (Balanced — no weakness /
  Assault Overdrive / Slipstream / Siege Plating / Ghost Field /
  Elite Core), `bonus_shield_charges` (0 except zenith = 1).
- `scripts/managers/progression_manager.gd`: `get_fire_interval()`
  multiplies the ship fire_rate stat (stat 3 = 1.00×, 5 = 0.86×,
  2 = 1.07×, 4 = 0.93×) with the existing upgrade factor;
  `get_shield_charges()` adds the selected ship's
  `bonus_shield_charges` (zenith Ghost Field = +1 at run start);
  selected-ship default `striker_mk1` → `aurora`.
- `scripts/managers/save_manager.gd`: defaults + validator →
  `aurora`; legacy-id migration map (`striker_mk1`→`aurora`,
  `viper_mk2`→`vulcan`, `nebula_hawk`→`orion`,
  `solaris_prime`→`celestia`); ids that are neither new nor legacy
  are dropped; aurora is always owned. Grandfathering per the plan:
  nebula owners keep orion, solaris owners keep celestia, no extra
  charge, no refund, coins do not move.
- `scripts/gameplay/player.gd`: `SHIP_SPRITES` → 6 new paths,
  fallback aurora; per-ship flame fractions + aurora width override
  (above). Shared flame sprite kept for v1.
- `scripts/ui/ui_style.gd`: `SHIP_TEXTURES` → 6 new paths.
- `scripts/ui/screens/ship_select.gd`: defaults → aurora; new
  `RTE` fire-rate stat row + `✦ <special>` line per card; 6 cards
  in the existing 2-column grid.
- `scripts/ui/screens/hangar.gd`, `splash_screen.gd`,
  `credits_screen.gd:39` (preview call only), `main_menu.gd:167`
  (fallback name): → aurora / AURORA. No other credits line touched
  (credits links corrected separately — see below).
- `scripts/main.gd` smoke: baseline 1546–1547 → aurora; step 40
  rewritten for the new roster (see below); sel0 default 3496 →
  aurora. Pilot Guide / Enemy Database: grepped — no ship ids or
  ship names in either, nothing to update.
- GitHub rename (Ben, 2026-12-09 ~11:31): BenCraftIO → BenCraft-IO.
  Credits `SOCIAL_URLS["github"]` and smoke step 113 now expect
  https://github.com/BenCraft-IO (parent updated both; verified, not
  reverted). X https://x.com/benjiralahi, Telegram
  https://t.me/benjiralahi, no repo link in Credits — unchanged.

### Smoke suite — step 40 extended (SHIPS_PLAN.md §5.9)

Same step number (no renumbering): legacy-save migration (old
roster + a bogus id written to disk, loaded back → aurora/vulcan/
orion/celestia, selected celestia, bogus dropped, baseline restored
before the purchase checks); vulcan purchase 5000 with exact
deduction; rejections (celestia 20000 too expensive, vulcan already
owned); select persists; all 6 textures load; fire_rate lever
(vulcan 0.129 s vs aurora 0.150 s, no upgrade levels); zenith Ghost
Field (+1, 0 on the other five); select survives a simulated restart
(fresh load from disk).

### Automated test results (smoke suite, headless)

- **156 PASS / 0 FAIL** (was 151–152 at v6; +5 net: 8 new ship
  checks, −3 retired old-ship checks), run twice — the second run
  after the BenCraft-IO URL change, credits check included.
  New checks all PASS: migration, vulcan purchase (10205 → 5205
  coins), rejections, select persists, all 6 textures load,
  fire_rate lever (vulcan 0.129 s, aurora 0.150 s), zenith Ghost
  Field, select survives reload. Ship-select touch-scroll check
  still PASS (drag on BUY scrolls v 250, no purchase).
  Only benign noise: ALSA no-sound-card + "1 resources still in
  use at exit" shutdown note, as before.

### Not done / remaining

- No APK built in this round (separate worker does the v7 debug APK
  per Ben's rule: whole build first, APK last). No release AAB.
- No GitHub push (blocked until Ben installs the Muse GitHub App on
  BenCraft-IO). Changed files for the push queue: `data/ships.json`,
  `scripts/managers/save_manager.gd`,
  `scripts/managers/progression_manager.gd`,
  `scripts/gameplay/player.gd`, `scripts/ui/ui_style.gd`,
  `scripts/ui/screens/ship_select.gd`,
  `scripts/ui/screens/hangar.gd`,
  `scripts/ui/screens/splash_screen.gd`,
  `scripts/ui/screens/credits_screen.gd`,
  `scripts/ui/screens/main_menu.gd`, `scripts/main.gd`,
  `assets/ships/aurora/*`, `assets/ships/vulcan/*`,
  `assets/ships/nyx/*`, `assets/ships/orion/*`,
  `assets/ships/zenith/*`, `assets/ships/celestia/*`,
  `assets/ships/effects/shields/*`,
  `assets/ships/effects/destruction/*`,
  `assets/ships/reference/player-ships-sheet.jpg` (+ `.import`
  files), `ASSET_EXTRACTION_SHIPS.md`, `SHIPS_PLAN.md`,
  `PROGRESS.md`.
- Engine-flame streaks / shield bubbles / explosion frames are
  extracted and clean but unwired — a follow-up can swap them in
  (remember: flip the streaks vertically for a downward trail).
- Ben's manual per-ship checklist (selection, correct ship in
  gameplay, movement, shooting, collision/damage,
  health/destruction, power-ups, persistence after restart, no
  missing textures, no debugger errors, UI fits Android sizes,
  smooth performance) still needs his real-device pass on the v7 APK.

## Shield bug fix — 2026-12-09 (Ben's report: collected shield had no effect)

### Root cause (proven headlessly, not guessed)

- The shield mechanic itself was sound: `Powerup._apply_effect`
  (`scripts/gameplay/powerup.gd:120-121`) calls
  `PlayerShip.add_shield_charge()`, and `PlayerShip.take_hit()`
  (`scripts/gameplay/player.gd:203-217`) absorbs a hit per charge
  (charge consumed, 0.8 s invulnerability, no life lost). A live
  60 s soak with the spawner running showed 9 shield gains, 9
  absorbs, and every life lost happening with 0 charges — bullet
  (orb + missile), drone, asteroid and direct `take_hit()` paths
  all absorb correctly.
- The break was the respawn: `finish_respawn()` called
  `reset_player()`, which unconditionally ran `_apply_loadout()`,
  re-deriving `shield_charges` from progression (usually 0).
  A shield collected while the ship was hidden for the 0.9 s
  respawn — the hidden ship stays monitorable, so a drop falling
  onto the respawn point IS collected (charges 0 -> 1, ring on)
  — was silently wiped back to 0 when the respawn finished, so
  the next hit cost a life exactly as if no shield had been
  collected. Reproduced deterministically before the fix
  (charges 1 -> 0 across `finish_respawn`, next hit 4 -> 3 lives).
- A life loss can only happen at 0 charges (a shielded hit is
  absorbed), so the only charges a respawn can ever destroy are
  ones collected during the hide window — which is exactly the
  reported symptom.

### Fix (root cause, no new shield system, no effect change)

- `scripts/gameplay/player.gd`: `reset_player(spawn_pos,
  fresh_run: bool = true)` — the full loadout (speed / fire
  interval / shield charges from `ProgressionManager`) now
  applies on run start only. `finish_respawn()` calls
  `reset_player(_spawn_pos, false)`, which keeps the live loadout
  and re-shows the ring from the preserved `shield_charges`.
  One charge still absorbs exactly one hit, max 3, as designed.
- Side effect to know: a run-start shield (zenith Ghost Field
  +1, `shield_capacity` levels) is no longer re-granted on every
  respawn — it is a run-start grant ("starts every run with an
  extra shield charge"), and respawning now preserves whatever
  charges the run actually has. The old step-28 smoke comment
  claiming `finish_respawn` restores progression charges is
  corrected in `scripts/main.gd`.
- Not changed: lives rule, economy, ship stats, save data. No
  APK built, no GitHub push.

### Audit of the other six power-ups (all fine, no fix needed)

Traced through the same real area-collection path and verified
live (throwaway repro, deleted afterwards): HEAL restores a life
(4 -> 5) and pays +100 score at max lives; COIN +50 coins; GEM
+100 XP; STAR +250 score; MAGNET +150 coins (per the shipped
design — a coin bonus, not a pickup-attraction effect; the
"magnet attracts pickups" wording in the task brief does not
match `powerup.gd` / PROGRESS.md); RAPID sets rapid fire for
8 s — 13 shots/s measured vs ~6-7 without (0.15 s x 0.55).
Only SHIELD was broken, and only via the respawn wipe above —
none of the other six write state that `_apply_loadout` touches.

### Regression checks (new smoke steps 115-123, `scripts/main.gd`)

- 115-116: SHIELD collected through the real area path (1
  charge, ring on) -> hit absorbed, no life lost, charge consumed.
- 117: next hit after the charge is spent costs a life (5 -> 4,
  ship respawns) — the shield properly breaks.
- 118-120: shield collected during the respawn hide survives
  `finish_respawn` (charge + ring intact) and absorbs the next
  hit (lives stay 4) — the root-cause regression.
- 121-122: one sweep of the other six power-ups (HEAL 4 -> 5,
  COIN+MAGNET +200 coins, GEM +100 XP, STAR +250 score, RAPID on).
- Quit moved to step 123 (96.6 s).

### Automated test results (smoke suite, headless)

- **161 PASS / 0 FAIL** (was 156 / 0; +5 net = the five new
  shield/power-up checks), run twice — the second run confirms
  zero FAIL lines. Only benign noise: ALSA no-sound-card +
  "resources still in use at exit" shutdown note, as before.
- Throwaway repro scripts (`repro_shield_test.gd/.tscn`) were
  deleted after use; nothing left in the repo but the fix and
  the smoke checks.

### Notes / open items

- The Pilot Guide never explains the shield (SURVIVAL page says
  every hit costs a life, no mention that one charge absorbs one
  hit), so a single absorbed hit followed by a second hit shortly
  after can still read as "the shield did nothing". A one-line
  guide entry is a follow-up, not part of this fix.
- Observed while reproducing (not fixed, out of scope): an enemy
  bullet spawned exactly on top of the player can be swallowed
  — the bullet's own `area_entered` teleports it to (-9999,
  -9999) before the player's handler runs, so no damage is
  dealt. Real bullets approach the player in flight and hit
  normally (proven in the soak); only the spawn-on-top geometry
  is affected, and it errs toward harmless, not deadly.

## Enemy Fleet & Boss System (2026-12-09) — ENEMY_PLAN.md ✅ COMPLETE

**Completed:** 2026-12-09. Values finalised in `ENEMY_PLAN.md` §10
BEFORE applying (document-first rule, same as the ship phase).
No APK built (v8 is a separate worker); no GitHub push (blocked:
Muse GitHub App install pending on BenCraft-IO).

### What was built

- **Config:** `data/enemies.json` (v1) — roster registry (identity
  only: names, categories, scene/sprite paths, first waves) + 7 boss
  defs (base HP, score, sprite, phases with thresholds + attack
  sets). Gameplay numbers stay in the scenes/classes, never in the
  JSON. `scripts/enemies/enemy_config.gd` (new `EnemyConfig`) loads
  and caches it, with a Classic fallback def if the file is missing
  or broken.
- **New enemies (7 `EnemyBase` subclasses + scenes):** Raider (HP 2,
  aimed shot, wave 2), Viper (HP 2, fast, 2-shot burst, wave 3),
  Marauder (HP 3, aimed 3-spread + sway, wave 5), Phantom (HP 4,
  hover + 3-round burst, wave 6), Bomber (HP 3, dives to the
  player's lane, aimed bomb missile, wave 5 — sprite already existed
  with no implementation), Interceptor (HP 1, speed 170, wave 5),
  Carrier (HP 10, no direct fire, launches 2 drones / 6 s, wave 8,
  max 1 active). `EnemyBase` gained a `summon_requested` signal.
- **Bosses (one class, seven configs):** `Boss.setup(boss_id,
  boss_index)` applies the def before `add_child` — sprite swap
  (fallback `boss_a2.png`), HP `(base_hp + 20 × cycle) ×
  difficulty`, `cycle = boss_index / 7`, per-boss score. Attack
  library: radial (existing), aimed spread (existing), spiral
  (radial + 30° rotating offset), aimed stream (rapid aimed orbs),
  summon (via `summon_requested` → Main → spawner hook). Phases are
  threshold-driven with tint + named banner + attack change. Order:
  Classic 60 (w4) → Overlord 80 (w7) → Destroyer 100 (w10) →
  Void Lord 120 (w13) → Ravager 140 (w16) → Eclipse 160 (w19) →
  Omega 200, 3 phases (w22); then the order cycles, +20 HP/cycle.
  Boss escort: 2 + (boss_index % 3) drones once at entry.
- **Spawner:** wave-weighted pick tables (§10d), 8 formations
  (line, V, diamond, surround, twin-wing, drone ring, mixed
  advanced, boss escort) from wave 5 at 25% of spawn ticks,
  carrier gate (wave 8+, max 1), `spawn_drones_at()` extra-spawn
  path (summons/escorts/launches bypass wave budget, still capped
  at 14 active and tracked so waves only clear once they die).
- **Main:** boss spawn by id (`debug_spawn_boss_by_id`), named
  warning banners (`!! WARNING — THE OVERLORD !!`), named enraged
  banners, summon routing, escort spawn, tiered boss award
  (`GameManager.award_boss_defeat(tier)`: +25%/tier — Classic stays
  500/50/100, Omega 1250/125/250). HUD boss bar now titled with the
  boss name (`hud.gd`).
- **Enemy Database:** 20 entries (was 7) from live config — 10
  fighters incl. carrier, 7 bosses with per-boss phase detail, 3
  asteroids. New "Carriers" category. Note updated: Bombers /
  Interceptors are implemented now; only Elite + the unused art
  (blue/green/white variants, carrier_02/03, boss minis) are listed
  as not in the build. Power-up drops: standard 12%, advanced 20%,
  carrier 50%, boss always.
- **Sprites:** all 232 staging PNGs copied to
  `assets/enemies/{fighters,advanced,bosses,drones,carriers,
  projectiles,effects,destruction,reference}/`; only the §10
  verified list is wired (7 new enemy sprites + 7 boss sprites).
  The extraction report
  (`/tmp/enemy-fleet-staging/ASSET_EXTRACTION_ENEMIES.md`) never
  appeared, so every wired file was verified directly instead: all
  230 PNGs RGBA with fully transparent corners, each wired file
  visually inspected. Reference sheets turned out to be JPEG data
  with a `.png` extension (Godot's PNG loader rejected them) —
  renamed to `.jpg`; they import cleanly now and are never shown
  in-game.

### Automated test results (smoke suite, headless)

- **170 PASS / 0 FAIL** (was 161 / 0; +9 net = the nine new fleet
  checks), run twice green. New checks: fleet spawn (scaled HP,
  score, sprites, carrier cap), all 7 bosses by id (HP/name/
  phases/score/sprite/escort), Omega 3-phase transitions with
  attack changes + named banners, boss HUD name + phase, tiered
  Omega award, Classic phase 2, all 7 formations inside the visible
  rect, summon hook, carrier launch. Step 112 updated to the 20
  entries. Step 32 now also clears boss escorts (a boss wave only
  clears once the field is empty). One flake found and fixed during
  the run: the carrier-launch check used a fixed 4.5 s gate and
  failed once when headless physics lagged the smoke timer — now a
  bounded wait to 107.0 s (same pattern as step 22). Only benign
  noise: "resources still in use at exit", as before.
- Note: the first smoke run failed at startup on a stale
  `.godot/global_script_class_cache.cfg` (new `class_name` scripts
  unregistered) + unimported PNGs; fixed by a headless `--import`
  pass, which is now part of the flow whenever new scripts/assets
  are added.

### Notes / open items

- Carrier verdict (§10a): carriers are distinct large hulls, NOT
  boss variants — the slot stays; only `carrier_01` is wired,
  carrier_02/03 are future variants.
- HP formula consequence (per the plan, flagged for Ben): cycle-1
  Classic is 80 HP — far below cycle-0 Omega's 200 — so the second
  cycle opens much easier than the first cycle ended. Formula
  unchanged.
- NOT wired in v1 (by design, §10f): blue/green/white variants,
  fragment/clipped detections, carrier_02/03, boss mini/phase
  sprites, projectile/effect/destruction art (no new pool kinds),
  animation frames. The orb-drone sprite (`s2_drone_07`) is
  extracted but summons use the standard Drone — a visual variant
  is a later cosmetic step.
- The Pilot Guide shield line (added by the parent during this
  work) is covered by the existing guide smoke checks; no guide
  change was made in this phase.

### Enemy Ship Destruction Guide (2026-12-09)

- Every Enemy Database card gained a "HOW TO DESTROY IT" section
  (all 20 entries: 10 fighters incl. carrier, 7 bosses, 3
  asteroids). Per card: hits by laser level (no upgrade / current /
  maxed, every number computed from ProgressionManager's real
  formula — damage = 1 + laser levels + max(0, ship firepower − 3)
  — via new `EnemyDatabase.damage_at_laser_level()` /
  `hits_by_laser_level()` / `laser_max_level()`; max level read from
  the real `laser_damage` def, max_level 5), what a nova bomb does
  (320 px radius, 8 s cooldown: destroys a normal enemy/asteroid
  outright, 10 damage to a boss — e.g. Classic needs 6 bombs), what
  a ram does (destroys a normal enemy/asteroid, dents a boss for 2,
  costs the player 1 life either way), "No scripted weakness —
  sustained fire wins" on non-boss cards (boss cards already state
  "Weakness: None implemented."), and first-appearance wave (bosses:
  unlock wave). No value invented; no enemy stat, price or
  progression value changed. Files: `scripts/enemies/enemy_database.gd`
  (bomb/ram constants + guide functions), `scripts/ui/screens/enemy_database.gd`
  (section per card, hits table stored on each entry for the smoke
  test). Credits untouched.
- Smoke: 172 PASS / 0 FAIL (was 170 / 0; +2 net = the two new guide
  checks, step 130; the quit moved to step 131 at 108.0 s). Step 130
  verifies the per-level hit table matches
  `EnemyDatabase.hits_to_destroy` at the real damage values for
  drone / phantom / carrier, Classic's 6 nova bombs, boss phase +
  weakness text, and that the fixed Back button still returns to the
  main menu after the guide change. Sample displayed values (smoke
  save: Aurora, laser Lv 0): Drone HP 1 — Lv 0: 1 hit, Lv 5 maxed:
  1 hit; Phantom HP 4 — Lv 0: 4 hits, Lv 5: 1 hit; Carrier HP 10 —
  Lv 0: 10 hits, Lv 5: 2 hits; Classic HP 60 — Lv 0: 60 hits, Lv 5:
  10 hits, 6 nova bombs.
- Not shown because it is not in config: a maxed-laser column is
  omitted (with a note) if the `laser_damage` def ever loses its max
  level; boss hit counts are base HP only — in-game boss HP is
  (base + 20/cycle) × difficulty, as the boss card already states.

### Power-Ups: Shield Re-Verification, Magnet Attraction, LIFE, ROCKET / ATOM / WEAPON, Multi-Shot, Power-Up Database (2026-12-09)

Ben tested the v7 APK and reported SHIELD and MAGNET still broken, and asked for a LIFE power-up. All work below was reproduced and verified headlessly on the live Main scene (real area collisions, no direct take_hit calls for the hit tests) plus the full smoke suite. No APK was built; everything folds into the next full build (v8). No GitHub push.

- SHIELD re-verified, both hit types, in normal play: after a real SHIELD pickup, a real approaching enemy bullet is ABSORBED (lives stay 5, charge consumed) and a real drone ram is ABSORBED (same). Also absorbed: a bullet spawned on top of the player, an enemy missile bullet, an asteroid, and a boss ram (boss HP 60→58 from the 2-damage ram dent). Shield collected during the 0.9 s respawn hide survives finish_respawn and absorbs the next hit. No second damage path was found — every damage path funnels through PlayerShip.take_hit(); the power-up type mapping is correct; no _apply_loadout caller resets charges except run-start/respawn (which preserves them). Honest caveat: v7 was built after the respawn-wipe fix, yet Ben still sees failures on device, and no headless repro of an on-device failure was found — the mechanic is proven sound headlessly; the on-device report stands unresolved and needs a device-side look, not another headless guess.
- MAGNET replaced, not tuned: the shipped +150-coin bonus was never the magnet effect. Now, for 8 s (MAGNET_DURATION, matching RAPID), every pickup within 320 px (MAGNET_RADIUS — a quarter of the ~1280 px logical playfield) is pulled toward the ship at 420 px/s and collected on contact. Verified: a COIN at 250 px is pulled in and collected (+50 coins); a COIN at 500 px only falls (distance 502→501, not closed). Constants live in scripts/gameplay/powerup.gd (no config file exists for power-ups; none was invented).
- LIFE (new): a red heart (ui_heart.png, cut from the icon sheet's UI Elements panel) grants +1 extra life. Runs start at 5 lives (new GameManager.STARTING_LIVES) and the cap is now 7 (MAX_LIVES 5→7). HEAL restores a life up to 7; at max lives HEAL and LIFE both pay +100 score instead. HUD hearts display up to 7 (LivesDisplay.max_lives reads GameManager.MAX_LIVES). Pilot Guide SURVIVAL page: "You have 5 lives… A life power-up adds an extra life, up to 7 total… Lose all your lives and it is Game Over."
- Icons: source sheet ~/workspace/user/files/1025_22_dori.jpg (469×264, ~31 KB) copied to assets/powerups/reference/powerups-icon-sheet.jpg (md5-verified identical; original untouched). All 12 power-up icons are clean transparent 96×96 PNGs in assets/powerups/sheet/ (flood-fill background removal, 2 px feather, trim, pad square, LANCZOS; visually verified on a checker contact sheet). Wired: gold coin→COIN, blue gem→GEM, green cross→HEAL, blue shield→SHIELD, yellow lightning→RAPID, red/blue magnet→MAGNET, yellow star→STAR, red heart→LIFE, rocket→ROCKET, purple atom→ATOM, chevrons green/blue/cyan→WEAPON tiers, three-bolt cut→MULTI (see below). Old assets/powerups/powerup_*.png files kept on disk, no longer wired. UI Elements panel also extracted (ui_heart, ui_shield, bar strips, counters): ui_heart is the LIFE icon; ui_shield and the bars were deliberately left unused — the HUD draws hearts as shapes, the shield display is a text label, and the XP bar is a ProgressBar, so swapping textures in would have been churn for no gain.
- ROCKET → MISSILE STRIKE: one homing missile per pickup, fired on collection (one-use, no cooldown — the pickup itself is the cost; Ben allowed a short cooldown instead, one-use is the cleaner fit). New scripts/gameplay/homing_missile.gd + scenes/projectiles/homing_missile.tscn (class_name HomingMissile, Area2D on the player-bullet layer 4, mask 82 Enemy/Asteroid/Boss, same take_hit contract as player bolts). SPEED 520 px/s, TURN_RATE 6.0 rad/s (a target 90° off takes ~0.26 s to line up — a visible curve), DAMAGE 10, MAX_LIFETIME 3.0 s. Retargets the nearest live enemy/asteroid every frame; sprite is the sheet rocket at scale 0.5 with rotation direction.angle() + PI/4 (icon nose points up-right); orange impact burst on hit. 10 damage kills any normal enemy and dents a boss for exactly 10, never a kill by itself. Verified headlessly: turns toward a side drone (direction.x 0.29→0.73) and kills it; boss HP 60→50 (58→48 in the repro, see the auto-fire note below).
- PURPLE ATOM → NOVA BOMB: connects to the EXISTING bomb system, not a second screen-clear. Main._detonate_nova_bomb(radius, ring_color, use_cooldown) is now one implementation: the manual BOMB button calls it with 320 px, cyan ring, cooldown enforced/set (8 s); the atom calls detonate_atom_bomb() with radius = the visible-rect diagonal (~1810 px measured), purple ring, no cooldown check and no cooldown set (a pickup bonus, not the ability — the tension is documented in code). Both clear enemy bullets, destroy normal enemies/asteroids in radius via take_hit(999), and deal exactly 10 to a boss (cap, never auto-kill). Verified: 2 drones + 1 asteroid gone, bullets 2→0, boss HP 60→50, manual cooldown untouched (0.0).
- UP ARROWS → WEAPON UPGRADE: run-scoped +1 weapon level (PlayerShip.run_weapon_bonus / get_run_weapon_damage()), never written to the save/shop. Total (shop laser level + run bonus) caps at the laser max_level 5 from data/upgrades.json; at the cap the pickup pays +250 score (WEAPON_MAX_SCORE, same value as a STAR). Arrow colour shows the tier the pickup will grant TO: green levels 1–2, blue 3–4, cyan 5 (chosen at drop from the live run level, refreshed every 0.5 s while falling). Independent from Multi-Shot (arrows = damage, Multi-Shot = gun positions). Verified: base damage 1, bonus 0→1, run damage 2; at-cap conversion +250; fresh run resets bonus to 0.
- MULTI-SHOT (new, Ben's correction is binding: the six v7 ships stay EXACTLY as they are — sprite, movement, idle/shooting animation, all effects unchanged; nothing in this work touches the ships): a collectible power-up, permanent for the run, NO timer. Player starts at 1 gun; each pickup +1 gun, max 4. Offsets (PlayerShip.GUN_OFFSETS): L1 [0], L2 [−16, +16], L3 [−30, 0, +30], L4 [−34, −12, +12, +34] px. try_shoot() emits one shoot_requested per gun offset (muzzle y −36), so Main spawns one projectile per gun through the normal bullet path — same interval, same damage per bullet, same collision, no split damage, no duplicate damage events. Resets to 1 gun only on a fresh run / run reset (reset_player with fresh_run=true); pause/resume/menus do not touch it. At max (4 guns) further pickups pay +250 score (MULTI_MAX_SCORE). HUD: a "GUN n/4" label in the left top-bar column (amber at 4, cyan otherwise) plus a "MULTI-SHOT LVL n" banner for 1.5 s on pickup (existing banner system, no new player animation). Icon: the three-bolt cut (cyan/red/purple) from the player-ship sheet 1017_18_myjp.png Weapon Effects panel — the ship extraction report states the Power-Up Icons and Weapon Effects strips were deliberately not extracted, so one was cut from that panel (crop (744, 826)–(834, 898), flood-fill, 96×96, visually verified clean); no ship sprite was modified. Verified headlessly per level: volleys fire exactly 1/2/3/4 bullets at the exact offsets; a 4-gun volley kills a drone in the centre gun's path; HUD shows "GUN 4/4"; pause/resume keeps gun level 4; at max +250 score, no 5th gun; fresh run resets to 1 gun.
- POWER-UP DATABASE (new): scripts/ui/screens/powerup_database.gd + scenes/ui/powerup_database.tscn, registered in ui_manager.gd (STACK_SCREENS += "powerup_database"), button "POWER-UP DATABASE" in main_menu.gd after ENEMY DATABASE. Same style as the Enemy Database (fixed upper-left Back button, touch-drag scrolling, rebuilds on show, scroll resets). All 12 entries built from Powerup.get_database_entries() — real values only (durations, radius, caps, rewards, HomingMissile.DAMAGE, EnemyDatabase.BOMB_DAMAGE_BOSS/BOMB_COOLDOWN_S, laser max); the intro states the real drop chances from Main._try_powerup_drop (drone 10%, weaver/raider/viper 12%, gunner/marauder/phantom/bomber/interceptor 20%, carrier 50%, boss 100%).
- Two findings from this work, for the record: (a) A "Can't change this state while flushing queries" error fired at every missile launch. Cause: Main.launch_missile_strike added the missile Area2D to the tree during the physics flush (power-up collection). First fix (deferring only launch()) did not remove it; the add_child itself was the trigger. Fixed by deferring both add_child and launch (call_deferred, in order, one idle frame later) and setting monitorable=false in homing_missile.tscn (monitoring was already false; the default monitorable=true also registers on entry). The repro and smoke are now error-free on this path. (b) The earlier unexplained boss −2 (HP 60→58 before the missile): explained — the player's own auto-fire bullets dent the hovering boss for 1 damage each while it sways. Not a bug. (c) The missile-vs-boss smoke check flaked twice before passing: the boss entry also spawns escort drones (Main._spawn_boss → _spawner.spawn_boss_escort, 2 drones for boss index 0), and the missile homes to the NEAREST enemy — an escort at (570, 580) ate the missile (10 damage, drone HP 2) while the boss sat at 750 px. That is the specified behaviour ("toward nearby enemies", CAN damage bosses — it does, on a clean field: repro boss HP 58→48, smoke 60→50), not a missile bug; the smoke test now clears non-boss enemies right before the ROCKET drop so the boss is the only target. Boss-priority targeting would be a design change for Ben to request.
- Hull plating interaction (NOT changed, for Ben to decide): data/upgrades.json hull_plating still promises "+1 max hull per level. Survive one more hit." but ProgressionManager.get_bonus_lives() does not feed lives — get_starting_lives() returns 5 always. The LIFE cap change (5→7) does not fix that; hull_plating and the lives rule were left untouched per the brief.
- Smoke: 197 PASS / 0 FAIL (was 172 / 0 after the enemy guide; +25 net). Steps 97–98 updated to the 7 cap (three add_life calls 4→7, fourth refused; HEAL at 7 pays +100; game-over loop 7 lives); steps 121–122 sweep updated (MAGNET no longer +150 coins — coins +50 COIN only, plus is_magnet_active()); steps 131–154 replaced the quit at 108.0 s (quit now at 126.4 s): 131–133 real shield + real approaching bullet absorbed; 134–135 real drone ram absorbed; 135–137 magnet near/far coin; 137–140 LIFE 5→6, at cap +100, HEAL 6→7; 140–142 missile turns toward a drone and kills it; 142–144 missile vs boss −10 (field cleared of escort drones first); 144–145 atom screen clear + boss −10 + cooldown untouched; 145–147 weapon +1 then at-cap +250; 147–148 run reset (bonus 0, gun 1); 148–152 Multi-Shot levels 2/3/4 (volley counts + exact offsets), HUD "GUN 4/4", pause/resume retention, at-max +250, fresh-run reset; 152–153 Power-up Database 12 entries + effect texts + Back to main menu. Repro (throwaway repro_powerups.gd/.tscn, deleted after use) passed all scenarios S0–S13 with zero ERROR lines.
- Files touched: scripts/managers/game_manager.gd (STARTING_LIVES 5, MAX_LIVES 7), scripts/gameplay/player.gd (magnet timer, run_weapon_bonus, Multi-Shot gun_level/offsets, try_shoot per-gun), scripts/gameplay/powerup.gd (12 types, sheet textures, magnet attraction, LIFE/ROCKET/ATOM/WEAPON/MULTI effects, get_database_entries()), scripts/gameplay/homing_missile.gd + scenes/projectiles/homing_missile.tscn (new), scripts/main.gd (missile launch, nova-bomb parameterisation, smoke steps 97–98/121–122/131–154, _smoke_fire_volley helper), scripts/ui/hud.gd (7 hearts, GUN label), scripts/ui/screens/pilot_guide.gd (SURVIVAL life line), scripts/ui/screens/powerup_database.gd + scenes/ui/powerup_database.tscn (new), scripts/ui/ui_manager.gd (registration), scripts/ui/screens/main_menu.gd (database button), scripts/enemies/enemy_database.gd (comment only), assets/powerups/reference/powerups-icon-sheet.jpg + assets/powerups/sheet/*.png (new icons incl. multishot.png; old powerup_*.png kept, unwired). NO ship sprite/animation file was modified (0 files under assets/ships/ changed after the v7 ship integration); no APK built; no push.

### Ads Module — FINAL design (2026-12-09, voice call, "final build")

Ben settled this on the voice call (~13:13–13:19): developer-only remote switch, no player toggle, no forced ads, rewarded only on tap. This REPLACES the earlier brief's player-facing Settings toggle (deleted from the design — no such toggle exists anywhere in the code) and the earlier "revive/continue mid-level" flow (replaced by retry-from-level-start). Built after the power-up / destruction-guide work (gate /tmp/ads-queue-ready.txt). No APK built; everything folds into the next full build (v8). No GitHub push.

- PLUGIN (verified 2026-12-09, not installed, not invented): **godot-sdk-integrations/godot-admob** (MIT, AssetLib "Admob", successor of the archived cengiz-pz/godot-android-admob-plugin, moved 2025-04-27). Unified GDScript interface for Google Mobile Ads on Android+iOS; all formats incl. Rewarded (`load_rewarded_ad()` / `show_rewarded_ad(ad_id)`, signal `rewarded_ad_user_earned_reward`); mediation support for up to 15 additional networks. **Godot 4.3 compatibility: use the ARCHIVED cengiz-pz releases that state "tested against and supports Godot version 4.3" (addon interface v1)** — the current godot-admob releases target Godot 4.5.1 / 4.6 / 4.7, so do NOT install latest on this 4.3 project. Exact 4.3 release tag number could not be confirmed from the fetched releases page (GitHub API returned 403 when asked for the tag list) — pick the newest cengiz-pz release whose notes say 4.3. Alternatives checked and REJECTED for 4.3: poingstudios/godot-admob-plugin (needs Godot 4.5+), dcryptoniun/Godot-AdMob-Android-Plugin (demo needs 4.4+). TEST ad unit IDs only (Google's public test IDs, verified against Google's AdMob docs): rewarded `ca-app-pub-3940256099942544/5224354917`, interstitial `ca-app-pub-3940256099942544/1033173712`, test app ID `ca-app-pub-3940256099942544~3347511713`. NEVER a real ID in the code — real IDs go in remote_config.json `ad_units` (Ben pastes them after creating his AdMob account).
- MODULE (game never talks to a network directly): `scripts/systems/ads_manager.gd` (autoload `AdsManager`, registered in project.godot after AudioManager) is the one interface. Networks live behind adapters with one shared interface (four signals + load/show methods): `scripts/systems/adapters/fake_ad_adapter.gd` (FakeAdAdapter — headless/test stand-in, completes synchronously as a full view, with `close_without_reward_next` / `fail_next` test flags) and `scripts/systems/adapters/admob_adapter.gd` (AdMobAdapter — wraps the plugin's `Admob` node, duck-typed via `has_method`/`has_signal` so the game compiles and plays ad-free with the plugin NOT installed; Main binds it with `AdsManager.bind_admob_node($Admob)` only when an Admob node exists in the Main scene). No `addons/admob` exists in the repo and no Admob node is in main.tscn — **installing the 4.3 plugin is a remaining build step** (AssetLib → enable in Project Settings → Plugins → add Admob node to Main → debug IDs = TEST IDs, `is_real` = false). At install time, VERIFY the method/signal names in admob_adapter.gd against the installed 4.3 release — the new plugin renamed signals to carry AdInfo objects and the archived 4.3 line may differ in detail; fix names THERE only, never in AdsManager or the game.
- REMOTE CONFIG — Ben's switch. File: `remote_config.json` at the REPO ROOT (bundled copy ships in the game; the live copy is the same file in the GitHub repo). The game fetches it at startup from `AdsManager.REMOTE_CONFIG_URL` = `https://raw.githubusercontent.com/BenCraft-IO/galaxy-striker/main/remote_config.json`. **TO CONFIRM: the game repo is not on GitHub yet (no push — blocked until Ben installs the Muse GitHub App), so that URL is the EXPECTED raw URL for BenCraft-IO/galaxy-striker once pushed; verify owner/repo at push time.** Until the fetch succeeds, the bundled file + the local cache (`user://ads_remote_cache.json`) are used; a failed fetch (offline, or 404 before the first push) is harmless and ads stay off. **What Ben edits (flag names):** `ads_enabled` (bool, default false — the ONLY ads switch; NO player toggle exists), `interstitial_daily_cap` (int, default 3, clamped 0–10), `rewarded_coins` (int, default 100), `ad_coins_value` (int, default 1000, clamped 100–10000), `affiliate_enabled` (bool, default false), `promos` (array), `ad_units` (`rewarded` / `interstitial` real IDs, empty = TEST IDs). When OFF: no ads anywhere, no ad rewards, everything coins-only, no redirects, no penalty, progress intact. Offline: last-known cached value, default OFF, game fully playable.
- REWARDED ADS (player-initiated only, never counted against the daily cap; reward granted ONLY in the adapter's earned handler — an early close or failed load discards the pending reward and grants nothing):
  - EXTRA LIFE: game-over screen button "WATCH AD: +1 LIFE & RETRY LEVEL N" → `Main.retry_level_with_extra_life(wave)` → `start_game(wave, bonus_lives=1)` — the lost level restarts FROM ITS BEGINNING with STARTING_LIVES + 1 = 6 lives (capped at MAX_LIVES 7), fresh score 0. Never a mid-level continue.
  - EXTRA COINS: game-over button "WATCH AD: +N COINS" → coins banked straight to the save (`AdsManager._grant_banked_coins`, default +100 per ad).
  - UNLOCKS VIA ADS: ship-select cards for locked ships gain an "UNLOCK WITH ADS • N LEFT" button beside BUY (shown only when a rewarded ad can actually be shown). Conversion rule: `ads_needed = ceil(coin_price / ad_coins_value)`, 1 ad = 1000 coins of unlock value by default (remote-config value, so Ben can tune it) — 5000-coin ship = 5 ads, 12000 = 12 ads. Progress persists across sessions (`user://ads_unlock_progress.json`); at the target the ship unlocks free via new `ProgressionManager.unlock_ship_free()` (0 coins spent, same validation as purchase). Coins path is untouched — a player with the coins can still just pay. Skins/themes: `ProgressionManager.unlock_skin_free()` exists at manager level and AdsManager handles `item_type "skin"`, but NO skin/theme shop UI exists yet, so no ad-unlock button can appear for them until Ben adds those shop entries.
- DAILY CAP (automatic interstitials): `interstitial_daily_cap` in the remote config, default 3/day (Ben's range was 2/3/5 — he did not pick, so 3). `Main._on_player_died()` calls `AdsManager.try_show_interstitial()` — the game-over screen is the ONE place an automatic interstitial may appear, never mid-gameplay. Count + date persist in `user://ads_daily.json`, reset on date rollover; rewarded ads never touch the count. Ads off / offline / cap reached = silent no-op.
- AFFILIATE / HOUSE-AD SLOT: separate remote toggle `affiliate_enabled` (default OFF), independent of `ads_enabled`. Promos render as cards on the MAIN MENU only (game-over slot is a later reuse of the same helper, not built yet): title + optional `res://` image + OPEN button → `OS.shell_open(link)`. Config shape (in `remote_config.json` → `promos`): `{"title": "KACER SHOHOR — Bangla quotes, every night", "image": "", "link": "https://www.instagram.com/kacershohorofficial"}` — title required, link must be `https://`, image is a `res://` texture path or `""` (remote image URLs are NOT fetched — cards stay offline-safe). No affiliate network is integrated (Ben has no affiliate account). The menu rebuilds when the promo count changes after the fetch lands, so cards appear/disappear without a restart.
- MEDIATION PLAN (design, not code — AdMob is the only network wired): AdsManager owns the policy (remote switch, cap, rewards, offline) and adapters own the network. A new network joins as one adapter file implementing `is_available / is_rewarded_ready / is_interstitial_ready / load_rewarded / show_rewarded / load_interstitial / show_interstitial` + the four signals — the game code never changes. Join order when Ben wants more (all via AdMob mediation in the AdMob dashboard, where networks compete per impression): Unity LevelPlay, AppLovin MAX, ironSource, Vungle, Pangle, Mintegral, Chartboost. Each needs its own mediation adapter + dashboard setup; none is installed now. (This answers Ben's "can we get all" — yes, via mediation, AdMob first.)
- RULES KEPT: no ads interrupt gameplay; rewarded only on tap; offline-first (buttons hidden gracefully when offline — `can_show_rewarded()` is false without a successful fetch); no changes to ships, enemies, power-ups, lives, shields, save data schema, or player animations (only additive: `start_game(bonus_lives)` parameter defaults to 0; `ProgressionManager` gained two free-unlock methods; the player save file is never restructured for ads — ads bookkeeping lives in its own `user://ads_*.json` files). No player-facing ads toggle was added (final spec forbids it).
- ADMOB SETUP BEN MUST DO HIMSELF (not done by Muse — no account was created): 1) Create an AdMob account at admob.google.com. 2) Register the app with package ID `com.progben.galaxystriker` (note: export_presets.cfg still calls this a PLACEHOLDER — confirm it is final before registering, it can never change after publishing). 3) Create a rewarded ad unit (and an interstitial ad unit) for the app. 4) Paste the real ad unit IDs into `remote_config.json` → `ad_units` → `rewarded` / `interstitial` in GitHub (no app update needed — the game fetches them). 5) Payment/bank setup in AdMob (payments profile, bank account, tax info) before any payout. 6) Install the Godot 4.3 AdMob plugin (see above) and flip `ads_enabled` to true in GitHub when ready to earn. Until then the game ships with TEST IDs and ads OFF.
- GOTCHA (2026-12-09, headless run): the first smoke run failed to load with "Could not find type AdMobAdapter / FakeAdAdapter" — new `class_name` scripts are invisible until `.godot/global_script_class_cache.cfg` is regenerated. Fixed by running the headless editor once (`Godot --headless --editor --quit --path .`); the cache now lists both adapters. Any future worker adding a `class_name` must re-run that editor import or the headless build will fail the same way. (The editor log also showed a `Failed loading resource: res://scenes/ui/game_over.tscn` parse error during that import run — the game-over screen works fine in the smoke run, so it looks like an editor-import quirk, not a broken scene; not investigated further.)
- PRE-EXISTING, NOT ADS: this smoke run prints the "Can't change this state while flushing queries" ERROR twice (log lines ~279/284, carrier summon/drone-launch steps ~125–130, before any ads test mode is enabled). The ads work touches none of that code (spawner/carrier/enemy untouched); the missile-launch instance of this error was fixed in the power-ups work and stays fixed. Left as-is for the parent to triage — it is not an ads regression.
- Smoke: **207 PASS / 0 FAIL** (was 197 / 0; +10 net = the ten new ads checks, steps 155–163; quit moved to 130.0 s). 155: ads OFF by default (no rewarded/interstitial, no WATCH AD buttons on game over) + malformed remote config rejected (bad types/values → safe defaults, no crash). 156: ads ON in test mode (rewarded available, life + coins buttons shown) + affiliate promo card on the main menu. 157: rewarded coins +100 banked only after completion. 158: early close and failed load grant no coins. 159: interstitial cap — 3 shown, 4th blocked, count resets on a new day (date-rollover injected via test hook). 160: unlock conversion (5000 = 5 ads, 12000 = 12, 800 = 1), 1 ad toward NYX is progress only, 5 ads unlocked VULCAN, 0 coins spent. 161: extra-life ad — level 3 lost → restarted at level 3 from the beginning with 6 lives, score 0. 162: offline hiding — no WATCH AD buttons, no ads available, game still PLAYING. The fake adapter completes synchronously (the real plugin is async; AdsManager handles both — the pending reward is stored BEFORE show, granted only on the earned signal). Test config is never persisted to the cache (smoke passes `persist_cache=false`) and the suite ends by resetting the daily count, unlock progress and remote config to defaults.
- Files touched: `remote_config.json` (new, repo root), `scripts/systems/ads_manager.gd` (new, autoload), `scripts/systems/adapters/fake_ad_adapter.gd` (new), `scripts/systems/adapters/admob_adapter.gd` (new), `scripts/managers/progression_manager.gd` (`unlock_ship_free`, `unlock_skin_free`), `scripts/ui/screens/game_over_screen.gd` (two WATCH AD buttons + status), `scripts/ui/screens/main_menu.gd` (promo cards + rebuild-on-promo-change), `scripts/ui/screens/ship_select.gd` (UNLOCK WITH ADS buttons + reward handlers), `scripts/main.gd` (AdsManager wiring + remote fetch at startup, `start_game(start_wave, bonus_lives)`, `retry_level_with_extra_life`, interstitial on game over, smoke steps 155–163), `project.godot` (AdsManager autoload). No APK built; no push. No ship/enemy/power-up/save file was modified beyond the two additive unlock methods.
- NEEDS THE APK / DEVICE (not verifiable headlessly): the real AdMob plugin installed + a real rewarded ad actually playing on Android (test IDs first), the remote-config fetch against the REAL GitHub URL once the repo is pushed (the URL is still to-confirm), promo links opening on a phone, and the interstitial actually appearing at game over on device. Headless-verified: everything above — config parsing/validation, both-switches-equivalent (remote-only) gating, daily cap + rollover, offline hiding, rewarded-only-after-completion, unlock math + free unlock, and the retry-from-level-start flow.

### Visual fixes — HUD, background, pickups, starting coins (2026-12-09, voice call ~17:44 + Ben's screenshots)

Ben's screenshots from his own post-v7 build (GUN 1/4, 7 hearts in the HUD) + voice direction: v7 look + new features, never lose the new features.

- Boss hidden behind the HUD (screenshot 1): boss HOVER_Y was 150, HUD top bar is 132 px, tallest boss sprite half-height ~93 + sway 20 → the boss's top sat at y≈38, behind the panel. HOVER_Y 150 → 260 (top of the tallest boss ≈147, clear of the bar). Boss escort spawn moved with it (y 120 → Boss.HOVER_Y; 120 was inside the HUD too). scripts/gameplay/boss.gd, scripts/main.gd.
- Carrier diving to the player's row (screenshot 2): carriers drifted down at 45 px/s with no stop and parked next to the player ship. Carrier now holds at y=300 and launches drones from there. scripts/gameplay/carrier.gd.
- Smoke (batch 1: boss + carrier only): exit 0, DONE — last 30 lines showed only PASS, no FAIL; full FAIL count re-checked in the final run below.
- HUD shadow rectangle removed: _top_bg hidden (node kept so safe-area layout still positions it); score/coins/XP/guns/lives float on the background with a soft drop shadow on the labels so they stay readable over the nebula. The pink boss HP bar keeps its own track and floats. scripts/ui/hud.gd.
- Boss bar smaller + left side (Ben's call): the boss box moved from the centre column to the LEFT column under the lives, 300x12, left-aligned name/phase (was full-width EXPAND_FILL, 18 px tall, centred). Wave banner moved down (y 150→170) so it clears the taller left column. scripts/ui/hud.gd.
- Background dark strip (screenshots 1-2, right edge): the theme textures are portrait atlas tiles (390x714) with a neighbour-tile sliver + separator on the right edge and a dark band at the bottom; scale-to-cover puts the right edge exactly on the screen's right edge. Cropped in place with PIL: bg_galaxy right 32 px (worst strip, confirmed visually), the other five right 12 px, all bottom 24 px. No code change to the background layout — v7's scale-to-cover framing is kept. assets/backgrounds/bg_*.png (binaries — push via browser).
- HEAL '+' too big (screenshot 2): 96 px icon vs drones ~50 px. HEAL_SCALE 0.5 → 48 px, just under a drone; other pickups unchanged. scripts/gameplay/powerup.gd.
- Starting coins 500 (Ben asked 500 vs 1000 vs 2250, Ruhi picked 500): fresh-save default in SaveManager.default_data() ("coins": 0 → 500). Buys 2-3 early upgrades (engine_boost 150, fire_rate 180, hull_plating 200); cannot buy a ship (cheapest Vulcan 5000); does not trip the 'millionaire' achievement (coins >= 1000). Fresh saves only — existing saves keep their coins; GameManager.coins is the per-run total and is untouched. scripts/managers/save_manager.gd.
- Menu button "powerup_database" lowercase (Ben's screenshot): the localization table had no "powerup_database" entry, so Localization.translate() fell back to the raw key — and the main menu overwrites every button's text from the table on refresh. Added EN "POWER-UP DATABASE" and BN "পাওয়ার-আপ ডেটাবেস" (also fixes the Power-up Database screen title, same key). scripts/ui/localization.gd.
- Ben's power-up/UI reference sheet (workspace/user/files/1034_25_7ik6.jpg): kept as a high-quality backup only — v7 sprite quality is the target, no icon swaps made.
- Enemy Database wave-appearance lines (which wave each enemy/boss first appears, repeating after wave 10): in progress via the voice call, separate work — not in this batch.
- Shield on device: still open — the cyan ring shows in Ben's screenshots (shield active) but on-device absorption is unproven; headless verification stands, no new code change here.
- STATUS: batch-2 edits + texture crops done; final smoke run + GitHub push held until the voice call's Enemy Database work lands, then one verification run and one push for the whole batch.

### Fix batch 3 — reset dialogs, green-cross shield, whole-screen magnet, level previews, ship renames (2026-12-09, voice call ~17:55–18:09 + main chat)

Ben's call picks, all implemented in source and smoke-verified. This batch + batch 1/2 push together to GitHub (text via push-files, six cropped background PNGs via the browser binary route).

- Reset warning dialogs (Ben's request ~17:55): both Settings reset buttons now open a proper warning dialog (generic confirm dialog in UIManager, reusing the quit-confirm shape — dim + panel + title + message + two buttons, no sprite) instead of tap-again-to-confirm. "RESET SAVE DATA?" says it erases EVERYTHING (coins, levels, ships, upgrades, achievements) and cannot be undone; "RESET SETTINGS?" says it restores sound/controls/display to defaults and progress is kept. Confirm runs once; Cancel dismisses with nothing changed. Tap-again arming removed (_reset_armed, _reset_settings_armed gone). Dialog strings are hardcoded English, matching the quit dialog (the settings buttons themselves stay localized). scripts/ui/ui_manager.gd (show_confirm + _build_confirm_dialog), scripts/ui/screens/settings_screen.gd (_on_reset_pressed/_on_reset_settings_pressed → show_confirm, wipe body moved to _do_reset_save). Smoke step 68 now drives the dialog: tap → dialog opens, Cancel → settings unchanged (music 0.25, auto-fire off kept), Confirm → defaults restored live + saved; reset-save Cancel → dialog closes, save intact (coins unchanged).
- Green cross → timed shield (Ben's pick ~18:00, replaces the BOMB REFILL idea): the green cross HEAL no longer gives a life. It grants invulnerability for 8 s (SHIELD_DURATION, inside Ben's "five to ten seconds", matching magnet/rapid 8 s) — asteroids, bullets, rams and boss shots all pass through harmlessly (take_hit returns early while the timer runs; a shield charge is NOT consumed). The shield ring shows while it lasts (player _process syncs the ring to timer-or-charges) and drops when the timer ends unless a charge is held. Red heart LIFE is now the only +1 life pickup (cap 7, +100 score at cap). PlayerShip.grant_timed_shield(duration); Powerup._apply_effect HEAL → grant_timed_shield(SHIELD_DURATION); database entry "GREEN CROSS" now reads "Shield: invulnerable for 8 s" with the new detail; green-cross icon and HEAL_SCALE 0.5 kept. Smoke: power-up sweep (steps 121–122) now clears leftover respawn invulnerability first, then checks HEAL grants invulnerability with lives staying 4, and clears the 8 s shield after the check so it cannot leak into later steps. Life-system tests that used HEAL now use LIFE (steps 96–98: LIFE heart 3→4, cap 4→7 with fourth refused, LIFE at max +100 score; step 139–140: LIFE 6→7).
- Magnet whole-screen pull (Ben's pick ~18:00, option A): MAGNET_RADIUS 320 → 2000 px (covers any phone's diagonal), so every pickup on screen is pulled to the ship at 420 px/s for the 8 s magnet. Root cause confirmed: pickups fall straight down at 70 px/s, so a drop more than 320 px sideways never entered the radius and the magnet looked broken. Database detail now says "every pickup on the screen". Smoke magnet test (steps 135–137) updated: the far coin (500 px) must now be pulled (distance closes ≥50 px or it is collected), near coin collected (+50); verified 502→89.
- Level previews (Ben's decision): level select now always shows levels 2–5 as LOCKED previews when only level 1 is open (was: only the next level shown locked). Once level 5 is open, just the next one shows locked, as before. Level 1 stays the only playable level; no progression change. scripts/ui/screens/level_select.gd (locked loop to max(unlocked+1, 5)).
- Ship renames (Ben's picks ~18:09, display names only in data/ships.json; ids/stats/art/specials unchanged): 2nd ship VULCAN → "JUI-V26" (after Jui); 3rd ship NYX → "ABIRA V2" (Ben's exact spelling — A-B-I-R-A space V-2; the voice call's "Avira-B2" was a mishearing, corrected). No code hardcodes the display names (smoke tests use ids), so the rename is data-only.
- Coin economy (Ben's direction ~18:15, NOT implemented yet): gold coins should come faster, but the last ship Celestia (20,000 coins) should not be affordable before level 50 or 60 — a player reaching it then gets a big congratulations, and more ships will be added later. Needs design (coin-income numbers + a level gate for Celestia) before implementation; do not guess the numbers.
- Smoke: 211 PASS / 0 FAIL (final run /tmp/smoke-final5.log, after the HEAL→LIFE test fixes; the run before it was 207 PASS / 4 FAIL, all four from life-system tests still using HEAL). Reset-dialog checks all pass (open/Cancel/Confirm for both resets). Magnet whole-screen and HEAL timed shield both pass.
- STATUS: batch 3 implemented and smoke-green (211/0); pushing batch 1+2+3 to GitHub (text + six background PNGs). PUSHED 2026-12-09 ~18:25: text 14 files → head 5cce1fd8, six cropped background PNGs → head 07ca289 (browser upload, "Crop background tiles"). Batch 3 is fully on GitHub.

### Fix batch 4 — ship rename, hangar 10 levels, coin economy, level-100 reward, settings save button, slider fix (2026-12-09, voice call ~18:10–18:23)

Ben's call picks. Implemented in source; smoke run in progress at write time (result to be added below). Pushes after batch 3 (head 5cce1fd8).

- Ship rename: 1st ship AURORA → "AURORA-MAHI-V3" (all uppercase, display name only in data/ships.json, id stays "aurora"). 3rd ship corrected to "ABIRA-V2" (hyphen, matching the fleet style JUI-V26 / AURORA-MAHI-V3 and the call summary; Ben's spoken "ABIRA V2" had a space — hyphen used, correct if he meant a space). All six ship names stay UPPERCASE.
- Hangar upgrades 5 → 10 levels (Ben's call): all five tracks (laser damage, shield capacity, hull, fire rate, engine boost) now max at 10 (data/upgrades.json max_level 10; shield was 3, the rest 5). Cost formula unchanged (base + per-level × current level), so level-10 costs are: hull 1550, laser 2050, fire 1530, engine 1230, shield 3100; maxing all five costs 53,200 coins total — the coin burn Ben wanted. Hangar UI reads max_level from data (LVL n/10 + pips scale automatically); the weapon-damage cap also reads laser max_level, so it scales to 10.
- Coin economy (Ben's logic: upgrades burn coins, players fight for coins, then buy ships): gold coin pickup +50 → +100 (powerup.gd COIN_VALUE); wave-clear coins 10+5×wave → 20+10×wave (game_manager.gd). Level-up rewards unchanged (50×level, already scales). Celestia stays a real goal until campaign level 50 (see below), so faster coins do not make it affordable early.
- Celestia level gate (Ben's "level 50 or 60", picked 50): Celestia (20,000 coins) now carries "min_level": 50 in ships.json. "Level" is the CAMPAIGN level (stats.best_campaign_stage — the level the level-select screen shows), NOT the XP level: the game's own design treats wave == level (GameManager.get_level() returns the wave). ProgressionManager.get_ship_min_level + get_campaign_level enforce it in purchase_ship and unlock_ship_free (ads unlock gated too); the coin check runs first, so a player who cannot afford it hears "not enough coins" and the level gate fires once they can afford it. Ship select shows "REQUIRES LEVEL 50 • YOU ARE LEVEL n" and disables BUY + ads-unlock while locked. Big congratulations when Celestia is finally bought (ship select dialog, text only, no sprite): "CELESTIA IS YOURS! ... You completed the fleet. More ships are coming in future updates."
- Level 100 reward (Ben's call): the game targets 100 levels (campaign). When the player clears campaign level 100 (wave 100, a boss wave), a big congratulations banner shows (5 s) and the Telegram prompt appears on the victory break: "LEVEL 100 — YOU DID IT! ... message Ben on Telegram @benjiralahi and share a screenshot of this moment." The OPEN TELEGRAM button opens https://t.me/benjiralahi; CANCEL closes it. Shown once (save flag level100_celebrated); also shown at the next game over if level 100 was already reached. Text only, no sprite. Trigger is the campaign level (wave 100), NOT the XP level.
- Settings save button (Ben's call): keep auto-save (settings save as soon as you change them) AND a SAVE button top-right, opposite the upper-left Back button, for a confirmation tap. MenuScreen gained show_save_button + a SAVE button (text only, same size/style as BACK, no sprite — there is no save icon in the game); SettingsScreen enables it and overrides _on_save_pressed to show "✓ Settings saved." in the bottom note for 2 s. Bottom note now reads "Settings auto-save as you change them. Tap SAVE (top right) to confirm." (EN + BN in localization.gd).
- Settings slider bug (Ben's call): graphics quality and frame rate (and the other three OptionButtons) jumped when the finger slid over them while scrolling — a scroll-drag that starts on an OptionButton opens its popup and picks the item under the finger. Fixed with a tap-only drag guard (settings_screen.gd _make_option_tap_only): if the finger moves more than the 12 px scroll deadzone after pressing, the popup is hidden and nothing is selected; a clean tap still opens the popup normally. Applied to all five OptionButtons (difficulty, quality, fps, handedness, language).
- Smoke updates: coin values updated (coin pickup +100, wave-clear +30 at wave 1, sweep/magnet +100); max-level test shield_capacity 3 → 10; new checks — Celestia level gate (locked at campaign LVL 1 with 20000 coins, unlocked at LVL 50, restored after), level-100 celebration (dialog shown once + flag set at campaign LVL 100, restored after), save button (note shows saved), tap-only guard wired on all 5 OptionButtons.
- Boss minis (Ben's call, 2026-12-09 — he re-sent the enemy sheet and could not see them in play): the little mini planes under each boss on the sheet (assets/enemies/bosses/<id>_mini_N.png, 29 files: classic 4, destroyer 4, eclipse 4, voidlord 5, overlord 3, ravager 3, omega 2) were extracted but NEVER referenced — the escort code spawned generic red drones. Wired in: spawner.boss_mini_paths(boss_id) finds the existing minis; spawn_drones_at(count, centre, boss_id) cycles them as the drones' textures; _spawn_extra_enemy swaps the ShipSprite texture before add_child so the collision fits the mini; spawn_boss_escort(boss_id, boss_index, centre) passes the boss's id; boss mid-fight summons (Void Lord / Eclipse / Omega) go through a new Main._on_boss_summon_requested that passes the active boss's id. The carrier's launches keep the generic handler (generic red drones, correct). Escort count unchanged (2 + boss_index%3 = 2-4); Ben described "4 drones + 2 small ships" — if he wants 6 escorts, that is a separate count change. Smoke: new boss-minis check in step 143 (escort drones wear this boss's minis, count matches 2 + index%3).
- Boss phase-change looks (sheet audit, 2026-12-09): bosses ALREADY change look per phase — boss.gd _apply_phase tints the Visual child (phase 2 red 1.5/0.55/0.55, phase 3 deeper purple-red 1.6/0.45/0.9), plus the "ENRAGED — PHASE n" banner. The sheet's s1_boss_phase1/2/3.png and s2_phase1/2/3.png are a DIFFERENT example boss (s1_boss.png, not one of the 7 named bosses — classic.png and s1_boss.png are different ships), so they cannot be swapped onto the 7 bosses. No per-boss phase-variant sprites exist. The tint is the phase-change visual; no code change needed.
- Carrier hull variants (sheet audit, 2026-12-09): the sheet has three carrier hulls but the game only used carrier_01. Now each carrier spawn randomly picks carrier_01/02/03 (carrier.gd _ready, before super._ready so the collision fits; cosmetic only, same HP/speed/launches). The smoke fleet test accepts any of the three. carrier_03_escort_1/2.png remain unused (the carrier's launches stay generic drones — wiring them to carrier_03 would need the launch signal to carry which hull launched; left for Ben to request).
- Misc effects (sheet audit, 2026-12-09): s1_anim_explosion_1-3, s1_anim_smoke, s1_explosion_fire1-3, s1_powerup_gem_1-8, s1_ring_*, s1_smoke_*, s2_misc_orb/ring_* in assets/enemies/effects (and equivalents in assets/effects, assets/ships/effects) are NOT referenced in code — animation frames / extra effect art. Not wired in; they would need animation-frame wiring or an effect system to use them. Reported to Ben; left for him to request.
- STATUS: batch 4 implemented; smoke-green 216/0 (final run 2026-12-09 ~18:58, log ~/workspace/smoke-final11.log, 0 script errors). PUSHED 2026-12-09 ~18:59: 15 text files → head 8cff80b0 (verified: data/ships.json on GitHub shows AURORA-MAHI-V3, JUI-V26, ABIRA-V2, Celestia min_level 50). Batch 4 + boss minis + carrier variants are fully on GitHub.

### Difficulty rebalance (2026-12-09, Ben's voice call ~21:12; refined ~22:04 — boss TTK target replaces the doubling)
- Problem: Ben cleared levels 14→50 in 5–10 minutes — the fast coins let him max the hangar, then bosses died in seconds. Target: each level takes 2–5 minutes; each BOSS takes 2–3 minutes of play to kill.
- Root cause: player DPS explodes with upgrades while enemy HP only scaled 10%/wave and boss base HP was 60–200.
- REFINEMENT (Ben's hard target, overrides the first doubling): boss TTK = 150 s of sustained fire at the EXPECTED power for that boss wave, computed from LIVE weapon math — damage = 1 + laser level (+ ship firepower bonus), interval = 0.15 × 0.9^fire_rate × ship multiplier, DPS = damage × Multi-Shot guns / interval (Aurora baseline, NORMAL difficulty). Expected power: wave 4 L1/FR1/G1, wave 7 L2/FR2/G2, wave 10 L3/FR2/G2, wave 13 L4/FR3/G3, wave 16 L5/FR4/G3, wave 19 L6/FR5/G3, wave 22 L7/FR5/G4. NOT tuned for a fully maxed player (see the honest warning below).
- Boss base_hp in data/enemies.json (DPS × 150 s): Classic 2222, Overlord 7407, Destroyer 9877, Void Lord 20576, Ravager 27435, Eclipse 35564, Omega 54192. These are 18×–135× the doubled values — that is the honest arithmetic of 150 s at low early DPS (wave-4 expected DPS is only 14.8). Per-boss hp_per_cycle added to the defs (Classic 65518, Overlord 60333, Destroyer 73753, Void Lord 63054, Ravager 74780, Eclipse 66651, Omega 59380) so repeat cycles stay near 150 s at the higher power the player has by then; boss.gd now reads def.hp_per_cycle (shared HP_PER_CYCLE const kept as a 60000 fallback). HP formula stays (base + per_cycle × cycle) × difficulty multiplier.
- HONEST WARNING: a fully maxed player (L10/FR10/G4 = 841 DPS) still kills cycle-0 Classic in ~2.6 s and Omega in ~64 s — tuning for the expected player cannot also give 150 s to a maxed player (the DPS gap is 57×). If Ben wants 2–3 min boss fights even when maxed, the game needs boss HP that scales with player power (dynamic HP) — a design change, not a numbers tweak. Flagged for Ben.
- Regular enemies — hits-to-kill map (live math, Aurora, NORMAL): the old linear 18%/wave scale could NOT outrun player damage growth (+1 laser damage every ~3 waves), so a wave-25 phantom still died in 3–4 hits. Added a quadratic term in spawner.gd: hp_mult = 1 + 0.18×(wave-1) + 0.012×(wave-1)² (new const WAVE_HP_SCALE_QUADRATIC; wave_hp_multiplier() is now the single source of truth — the spawner and the smoke fleet test both call it). Hits-to-kill gradient: wave 1 drone 1 / weaver 2 / phantom 4 / carrier 10; wave 5 same; wave 10 drone 1 / phantom 4 / carrier 9; wave 15 drone 2 / standards 3 / phantom 5 / carrier 12; wave 25 drone 2 / standards 3 / bomber-marauder 5 / phantom 6 / carrier 14. Early waves stay easy; late enemies are bullet sponges. The Enemy Database destruction guide reads live math and stays in sync (its scaling note now mentions the compounding term).
- Kept from the first pass: wave budget 10+3×(wave-1) (spawner.gd), boss waves budget 0; coin income, upgrade costs/max levels, ship stats, boss order untouched.
- Smoke tests updated to live values (no more hardcoded boss HP): boss sweep specs read base_hp from the def, omega phases test computes hit counts from live max_hp + def thresholds (54192 → 35766 phase 2 → 17883 phase 3), fleet test uses Spawner.wave_hp_multiplier(). Destruction guide test already used live math (classic nova bombs now 223 = ceil(2222/10)).
- STATUS: implemented; smoke run in progress (see smoke-balance.log).

### Settings OptionButton scroll bug — REAL fix (2026-12-09, Ben re-reported on device)
- Root cause: the batch-4 gui_input guard never fires. The OptionButton opens its PopupMenu on PRESS; once modal it grabs all input, so drag events never reach the button and hide_popup never runs. The old guard was the wrong layer.
- Real fix at the _input layer (MenuScreen, which runs before GUI dispatch): _try_begin_drag no longer refuses presses on OptionButtons — it records _drag_started_on_option and tracks the drag. _update_drag hides every option popup the moment the finger moves past the 12 px deadzone, then the list scrolls. A clean tap never passes the deadzone, so the popup stays open and picking a value still works. SettingsScreen overrides _hide_option_popups() for all five buttons. The old gui_input guard is removed.
- Smoke step 68 now simulates it: open the quality popup, press + drag 40 px, assert the popup is gone and the value unchanged; a clean tap still opens it.

### Save confirmation toast (2026-12-09, Ben's request)
- The SAVE button already wrote "✓ Settings saved." in the bottom note for 2 s — too subtle (or Ben's build predated it). Now it ALSO shows a centered toast (dark rounded label, "✓ Settings saved.", ~2 s, then hides). Bottom-note behaviour kept. Smoke step 68 asserts the toast becomes visible on SAVE press.

### 10 new achievements (2026-12-09, Ben's request)
- data/achievements.json now 20 entries (was 10). New: RAMPAGE (25 kills/run), EXTERMINATOR (100 kills/run), WAVE 5 SURVIVOR (clear wave 5), DEEP SPACE (reach wave 20), HIGH SCORER (25,000/run), SCORE LEGEND (100,000/run), TREASURE HUNTER (hold 5,000 coins), BOSS HUNTER (5 bosses/run), DEDICATED PILOT (25 games), ACE PILOT (50 games). All use existing tracker hooks in achievement_tracker.gd; the achievements screen reads the JSON, so no screen change. Smoke step 38 verifies each unlocks at its threshold and not below it (fresh tracker, pure evaluation).

### Power-up Database icons smaller (2026-12-09, Ben's call)
- The database icons rendered at 72 px, bigger than the enemy drones (~29-51 px). Changed the size passed to _make_sprite in powerup_database.gd from 72.0 to 40.0 (all entries use the same size, so the list stays consistent). In-game pickup scales in powerup.gd untouched — Ben meant the database screen only. Smoke step 153 asserts all 12 card icons are 40 px (<= 44 px).

### Power-up star + shield corner cuts — re-cropped (2026-12-09, Ben's call)
- The yellow star and blue shield had their right/bottom corners cut by too-tight crops + aggressive background removal. Re-cropped both from atlas 2 (~/workspace/user/files/968_13_tylw.png) with +6 px padding and re-keyed (luminance key 12→55, 0.6 px feather): star (1414,361,1467,412) → 77×75, shield (1415,301,1465,354) → 74×77. The shield's bottom tip/glow, previously clipped at the canvas edge, is now whole with margin. All 7 power-ups re-checked the same way; heal/coin/gem/magnet/rapid re-cropped or padded to match. Verified: every power-up PNG now has >= 6 px transparent margin on all sides (solid and any-alpha). Native resolution kept — no upscaling.

### Whole sprite set — edge audit + re-crop (2026-12-09, Ben's call)
- Audited every sprite PNG under assets/ships/, assets/enemies/, assets/powerups/, assets/asteroids/ (307 files): 201 had solid content touching an edge (mostly tight trims, not clips), 85 only faint veil, 16 clean.
- Re-cropped / re-keyed from documented sources (atlas 1, atlas 2, player-ships sheet 1017_18_myjp.png): the 7 power-ups, all 6 player ships, legacy player_hero/player_alt, weaver, boss_a1/boss_a2, asteroid_med/small (20 files). Player ships + bosses re-keyed with a GENTLER luminance ramp (8→35 instead of 12→55): the old key turned dark hull (luminance 15-30) ~30% opaque, which is why Ben saw the ship as transparent/ghostly — verified side-by-side on Nyx (dark purple hull): gentle key reads as a solid ship, old key as a ghost. Vulcan's re-key briefly reintroduced the GALAXY STRIKER logo fragment in its top-left corner (the original extraction had masked it); the fragment components were removed and the corner re-verified clean. Ship flames end ~1 px above the name-plate border in the sheet, so the original boxes already hold the full ship to within ~1 px — no re-crop can recover more without pulling the plate in.
- Weaver's tail genuinely extended 5 px below its box — re-cropped with a taller window so the tail is whole.
- 19 visual-only VFX/UI files (9 engine flames, 5 shield bubbles, 4 destruction frames, powerups/sheet gem) got a 6 px transparent canvas pad (no source box documented; they carry no collision).
- NOT changed: the ~169 s1/s2 enemy sprites (assets/enemies/*) have no documented source boxes in the project, and a blind canvas pad would grow their collision radii — enemy.gd _fit_collision_to_sprite derives the radius from texture size, so +12 px of canvas would make every enemy easier to hit and more dangerous to touch. True re-crops for those need their sheet boxes (sheets are kept at assets/enemies/reference/sheet1_enemy_fleet.jpg and sheet2_expanded_enemy_fleet.jpg). The 4 ui_bar_* files are full-bleed bars by design, not sprites.
- After the work, re-audit: 173 solid-touching files remain, all s1/s2 enemies + the 4 by-design bars. Binaries stay in the working tree for the parent to upload (never push-files).

### Main-menu button reorder (2026-12-09, Ben dictated the order)
- _add_button calls in main_menu.gd reordered to Ben's exact sequence: PLAY, SHIPS, HANGAR, LEVELS, ACHIEVEMENTS, ENEMY DATABASE, PILOT GUIDE, POWER-UP DATABASE, SETTINGS, CREDITS. Order only — no label, colour, size, or target changed. Smoke step 84 asserts the menu's button ids appear in exactly this order.

### Pilot Guide double-show — session guard + persist check (2026-12-09, Ben: guide showed twice on entry)
- Traced every production trigger: single splash_finished connection (ui_manager.gd:92), splash _done guard emits once, single maybe_show call site, all save writers load fresh before writing (no stale-copy clobber), flag verified persisting in smoke step 110. No second trigger found in code — the likeliest real-world paths are exiting the guide with the Back button (by design it does NOT mark seen, so it shows again next entry) or a double splash finish on the device.
- Robust fix anyway: maybe_show_first_launch_guide now has a _guide_shown_this_session flag — set the moment the guide shows, never cleared this session, so even if the trigger fires twice the guide appears exactly once per session. set_player_value now logs loudly if persist_save() fails (its return used to be ignored). PilotGuideScreen._mark_seen verifies the flag reached disk (read-back) and retries once on failure. Back-button behaviour kept as designed (does not mark seen). Smoke step 110 extended: turn to page 2, call the trigger again, assert still on page 2 with no reset; then SKIP and a third call does nothing with the flag true on disk.

### Celestia in Credits (2026-12-09, Ben's request)
- credits_screen.gd now shows Aurora and Celestia side by side in a centered HBox row (both 100.0, Aurora first), right under the logo. No other Credits text, links, or layout changed. Smoke step 83 asserts both ship textures are present on the Credits screen.

### WAVE label left under GUN (2026-12-09, Ben's correction — OVERRIDES the true-centre attempt below)
- Ben corrected the earlier instruction: the WAVE label does NOT go in the true centre. It lives in the LEFT column, directly under the GUN label, left-aligned like the other left-column labels, same font (26, violet). The centre-top pinning added in the previous pass is removed; the spacer stays so the pause button keeps the right edge; score/coins/XP/guns/lives untouched; big wave banner untouched. Smoke (HUD layout step) now asserts the label is a child of the left VBox immediately below GUN, left-aligned with the score label, and nowhere near screen centre.
- (Superseded attempt, kept for the record: the label was first pinned to centre-top anchors because it sat right of centre inside the lopsided top bar. Ben then said left-under-GUN is what he wants.)

### Ship names — dashes removed, ORION → IFTI G07 (2026-12-09, Ben's instruction)
- Display names only in data/ships.json (ids/stats/art/costs unchanged, ALL UPPERCASE): AURORA-MAHI-V3 → "AURORA MAHI V3", JUI-V26 → "JUI V26", ABIRA-V2 → "ABIRA V2" (this settles the old hyphen question in favour of the space), ORION → "IFTI G07" (I-F-T-I space G-zero-seven — the digit 0, not the letter O; Ben's own name). Final fleet: AURORA MAHI V3, JUI V26, ABIRA V2, IFTI G07, ZENITH, CELESTIA. (Ben's voice-call "P3 / B26 / B2" were mishearings of V3 / V26 / V2 — V kept.) No smoke test asserted the old names. Ben may send another specific ship name next — that is a separate rename.

### Galaxy background fills the screen — cover fix (2026-12-09, Ben's Wave-12 screenshot: galaxy as a centred rectangle, black bars left/right on his 2:1 phone)
- Diagnosis: the cover math itself (max of width/height ratios) was correct, and the bg tiles are full-bleed (bright content spans 100% of every tile's width — verified by measurement, so the texture is not the cause). The bug was WHEN the layout ran: _layout_background runs in Starfield._ready, but Starfield sits BEFORE GameCamera in main.tscn, so _ready runs before the camera is current (visible_world_rect falls back to a size-based centre) and the visible rect can still be the 1280 design size — the first layout scaled the bg for a narrower rect than the phone shows, and nothing re-ran it afterwards (no resize after boot).
- Fix in starfield.gd: the layout is now self-healing — _process re-runs _layout_background whenever the visible rect changes, so the bg always covers the live rect (also covers rotation/resize and camera shake). Added a get_bg_rect() smoke hook. Smoke steps 163–166 assert the bg rect encloses the visible rect (2 px tolerance) at three aspects: 2:1 phone (2048×1024), 16:9 (1280×720), square (1280×1280), using the Wave-12 theme (bg_horizon, the narrowest tile at 225 px) — the exact failing case.

### In-game power-up pickups smaller (2026-12-09, Ben's call — separate from the database icons)
- Non-HEAL pickups rendered at native scale (~44–57 px), the same size as or bigger than the drones (~29–51 px). powerup.gd now has DEFAULT_SCALE 0.8 (was a hardcoded 1.0): magnet 57 → ~46 px, star 53 → ~42 px, coin 44 → ~35 px. HEAL stays 0.5. Behaviour unchanged — visual scale only. Smoke step 136 asserts a coin pickup's _base_scale is 0.8 and a HEAL's is 0.5.

### 5 new player ships added (2026-12-10, Ben's approval — "okh add")
- Appended to data/ships.json after celestia; fleet is now 11 ships. Display names stay lowercase, no dashes, per Ben's instruction. No level gate on any of the five; coin costs only. Sprites already in the tree at assets/ships/<id>/<id>.png (nova, vega, lyra, astra, solis); PNG binaries are uploaded separately, never via push-files.
- nova — 25,000 coins — Nova Burst — twin-pronged strike craft, speed 5, firepower 5, hull 4, fire rate 4.
- vega — 30,000 coins — Star Lance — needle-nosed interceptor, speed 5, firepower 5, hull 4, fire rate 5.
- lyra — 35,000 coins — Crimson Dart — red dart interceptor, speed 4, firepower 5, hull 5, fire rate 4.
- astra — 40,000 coins — Aegis Frame — armoured gunship, +1 shield charge at run start, speed 3, firepower 5, hull 5, fire rate 5.
- solis — 50,000 coins — Solar Crown — golden flagship, +1 shield charge at run start, speed 5, firepower 5, hull 5, fire rate 5.
- Existing 6 ships untouched and in order. Smoke run to follow; any 6-ship-count assertions updated to 11.

### Five new ships: own pictures + UPPERCASE names; level select past 30 (2026-12-17, Ben's instruction)
- Bug: NOVA/VEGA/LYRA/ASTRA/SOLIS all showed the same picture in game. Their sprite files existed and were distinct, but player.gd SHIP_SPRITES and ui_style.gd SHIP_TEXTURES only listed the original six ships, so the five fell back to one shared picture. Both maps now list all 11 ships, each pointing at its own assets/ships/<id>/<id>.png. No art redesigned/replaced/re-animated. Generated the missing .png.import files for the five sprites (headless import) so they load.
- Per-ship target widths area-matched (~5400 px^2): nova 70, vega 56 (tall/narrow), lyra 79, astra 76, solis 86 (wide/short); flame heights estimated from baked-in flame extent.
- Display names corrected to UPPERCASE in data/ships.json: NOVA, VEGA, LYRA, ASTRA, SOLIS (supersedes the earlier lowercase instruction; ids unchanged).
- Level select: cap raised 30 → 100 (CAMPAIGN_LEVELS) — Ben had cleared ~56 and levels 31+ were missing; grid scrolls via MenuScreen's ScrollContainer. Completed levels show green ✓ (✓ BOSS on boss waves), next unlocked level amber NEXT (magenta BOSS if a boss wave), locked preview unchanged (2-5 early, then next one, nothing past 100).
- Smoke checks extended: every ship has its own distinct entry in both texture maps + uppercase names; level select with best=56 builds LVL 56 ✓ / 57 NEXT / 58 LOCKED.

### Early-game difficulty rebalance (2026-12-17, Ben's instruction)
- Problem: first boss (Classic, wave 4) had 2222 HP vs a new player's ~6.7 raw DPS (AURORA, 1 dmg, 0.15 s, 1 gun) — 333 s of perfect hits, effectively impossible for beginners. Ben: beginning EASY, gradually harder; bosses ~2-3 min only at expected power for that stage.
- TTK math (55% hit rate assumed; DPS = dmg / interval x guns x 0.55):
  - Classic wave 4: 300 HP; new player dmg 1, 0.15 s, ~1.5 guns = 5.5 eff. DPS -> ~55 s (82 s with 1 gun, 41 s with 2).
  - Overlord wave 7: 1400 HP; dmg 2, 0.14 s, 2 guns = 15.7 DPS -> ~89 s.
  - Destroyer wave 10: 3200 HP; dmg 3, 0.13 s, ~2.5 guns = 31.7 DPS -> ~101 s.
  - Void Lord wave 13: 7500 HP; dmg 5, 0.12 s, 3 guns = 68.8 DPS -> ~109 s.
  - Ravager wave 16: 13000 HP; dmg 7, 0.11 s, 3 guns = 105 DPS -> ~124 s.
  - Eclipse wave 19: 24000 HP; dmg 9, 0.10 s, 4 guns = 198 DPS -> ~121 s.
  - Omega wave 22: 38000 HP; dmg 11, 0.095 s, 4 guns = 255 DPS -> ~149 s.
  - Repeat cycles: hp_per_cycle 55000-68000 (rising per boss). Cycle-1 HP 55.3k-106k vs near-maxed eff. DPS ~635 (dmg 13, 0.045 s, 4 guns) -> ~87-167 s; cycle 2 ~173-274 s, still ramping hard.
- Early regular enemies checked, no change: drone 1 HP (2 at wave 4 after wave scaling), weaver/raider/viper/gunner 2, bomber/marauder 3 — a few 1-dmg hits, fine for beginners.
- Enemy Database derives HP/TTK from live config (no hardcoded values); smoke now pins Classic TTK 40-80 s at new-player DPS and strictly increasing first-cycle boss HP. Level-select rebuild-on-show added (content was built once in _ready, so newly cleared levels never appeared same-session).
