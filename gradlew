#!/usr/bin/env bash
# Not Gradle. This is a Godot project; the shared Android workflow in
# Slavs109/android-build-tools calls ./gradlew <task>, so each task maps to Godot here.
set -euo pipefail
cd "$(dirname "$0")"
godot="${GODOT:-Godot_v4.3-stable_linux.x86_64}"

# Godot can log script errors and still exit 0, so errors in the output fail the task.
run() {
  local log; log="$(mktemp)"
  "$godot" --headless --path . "$@" 2>&1 | tee "$log"
  if grep -E 'SCRIPT ERROR|Parse Error|Failed to load|Cannot export|Project export .* failed' "$log"; then
    echo "Godot reported errors"; exit 1
  fi
}

for task in "$@"; do
  case "$task" in
    --*) ;;
    importProject) run --editor --import ;;
    chessTest) run --script tests/chess_test.gd ;;
    startupTest) run --quit-after 120 ;;
    exportApk)
      code="${VERSION_CODE:-1}"
      sed -i -e "s/^version\/code=.*/version\/code=$code/" -e "s/^version\/name=.*/version\/name=\"0.1.$code-preview\"/" export_presets.cfg
      mkdir -p build
      run --export-debug Android "build/WizardChess-0.1.$code-preview.apk"
      test -s "build/WizardChess-0.1.$code-preview.apk" ;;
    *) echo "Unknown task: $task"; exit 1 ;;
  esac
done
