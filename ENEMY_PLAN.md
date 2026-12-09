# Galaxy Striker — Enemy Fleet & Boss System Plan (2026-12-09)

Ben's two new sheets (Original + Expanded enemy fleets) grow the enemy
roster to new fighters, advanced enemies, carriers, and 7 distinct
bosses. Written BEFORE any new stats are applied, per Ben's rule: no
invented stats, no silent progression overwrite. Old values below are
the documented baseline; every change lists its reason. Extraction
runs in parallel in /tmp staging; integration starts only AFTER the
v7 APK export finishes (same project tree — no race with the export).

## 1. Existing architecture (inspected 2026-12-09)

- `scripts/gameplay/enemy.gd` (`EnemyBase`) — shared base: HP, score,
  movement (default straight down), engine flame (orange, above hull —
  enemies fly downward), collision fitted to the sprite, `destroyed` /
  `escaped` signals, `take_hit(damage, pos)`, `shoot_requested` /
  `missile_requested` signals (Main routes them to the pooled
  enemy-bullet pool; enemies never touch pools). Damage model: EVERY
  enemy hit (bullet or ram) costs exactly 1 life out of 5 — there are
  no per-projectile damage numbers.
- `scripts/gameplay/drone.gd` — 1 HP, 100 score, speed 110, straight
  drift, aimed shot every 3.0 s at 260 px/s (first shot after 1.2 s).
- `scripts/gameplay/weaver.gd` — 2 HP, 150 score, speed 95, sine sway
  ±90 px, straight-down shot every 3.2 s at 260 px/s.
- `scripts/gameplay/gunner.gd` — 2 HP, 250 score, speed 80, descends
  then hovers 160–260 px and strafes ±36 px, aimed shot every 1.4 s
  at 300 px/s, every 3rd shot a missile at 220 px/s.
- `scripts/gameplay/boss.gd` (`Boss`, one class, scene
  `scenes/bosses/boss.tscn`, sprites `assets/ships/bosses/boss_a1/a2`)
  — 2 phases: P1 radial bursts of 16 every 2.6 s; P2 (HP ≤ 50%):
  bursts every 1.8 s + aimed 5-missile spreads every 2.2 s, faster
  hover, red tint, 0.5 s purple telegraph before each burst. HP =
  (60 + 20 × boss_index) × difficulty multiplier. Enters from top,
  hovers at y=150. `setup(boss_index)` runs BEFORE add_child.
- `scripts/systems/spawner.gd` — discrete waves; budget 8 + 2/wave;
  boss waves 4, 7, 10, 13… (FIRST_BOSS_WAVE 4, interval 3), boss
  replaces regular spawns and regular spawns pause while boss_active.
  `_pick_enemy_type`: wave 1 drones only; wave 2 weaver 30%; wave 3+
  gunner 20% / weaver 30% / drone 50%. MAX_ACTIVE_ENEMIES 14.
  Scaling: HP × difficulty × (1 + 0.10/wave past 1); speed ×
  (1 + 0.05/wave past 1, cap +50%); spawn interval from
  1.6 s → 0.55 s floor. Breather 4 s between waves.
- `scripts/gameplay/enemy_bullet.gd` — Kind ORB (purple orb) /
  MISSILE (orange rocket, nose along travel), pooled, layer 8.
- `scripts/main.gd` — spawner setup with 3 scenes; `_spawn_boss()`
  (boss_index = (wave − 4) / 3, centred spawn, warning banner,
  boss bar via `get_boss_hp()`); boss-defeat award via
  `GameManager.award_boss_defeat()`; power-up drops on kill
  (standard ~12%, gunner 20%, boss always).
- `scripts/enemies/enemy_database.gd` — the Database reads LIVE config
  (scene exports + class constants), never duplicated stats. 7 entries:
  Drone, Weaver, Gunner, Boss, Small/Medium/Large Asteroid.
  Categories: Standard Fighters, Advanced Fighters, Bosses, Hazards.
  NOT_IMPLEMENTED_NOTE currently says Bombers / Interceptors / Elite
  have sprites but no implementation — their sprites already exist
  (`assets/ships/enemies/bomber.png`, `interceptor.png`, unused).
