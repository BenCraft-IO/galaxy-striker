# Galaxy Striker — Asset Extraction Report

**Date:** 2026-12-08
**Sources:** Ben's two sprite atlases
- Atlas 1: `~/workspace/user/files/967_12_kd63.png` (1536×1024, 451,413 bytes)
- Atlas 2: `~/workspace/user/files/968_13_tylw.png` (1536×1024, 460,598 bytes)
**Output:** `res://assets/` — 53 transparent PNGs + 6 full-bleed backgrounds (4.2 MB total)
**Method:** Python/PIL + numpy + scipy connected-component analysis. Sprites were located
by bright-pixel components inside hand-verified panel rects, cropped tight, then given
transparency by a luminance key (alpha ramps from ~12 to ~55 luminance, 0.6 px feather),
trimmed to content, and visually verified on a dark game-like background via contact sheets.
Three fix rounds corrected mislabelled/mis-cropped assets (see "Fixes applied").

## Honest summary — what the atlases actually are

Both atlases are **AI-generated labelled collage sheets on dark backgrounds, not clean
transparent sprite files**. That matters:

- **Ships are blue-on-blue.** The panel backgrounds are dark-blue gradients with clouds,
  and the ships are bright blue/cyan on top of them. A naive luminance threshold merges
  the whole panel into one blob (atlas 1's Player panel is the worst: its background wash
  is bright enough that thresholding finds zero separate sprites). Saturation does not
  separate them either (background saturation 0.7–1.0, same as the ships).
- **What worked:** atlas 2's panels have darker backgrounds (10th-percentile luminance
  12–21 vs 25–47 in atlas 1), so a gentle luminance key (floor 12, full opacity at 55)
  separates ships cleanly there. Atlas 1 was used only where its panels are dark enough
  (enemy/boss/projectiles/power-ups/asteroids/backgrounds).
- **What did not work and was NOT forced:** the red ring projectile in atlas 2 is cut
  by its panel edge — it was dropped, not shipped half-cut. The atlas 1 player panel
  was skipped entirely in favour of atlas 2's player ships.
- **The complete labelled atlas is NEVER used as an in-game texture.** Every in-game
  asset is an individually cropped, transparency-keyed sprite. The only whole-panel
  crops are the six full-bleed parallax background strips, which are images, not sprites.
- **Halo risk:** the luminance key leaves a faint dark veil (semi-transparent dark-blue
  pixels, luminance 12–55) around sprites. On the game's near-black background this is
  invisible in the contact-sheet review. Ship dark hull parts (luminance 15–30) survive
  as semi-transparent dark blue, which reads fine against dark space.

## Extracted assets (53)

### Player ships — `assets/ships/player/` (atlas 2)
| Asset | Size | Source box (atlas 2) | Notes |
|---|---|---|---|
| `player_hero.png` | 102×118 | (340,44,442,162) | Main player ship (blue, twin engines). Primary sprite. |
| `player_alt.png` | 74×120 | (482,40,556,160) | Alternate blue ship (taller, narrow). Ship variant. |
| `player_small.png` | 66×96 | (326,158,392,254) | Small blue ship. Ship variant. |
| `player_anim_a.png` | 107×94 | (16,304,123,398) | Wide swept-wing blue ship (animation panel). Ship variant. |
| `player_anim_b.png` | 82×75 | (30,398,112,473) | Narrow blue ship (animation panel). Ship variant. |
| `engine_flame.png` | 22×78 | (520,170,542,248) | Orange/blue engine flame. Engine-flame animation frame. |

Five distinct player ships cover the game's four selectable ships (Viper, Nebula Hawk,
Solaris Prime + default) with one spare variant.

### Enemy ships — `assets/ships/enemies/` (atlas 2 fighters/bombers/interceptors, atlas 1 enemy)
| Asset | Size | Source | Notes |
|---|---|---|---|
| `drone.png` | 57×40 | atlas 2 (602,185,659,225) | Small red dart. Drone. |
| `weaver.png` | 58×64 | atlas 2 (602,46,660,110) | Medium red swept-wing. Weaver. |
| `gunner.png` | 98×83 | atlas 1 (437,52,535,135) | Big bulky red ship. Gunner. |
| `bomber.png` | 39×69 | atlas 2 (862,44,901,113) | Orange bomber. Advanced enemy. |
| `interceptor.png` | 52×66 | atlas 2 (1064,45,1116,111) | Purple interceptor. Advanced enemy. |

