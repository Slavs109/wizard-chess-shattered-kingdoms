# Android development standard

For every app change, inspect the existing architecture and build configuration. Preserve application ID, signing identity, user data and existing functionality. Prefer small changes and stable UI identifiers. Use Android architecture guidance: https://developer.android.com/topic/architecture/recommendations.

## Required release process
Use the reusable android-apk.yml workflow. Run unit tests and Android lint. Configure Detekt and ktlint for Kotlin projects where compatible; add their tasks to quality-tasks. Set require-maestro: true for production callers and maintain app-specific flows in .maestro. Test new features, regression cases, navigation, invalid inputs and persistence. Review emulator screenshots and UI hierarchy; compare against approved baselines using Paparazzi or Roborazzi when configured. Do not claim visual review happened unless actually performed.

Review manifest permissions, APK size, signing certificate, memory and rendering reports. Use LeakCanary in debug builds, Chucker only in debug builds with sensitive data redacted, Macrobenchmark for performance-sensitive apps, and MobSF for deeper security review when available. Configure Renovate with reviewed dependency updates, not unconditional auto-merge. Use JADX for APK inspection when needed. Consider R8 and baseline profiles; verify behavior after optimization.

On failure inspect logs, reproduce, fix root cause, add regression coverage and rerun. Never bypass a failed gate to publish. After three failed attempts, report the blocker and switch to a materially different diagnostic or repair strategy. Continue independently while actionable alternatives exist; never bypass quality gates or repeat unchanged retries. AI repair requires an active coding agent; CI does not independently repair code.

Publish only verified signed APKs; verify download checksum and report exact version, tested features, screenshots, limitations and direct release link. Use least-privilege credentials and never commit secrets. Pin reviewed workflow/action versions for production.

## App-specific coverage
Woodworking: create/edit cabinets, add doors/drawers/shelves, dimensions, colors, save/reopen.
Murdoku/Sudoku: generation, valid solutions, input, difficulty, persistence.
Clothing deals: search, empty results, discount math, links.
Bluetooth radar: permissions, simulated scanning, saved locations; physical radio accuracy requires real-device testing.
Stock options: calculation correctness, historical backtesting, stale-data handling; no live trades in tests.

## Adoption
Copy these instructions into AGENTS.md and CLAUDE.md in each caller repository, preserving existing project-specific instructions. Keep architecture, testing, design and changelog documentation current. Use Android CLI where available for local agent-driven device inspection. Shared CI is not a replacement for real-device testing.

## Extended agent workflow
Follow [review stages](docs/review-pipeline.md) and define acceptance criteria using [feature template](templates/FEATURE.md). Use [agent tooling](docs/agent-tooling.md) when available; configure and verify MCP servers before use. Follow [shared component guidance](docs/shared-app-components.md) when relevant. Do not install unrelated dependencies or claim unavailable tools ran.

## Project continuity and quality gates
Maintain PROJECT_STATE.md using templates/PROJECT_STATE.md. Follow docs/quality-gates.md; use isolated branches, regression coverage and verified evidence. Configure the reusable security-scan.yml as a required caller job before production release. Developer Hub snapshots are available as workflow artifacts; latest workflow status is not a percentage of feature completion.

## Game development
Follow docs/free-game-tools.md and templates/GAME_DESIGN.md. Maintain an asset manifest using templates/GAME_ASSETS.csv. Default to free local tooling and Godot when appropriate; do not introduce mandatory paid services. Verify asset licenses and game-specific tests before release.

## Resource discovery and dependency selection
Consult docs/resource-catalog.md and resources/catalog.json before reinventing common systems. Use templates/DEPENDENCY_REVIEW.md for new dependencies or assets. Catalog entries are candidates, not preapproved installations. Prefer free local options, official documentation, verified licenses and pinned compatible versions. Keep the catalog current when a useful resource is actually evaluated.

## AI-assisted game production
For every game, also follow [AI game development standards](docs/ai-game-development.md). Require a design document, art bible, playable vertical slice, licensed production assets, rendered gameplay review and game-specific regression evidence before release. Evaluate optional AI and MCP tooling without mandatory subscriptions.

## Slavs Game Studio
For every game consult game-framework/README.md and game-framework/registry.json before implementation. Prefer stable tested shared modules and assets, then verified external dependencies, then custom code. Candidate entries are not approved dependencies; planned modules are not implemented. Contribute generic improvements back with tests and documentation. Preserve existing game-specific behavior and follow Android release gates.