- `scripts/gameplay/asteroid.gd` — 3 sizes, untouched by this phase.
- No `data/enemies.json` exists — config lives in scene exports +
  class constants. (See §2 for the new config approach.)
- Difficulty: NORMAL/EASY/HARD via `GameManager` multipliers
  (`get_enemy_hp_multiplier()`, `get_spawn_interval_multiplier()`).

## 2. Config system (reusable, mirrors the ship system)

- NEW `data/enemies.json` — the roster registry (identity, not
  duplicated numbers): per enemy id, name, category (Standard /
  Advanced / Boss / Carrier / Drone), scene path, sprite path,
  first_wave, unlock text, special/strategy text. Gameplay numbers
  (HP, speed, fire interval) STAY in the scenes/classes as today —
  the Database keeps reading those, so no stat is ever duplicated.
- Boss defs live in `data/enemies.json` too (one def per boss):
  name, sprite, base HP, phases (thresholds + attack sets),
  unlock wave, reward tier. ONE `Boss` class applies the def in
  `setup(boss_id, boss_index)` — seven configs, not seven classes.
- New enemy types subclass `EnemyBase` like Drone/Weaver/Gunner
  (movement + firing overrides only). No new base classes.

## 3. New roster (slots — exact designs/names filled from the extraction report)

Sheet 1 (Original) + Sheet 2 (Expanded) hold the art. The extractor
reports the real designs; the integrator finalises per-design values
in this file BEFORE applying them (same rule as ships).

- Class A — Standard Fighters (red/crimson, early/intermediate):
  Drone, Weaver (existing) + new red fighters from the sheets.
  Bands: HP 1–2, speed 95–140, score 100–200, simple aimed or
  straight shots every 2.5–3.5 s. First waves 1–3.
- Class B — Advanced Fighters (purple, later waves): Gunner
  (existing) + new purple advanced from the sheets. Bands: HP 2–4,
  speed 80–130, score 250–400, faster/complex fire (spreads, bursts).
  First waves 3+.
- Bombers / Interceptors (sprites already in the art pack, no
  implementation yet — this phase implements them):
  - Bomber (Class A/B borderline): slow, HP 3, dives toward the
    player's lane, drops a slow aimed bomb. Proposed first wave 5.
  - Interceptor (Class A): very fast (speed ~170), HP 1, quick
    aimed shots every 2.0 s. Proposed first wave 4.
  Values are proposals — the integrator confirms against the
  extraction report and documents any change here first.
- Drones (small): the sheets' drone designs are variants of the
  existing Drone role (escorts / summoned). A summoned drone uses
  the existing Drone class with a different sprite; no new class
  unless the art demands one.
- Carriers (large, new): slow, HP 8–12, no direct fire, periodically
  launches 2 drones (uses the existing Drone spawn path). Appears
  from wave 8, at most 1 active. If the sheets' "carriers" turn out
  to be boss variants, the integrator says so here and drops the
  carrier slot instead of inventing one.
- Class C — the 7 bosses (see §4). Blue/green/white enemy variants
  on the sheets are extracted but FLAGGED do-not-use as standard
  enemies — they would read as player ships (blue/cyan/white).
  They stay out of the v1 roster.

## 4. The 7 bosses (one class, seven configs)

Order = encounter order. Boss waves stay 4, 7, 10, 13, 16, 19, 22
(then the order cycles: wave 25 = Classic again, tougher).