### Bosses — `assets/ships/bosses/`
| Asset | Size | Source | Notes |
|---|---|---|---|
| `boss_a2.png` | 270×214 | atlas 2 (1252,42,1522,256) | Primary boss. Big red capital ship. |
| `boss_a1.png` | 210×180 | atlas 1 (986,43,1196,223) | Alternate boss (atlas 1 design). Spare. |

### Projectiles — `assets/projectiles/`
| Asset | Size | Source | Notes |
|---|---|---|---|
| `laser_cyan.png` | 30×133 | atlas 2 (600,295,630,428) | Player laser bolt (cyan). |
| `bolt_red.png` | 26×124 | atlas 2 (959,296,985,420) | Enemy red beam. |
| `missile.png` | 27×74 | atlas 2 (713,296,740,370) | Orange rocket + flame. Enemy missile. |
| `orb_purple.png` | 40×40 | atlas 1 (1434,126,1474,166) | Purple orb projectile. |
| `orb_bolt_purple.png` | 33×101 | atlas 1 (816,372,849,473) | Purple bolt + orb ("!"). Enemy projectile. |
| `orbs_purple.png` | 32×62 | atlas 2 (804,300,836,362) | Two stacked purple orbs. |

### Explosions & flames — `assets/explosions/`
| Asset | Size | Source | Notes |
|---|---|---|---|
| `explosion_small.png` | 48×58 | atlas 2 (1098,298,1146,356) | Small fireball. |
| `explosion_med.png` | 62×63 | atlas 2 (1146,298,1208,361) | Medium fireball. |
| `explosion_large.png` | 59×67 | atlas 2 (1208,294,1267,361) | Large fireball. |
| `explosion_smoke.png` | 58×54 | atlas 2 (1156,361,1214,415) | Grey smoke cloud. |
| `starburst_purple.png` | 54×58 | atlas 2 (1158,420,1212,478) | Purple starburst (shield/boss hit). |
| `flame_blue.png` | 24×79 | atlas 2 (902,922,926,1001) | Blue flame column. |
| `flame_orange.png` | 34×79 | atlas 2 (516,922,550,1001) | Orange flame column. |

### Asteroids — `assets/asteroids/`
| Asset | Size | Source | Notes |
|---|---|---|---|
| `asteroid_large.png` | 71×56 | atlas 1 (1327,642,1398,698) | Largest grey rock. |
| `asteroid_med.png` | 55×59 | atlas 2 (1050,581,1105,640) | Medium grey rock. |
| `asteroid_small.png` | 44×40 | atlas 1 (1403,698,1447,738) | Small grey rock. |
| `crystal.png` | 48×60 | atlas 2 (1118,514,1166,574) | Blue crystal cluster (crystal asteroid). |

### Power-ups — `assets/powerups/` (atlas 2)
| Asset | Size | Source | Notes |
|---|---|---|---|
| `powerup_heal.png` | 54×52 | (1352,302,1406,354) | Green cross — heal. |
| `powerup_shield.png` | 50×53 | (1415,301,1465,354) | Blue shield — shield charge. |
| `powerup_coin.png` | 44×45 | (1473,304,1517,349) | Gold coin — coins. |
| `powerup_gem.png` | 49×50 | (1356,361,1405,411) | Purple gem — XP/rare. |
| `powerup_star.png` | 53×51 | (1414,361,1467,412) | Gold star — score bonus. |
| `powerup_magnet.png` | 57×56 | (1359,414,1416,470) | Magnet — coin attraction. |
| `powerup_rapid.png` | 44×57 | (1474,416,1518,473) | Green crystal — rapid fire. |

### Shields / VFX + logo — `assets/ui/`
| Asset | Size | Source | Notes |
|---|---|---|---|
| `shield_dome.png` | 83×66 | atlas 2 (1002,758,1085,824) | Blue shield dome. |
| `shield_sphere.png` | 87×75 | atlas 2 (1083,754,1170,829) | Blue hex shield sphere. |
| `shield_rings.png` | 78×68 | atlas 2 (1212,768,1290,848) | Blue double ring (bottom 12 px trimmed — beam tips). |
| `logo_galaxy_striker.png` | 323×118 | atlas 1 (1199,864,1522,982) | GALAXY STRIKER logo. Subtitle strip excluded. |

