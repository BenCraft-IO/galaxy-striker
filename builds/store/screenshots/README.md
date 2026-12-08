# Phone screenshots for Google Play — Galaxy Striker

## Google Play phone-screenshot rules (checked Phase 10)
- At least 2, at most 8 screenshots.
- Each: minimum 320 px on each side, maximum 3840 px.
- Aspect ratio 16:9 or 9:16.
- PNG or JPEG. (These are RGB PNGs — no alpha channel.)

## The set (7 shots, all 1920x1080, 16:9, RGB PNG)
Captured fresh in Phase 10 from the game itself (`-- --shots` under Xvfb
at 1920x1080, from the final Phase 10 build). Visually checked:
main menu and gameplay confirmed in-frame; the other five match the
shots verified in the overhaul (`screenshots-1280/` / `screenshots-2400/`).

| File | Screen | What it shows |
| --- | --- | --- |
| `00-splash.png` | Splash | Logo splash on the starfield |
| `01-main-menu.png` | Main menu | Logo, ship preview (Striker MK-1), PLAY / SHIPS / HANGAR |
| `02-ship-select.png` | Ship Selection | The 4 unlockable ships |
| `03-hangar.png` | Hangar | Upgrade cards, HULL PLATING on one line, costs |
| `04-settings.png` | Settings | Volume sliders, quality, toggles |
| `05-gameplay.png` | Gameplay | Player ship, lasers, enemies, shield power-up, HUD |
| `06-pause.png` | Pause menu | RESUME / RESTART / SETTINGS / MAIN MENU / BACK |

Upload order for Play Console: 05-gameplay, 01-main-menu, 03-hangar,
02-ship-select, 04-settings, 06-pause, 00-splash (gameplay first —
it sells the game; splash last).

## Why the 2400x1080 shots were NOT used
`screenshots-2400/` is 2400x1080 = 20:9, which is not a 16:9 phone
aspect, so it does not meet Play's phone-screenshot aspect rule. The
1280x720 set (`screenshots-1280/`) is 16:9 and compliant, but this
1920x1080 set is the same 7 shots at higher resolution, so use this one.

## Other graphics in builds/store/
- `icon-512.png` — 512x512 app icon (Play's required size).
- `feature-graphic-1024x500.png` — 1024x500 feature graphic (Play's
  required size; RGB, no alpha).
