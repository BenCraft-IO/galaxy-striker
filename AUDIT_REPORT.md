# GALAXY STRIKER — Source Code Review Audit (2026-12-08)

Reviewer: source-review pass (Godot 4.3). Project at `~/workspace/projects/galaxy-striker/`.
Repo: https://github.com/Prog-Ben/galaxy-striker (main, head `bfbc5703`).
Baseline verified by this review BEFORE any fix: editor import exit 0;
headless `-- --smoke` **76/76 PASS, 0 FAIL** (log `/tmp/gs-smoke-baseline.log`).
Screenshots compared: `screenshots-2400/` (8) and `screenshots-1280/` (8).

## A1 — HIGH — Menu content does not expand to the panel width (UI)

**Files:** `scripts/ui/menu_screen.gd` (`_ready()`, `_fit_panel()`),
`scripts/ui/screens/main_menu.gd`, `scripts/ui/screens/hangar.gd`,
`scripts/ui/screens/ship_select.gd`, `scripts/ui/screens/settings_screen.gd`.

**Finding:** `_fit_panel()` sizes the panel viewport-relative (44–52% of
viewport width, cap 780–1100 px), but `_content` (the VBox inside the
ScrollContainer) is created without `SIZE_EXPAND_FILL`. A ScrollContainer
sizes its child to the child's minimum size, so the VBox is only as wide
as its widest child (~570 px main menu, ~770 px settings) while the panel
is 900–1100 px wide. Verified in `screenshots-2400/01-main-menu.png`,
`02-ship-select.png`, `03-hangar.png`, `04-settings.png`: every screen's
content sits left-aligned in a narrow column with the right half of the
panel empty; the main menu scrolls on a 1080-tall screen although it
should not need to.

**Fix:** `_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL` in
`menu_screen.gd`; add an adaptive two-column main-menu layout for
aspect >= 1.9 (logo + ship + chips left, buttons right); verify panel
rects programmatically at 1280x720, 1920x1080, 2400x1080, 2340x1080,
2560x1600, 720x1280 portrait (use `MenuScreen.get_panel_rect()`).

## A2 — HIGH — Sprite extraction veil visible as dark squares (Graphics)

**Files:** `assets/ships/player/*.png`, `assets/ships/enemies/*.png`,
`assets/tiles/*.png`, `assets/explosions/*.png`,
`assets/asteroids/*.png`, `assets/powerups/*.png`,
`assets/projectiles/*.png`; workaround in `scripts/systems/starfield.gd`
(`_spawn_decor`, decor alpha 0.3–0.55).

**Finding (measured with PIL):** the sprite rects carry a
semi-transparent dark veil over the whole image bounds, not just the
ship: `player_hero.png` corners/edges alpha 35–106 (only 4/780 sampled
px fully transparent); `player_anim_a.png` 0–195; `drone.png` 11–127;
`gunner.png` 94–215; `crystal_cluster.png` 88–225. Visible as square
edges around ships/enemies/crystals in
`screenshots-2400/05-gameplay.png`, behind every menu ship preview, and
around the bomb fireball in `05b-bomb.png`. The starfield deliberately
dims decor to hide it.

**Fix:** edge-connected flood-fill veil removal on the PNGs (pixels
connected to the border through dark low-alpha veil become transparent;
interior ship pixels are untouched). Re-import and verify visually in
gameplay AND menu previews. `assets/ui/logo_galaxy_striker.png` (edges
alpha 174–255) is an opaque title plate by design — leave alone.

## A3 — MEDIUM — Control sensitivity applied TWICE on touch (Settings)

**Files:** `scripts/ui/virtual_joystick.gd:53`, `scripts/gameplay/player.gd:212`.

**Finding:** `VirtualJoystick.get_output()` returns
`output * GameManager.control_sensitivity`, and `PlayerShip` multiplies
the same input by `GameManager.control_sensitivity` again. Keyboard
input is scaled once; touch/mouse-drag is scaled twice (0.5x setting
-> 0.25x touch speed; 1.5x -> 2.25x). Invisible at the default 1.0,
which is why no test caught it.

**Fix:** remove sensitivity from one place (keep it in `player.gd`,
which covers all input uniformly); add a smoke check that a 0.5x
sensitivity yields 0.5x (not 0.25x) joystick speed.

## A4 — LOW — ImpactEffect debris updated twice per frame (Effects)

**File:** `scripts/gameplay/impact_effect.gd` (`_process()`).

**Finding:** the debris position/rotation loop followed by
`queue_redraw()` appears twice in a row. Debris flies at 2x designed
speed. No crash; smoke passes. Fix: delete the duplicate loop.

## A5 — MEDIUM — Ship-select cards near-identical + clipped description (UI)

**Files:** `scripts/ui/screens/ship_select.gd`,
`assets/ships/player/player_hero.png`,
`assets/ships/player/player_anim_a.png`.

**Finding:** in `screenshots-2400/02-ship-select.png` the STRIKER MK-1
and VIPER MK-2 cards render visually near-identical blue ships, and
the Viper description is cut mid-sentence at the card edge
("Fast attack craft. High"). Verify the two PNGs really differ; fix the
clipping by letting cards expand to the grid width (follows from A1).
Do NOT invent new ship art — if the variants are genuinely
near-duplicates, report it and propose using an existing distinct
variant (`player_small.png` is the spare).

