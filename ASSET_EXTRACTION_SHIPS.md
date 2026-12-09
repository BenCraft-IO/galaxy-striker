# Galaxy Striker — Player Ships Extraction Report

**Date:** 2026-12-09
**Source:** Ben's player-ships sheet `~/workspace/user/files/1017_18_myjp.png`
(1536×1024, JPEG bytes despite the `.png` extension, 464,527 bytes).
Copied untouched into the project for the record at
`assets/ships/reference/player-ships-sheet.jpg` (md5-verified identical to the
original: `0762586ff4b9a6fe2ec7a6a36d899296`). The original was never modified.
**Output:** `assets/ships/` — 24 transparent PNGs (6 base ships, 9 engine flames,
5 shield bubbles, 4 destruction frames).
**Method:** same as `ASSET_EXTRACTION_REPORT.md` — hand-verified source boxes,
luminance key (alpha ramps 12→55 luminance, 0.6 px feather), connected-component
cleanup (keeps the main blob + parts within 15 px of it + any part ≥200 px, so
detached side flames and Celestia's halo ring survive while stray stars/glow are
dropped), trimmed tight to content, visually verified on a dark game-like
background.

## Facing direction (read this first, integrator)

**All six ships point UP.** Nose at the top, three engine flames at the bottom.
The game is a vertical shooter with the player at the bottom shooting upward,
so these sprites are already in the correct orientation — no rotation needed.
Each base sprite includes its baked-in engine flames at the bottom (roughly the
bottom 25–45 px of each sprite). The separate `engine_flame_*.png` trails are
for an animated/extended trail effect behind the ship, not a replacement for
the baked-in flames.

## Base ships — `assets/ships/<id>/<id>.png`

| Ship | File | Size | Source box | Status |
|---|---|---|---|---|
| Aurora (Classic, blue/white) | `aurora/aurora.png` | 279×178 | (15,140,305,322) | **Clean** |
| Vulcan (Assault, red/white) | `vulcan/vulcan.png` | 241×236 | (308,78,558,322) | **Clean** |
| Nyx (Advanced, purple) | `nyx/nyx.png` | 215×241 | (568,78,788,322) | **Clean** |
| Orion (Heavy, orange/gold) | `orion/orion.png` | 220×246 | (790,76,1012,322) | **Clean** |
| Zenith (Stealth, green) | `zenith/zenith.png` | 239×241 | (1018,68,1266,322) | **Clean** |
| Celestia (Elite, gold/white/blue) | `celestia/celestia.png` | 244×244 | (1276,78,1522,322) | **Clean** |

Approximate hull-vs-flame split (trimmed sprite, flames at the bottom):
Aurora hull ~155 px + flames ~23 px (widest ship, shortest); Vulcan ~204 + ~32;
Nyx ~213 + ~28; Orion ~215 + ~31; Zenith ~200 + ~41; Celestia ~200 + ~44
(longest flames). Aurora is the only ship wider than tall — its swept wings
span 279 px. All six were visually checked: no panel border, no label text, no
neighbour glow, full ship inside the frame, halo ring intact on Celestia.

## Engine flames — `assets/ships/<id>/engine_flame_<n>.png`

Taken from the labelled **"Engine Trails"** strip, not from the variation rows:
the variation rows' flames are ~10 px slivers attached to the mini ships and
are not usable as separate frames. The strip's streaks are clean colour
variants, not distinct animation poses — use them as a static trail (or scale /
flicker them), not as a frame-by-frame flame animation.

| File | Size | Colour | Status |
|---|---|---|---|
| `aurora/engine_flame_1.png` | 28×131 | blue | Clean |
| `aurora/engine_flame_2.png` | 33×132 | cyan-blue | Clean |
| `vulcan/engine_flame_1.png` | 31×131 | red | Clean |
| `vulcan/engine_flame_2.png` | 27×106 | red, shorter | Clean |
| `nyx/engine_flame_1.png` | 27×131 | purple | Clean — only 1 purple streak exists in the strip |
| `orion/engine_flame_1.png` | 32×131 | gold | Clean |
| `orion/engine_flame_2.png` | 40×128 | gold, widest | Clean |
| `zenith/engine_flame_1.png` | 29×126 | green | Clean — only 1 green streak exists |
| `celestia/engine_flame_1.png` | 33×132 | cyan-blue | Clean — same source streak as Aurora's `_2` (both ships are blue-flamed; separate file copy so either can be retinted/replaced independently) |

**Orientation warning:** as drawn, each streak tapers to a sharp point at the
TOP with a bright sparkle flare at the bottom — i.e. shaped like an upright
flame. The baked-in flames on the ships taper the other way (point at the
bottom, away from the ship). To use a streak as a downward trail under an
upward-facing ship, **flip it vertically** (or rotate 180°) in Godot; used
as-is it reads as an upward beam. Files are extracted faithfully as drawn;
the flip is a one-line integrator choice.