| # | Boss (wave) | Base HP | Phases | Attacks (P1 → P2) |
|---|-------------|---------|--------|-------------------|
| 0 | Classic (4) | 60 | 2 (50%) | radial 16 → faster radial + aimed spread (the current boss, unchanged behaviour, new sprite) |
| 1 | The Overlord (7) | 80 | 2 (50%) | aimed spreads → radial + aimed stream |
| 2 | The Destroyer (10) | 100 | 2 (50%) | radial + aimed spread → spiral bursts |
| 3 | The Void Lord (13) | 120 | 2 (50%) | spiral → radial + drone summons |
| 4 | The Ravager (16) | 140 | 2 (50%) | aimed stream → radial + aimed stream (faster) |
| 5 | The Eclipse (19) | 160 | 2 (50%) | radial + summons → spiral + aimed spread |
| 6 | The Omega (22) | 200 | 3 (66% / 33%) | radial → spiral + summons → radial + stream + spread (fastest) |

- HP formula (preserves the existing +20 growth): HP =
  (def.base_hp + 20 × cycle) × difficulty multiplier, where
  cycle = boss_index / 7. Later cycles repeat the order tougher.
- Attack pattern library (reusable, added to `Boss`): radial burst
  (exists), aimed spread/missiles (exists), spiral (radial with a
  rotating offset — small addition), aimed stream (rapid aimed shots
  in a short burst), summon drones (spawn 2–3 drones via the
  spawner hook — needs a Main-mediated spawn request, never a
  direct pool touch). Each boss uses 1–2 patterns per phase.
- Phases are health-threshold triggered with a visual transition
  (tint + banner/phase label + telegraph) and an attack change —
  never just a sprite swap. Phase changes emit the existing
  `phase_changed` signal; the HUD shows name + HP bar + phase.
- Entrance: existing top entry + hover + warning banner, now with
  the boss's NAME ("!! WARNING — THE OVERLORD !!"). Defeat: existing
  award path; reward scales with boss tier via
  `GameManager.award_boss_defeat()` (integrator reads its current
  scaling and documents the tier multiplier here before applying).
- Bosses are NEVER spawned together. Boss waves replace regular
  spawns (existing rule); escorts (2–4 drones) may accompany a
  boss — spawned once at boss entry, not continuously.

## 5. Wave progression + formations

- `_pick_enemy_type` becomes wave-weighted with the new roster:
  waves 1–2 fighters only; wave 3 gunner + first advanced;
  wave 4 boss Classic; waves 5–6 mixed + first formations;
  wave 7 boss Overlord; waves 8–9 carriers + advanced formations;
  wave 10 boss Destroyer; later waves mix everything with more
  advanced weight. Exact weights are set by the integrator from
  the extraction report and documented here first. No random HP /
  damage inflation — difficulty comes only from the existing
  spawner scaling (§1).
- Formations (spawn batches with relative offsets, spawned at the
  top inside the visible rect, sharing the formation's entry drift
  and then acting normally — fair, never spawning on the player):
  straight (line), V, diamond, surround (ring), twin-wing (two
  flanks), drone ring, mixed advanced, boss escort. Formation
  spawns respect MAX_ACTIVE_ENEMIES (14) and the wave budget.
  The sheets depict formations as reference — the integrator lists
  which of the 8 are implemented from the extraction report.

## 6. Attacks & projectiles

