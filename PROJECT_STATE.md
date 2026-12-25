# Project state
Version 1.0.0 on branch `android-preview-shared-pipeline`. `main` is untouched. All approved features are in; release needs the signing secrets below.

## Content
- Classic chess: full rules, three AI levels, two players on one device, hints, undo, 10 kinds of draw and ending.
- Fantasy mode: mana, cooldowns, ultimates, terrain, passives, 18 items, 72 skills. Rules and balance: docs/MECHANICS.md.
- Campaign: 30 levels, 6 bosses, two illustrated stories, maps, stars, hidden objectives, hardcore, three save slots. See docs/CAMPAIGN.md.
- Armory, 35 achievements, lessons, English and Spanish, text size, reduced motion, graphics levels.
- Art and sound: original, or licensed as listed in assets/manifest.csv.

## Checks
Every push runs lint, licence manifest, rules, content, interface, view, arena and audio tests, a signed-build check, an Android 15 emulator run by touch (ci/device-test.sh) and the security scan.

## Not checked
- A real phone: frame rate, heat, touch feel. The emulator draws in software.
- Sound by ear, and Spanish by a native speaker.
- Emulator screenshots: they are run artifacts and have not been reviewed. Visual review used desktop renders.

## Needed for the public release
Repository secrets KEYSTORE_BASE64, KEYSTORE_PASSWORD, KEY_ALIAS, KEY_PASSWORD, then a published `v1.0.0` release. The signing job refuses a tag without them.

## Lessons
- Desktop tests cannot replace the device run. On Android, making a folder that exists returns an error, so every save after the first failed; the emulator found it.
- Godot 4.3 to 4.5: a ternary choosing between two script classes corrupts memory. tests/lint.py forbids it.
- The compatibility renderer reserves uniforms for 32 lights by default; some Android drivers cannot link that. The cap is 8 (arenas use 3).
- `until <layout logged>` must mean the camera is at rest, or taps miss.
- Godot 4.3 Android export needs textures/vram_compression/import_etc2_astc.
- "Parameter m is null" (dummy mesh_storage.h) in headless runs comes from Godot's dummy renderer, not the game.
- android-actions/setup-android@v3 fails by default because the SDK package "tools" was removed. Hosted runners already have the SDK.
