# android/ — Android export & release materials (Phase 9)

This folder holds the Android release paperwork when Phase 9 arrives:

- `export_presets.cfg` lives at the **project root**, not here (Godot convention).
- Release checklist, store listing text, screenshots and feature graphic.
- Keystore setup guide (how Ben creates his OWN release keystore).

## Rules

- **Never commit a keystore, key password, or any signing credential here.**
- **No signing credentials are invented or stored by the agent.**
- The placeholder package ID is `com.progben.galaxystriker` — change it to
  the final ID in Phase 9 before the first release build.

## Status (Phase 1)

- JDK: **not installed** (needed: JDK 17+ for Godot 4.3 Android export)
- Android SDK: **not installed** (needed: SDK + platform-tools + build-tools,
  plus the Godot Android export templates)
- `adb` / `sdkmanager`: **not found**

These are installed and verified in Phase 8/9, not in Phase 1.
