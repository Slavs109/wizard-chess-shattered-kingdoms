# Project state
Design approved. Internal greybox preview only; no release authorized until all gates pass.

## Verified (run 51709563582, commit c610485, APK 0.1.4-preview)
- Built, scanned, and tested through the shared android-apk.yml and security-scan.yml, pinned to 3495fdd.
- Android 15 (API 35) emulator, offline, portrait and landscape, by touch: legal move, illegal move refused, undo, restart, checkmate. Maestro: launch and resume from background.
- Rules regression: perft depth 3, checkmate, undo, threefold repetition, AI returns a legal move.

## Implemented but not reachable in the app
- AI opponent (scripts/chess_ai.gd) and draw claims have no controls. Play is two people on one device.

## Not started
Production art, sound, touch orbit/zoom, saves, tutorial, fantasy mode, campaign, settings.

## Blockers for a release
- Signing secrets (KEYSTORE_BASE64, KEYSTORE_PASSWORD, KEY_ALIAS, KEY_PASSWORD) do not reach the build. Each preview has a new throwaway debug key, so previews cannot update each other.
- Emulator screenshots have not been reviewed; layout was reviewed from desktop renders only. No real-device test.

## Lessons
- Godot 4.3 Android export needs textures/vram_compression/import_etc2_astc; without it the configuration error is blank.
- android-actions/setup-android@v3 fails by default because the SDK package "tools" was removed. Hosted runners already have the SDK.
- Android's "Viewing full screen" notice takes taps at the top of the screen until dismissed.
- "Parameter m is null" (dummy mesh_storage.h) in headless runs comes from Godot's dummy renderer, not the game; it does not appear in rendered runs.