### Space decor — `assets/tiles/`
| Asset | Size | Source | Notes |
|---|---|---|---|
| `planet_ringed.png` | 120×60 | atlas 1 (1400,438,1520,498) | Ringed purple planet (neighbour planet excluded). |
| `moon.png` | 74×80 | atlas 1 (78,868,152,948) | Grey cratered moon. |
| `planet_purple.png` | 54×54 | atlas 1 (14,941,68,995) | Small purple planet. |
| `galaxy_swirl.png` | 145×132 | atlas 1 (230,868,375,1000) | Purple galaxy swirl. |
| `station.png` | 143×88 | atlas 2 (1244,520,1387,608) | Space station (bottom fragment excluded). |
| `crystal_cluster.png` | 90×65 | atlas 1 (1432,755,1518,816) | Blue crystal cluster (was mislabelled asteroid_large). |

### Backgrounds — `assets/backgrounds/` (atlas 1 parallax strips, full-bleed, ×3 Lanczos upscale, opaque)
| Asset | Size | Source strip | Theme mapping |
|---|---|---|---|
| `bg_purple_nebula.png` | 402×714 | (14,596,148,834) | Purple Galaxy / Alien Sector |
| `bg_deep_blue.png` | 390×714 | (156,596,286,834) | Deep Blue Nebula |
| `bg_planet_earth.png` | 396×714 | (294,596,426,834) | Frozen Planet (Earth) |
| `bg_asteroid_belt.png` | 402×714 | (434,596,568,834) | Asteroid Belt |
| `bg_galaxy.png` | 390×714 | (576,596,706,834) | Purple Galaxy |
| `bg_horizon.png` | 237×714 | (711,596,790,834) | Dark Space Station backdrop (Earth horizon) |

Strip boundaries were verified by viewing the panel zoomed: the strips are NOT uniform
width (Earth is ~132 px wide, horizon only ~79 px). The first pass used uniform 108 px
slices and mislabelled three backgrounds; all six were re-cropped from measured boundaries.

## Animation frames available
- **Player engine flame:** `engine_flame.png` + `flame_orange.png` / `flame_blue.png`
  (2–3 flame shapes for a flicker cycle); `player_anim_a/b` are alternate ship variants,
  not flame states.
- **Explosions:** small/med/large fireballs + smoke + purple starburst = a 3-stage
  explosion sequence (flash → fireball → smoke).
- **No true multi-frame walk cycles exist in the atlases** — ships are static poses.
  Engine flame flicker, explosion staging, and projectile motion are the animation
  mechanisms (plus GPUParticles2D for trails/sparks).
- **Boss:** single static pose (270×214). Boss "attack effects" use the projectile and
  starburst sprites, not boss animation frames.

## Fixes applied (3 rounds, all verified on contact sheets)
1. **Background strips mislabelled** — uniform slices were wrong; re-cropped from measured
   strip boundaries (Earth is wide, horizon is narrow and sits at x 711–790, past the
   first panel edge estimate).
2. **Wrong-content crops** — `asteroid_large` was blue crystals (renamed
   `tiles/crystal_cluster.png`, real rock re-cropped); `missile` was purple orbs twice
   (purple orbs kept as `orbs_purple.png` / `orb_bolt_purple.png`, real orange rocket
   re-cropped from the rocket columns); `explosion_smoke` contained a purple starburst
   (split into smoke + `starburst_purple.png`); `planet_ringed` contained a second galaxy
   below it (tightened); `logo` contained the "2D SPACE SHOOTER - ASSET PACK" subtitle
   (excluded); `moon` had a pink sliver (tightened); `station` had a bottom fragment
   (tightened); `bolt_red` contained a red ring fragment (shortened); `shield_rings`
   contained beams + a flame (tightened, bottom 12 px trimmed).
3. **Dropped, not forced** — `ring_red.png` (red ring projectile) is cut by its atlas
   panel edge; removed rather than shipped half-cut.

## Assets needing manual cleanup (residual, minor)
- `logo_galaxy_striker.png` — a faint vertical blue glow line at the extreme left edge
  (panel border glow). Nearly invisible on the dark menu; acceptable.
- `boss_a2.png` — the boss's right wingtip touches the atlas edge (x 1522); the tip may
  be very slightly clipped. `boss_a1.png` is the unclipped alternate.
- `planet_ringed.png` — the ring's right tip touches the atlas edge; minor.
- Ship sprites carry a faint dark veil (see "Halo risk" above) — invisible on dark
  backgrounds, but would show on a light background. The game never uses a light
  background, so this is not a practical problem.