## A6 — INFO — HUD top bar narrows under Xvfb (not a bug)

**File:** `scripts/ui/hud.gd` (`_get_safe_area()`).

**Finding:** under Xvfb the HUD top bar is narrower than the window
because the virtual display is 1280x1024 while the window is
2400x1080, so `DisplayServer.get_display_safe_area()` returns the
smaller rect. On a real phone the display IS the window. No fix.

## A7 — MEDIUM — .gitignore missing keystore/JKS/idsig rules (Repo)

**File:** `.gitignore`.

**Finding:** `.godot/`, Android intermediates (`android/build/`,
`android/.gradle/`, `android/app/build/`, `android/local.properties`),
`*.apk`, `*.aab` are covered, but there is no `*.keystore`, `*.jks`,
or `*.idsig` rule. (The current `.idsig` sits under the ignored
`builds/android/`, so it is covered today; a keystore anywhere else
would not be.)

**Fix:** add `*.keystore`, `*.jks`, `*.idsig` (and `*.p12`).

## A8 — LOW — README is stale (Repo)

**File:** `README.md`.

**Finding:** says "Phase 8 of 10 complete", "51-check smoke test",
"Phase 9 builds the APK", "No keystore exists yet. Ben creates his own
release keystore in Phase 9", controls describe the old drag scheme,
"Collision layers (planned, Phase 2)". Truth: 10/10 complete, smoke
76, APK v3 delivered, unsigned AAB built at targetSdk 36, floating
joystick, bomb destroys in-range enemies. Rewrite to current state.

## A9 — MEDIUM — Screenshot PNGs bloat the APK (Build)

**Files:** `screenshots/`, `screenshots-1280/`, `screenshots-2400/`
(inside `res://`, imported as textures).

**Finding:** APK grew 52.6 MB (v2) -> 59.1 MB (v3) because the new
screenshot sets live inside the project and import as textures.
Fix: add a `.gdignore` in each of the three dirs (files stay on disk
for review; Godot stops importing them). Verify the next debug APK
shrinks and the smoke test still passes.

## A10 — HIGH — 16 KB page-size non-compliance (Android)

**Files:** `builds/android/galaxy-striker-release.aab`,
`export_presets.cfg` (preset 1, `target_sdk="36"`).

**Finding (Phase 10, re-confirmed by this review's file check):**
`libgodot_android.so` in the Godot 4.3-based AAB has LOAD-segment
alignment `0x1000` (4 KB), not `0x4000` (16 KB). Play requires 16 KB
page-size support for apps targeting API 35+; from 1 Feb 2027 updates
without it cannot be released. Likely fix: Godot 4.4+ (which added
16 KB Android support). Must be tested in a COPY of the project with
4.3 kept as the working engine; only 4.3 is installed
(`~/workspace/tools/godot-4.3/`), so 4.4 + export templates must be
downloaded first. Do NOT upgrade blindly.

## A11 — LOW — Missing effects (Graphics, additive)

**Files:** `scripts/gameplay/player_bullet.gd`,
`scripts/gameplay/enemy_bullet.gd`, `scripts/gameplay/enemy.gd`,
`scripts/gameplay/drone.gd`, `scripts/gameplay/weaver.gd`,
`scripts/gameplay/gunner.gd`, `scripts/gameplay/boss.gd`,
`scripts/gameplay/powerup.gd`.

**Finding:** no projectile trails exist anywhere (grep "trail" = none);
enemies have no engine-flame animation; boss radial bursts fire with
no telegraph; power-up collection has no burst effect (sound +
apply only). All are additive, low-risk improvements — do not invent
animation frames from unrelated static ship variants; reuse the
existing flame textures (`assets/explosions/flame_blue.png`,
`flame_orange.png`).

## A12 — INFO — Settings wiring verified (all except A3)

Checked by grep + reading, all with real consumption points:
music/SFX -> `AudioManager.set_music_volume/set_sfx_volume`
(`AudioServer.set_bus_volume_db`); quality -> `GameManager.get_effect_level()`
/ `low_quality` in `impact_effect.gd`, `starfield.gd`, `main.gd:716-718`;
FPS -> `GameManager.apply_fps()` (`Engine.max_fps`); vibration ->
`GameManager.vibrate()` (`player.gd:160` shield 30 ms, `:165` life
80 ms); screen shake -> `Main.add_shake()` + quality scaling;
damage numbers -> `Main.spawn_damage_number()` guard; auto-fire ->
`player.gd:223`; handedness -> `HUD.apply_handedness()` /
`_layout_touch_buttons()`; language -> `Localization.translate()`,
70/70 keys in EN and BN, no gaps; save persistence ->
`SaveManager.default_data()` complete, settings persist on every
change (`UIManager.set_setting()`). No duplicate settings systems.
Minor redundancy (not a bug): `Main._apply_saved_settings()` sets
`low_quality` directly AND `apply_settings_dict()` sets it via
`set_graphics_quality()` — both read the same save dict and agree.

## A13 — INFO — Smoke suite is 76 checks (not 72)

`scripts/main.gd` contains 76 PASS assertions; verified 76/76 headless
by this review. The brief's "72" is the pre-bugfix count. Extend from
76.

## Not verified by this review (no device)

Real-device touch feel, real 60 FPS, real safe-area insets against a
camera cutout, Bangla glyph shaping on Android, vibration on a real
phone, Play Console verdict on the 16 KB issue.
