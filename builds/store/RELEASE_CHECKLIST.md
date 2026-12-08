# Galaxy Striker — Release Checklist (Phase 10, 2026-12-08)

Honest status: what is done, and what still needs Ben. Nothing here is
claimed as submitted — nothing has been submitted anywhere.

## DONE (verified this phase)
- [x] Game complete — all 10 phases; smoke **72/72 PASS, 0 FAIL,
      0 ERROR**; editor import exit 0, 0 errors; headless run exit 0.
- [x] Debug APK v2 — `builds/android/galaxy-striker-debug.apk`,
      55,209,558 bytes (~52.6 MB), SHA-256
      `2cfc8ee3dadb64e8da54447e0c378ab8232aec8251aad62782b19762e0113dc9`,
      signed (debug keystore), apksigner verify passes. Contains the
      back-button fix, floating joystick, sprites, power-ups, settings.
      (Not installed on a real phone by any agent — Ben is the device test.)
- [x] Target API 36 — Google Play requires API 36 (Android 16) for new
      apps since 31 Aug 2026 (verified against developer.android.com
      and Play Console Help; the Nov 1, 2026 extension has ended).
      `platforms;android-36` and `build-tools;36.0.0` installed.
      Release preset targetSdk bumped 34 → 36; release AAB rebuilt.
- [x] Release AAB (unsigned) — `builds/android/galaxy-striker-release.aab`,
      52,398,962 bytes (~50.0 MB), SHA-256
      `230f5c42d2521149c64509acbc5a765b11d5a7bfcf7eda8976de01fcd6315a51`.
      Verified: valid AAB (BundleConfig.pb, base/dex, base/lib arm64-v8a +
      armeabi-v7a, 404 files), merged manifest shows
      `android:minSdkVersion="21"`, `android:targetSdkVersion="36"`,
      package `com.progben.galaxystriker`, versionCode 1, versionName
      `0.1.0-phase9`; overhaul sprites present (.ctex). No signing
      signature files in META-INF — unsigned, as expected.
      Previous SDK-34 AAB backed up as
      `builds/android/galaxy-striker-release-sdk34.aab` (SHA-256
      `c875df861dffdf2bcc4b6aec821864fbefbfc9510c8dd7189daf3d8b2cd0dacc`).
- [x] Store listing — `builds/store/STORE_LISTING.md` (title, 80-char
      short description, full description, category Action, tags,
      content-rating answers, "what's new" v0.1.0).
- [x] App icon — `builds/store/icon-512.png` (512x512 RGBA, rendered
      from the original `res://icon.svg` rocket; transparent corners).
- [x] Feature graphic — `builds/store/feature-graphic-1024x500.png`
      (1024x500 RGB, gameplay screenshot + in-game logo; visually checked).
- [x] Phone screenshots — `builds/store/screenshots/` (7 shots,
      1920x1080, 16:9, RGB PNG, all < 1 MB; captured fresh this phase).
- [x] Privacy policy draft — `builds/store/PRIVACY_POLICY.md`
      (offline-first, no accounts/ads/analytics; contact
      benjiralahi.dev@gmail.com — already public on his portfolio).
- [x] Keystore guide — `android/KEYSTORE_GUIDE.md` (how Ben creates his
      own release keystore; no credential invented or stored).
- [x] itch.io page draft — `builds/store/ITCH_IO_PAGE.md` (title,
      descriptions, tags, requirements, APK install instructions).
      Nothing published to itch.io.
- [x] Gradle export path works — IPv4 fix documented in PROGRESS.md
      Phase 9; this phase's export ran clean (exit 0).

## NEEDS BEN (cannot be done by an agent)
- [ ] **Final package ID** — currently the placeholder
      `com.progben.galaxystriker` in both presets. Ben must confirm the
      final Play Store application ID. It can NEVER change after the
      first publish. Change `package/unique_name` in both presets
      before the first release build.
- [ ] **Release keystore** — Ben creates his own (guide:
      `android/KEYSTORE_GUIDE.md`), then fills preset 1's three keystore
      fields TOGETHER (`keystore/release`, `keystore/release_user`,
      `keystore/release_password`) and sets `package/signed=true`,
      then re-exports the signed AAB. Never commit the keystore or
      passwords. The debug keystore must never be used for release.
