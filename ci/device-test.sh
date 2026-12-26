#!/usr/bin/env bash
# Plays the release build by touch on the emulator, offline. The game logs its page, where its
# buttons and squares are, and every move it accepts, so nothing here depends on fixed coordinates.
set -euo pipefail
pkg=com.slavs109.wizardchess
out=emulator-diagnostics/wizard-chess; mkdir -p "$out"
trap 'adb logcat -d > "$out/logcat.txt"; adb shell cmd connectivity airplane-mode disable || true; adb emu sensor set acceleration 0:9.81:0 || true' EXIT
log() { adb logcat -d -v brief | tr -d '\r' | grep -o 'WCTEST .*' || true; }
fail() { echo "FAILED: $*"; log | grep -vE 'layout|buttons' | tail -20; adb exec-out screencap -p > "$out/failed.png"; adb shell dumpsys window | grep -E 'mCurrentFocus|mCurrentRotation|mLastOrientation|mUserRotation' | head -8 || true; adb shell settings get system accelerometer_rotation || true; exit 1; }
shot() { adb exec-out screencap -p > "$out/$1.png"; }
# until <seconds> <regex>: wait for a line written since the last `mark`
start=0
mark() { start=$(log | wc -l); }
since() { log | tail -n +$((start + 1)); }
until_log() { local t=$1; for _ in $(seq 1 "$t"); do if grep -qE "$2" <<< "$(since)"; then echo "ok: $2"; return; fi; sleep 1; done; fail "waited ${t}s for: $2"; }
open_app() { mark; adb shell monkey -p "$pkg" -c android.intent.category.LAUNCHER 1 >/dev/null; until_log 180 'buttons menu'; }
press() { # page button
  local at; at="$(log | grep "WCTEST buttons $1 " | tail -1 | tr ' ' '\n' | grep "^$2:" | head -1 | cut -d: -f2 || true)"
  [[ -n "$at" ]] || fail "no button $2 on page $1"; mark; adb shell input tap "${at%,*}" "${at#*,}"; }
