# Galaxy Striker — New Player Ships Plan (2026-12-09)

Ben's new artwork sheet (6 ships) replaces the 4-ship roster. Written BEFORE
any stats are applied, per Ben's rule: no invented stats, no silent
progression overwrite. The old values below are the documented baseline;
every change is listed with its reason.

## 1. Existing architecture (inspected 2026-12-09)

- `data/ships.json` — the single ship roster. 4 ships, 1–5 scale stats:
  `speed` / `firepower` / `hull`, plus `cost`, `unlock_text`,
  `description`, `unlocked`. No `fire_rate` and no `special` field yet.
- `scripts/managers/progression_manager.gd` — the stat levers (all read
  the save file; purchases apply on next run):
  - damage = 1 + `laser_damage` levels + max(0, firepower − 3)
    (firepower 3 = baseline, 4 = +1, 5 = +2)
  - fire interval = 0.15s × 0.9^`fire_rate` levels — ship does NOT
    affect fire rate today (new lever needed, see §3)
  - speed = 640 px/s × (0.7 + 0.1 × speed stat) × engine_boost
    (stat 3 = 1.0× = 640, 5 = 1.2× = 768, 2 = 0.9× = 576)
  - bonus lives = `hull_plating` levels + (hull − 3). OPEN BEN DECISION
    (from v6): under the fixed-five-lives rule this bonus may be inert.
    Hull values are kept on the same 1–5 scale regardless; the lives
    rule itself is NOT changed here.
  - shield charges at run start = `shield_capacity` levels only.
- `scripts/gameplay/player.gd` (`PlayerShip`) — ONE reusable ship:
  `SHIP_SPRITES` id → texture, width normalised to 72 px, collision
  radius 26 unchanged, animated flame sprite anchored below the hull
  (assumes the bottom ~20% of the sprite is baked-in flame; hull centre
  ~10% above image centre). Movement (joystick/keyboard), shooting
  (pooled, `shoot_requested`), nova bomb (`special_requested`),
  shield charges, lives via GameManager. No per-ship code paths.
- `scripts/ui/screens/ship_select.gd` — 2-column card grid, large
  preview on top (130 px), stat bars, BUY / SELECT / SELECTED, coins
  label, unlock text. Already meets most of Ben's screen spec; needs a
  fire-rate row + special line per card and the new ids.
- `scripts/ui/screens/hangar.gd` — upgrades shop (5 tracks) + selected
  ship preview (170 px) + HULL/WEAPON/SHIELD chips. Shows the selected
  ship automatically; only its fallback id changes.
- `scripts/ui/ui_style.gd` — `SHIP_TEXTURES` id → path (fallback
  `player_small.png`), `ship_texture(id)`, `make_ship_preview(id, h)`.
- `scripts/managers/save_manager.gd` — save keys
  `player.unlocked_ships` (default `["striker_mk1"]`) and
  `player.selected_ship` (default `"striker_mk1"`). Validator FORCES
  `striker_mk1` into the unlocked list and resets the selection to it.
  This validator MUST be updated or it will re-add a dead id forever.
- Hardcoded `striker_mk1` defaults (all must change to `aurora`):
  save_manager.gd (defaults + validator), progression_manager.gd:198,
  player.gd `SHIP_SPRITES` + fallback, ui_style.gd `SHIP_TEXTURES`,
  ship_select.gd (×3), hangar.gd preview, credits_screen.gd:39 preview,
  splash_screen.gd:26 preview, main.gd:1546-1547 (smoke save setup),
  main.gd:3496 (default). Smoke ship test main.gd:2262-2284 buys
  `viper_mk2` (5000) — update to the new ids (see §5).
- Old sprites `assets/ships/player/*.png` (player_hero, player_anim_a,
  player_alt, player_anim_b, engine_flame, player_small) are KEPT, not
  deleted; `player_small.png` stays the UIStyle fallback.
- Credits screen: already corrected 2026-12-09 (BenCraft-IO GitHub, X
  @benjiralahi, no repo link, "Created By BenCraft-IO"). Only the
  preview call `make_ship_preview("striker_mk1", ...)` changes → aurora.
- Coin economy (unchanged): wave-clear coins 10 + 5×wave, boss coins,
  coin pickups, level-up reward 50×level. Old ship prices 5000 / 8000 /
  12000 are long-term goals by design; the new ladder extends them.

## 2. New roster (replaces the 4 old ships)

Source: Ben's sheet `~/workspace/user/files/1017_18_myjp.png`
(1536×1024; copied to `assets/ships/reference/` by the extractor).
Ships point UP, as the current sprites do (extractor to confirm).

| id | name | role | cost | unlock |
|----|------|------|------|--------|
| aurora | AURORA | Classic / Balanced | 0 | unlocked (starter) |
| vulcan | VULCAN | Assault | 5000 | 5000 coins |
| nyx | NYX | Advanced | 8000 | 8000 coins |
| orion | ORION | Heavy | 12000 | 12000 coins |
| zenith | ZENITH | Stealth | 16000 | 16000 coins |
| celestia | CELESTIA | Elite | 20000 | 20000 coins |

## 3. Proposed balanced stats (1–5 scale, same levers as before)

| id | speed | firepower | hull | fire_rate* | special |
|----|-------|-----------|------|------------|---------|
| aurora | 3 | 3 | 3 | 3 | — (balanced, no weakness) |
| vulcan | 4 | 5 | 2 | 5 | Assault Overdrive (fastest trigger) |
| nyx | 5 | 4 | 2 | 4 | Slipstream (fastest hull) |
| orion | 2 | 5 | 5 | 2 | Siege Plating (toughest hull) |
| zenith | 5 | 3 | 3 | 3 | Ghost Field (+1 shield charge at run start) |
| celestia | 4 | 5 | 4 | 4 | Elite Core (peak stats across the board) |