- Reusable attack configs on the enemy/boss classes; projectiles
  stay ORB / MISSILE kinds in the existing pool, visually distinct
  from player bolts (purple/orange vs the player's cyan). New
  projectile sprites from the sheets wire into the existing kinds
  (orb → energy orbs, missile → rockets); no new pool kinds unless
  the art demands one — and then only with the integrator's note.
- Direction, collision (layer 8 vs player), configured damage
  (1 life — the game's honest model, unchanged), off-screen
  cleanup (existing MARGIN), pooling (existing pools).

## 7. UI + Enemy Database

- Boss HUD: existing HP bar now shows the boss NAME + phase
  (e.g. "THE OVERLORD — PHASE 2"). No other screen redesigns.
- Enemy Database: new entries for every new enemy + all 7 bosses,
  from REAL config only (scene exports + class constants + boss
  defs). Boss cards show phases, transition conditions, special
  attacks, unlock wave. The NOT_IMPLEMENTED note is updated: the
  implemented types come OUT of it; the unused blue/green/white
  variants stay listed as not in the build.
- The Pilot Guide gets one line about the shield? — no, that is the
  shield worker's follow-up, not this phase. Do not touch the guide.

## 8. Implementation checklist

1. Extraction (running, /tmp staging): clean PNGs + report at
   `/tmp/enemy-fleet-staging/ASSET_EXTRACTION_ENEMIES.md`. Move
   files into `assets/enemies/{fighters,advanced,bosses,drones,
   carriers,projectiles,effects,destruction}/` + `reference/` ONLY
   after the v7 APK export finishes. Wire sprites ONLY from the
   verified report.
2. `data/enemies.json`: roster registry + 7 boss defs (§2–§4).
3. New enemy classes (EnemyBase subclasses) for the new fighters /
   advanced / bomber / interceptor / carrier — movement + firing
   overrides only. Boss: `setup(boss_id, boss_index)`, pattern
   library (§4), phase transitions with feedback.
4. Spawner: wave-weighted picks, formation batches, boss escort,
   carrier cap (max 1 active, wave 8+).
5. Main: boss spawn by id (order cycle), boss name in banner +
   HUD bar, summon hook for bosses, escort spawn.
6. Enemy Database: entries from live config; updated note.
7. Smoke: extend the suite (spawn each type, each boss
   encounterable via debug spawn, phase transitions, formations,
   database counts, no regressions). Keep it green.
8. APK LAST (Ben's rule): this becomes v8 (v7 is the ship+shield
   build in flight). No release AAB, no keystore.

## 9. Constraints

- Do not rewrite the game; preserve player mechanics, progression
  and save data; do not discard existing work (old enemy sprites
  stay; `boss_a1/a2` stay as fallbacks).
- No GitHub push (blocked: Muse GitHub App install pending on
  BenCraft-IO). This work joins the push queue.
- Report per stage: extraction, integration, testing, APK.

## 10. Finalised values (integrator, 2026-12-09 — documented BEFORE applying)

Sprite verification status: the extraction report
`/tmp/enemy-fleet-staging/ASSET_EXTRACTION_ENEMIES.md` was NOT
present when integration ran (extraction files finished ~06:01 UTC;
no report file, no worker process left running). The integrator
verified every wired PNG directly instead: all 230 staging PNGs are
RGBA with fully transparent corners (min alpha 0), and each wired
file was visually inspected on contact sheets. Only the files listed
below are wired; everything else stays in staging, never in-game.

### 10a. Carrier verdict — slot KEPT, not a boss variant
`carriers/carrier_01.png` (107×114), `carrier_02.png` (74×116),
`carrier_03.png` (90×84) are three distinct large slow hulls with
their own escort sprites (`carrier_03_escort_1/2`) — visually
different ships from all 7 bosses (different silhouette, size and
detail). The carrier slot stays. Only `carrier_01` is wired in v1;
carrier_02/03 are kept as future variants, not invented into the
roster now.

### 10b. New roster (final)
All new types are `EnemyBase` subclasses (movement + firing
overrides only). Stats below are the scene/class values; the
spawner's existing wave scaling (§1) still applies on top.

| id | Name | Class | Sprite | HP | Speed | Score | Fire | First wave |
|----|------|-------|--------|----|-------|-------|------|------------|
| raider | Raider | Standard | fighters/s1_fighter_04.png (99×85) | 2 | 125 | 150 | aimed shot every 2.8 s @ 280 | 2 |
| viper | Viper | Standard | fighters/s2_fighter_01.png (75×95) | 2 | 140 | 175 | straight-down 2-shot burst every 3.2 s @ 280 | 3 |
| marauder | Marauder | Advanced | advanced/s1_advanced_02.png (108×87) | 3 | 110 | 300 | aimed 3-shot spread (±0.25 rad) every 2.6 s @ 280, sine sway ±50 | 5 |
| phantom | Phantom | Advanced | advanced/s2_advanced_01.png (99×104) | 4 | 95 | 400 | aimed 3-round burst every 2.4 s @ 300, hover + strafe ±40 | 6 |
| bomber | Bomber | Advanced | assets/ships/enemies/bomber.png (39×69, pre-existing) | 3 | 70 | 300 | dives toward the player's lane, slow aimed bomb (MISSILE) every 3.5 s @ 200 | 5 |
| interceptor | Interceptor | Advanced | assets/ships/enemies/interceptor.png (52×66, pre-existing) | 1 | 170 | 200 | aimed shot every 2.0 s @ 320 | 5 (plan said 4, but wave 4 is a boss wave with no regular spawns, so 5 is the first effective wave) |
| carrier | Carrier | Carrier | carriers/carrier_01.png (107×114) | 10 | 45 | 500 | no direct fire; launches 2 drones every 6.0 s via the summon hook | 8, max 1 active |

Summoned/escort drones use the EXISTING Drone class/scene via the
spawner hook (no new drone class). The orb-drone sprite
(`drones/s2_drone_07.png`, 43×43, clean) is extracted and available
but NOT wired as a separate variant in v1 — one Drone type keeps
the summon path simple; a visual variant is a later cosmetic step.

### 10c. Boss defs (final — `data/enemies.json`)
One `Boss` class, `setup(boss_id, boss_index)` swaps the
`ShipSprite` texture from the def (fallback: `boss_a2.png`) before
`add_child`, so `_ready()` fits collision/flame to the new sprite.
Score is per-boss (set in `setup` from the def). HP formula exactly
as §4: `(base_hp + 20 × cycle) × difficulty`, `cycle = boss_index
/ 7` (integer). OBSERVED CONSEQUENCE (per the formula, not a bug):
cycle-1 Classic is 80 HP — far below cycle-0 Omega's 200 — so the
second cycle opens much easier than the first cycle ended. Flagged
for Ben; formula unchanged.

| # | id | Name | Wave | Base HP | Score | Sprite | Phases (threshold → attacks) |
|---|----|------|------|---------|-------|--------|------------------------------|
| 0 | classic | Classic | 4 | 60 | 1000 | bosses/classic.png (293×184) | P1 radial 16 / 2.6 s → P2 (50%) radial 16 / 1.8 s + aimed spread 5 / 2.2 s (current behaviour, unchanged) |
| 1 | overlord | The Overlord | 7 | 80 | 1500 | bosses/overlord.png (276×186) | P1 aimed spread 5 / 2.0 s → P2 (50%) radial 16 / 2.2 s + aimed stream 6 shots / 2.8 s |
| 2 | destroyer | The Destroyer | 10 | 100 | 2000 | bosses/destroyer.png (261×186) | P1 radial 16 / 2.4 s + aimed spread 5 / 2.6 s → P2 (50%) spiral 12 / 1.9 s |
| 3 | voidlord | The Void Lord | 13 | 120 | 2500 | bosses/voidlord.png (287×118) | P1 spiral 12 / 2.0 s → P2 (50%) radial 16 / 2.2 s + summon 3 drones / 6.0 s |
| 4 | ravager | The Ravager | 16 | 140 | 3000 | bosses/ravager.png (277×113) | P1 aimed stream 8 shots / 2.4 s → P2 (50%) radial 16 / 1.8 s + aimed stream 8 shots / 2.0 s |
| 5 | eclipse | The Eclipse | 19 | 160 | 3500 | bosses/eclipse.png (285×116) | P1 radial 16 / 2.4 s + summon 2 / 7.0 s → P2 (50%) spiral 12 / 1.8 s + aimed spread 5 / 2.2 s |
| 6 | omega | The Omega | 22 | 200 | 5000 | bosses/omega.png (285×116) | P1 radial 16 / 2.2 s → P2 (66%) spiral 12 / 1.8 s + summon 3 / 6.0 s → P3 (33%) radial 16 / 1.6 s + aimed stream 8 / 1.8 s + aimed spread 5 / 2.4 s |

Attack library: radial (exists), aimed spread / missiles (exists),
spiral (radial with a rotating offset, +~30° per burst), aimed
stream (rapid aimed orbs: N shots 0.09–0.12 s apart), summon
(`summon_requested` signal → Main → spawner hook, 2–3 drones).
Boss escort: 2 + (boss_index % 3) drones spawned once at boss entry
(2–4, per §4). Bosses are never spawned together.

Boss-defeat reward tier (read first: `GameManager.award_boss_defeat`
is currently FLAT — 500 score / 50 coins / 100 XP for every boss).
Tier multiplier documented here before applying:
`award_boss_defeat(tier)` with `tier = boss_index` (0-based across
encounters), multiplier `1.0 + 0.25 × tier`, rounded to integers.
Classic (tier 0) stays 500/50/100; Omega (tier 6) is 1250/125/250.
Default `tier = 0` preserves the current values for any other
caller. This is the §4 tier scaling, not a change to the
lives/economy rules (lives, wave-clear awards and drop rates are
untouched).

### 10d. Wave weights (final)
- W1: drone 100%.
- W2: drone 50%, weaver 30%, raider 20%.
- W3: drone 35%, weaver 30%, raider 20%, viper 15%.
- W4: boss Classic.
- W5: drone 10%, weaver 25%, raider 20%, viper 10%, gunner 20%, interceptor 10%, bomber 5%.
- W6: drone 10%, weaver 20%, raider 15%, viper 10%, gunner 20%, interceptor 10%, bomber 10%, marauder 5%.
- W7: boss Overlord.
- W8: drone 5%, weaver 15%, raider 15%, viper 10%, gunner 20%, interceptor 10%, bomber 10%, marauder 10%, carrier 5% (only if no carrier active).
- W9: drone 5%, weaver 15%, raider 10%, viper 10%, gunner 20%, interceptor 10%, bomber 10%, marauder 10%, phantom 5%, carrier 5%.
- W10: boss Destroyer. W11+: drone 5%, weaver 10%, raider 10%, viper 10%, gunner 20%, interceptor 10%, bomber 10%, marauder 10%, phantom 10%, carrier 5%.
- Formations from wave 5: 25% of spawn ticks spawn a formation
  instead of a single enemy (only if the remaining budget covers
  it); every formation member counts against the budget and
  MAX_ACTIVE_ENEMIES (14).

### 10e. Formations (final — all 8 implemented)
line (3 in a row), V (5), diamond (5), surround/ring (6 in a
circle), twin-wing (2 flanks of 3), drone ring (6 drones), mixed
advanced (gunner + marauder + phantom + gunner), boss escort (2–4
drones at boss entry). All spawn at the top inside the visible rect
with relative offsets, then act normally.

### 10f. NOT wired in v1 (limitations, by design)
- Blue/green/white variants (`fighters/s1_variant_blue/green/white`,
  `s1_variant_purpleblue`, `s1_variant_gold`, `s1_variant_red`) —
  do-not-use as standard enemies (would read as player ships).
- Fragment/clipped detections (visible frame lines or cut hulls on
  the contact sheets): `advanced/s1_advanced_05/06/07`,
  `advanced/s2_advanced_02/04/07/08/09/10/13`,
  `drones/s1_drone_03/06/09/11/12`, `advanced/s1_advanced_04`
  (partial), `fighters/s1_fighter_01` (oversize duplicate of the
  standard fighter design — the smaller clean copies are used).
- `carriers/carrier_02/03` (+ escorts) — future variants only.
- `bosses/s1_boss.png`, `s1_boss_phase1/2/3.png`,
  `bosses/s2_phase1/2/3.png`, all `bosses/*_mini_*.png` — mini /
  phase reference variants, not wired (the 7 named boss sprites
  above are the in-game art).
- `projectiles/`, `effects/`, `destruction/`, `advanced/s1_anim_*`,
  `fighters/s1_anim_red_*` — no new pool kinds; existing ORB /
  MISSILE sprites stay (see §6). Effects/destruction art is
  available for a later effects pass.
- `reference/` sheet copies — never displayed in-game.