## What was NOT extracted (deliberate)
- **UI buttons with baked-in text** (PLAY/CONTINUE/SHOP pills, "GO!GNE" etc.) — the game
  already has Godot buttons with real text; baked atlas text would break localisation
  and look wrong at other sizes.
- **Font/number sheets** — Godot's font rendering is used instead.
- **Tiles & Platforms (space-station pipe tiles)** — platformer tiles for a genre the
  game does not have; the station sprite covers the "space station" theme.
- **Atlas 1 player panel** — background wash too bright for a clean key; atlas 2's
  player ships used instead.

## Nothing deleted
No existing working assets or gameplay systems were deleted. The extracted PNGs are
additive under `res://assets/`; the existing polygon-drawn ships/bullets remain as
fallbacks in their scenes. Nothing was replaced without keeping the original scene
structure — sprite integration swaps the visual child node only.

---

# Addendum — UI icons (2026-12-09)

**Sources:** the same two atlases, re-shared by Ben (md5-verified identical to the
2026-12-08 sheets: `967_15_n8k2.png` fc8a1019…, `968_16_883x.png` 02fa3904…).
**Output:** `res://assets/ui/icons/` — 16 transparent PNGs (~76 KB total).
**Method:** same as the overhaul — hand-verified grid boxes, bright-pixel
connected-component check, luminance key (alpha ramps 12→55, 0.6 px feather),
trimmed to content, visually verified on a dark contact sheet.

| Asset | Size | Source | Notes |
|---|---|---|---|
| `icon_play.png` | 47×46 | atlas 1 (880,352,927,398) | Framed ▶. |
| `icon_pause.png` | 43×46 | atlas 1 (936,352,979,398) | Framed ❚❚. |
| `icon_settings.png` | 41×46 | atlas 1 (987,352,1028,398) | Framed ⚙. |
| `icon_close.png` | 47×46 | atlas 1 (1035,352,1082,398) | Framed ✕. |
| `icon_home.png` | 47×44 | atlas 1 (880,407,927,451) | Framed ⌂. |
| `icon_trophy.png` | 43×44 | atlas 1 (936,407,979,451) | Framed 🏆. |
| `icon_star.png` | 41×44 | atlas 1 (987,407,1028,451) | Framed ★. |
| `icon_info.png` | 47×44 | atlas 1 (1035,407,1082,451) | Framed ⓘ. |
| `icon_arrow_left.png` | 47×44 | atlas 1 (880,460,927,504) | Framed ←. Fixed Back button + guide PREVIOUS. |
| `icon_arrow_right.png` | 43×44 | atlas 1 (936,460,979,504) | Framed →. Guide NEXT. |
| `icon_music.png` | 45×44 | atlas 2 (363,756,408,800) | Round ♪. |
| `icon_sound.png` | 42×44 | atlas 2 (419,756,461,800) | Round 🔊. |
| `icon_crown.png` | 45×36 | atlas 2 (363,806,408,842) | Round 👑 (elite/boss marker). |
| `icon_help.png` | 42×36 | atlas 2 (419,806,461,842) | Round ?. |
| `icon_heart.png` | 28×26 | atlas 2 (484,760,512,786) | Red heart (HUD life / HP row). |
| `icon_shield.png` | 27×29 | atlas 2 (603,756,630,785) | Blue shield (defense row). |

**What was NOT extracted (deliberate, second time):** the button pills with
baked-in text (PLAY / CONTINUE / SHOP / UPGRADES / ACHIEVEMENTS / CREDITS /
EXIT) — the text is baked into the pill pixels, one pill reads "GO!GNE"
(garbled AI text), and using them would break Bangla localisation. The
game keeps its Godot buttons with real text; the extracted arrow/icon
sprites are the atlas UI that is actually used. Font/number glyph sheets
were not extracted either — Godot font rendering is used instead.
Social icons (GitHub / X / Telegram) are NOT in these sheets; Credits
uses labeled text buttons, never fake brand logos.
**Usage:** fixed Back button (arrow_left) and Pilot Guide PREVIOUS/NEXT
(arrows) across the menu system; hearts/shields in Enemy Database cards
and guide illustrations; trophy/star/info/crown as section accents.
See PROGRESS.md "Global scrolling & back button + pilot guide (2026-12-09)".
