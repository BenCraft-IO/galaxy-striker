# Release Keystore Guide — GALAXY STRIKER

**Who this is for:** Ben (the developer). **You** create the release keystore
yourself, on your own machine. Nobody else — not Ruhi, not any agent — should
ever create, hold, or see your release signing key or its passwords.

## Why this matters

- The **release keystore** signs every release build (AAB/APK) you upload to
  Google Play. Google Play ties your app to this key **forever**.
- **If you lose the keystore file or forget its passwords, you can NEVER
  update this app on Google Play again.** You would have to publish a brand
  new app with a new package name and lose all users, reviews, and history.
- Google Play offers "Play App Signing" (Google holds the upload key's
  counterpart), but the upload keystore you create here is still the key
  that signs what you upload. Losing it still blocks updates.

## What you need

- A computer with Java installed (JDK 17 is already on the build machine;
  on your own computer any recent JDK works). The tool is `keytool`, which
  ships with the JDK.
- About 5 minutes.

## Step 1 — Create the keystore (run once, on your own computer)

Open a terminal and run (replace the placeholder values with your own):

```bash
keytool -genkeypair \
  -v \
  -keystore galaxy-striker-release.keystore \
  -alias galaxy-striker \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000 \
  -storepass 'YOUR-STRONG-STORE-PASSWORD' \
  -keypass 'YOUR-STRONG-KEY-PASSWORD' \
  -dname "CN=Benjir Alahi, OU=Galaxy Striker, O=Prog-Ben, L=Dhaka, ST=Dhaka, C=BD"
```

What each part means:

| Part | Meaning / recommendation |
|---|---|
| `-keystore galaxy-striker-release.keystore` | The file that will hold your key. Keep this exact filename. |
| `-alias galaxy-striker` | The name of the key inside the file. The export preset already references this alias. |
| `-keyalg RSA -keysize 2048` | Standard signing key type/size. |
| `-validity 10000` | The key is valid for 10,000 days (~27 years). Google Play requires the key to be valid past 2033; 10,000 days is the usual choice. |
| `-storepass` | Password that unlocks the **keystore file**. |
| `-keypass` | Password that unlocks the **key itself**. Use a *different* password from the store password. |
| `-dname` | Your identity on the certificate. Fill in your real details; `CN` is your name. |

When `keytool` asks "Is CN=... correct? [no]:" type `yes`.

**Passwords:** use long, random, unique passwords (20+ characters, mixed
case, digits, symbols — a password manager is ideal). **Never** reuse a
password you use anywhere else. You will need these two passwords every
time you build a release — store them in a password manager, not in a
text file, not in the repo, not in chat.

## Step 2 — Back the keystore up (do this immediately)

Make **at least two independent backups** of `galaxy-striker-release.keystore`
**and** of the two passwords, in different places, e.g.:

1. An encrypted USB drive (or encrypted cloud storage you control).
2. A password manager entry (for the passwords) plus a second copy of the
   file somewhere only you can reach.

Verify a backup by copying it back to a test folder and running:

```bash
keytool -list -v -keystore galaxy-striker-release.keystore -alias galaxy-striker
```

It should print the certificate details (owner, issuer, validity, SHA-256
fingerprint). If that works, the backup is good.

## Step 3 — Point the export preset at your keystore

The release export preset (`preset.1` in `export_presets.cfg`) already has
placeholders. Edit it and fill in **only** these three fields:

```ini
keystore/debug="galaxy-striker-release.keystore"   ; path to YOUR keystore file
keystore/debug_user="galaxy-striker"               ; the alias you chose
keystore/debug_password=""                         ; leave empty in the file
```

Wait — those field names say `debug` because Godot 4.3 stores the release
keystore settings under the `keystore/debug*` keys for the Android preset.
That is normal; the preset is the **Release** preset (AAB).

**Passwords:** do NOT write the store/key passwords into
`export_presets.cfg`. Godot will prompt you for the keystore password and
the key password when you run the release export. Type them in when asked
and do not save them in the file.

If you build on the same machine that holds the keystore, put the keystore
file next to the project (or give an absolute path). The preset's default
path is just the filename, meaning "in the project folder".

## Step 4 — Build the signed release AAB

1. In Godot: **Project → Export… → Android Release → Export Project**,
   save as `builds/android/galaxy-striker-release.aab`.
2. When prompted, enter the **keystore password** and then the **key
   password**.
3. Verify the AAB is signed:

```bash
jarsigner -verify -verbose -certs builds/android/galaxy-striker-release.aab
```

You should see `jar verified.` and your certificate details.

## What NEVER to do

- **Never commit the `.keystore` file to Git/GitHub.** The repo has a
  `.gitignore` entry for `*.keystore` — keep it there. A leaked keystore
  lets anyone sign fake updates as your app.
- **Never share the keystore file or either password** with anyone, in any
  chat, screenshot, email, or issue.
- **Never store the passwords in the repo, in `export_presets.cfg`, or in
  any file that gets uploaded anywhere.**
- **Never lose the file.** There is no "forgot keystore" recovery.
- **Never use the debug keystore for a release.** The debug keystore is a
  well-known, public key — Google Play will reject it, and anyone could
  sign as your app.

## Before you publish (checklist)

- [ ] Keystore created with the command above, alias `galaxy-striker`.
- [ ] Two independent backups of the file + both passwords verified.
- [ ] `export_presets.cfg` preset.1 points at your keystore path and alias.
- [ ] Passwords are NOT in any file in the repo.
- [ ] Final Play Store **package ID confirmed** (currently the placeholder
      `com.progben.galaxystriker` — confirm this is the ID you want forever,
      because it can never change after the first Play upload).
- [ ] Signed AAB builds and `jarsigner -verify` passes.
- [ ] Version code/name bumped for the release (currently
      versionCode 1 / versionName `0.1.0-phase9`).

## Quick reference

| Item | Value |
|---|---|
| Keystore file | `galaxy-striker-release.keystore` (you create it) |
| Key alias | `galaxy-striker` |
| Key algorithm / size | RSA / 2048 |
| Validity | 10,000 days |
| Package ID (placeholder) | `com.progben.galaxystriker` — confirm before release |
| AAB output | `builds/android/galaxy-striker-release.aab` |