## New game discovery (GrillMe)
Before starting any new game, conduct a GrillMe-style adaptive design interview. Use the GrillMe agent if available; otherwise conduct the interview directly. Ask relevant questions until material design decisions are resolved, one decision at a time by default, with recommended defaults and tradeoffs. Cover core loop, genre, audience, art, controls, progression, world, story, AI, multiplayer, offline behavior, scope, performance, assets, accessibility, monetization and release criteria as applicable. Inspect existing project context first; avoid redundant or irrelevant questions. Record agreed decisions in the game design document and map features to reusable Studio modules. Do not repeatedly request approval during implementation once discovery is complete unless a material unresolved decision or blocker arises.

## Update discovery and release consolidation
For existing games and apps, before implementing an update, inspect current code, known issues, project state and pending changes. Conduct an adaptive GrillMe interview proportional to the scope; use the actual agent when available, otherwise interview directly. Proactively recommend related features, fixes, UX, performance, compatibility and regression improvements, explain tradeoffs and group agreed changes into one coherent release plan. Do not add unrelated scope without agreement. Use development branches and internal commits/builds for iteration; avoid publishing an APK or incrementing public release versions for every small change. Consolidate compatible changes into one tested signed release with a unified changelog. Preserve signing, app ID, saves and migration compatibility. Urgent security, data loss or critical functionality fixes may warrant separate hotfix releases. Never skip quality gates or required Android versionCode increments for published updates. After discovery, execute independently unless a material blocker or new design decision arises.

## Studio-quality production
For new games and updates follow docs/studio-quality.md. Apply proportionate production stages, specialized review roles, game-feel checklist and measured performance budgets. Reuse proven modules; consolidate public releases; never claim tests, agent reviews or visual checks without evidence.

# Project-specific
Approved design in GAME_DESIGN.md. Godot 4 native Android export requires equivalent game-specific CI gates; do not blindly use Gradle-only tasks. No public release before verified production art and signed APK.

## Mandatory error-to-APK closure
Every build, test, lint, runtime, export, signing, CI or release error and failed report must be triaged, tracked and addressed, including errors emitted by otherwise passing jobs. Investigate root causes, implement fixes, add regression coverage where applicable and rerun affected gates until a verified signed APK is produced and available for download. Do not treat a passing exit code as proof that logged errors are resolved. Document evidence for any false positive; never suppress real errors or bypass failed gates. Escalate repeated failures to alternative compatible approaches without waiting for user approval. Only stop for a genuine access, resource, safety or material decision blocker; report the exact blocker and outstanding work. Respect explicitly authorized test deferrals and label such APKs as internal previews, not production-verified releases. CI cannot independently repair code without an active agent; scheduled monitoring must report failures and recovery truthfully. Apply identically to Claude Code and ChatGPT/Codex.

## Technical art and game polish
Follow the [shared technical-art and game-polish standard](https://github.com/Slavs109/android-build-tools/blob/0662a234caeac50e998802764ad5a0d8af2cf3d5/docs/technical-art-and-game-polish.md) (check its current main revision when starting each production pass). Prioritize the existing carved-statue PBR look, unmistakable move/impact feedback, stable skeletal contact, and mobile frame pacing. Keep particles, fracture geometry and transparency bounded by quality tier; do not introduce shader/renderer dependencies that break GL Compatibility or reduce board readability. Essential board marks and health/ability signals must survive VFX limits. Verify all quality tiers and reduced motion in regression tests, then visually review Android captures. Keep the approved 150 MB size target and production APK gates. Apply identically in Claude and Codex.

## Studio automated build review
Follow the shared studio standards at https://github.com/Slavs109/android-build-tools/blob/main/AGENTS.md and https://github.com/Slavs109/android-build-tools/blob/main/docs/studio-review-automation.md. Review every new completed build attempt, including errors in otherwise successful jobs. Download the studio-build-review artifact, inspect actual evidence, use the shared review roles, prioritize actionable fixes and suggestions, implement confirmed approved-scope improvements in the authorized development branch, then retest. Keep signing, existing save data, user-approved scope and all mandatory release gates. Mark unknown evidence; never silently certify a build. Claude/Codex use the same review packet and task instructions; separate hosted provider review requires explicit repository opt-in and credentials. No automatic paid activation or auto-publish. Respect branch protections; the designated rollout branch is android-preview-shared-pipeline.

## Operational studio resource selection
Before game/asset work, load the `studio-resource-router` portable skill and run `python3 .studio/resource-router.py --check` then `python3 .studio/resource-router.py --task all` (or the task being worked on). The project-specific route uses its current engine/layout, reviewed resource pins, native-first fallback and acceptance scenario. Follow [shared operational guidance](https://github.com/Slavs109/android-build-tools/blob/145d901d0116c23ede7e56bd82e0cae8f0fa5dc9/docs/studio-operational-resource-router.md). No automated installation, migration, model call, visual approval, gameplay/device verification or publishing is implied. Preserve existing mandatory stage, build, signing, test and art approval gates.