- *`fire_rate` is NEW. Proposed lever (same pattern as speed):
  fire interval × (1.0 − 0.07 × (fire_rate − 3)). Stat 3 = 1.00×,
  5 = 0.86×, 2 = 1.07×, 4 = 0.93×. Multiplies with the existing
  `fire_rate` upgrade (0.9^level) — no upgrade values change.
- `special` is a display string in ships.json. Only ONE has a
  mechanical effect: zenith's Ghost Field = +1 shield charge at run
  start, via the existing `get_shield_charges()` (a free
  shield_capacity level, fair for a 16000-coin ship). All other
  specials describe the stat profile; no new systems are invented.
- No ship dominates everywhere: vulcan/nyx have hull 2, orion is slow
  (speed 2, fire_rate 2), zenith hits at baseline damage, celestia is
  the most expensive by far. Old role lines are kept where the role
  matches (aurora = striker's "Balanced interceptor…", orion =
  nebula's "Heavy gunship. Slow, but it hits like a freight train.",
  celestia = solaris's "The best of everything.").
- Damage check (firepower 5 = +2 over base 1, before upgrades):
  vulcan/orion/celestia hit 3 per bullet at base; aurora/zenith hit 1.
  That matches the old top tier (firepower 5) — no damage creep.
- Speed check: nyx/zenith 768 px/s, aurora 640, orion 576. Same
  envelope as the old roster (576–768). No speed creep.

## 4. Save migration (preserves progression — no reset)

Old ids map to new ids BY ROLE (what the player bought, not the price):
`striker_mk1` → `aurora`, `viper_mk2` → `vulcan`,
`nebula_hawk` → `orion`, `solaris_prime` → `celestia`.
Nyx and zenith have no migration source (nobody owned them — correct,
they are new). Migration runs in the save validator: rewrite any legacy
id in `unlocked_ships`/`selected_ship` through the map, drop ids that
are neither new nor legacy, force `aurora` (not `striker_mk1`) as the
always-owned starter. Grandfather note: nebula owners paid 8000 and
keep orion (now 12000); solaris owners paid 12000 and keep celestia
(now 20000). No extra charge, no refund — ownership migrates, coins
do not move. A player who owned nothing still starts with aurora only.

## 5. Implementation checklist

1. Extraction (separate worker, running): clean transparent PNGs to
   `assets/ships/<id>/<id>.png` + engine/shield/destruction effects;
   report in `ASSET_EXTRACTION_SHIPS.md` (geometry: flame fraction,
   facing, px size). Wire sprites ONLY from that report — if a ship is
   not clean, it does not ship; report the limitation.
2. `data/ships.json`: 6 ships with the §2/§3 values + new fields
   `fire_rate` (int 1–5), `special` (string),
   `bonus_shield_charges` (int, 0 except zenith = 1).
3. `progression_manager.gd`: `get_fire_interval()` applies the ship
   fire_rate multiplier; `get_shield_charges()` adds the selected
   ship's `bonus_shield_charges`. Nothing else in the economy changes.
4. `save_manager.gd`: defaults + validator → aurora; legacy-id
   migration map (§4).
5. `player.gd`: `SHIP_SPRITES` → 6 new paths, fallback aurora.
   Adapt `_apply_ship_sprite` ONLY if the extraction report shows a
   different flame fraction — keep width normalisation (72 px) and
   collision radius 26. Keep the shared flame sprite for v1; swap in
   per-ship flame frames only if the extractor delivered clean ones.
   Shield ring reuses `shield_ring.gd` (reskin with extracted bubbles
   only if clean).
6. `ui_style.gd`: `SHIP_TEXTURES` → 6 new paths.
7. `ship_select.gd`: fallbacks → aurora; add a fire-rate stat row and
   a special-ability line per card; 6 cards in the existing 2-column
   grid; Back button already fixed upper-left via MenuScreen (verify).
8. `hangar.gd`, `splash_screen.gd`, `credits_screen.gd:39`: preview
   fallback/call → aurora. Do NOT touch any other credits line.
9. `main.gd` smoke: save setup 1546-1547 → aurora; ship test
   2262-2284 → buy vulcan (5000), too-expensive celestia (20000),
   select persists with vulcan, restore aurora; sel0 default 3496 →
   aurora. Add a smoke check that all 6 ship textures load and the
   selected ship persists after a simulated restart (save reload).
10. Pilot guide / enemy database: grep for ship ids; update any
    `striker_mk1` reference to aurora. (Guide text mentions no ship
    names — verify, don't assume.)
11. Keep old `assets/ships/player/*.png` files. Do NOT touch
    `backup-review-2026-12-08/`, screenshot folders, `.godot/`,
    `builds/android/`, `*.apk`/`*.aab`.

## 6. Testing + delivery

- Smoke suite `-- --smoke` must stay green (was 151–152 PASS, 0 FAIL
  at v6) and cover the new ships (load, select, persist, purchase,
  migration from a legacy save).
- Manual checklist per ship (Ben's list): selection, correct ship in
  gameplay, movement, shooting, collision/damage, health/destruction,
  power-ups, persistence after restart, no missing textures, no
  debugger errors, UI fits Android sizes, smooth performance.
- Android debug APK LAST (Ben's rule): v7 at
  `builds/android/galaxy-striker-debug-v7.apk` with size + SHA-256.
  No release AAB, no keystore. (Env notes: OpenJDK 17, Gradle
  GRADLE_USER_HOME=/home/hatch/.gradle + IPv4 opts.)
- NO GitHub push (blocked: Muse GitHub App has no write access to
  BenCraft-IO repos until Ben installs it). This work joins the pending
  push queue with the credits fixes + v6 source/binaries.
