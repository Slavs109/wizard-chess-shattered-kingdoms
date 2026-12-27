#!/usr/bin/env bash
# Not Gradle. This is a Godot project; the shared Android workflow in
# Slavs109/android-build-tools calls ./gradlew <task>, so each task maps to Godot here.
set -euo pipefail
cd "$(dirname "$0")"
godot="${GODOT:-Godot_v4.3-stable_linux.x86_64}"

# Godot can log script errors and still exit 0, so errors in the output fail the task.
# 'mesh_storage.h' lines come from Godot's headless dummy renderer and are not game errors.
run() {
  local log; log="$(mktemp)"
  local code=0
  timeout 1500 "$godot" --headless --path . "$@" > "$log" 2>&1 || code=$?
  grep -vE 'mesh_storage|Parameter "m" is null' "$log" | tail -60 || true
  if [[ $code != 0 ]] || grep -E 'SCRIPT ERROR|Parse Error|Compile Error|Failed to load|Resource file not found|Cannot export|Error calling deferred method|Project export .* failed|handle_crash|_fp" is null|failures: [1-9]' "$log"; then
    echo "Godot reported errors"; exit 1
  fi
}
# Tests that need the autoloads extend Node and start through tests/boot.gd.
suite() {
  echo "== $1"
  if grep -q '^extends SceneTree' "tests/$1.gd"; then run --script "tests/$1.gd"; else RUN="res://tests/$1.gd" run --script tests/boot.gd; fi
}

for task in "$@"; do
  case "$task" in
    --*) ;;
    lintProject) python3 tests/lint.py ;;
    importProject) run --editor --import ;;
    rulesTest) for t in chess_test fantasy_test ai_test save_test; do suite $t; done ;;
    contentTest) for t in campaign_test arena_test audio_test; do suite $t; done ;;
    motionTest) suite motion_profile_test ;;
    playTest) for t in motion_profile_test effects_test view_test ui_test; do suite $t; done ;;
    startupTest) run --quit-after 120 ;;
    exportApk)
      code="${VERSION_CODE:-1}"
      name="$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)"
      sed -i -e "s/^version\/code=.*/version\/code=$code/" -e "s/^version\/name=.*/version\/name=\"$name\"/" export_presets.cfg
      mkdir -p build
      run --export-release Android "build/WizardChess-$name.apk"
      test -s "build/WizardChess-$name.apk" ;;
    *) echo "Unknown task: $task"; exit 1 ;;
  esac
done