- [ ] **Play Console account** — $25 one-time fee. Ben does not have
      one yet (confirmed 2026-12-08; he has no money for it right now).
      Signup also needs a card payment + identity verification +
      developer profile. Nothing can be submitted until this exists.
- [ ] **Content rating** — complete the IARC questionnaire in Play
      Console when the app is created (honest answers prepared in
      `STORE_LISTING.md`; expected Everyone / PEGI 7 for fantasy
      violence — the rating is assigned by the questionnaire).
- [ ] **Privacy policy URL** — host `PRIVACY_POLICY.md` at a public URL
      and enter it in Play Console (Play requires a URL, not a file).
- [ ] **Closed testing** — new personal Play accounts must run a closed
      test with **at least 12 testers for 14 continuous days** before
      production. Plan for this after the Console account exists.
- [ ] **Version name decision** — current versionName is `0.1.0-phase9`
      (versionCode 1). Ben may want `1.0.0` for the first public release;
      decide before the signed export. (versionCode stays 1 for a first
      release either way.)

## RELEASE RISK — 16 KB PAGE SIZE (needs resolution before Play submission)
- [ ] **16 KB ELF alignment — NOT COMPLIANT in the current AAB.**
      Measured this phase: `libgodot_android.so` (arm64-v8a and
      armeabi-v7a) in the rebuilt AAB has LOAD-segment alignment
      `0x1000` (4 KB), not `0x4000` (16 KB). Google's page-size guide
      (developer.android.com/guide/practices/page-sizes, checked
      2026-12-08): all apps targeting Android 15 (API 35) and higher
      must support 16 KB memory page sizes on 64-bit devices on Google
      Play, and from **1 February 2027** updates without that support
      cannot be released. The game targets API 36, so it is in scope.
      The `.so` comes prebuilt with the Godot 4.3 export templates and
      cannot be re-aligned by changing a preset — it needs the engine
      build that ships 16 KB-aligned Android libraries (Godot 4.4+
      added 16 KB page-size support for Android). Likely path: upgrade
      the project to Godot 4.4 or newer, re-verify (import, headless,
      smoke 72/72), rebuild the AAB, and re-check the ELF alignment —
      OR confirm the actual Play Console verdict by uploading the AAB
      to App Bundle Explorer once the Console account exists (Play
      Console reports 16 KB support per bundle). **Do not claim Play
      compliance until one of those checks passes.**

## NOT DONE / NOT ATTEMPTED (honest)
- No submission to Play Console (no account exists).
- No GitHub push yet (next step — see the GitHub-push handoff in
  PROGRESS.md Phase 10).
- No on-device testing by any agent (no adb device on this machine);
  real-device 60 FPS / touch feel / real lifecycle still unverified.
- No engine upgrade attempted in this phase (out of scope; the 16 KB
  item above is documented, not fixed).
- Debug preset still targets SDK 34 (only the Release preset was
  bumped to 36, per the Phase 10 brief). The debug APK is for testing,
  not for the store.

## How to rebuild the release AAB (for the next agent)
Run from the project root with the REAL home (templates + SDK live
under `~/.local/share/godot/` and `~/Android/sdk/`):
```
export ANDROID_HOME="$HOME/Android/sdk" ANDROID_SDK_ROOT="$HOME/Android/sdk"
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
export GRADLE_OPTS="-Djava.net.preferIPv4Stack=true -Djdk.http.auth.tunneling.disabledSchemes= -Djdk.http.auth.proxying.disabledSchemes="
export JDK_JAVA_OPTIONS="$GRADLE_OPTS"
~/workspace/tools/godot-4.3/Godot_v4.3-stable_linux.x86_64 --headless --path . \
  --export-release "Android Release" builds/android/galaxy-striker-release.aab
```
Verify the manifest: merged manifest at
`android/build/build/intermediates/merged_manifest/release/AndroidManifest.xml`
must show `android:targetSdkVersion="36"`. Verify ELF alignment:
`unzip -p <aab> base/lib/arm64-v8a/libgodot_android.so` → check LOAD
`p_align` with `readelf -lW` (want `0x4000`).