points() { read -r -a line <<< "$(log | grep 'WCTEST layout' | tail -1)"; [[ ${#line[@]} -eq 69 ]] || fail "no board layout"; p=("${line[@]:3}"); }
touch_sq() { points; adb shell input tap "${p[$1]%,*}" "${p[$1]#*,}"; sleep 1.5; }
moves() { log | grep -cE 'WCTEST move' || true; }
battle_ready() { until_log 240 'WCTEST screen battle'; until_log 240 'WCTEST layout'; sleep 6; }

adb shell settings put secure immersive_mode_confirmations confirmed
adb shell cmd connectivity airplane-mode enable
adb emu sensor set acceleration 0:9.81:0
adb logcat -G 16M || true  # the default buffer can drop early lines
adb shell am force-stop "$pkg"; adb shell pm clear "$pkg" >/dev/null; adb logcat -c

# Each part starts the app afresh and runs even if an earlier one failed, so one run shows every problem.
bad=0
# The 3D board must really be drawn. Only asked of a renderer that can link the engine's shaders.
drawn() {
  [[ "${STRICT_SHADERS:-0}" == 1 ]] || return 0
  adb exec-out screencap > "$out/board.raw"; python3 ci/pixels.py "$out/board.raw" || fail "the board is not drawn"; rm -f "$out/board.raw"; echo "ok: board drawn"
}
# Waits for the game to run again. If it does not, shows what its threads are waiting for.
resumed() {
  for _ in $(seq 1 60); do if grep -q 'app resumed' <<< "$(since)"; then echo "ok: app resumed"; return; fi; sleep 1; done
  local pid; pid=$(adb shell pidof "$pkg" | tr -d '\r'); echo "-- log of $pid"
  adb logcat -d --pid="$pid" | grep -v 'WCTEST layout' | tail -40 | cut -c1-220
  adb root >/dev/null 2>&1 || true; sleep 3; echo "-- threads"
  adb shell debuggerd -b "$pid" 2>/dev/null | grep -E '^"|#0[0-9]' | grep -A9 -E '"(.*GLThread|main|.*wizardchess|Thread-).*' | cut -c1-170 | head -90
  fail "the game did not run again after the background"
}
part() { echo "== $1"; ( "$1" ) || { echo "FAILED PART: $1"; bad=1; }; adb shell am force-stop "$pkg"; sleep 2; }

battle_and_undo() {
  open_app; sleep 4; shot 01-menu
  press menu quick; until_log 60 'buttons quick'; shot 02-quick
  press quick fight; battle_ready; shot 03-battle
  local before; before=$(moves)
  mark; touch_sq 52; shot 04-moves; touch_sq 36; until_log 40 'move 52-36'
  for _ in $(seq 1 240); do (( $(moves) >= before + 2 )) && break; sleep 1; done
  (( $(moves) >= before + 2 )) || fail "the computer did not answer"; echo "ok: computer replied"; sleep 12; shot 05-reply; drawn
  points; mark; adb shell input tap "${p[64]%,*}" "${p[64]#*,}"; until_log 60 'undo'
  sleep 5; before=$(moves); mark; touch_sq 51; touch_sq 35; until_log 60 'move 51-35'
  for _ in $(seq 1 240); do (( $(moves) >= before + 2 )) && break; sleep 1; done; (( $(moves) >= before + 2 )) || fail "no second answer"; sleep 12
}
# Killed mid-battle: the saved game must be offered and continue. Then the background, then a turn to landscape.
resume_background_landscape() {
  open_app; press menu continue; battle_ready; shot 06-resumed
  # The computer had already answered, so a move now would mean that an older position came back.
  sleep 6; if grep -q 'WCTEST move' <<< "$(since)"; then fail "an older position was resumed"; fi; echo "ok: latest position resumed after a kill"
  mark; adb shell input keyevent HOME; until_log 30 'app paused'; sleep 2
  adb shell monkey -p "$pkg" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; resumed; sleep 4
  adb shell pidof "$pkg" >/dev/null || fail "died in the background"
  mark; adb emu sensor set acceleration 9.81:0:0; until_log 60 'WCTEST window'; until_log 90 'WCTEST layout'; sleep 2
  points; local size=${line[2]}; (( ${size%x*} > ${size#*x} )) || fail "not landscape: $size"; shot 07-landscape; drawn; echo "ok: landscape $size"
}
campaign() {
  open_app; press menu campaign; until_log 60 'buttons sagas'; press sagas New0; until_log 60 'buttons map'; shot 08-map
  press map legion_01; until_log 60 'buttons level'; shot 09-story; press level fight; battle_ready; shot 10-campaign; drawn
}
armory() {
  open_app; press menu armory; until_log 60 'buttons army'; sleep 4; shot 11-armory
  press army Tab_look; until_log 60 'buttons army'; sleep 3; shot 12-look
}
spanish_fantasy_lesson() {
  adb shell cmd locale set-app-locales "$pkg" --user 0 --locales es-MX || true
  open_app; sleep 3; shot 13-spanish
  press menu lessons; until_log 60 'buttons lessons'; shot 14-lessons
  press lessons Lesson_strike; battle_ready; sleep 4; shot 15-fantasy-lesson; drawn
  adb shell pidof "$pkg" >/dev/null || fail "the game is not running at the end"
  adb shell dumpsys meminfo "$pkg" | grep -E 'TOTAL PSS|Graphics|Native Heap' | tee "$out/memory.txt" || true
}
# Switching away and back at awkward moments used to freeze the game (see awake() in scripts/main.gd).
away_and_back() {
  open_app; press menu quick; until_log 60 'buttons quick'; press quick fight; battle_ready
  for n in $(seq 1 8); do
    mark; adb shell input keyevent HOME; until_log 60 'app paused'; sleep $((n % 4))
    adb shell am start -W -n "$pkg/com.godot.game.GodotApp" >/dev/null; resumed; sleep $((n % 3 + 1))
  done
}
part battle_and_undo
part resume_background_landscape
adb emu sensor set acceleration 0:9.81:0; sleep 4
part away_and_back
part campaign
part armory
part spanish_fantasy_lesson
adb shell cmd locale set-app-locales "$pkg" --user 0 --locales "" || true

if adb logcat -d | grep -E "SCRIPT ERROR|FATAL EXCEPTION|ANR in $pkg|Fatal signal|_fp. is null|Resource file not found|Lambda capture|Save: could not|SHADER ERROR" | cut -c1-200 | sed -E 's/^[^E]*E /E /' | sort | uniq -c | grep .; then echo "FAILED: errors in the device log"; bad=1; fi
# The shared emulator draws with SwiftShader 4.0, which counts Godot's built-in uniform blocks against
# its limit of 261 and so refuses even the engine's own sky shader. Real drivers count blocks apart.
# Only that exact message is excused, and only there; the render job (STRICT_SHADERS=1) allows none.
adb shell dumpsys SurfaceFlinger | grep -m1 -i 'GLES:' || true
links=$(adb logcat -d | grep -c 'Program linking failed' || true); known=$(adb logcat -d | grep -c 'exceed GL_MAX_FRAGMENT_UNIFORM_VECTORS (261)' || true)
echo "shader link failures: $links, of which the known SwiftShader 4.0 limit: $known"
if (( links > known )) || { [[ "${STRICT_SHADERS:-0}" == 1 ]] && (( links > 0 )); }; then echo "FAILED: shaders do not link"; bad=1; fi
echo "== engine warnings and errors"; adb logcat -d -v brief | tr -d '\r' | grep -E '^[EW]/godot' | grep -v WCTEST | cut -c1-220 | sed -E "s/\\( *[0-9]+\\)//" | sort | uniq -c | sort -rn | head -40 || true
(( bad == 0 )) || exit 1
echo "Gameplay checks passed"
