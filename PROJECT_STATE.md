# Project state
Version 1.0.0 on branch `android-preview-shared-pipeline`. `main` is untouched. All approved features are in; release needs the signing secrets below.

## Content
- Classic chess: full rules, three AI levels, two players on one device, hints, undo, 10 kinds of draw and ending.
- Fantasy mode: mana, cooldowns, ultimates, terrain, passives, 18 items, 72 skills. Rules and balance: docs/MECHANICS.md.
- Campaign: 30 levels, 6 bosses, two illustrated stories, maps, stars, hidden objectives, hardcore, three save slots. See docs/CAMPAIGN.md.
- Armory, 35 achievements, lessons, English and Spanish, text size, reduced motion, graphics levels.
- Art and sound: original, or licensed as listed in assets/manifest.csv.

## Checks
Every push runs lint, licence manifest, rules, content, interface, view, arena and audio tests, a signed-build check, two Android 15 emulator runs by touch (ci/device-test.sh; old and current graphics drivers) and the security scan.

## Not checked
- A real phone: frame rate, heat, touch feel. The emulator draws in software.
- Sound by ear, and Spanish by a native speaker.
- Emulator screenshots by eye: they are run artifacts. The pipeline measures that the board is drawn; visual review used desktop renders.

## Needed for the public release
Repository secrets KEYSTORE_BASE64, KEYSTORE_PASSWORD, KEY_ALIAS, KEY_PASSWORD, then a published `v1.0.0` release. The signing job refuses a tag without them.

## Lessons
- Nothing may be drawn while the app is in the background: a frame that ends on a replaced surface leaves Godot 4.3's GL thread waiting for ever. awake() in scripts/main.gd stops drawing; 30 of 30 returns worked with it, against a freeze on trip 2 or 3 without.
- The shared emulator's SwiftShader 4.0 cannot link Godot's own shaders (uniform blocks counted against its limit of 261). The render job uses ANGLE, where every shader links.
- Desktop tests cannot replace the device run. On Android, making a folder that exists returns an error, so every save after the first failed; the emulator found it.
- Godot 4.3 to 4.5: a ternary choosing between two script classes corrupts memory. tests/lint.py forbids it.
- The light cap is 8 (arenas use 3); the default of 32 only costs uniform space.
- `until <layout logged>` must mean the camera is at rest, or taps miss.
- Godot 4.3 Android export needs textures/vram_compression/import_etc2_astc.
- "Parameter m is null" (dummy mesh_storage.h) in headless runs comes from Godot's dummy renderer, not the game.
- android-actions/setup-android@v3 fails by default because the SDK package "tools" was removed. Hosted runners already have the SDK.

## Mobile VFX polish (2026-12-26)
The existing GL Compatibility/PBR carved-statue art is retained. Combat particles now have per-view hard budgets (96/240/480 particles, 12/24/40 emitters by low/medium/high) and ambient loops cannot consume more than half the budget. Essential spell rings, board markers, projectile cores and heal/shield feedback remain when decorative particles are dropped. Lower-quality spell pillars become board rings, and rings/columns have quality-scaled subdivisions and no shadow overhead. Reduced motion suppresses decorative loops and flying fractures, limits particles and movement, dims glow and keeps stationary rings. Animated fracture chunks are capped at 12/24/48. Reset clears transient/reparented emitters and rubble. No saves, art assets, chess rules, renderer or app version changed.

Added `tests/effects_test.gd` to `playTest`: overload at all three qualities with both reduced-motion settings, projectile completion under saturation, reserved impact capacity, stationary fallback, reparented cleanup, shadow-free cues and bounded fracture geometry. The new test passes on local Godot 4.8 headless (zero failures); Android target Godot 4.3, actual visuals and frame timing require CI/emulator and device evidence before release. No APK release is claimed for this change.

The local UI suite exposed a pre-existing deferred button-log race during rapid page replacement: a queued Control could be freed before dispatch. Logging now carries an instance ID, re-resolves it after yields and only records the live current page. The rapid-switch regression passes locally without the deferred-call error; the runner now treats that error as a failing gate even if Godot exits 0. Explicit UI test teardown gives queued frees time to complete. The local rules, arena, audio, effects and full seeded view regressions passed (the audio test's single deliberate missing-file warning is expected). Production device verification remains pending.

A second local UI diagnostic exposed one orphan Label per battle HUD (25 leaked labels after the suite). Removed the unused, unattached lesson_label; the existing visible goal_label already presents lesson text. The orphan-count stress test builds and frees 25 HUDs and passes locally with zero additional orphan nodes. No visible UI changed.

## Quantified motion and accessible camera pilot (2026-12-26)
- Reused the current Godot scene, rigged statue models, animations, audio and mobile VFX budgets. Original native helper `scripts/view/motion_profile.gd` describes cosmetic-only motion with numerical time/position bounds: constant-downward-acceleration knight arc, maximum apex 1.25 world units, exact final placement, and a grounded sine/smoothstep path for reduced motion. The prior normal travel-duration range (0.34–1.05 seconds before animation-speed scaling) is preserved.
- Camera impact uses a continuous 0.32-second real-time envelope, with at most 0.10 world-unit offset, replacing random per-frame shake. Overlapping impacts cannot restart the same motion window; changing reduced-motion settings immediately clears offsets and prevents new kick. A reduced-motion summon remains on the board while keeping its spell marker, audio and dust; landing feedback happens after the model reaches its destination.
- New `tests/motion_profile_test.gd` samples 30/60/120 FPS, checks curve endpoints, apex, acceleration and speed scaling, clamp/bounds/overlapping impact behavior and immediate reduced-motion camera reset; it also performs the real knight move and reduced-motion summon using the existing Godot scene and rigs. The focused local headless test and project import passed on Godot 4.8; shipping Godot 4.3 and Android verification remain mandatory. No production APK, visual device review, new dependency or APK version change is claimed.
- `./gradlew motionTest` runs this focused regression; `playTest` includes it. Project rules, saves, board size, approved art and existing release gates are unchanged.
