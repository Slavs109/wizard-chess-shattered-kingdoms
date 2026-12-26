@AGENTS.md

Read GAME_DESIGN.md and PROJECT_STATE.md. Implement approved scope independently. Never report unrun tests or publish unverified APKs.

## Mandatory error-to-APK closure
Every build, test, lint, runtime, export, signing, CI or release error and failed report must be triaged, tracked and addressed, including errors emitted by otherwise passing jobs. Investigate root causes, implement fixes, add regression coverage where applicable and rerun affected gates until a verified signed APK is produced and available for download. Do not treat a passing exit code as proof that logged errors are resolved. Document evidence for any false positive; never suppress real errors or bypass failed gates. Escalate repeated failures to alternative compatible approaches without waiting for user approval. Only stop for a genuine access, resource, safety or material decision blocker; report the exact blocker and outstanding work. Respect explicitly authorized test deferrals and label such APKs as internal previews, not production-verified releases. CI cannot independently repair code without an active agent; scheduled monitoring must report failures and recovery truthfully. Apply identically to Claude Code and ChatGPT/Codex.

## Technical art and game polish
Follow the [shared technical-art and game-polish standard](https://github.com/Slavs109/android-build-tools/blob/0662a234caeac50e998802764ad5a0d8af2cf3d5/docs/technical-art-and-game-polish.md) and the project-specific technical-art section in AGENTS.md. Apply the same requirements, prioritization, evidence and quality gates as Codex.
