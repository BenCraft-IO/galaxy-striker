# Galaxy Striker

A neon sci-fi 2D arcade space shooter for Android, built with **Godot 4.3** and GDScript. The project is designed for landscape play and remains playable offline.

**Project status:** active development. The current source includes the six-ship roster, wave-based combat and bosses, player upgrades, power-ups, save/progression systems, menu screens, guides and databases, audio, and an optional ads module. The v8 Android build has **not** yet been verified or produced from this repository branch.

## Requirements

- Godot **4.3 stable** with matching export templates.
- For Android export: a compatible JDK, Android SDK/platform-tools/build-tools, and the Godot Android export templates.
- The Android Debug preset uses a local debug keystore. The Android Release preset is currently configured for an **unsigned AAB**.

## Run the game

1. Open Godot 4.3 and import this folder by selecting `project.godot`.
2. Run the project with **F6/F5** or the Play button.
3. Run the headless smoke suite with:

   ```bash
   godot --headless --path . -- --smoke
   ```

The smoke suite exercises gameplay systems and UI flows. A successful source-level or headless run does not replace testing on a real Android device.

## Controls

| Action | Keyboard / mouse | Touch |
|---|---|---|
| Move | WASD / Arrow keys | Floating virtual joystick |
| Shoot | Space / left mouse button | On-screen shoot control / auto-fire setting |
| Special ability | E / Shift | On-screen special button |
| Pause | P / Esc | On-screen pause control |

## Project structure

- `assets/` — ships, enemies, effects, UI, audio and fonts.
- `scenes/` — main scene, player, enemies, projectiles and UI scenes.
- `scripts/managers/` — game, save, progression and audio managers.
- `scripts/gameplay/` — player, weapons, enemies and effects.
- `scripts/systems/` — starfield, object pools and optional ads integration.
- `scripts/ui/` — menus, HUD, guides and databases.
- `data/` — game definitions and configuration.
- `android/` — Android export and release guidance.

## Android build and release cautions

- The package ID `com.progben.galaxystriker` is still marked as a **placeholder** in `export_presets.cfg`. Confirm the permanent application ID before publishing.
- Never commit a release keystore or signing passwords. Create and back up the release key privately; see `android/KEYSTORE_GUIDE.md`.
- The Release preset currently produces an unsigned AAB until the owner configures their own signing key.
- The current Godot 4.3 Android native library has a documented **16 KB page-size compatibility concern** for modern Play requirements. Do not treat a successful APK export as proof of Play Store readiness; verify this separately before publishing.
- Ads are disabled by default. The AdMob plugin is not bundled in this repository; the game must remain fully playable without it.

## Credits

Created by **BenCraft-IO**. The project uses Godot Engine 4.3 and GDScript. See the in-game Credits screen for acknowledgements.