Spare streak not extracted: a third gold streak (x283–306) sits between
Orion's two — available in the sheet if a third gold frame is ever needed.

## Shield bubbles — `assets/ships/effects/shields/`

| File | Size | Status |
|---|---|---|
| `shield_blue.png` | 75×82 | Clean — round, hex pattern |
| `shield_purple.png` | 68×81 | Clean — oval, hex pattern |
| `shield_orange.png` | 71×85 | Clean — oval, hex pattern |
| `shield_green.png` | 71×85 | Clean — oval, hex pattern |
| `shield_cyan.png` | 76×99 | Clean — tallest oval, denser hex pattern |

All five are complete bubbles with no panel border or label. Note the
interiors are dark/glassy: the luminance key leaves the bubble interior
semi-transparent (bright rim, dim centre), which is correct for a shield —
it reads as glass over the ship, not as a solid disc. On the dark game
background they look like the sheet.

## Explosions — `assets/ships/effects/destruction/`

| File | Size | Status |
|---|---|---|
| `explosion_1.png` | 88×80 | Clean — largest fireball |
| `explosion_2.png` | 63×64 | Clean — medium fireball |
| `explosion_3.png` | 65×67 | Clean — medium fireball |
| `explosion_flash.png` | 69×60 | Clean — gold starburst flash (extra; use as the first flash frame before the fireballs) |

A fourth smaller fireball (bottom-left of the Explosion Effects panel) and two
small starbursts were left in the sheet — available if more stages are needed.
The 4th variation row's flash frames (one per ship column) were NOT extracted:
they are tiny white/red/green/yellow bursts fused to the mini ships, and the
panel starburst above is cleaner and colour-neutral.

## Fixes applied during extraction (all re-verified visually)

1. **Vulcan logo fragment** — the "GALAXY STRIKER" logo's yellow/blue swoosh
   intrudes into Vulcan's box (x300–365, y70–130). First pass masked it with
   unclipped coordinates and a negative-index wrap put the mask in the wrong
   place, so a fragment survived; re-extracted with the mask clipped to the
   box. Clean now.
2. **Nyx right wingtip clipped** — first pass ended Nyx's box at x746, but the
   wingtip actually reaches x~778 (it crosses the nominal column boundary
   into Orion's column). Re-extracted to x788; the wing is now complete.
3. **Orion purple sliver** — first pass caught the tip of Nyx's wing/glow at
   Orion's left edge. Box moved to start at x790 (Orion's own wingtip starts
   ~x792). Clean now.
4. **Celestia star speck** — one 47 px background star survived near the top
   edge (dim blue, RGB ~9,30,70). Removed as a detached component. Clean now.
5. **Explosion flash label text** — first pass of `explosion_flash.png`
   included "ffects" from the "Explosion Effects" label tab (the starburst
   sits directly under the tab). Re-extracted starting below the tab (y774);
   the starburst's top spike is ~5 px shorter but the text is gone. Clean now.

## Residual limitations (same veil caveat as the earlier atlases)

- The luminance key leaves a faint dark veil (semi-transparent dark-blue
  pixels, luminance 12–55) around the ships, and dark hull parts
  (luminance 15–30) survive as semi-transparent dark blue. Invisible against
  the game's near-black background; it would show as a dark smudge on a
  light background. The game never uses a light background.
- Ships are AI-generated art, not vector-perfect: wing edges have a soft glow
  baked in, and the three flames per ship are part of the sprite (they cannot
  be separated from the hull without cutting into the engines).

## What was NOT extracted (deliberate)

- Title text "GALAXY STRIKER", "BenCraft STUDIOS" corner mark,
  "IMAGINE • BUILD • INSPIRE", all six name plates ("AURORA (Classic)" etc.)
  — baked-in text the game renders itself.
- Power-Up Icons and Weapon Effects strips — the game already has power-ups
  and weapons (see `assets/powerups/`, `assets/projectiles/`).
- The 4×6 variation grid's mini ships — same six ships at ~60 px wide, lower
  detail than the top row; the top row is the highest-detail version of each.
- Bottom-row small ships, crystals, bullets, rings — duplicates of assets the
  project already has (`assets/projectiles/`, `assets/asteroids/`).
- The 4th variation row's per-ship flash frames — fused to mini ships, too
  small; the panel starburst was used instead.

## Nothing deleted

No existing assets were modified or removed. The earlier `assets/ships/player/`
(5 ships from atlas 2), `enemies/`, `bosses/`, and all other folders are
untouched; these 24 files are additive. The full labelled sheet is kept only
as reference at `assets/ships/reference/player-ships-sheet.jpg` and must
never be used as an in-game texture.
