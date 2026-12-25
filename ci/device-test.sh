#!/usr/bin/env bash
# Plays the game by touch on the emulator, in both orientations and offline.
# The debug build logs where each square is and every move it accepts.
set -euo pipefail
pkg=com.slavs109.wizardchess
out=emulator-diagnostics/wizard-chess; mkdir -p "$out"
trap 'adb logcat -d > "$out/logcat.txt"; adb shell cmd connectivity airplane-mode disable || true; adb shell settings put system accelerometer_rotation 1 || true' EXIT
fail() { echo "FAILED: $*"; adb exec-out screencap -p > "$out/failed.png"; exit 1; }
events() { adb logcat -d | tr -d '\r' | grep -o 'WCTEST .*' | grep -v layout || true; }
shot() { sleep 1; adb exec-out screencap -p > "$out/$1.png"; }
tap() { adb shell input tap "${points[$1]%,*}" "${points[$1]#*,}"; sleep 0.7; }
sq() { local f; f=$(printf '%d' "'${1:0:1}"); echo $(((8 - ${1:1:1}) * 8 + f - 97)); }
move() { tap "$(sq "$1")"; tap "$(sq "$2")"; }
last() {
  local got
  for _ in 1 2 3 4 5; do
    got="$(events | tail -1 | sed 's/ *$//')"
    [[ "$got" == "WCTEST $1" ]] && { echo "ok: $1"; return; }
    sleep 1
  done
  adb shell dumpsys window windows | tr -d '\r' | grep -E 'Window #|mCurrentFocus' || true
  fail "expected '$1', got '$got'"
}
count() { events | wc -l; }

play() {
  local name=$1 rotation=$2 size
  adb shell am force-stop "$pkg"
  adb shell settings put system accelerometer_rotation 0
  adb shell settings put system user_rotation "$rotation"
  sleep 2; adb logcat -c
  adb shell monkey -p "$pkg" -c android.intent.category.LAUNCHER 1 >/dev/null
  for _ in $(seq 1 30); do adb logcat -d | grep -q 'WCTEST layout' && break; sleep 1; done
  sleep 4
  read -r -a line <<< "$(adb logcat -d | tr -d '\r' | grep -o 'WCTEST layout .*' | tail -1)"
  [[ ${#line[@]} -eq 69 ]] || fail "$name: no layout logged"
  size=${line[2]}; points=("${line[@]:3}"); echo "$name window $size"
  if [[ $name == portrait ]]; then (( ${size%x*} < ${size#*x} )) || fail "not portrait"; else (( ${size%x*} > ${size#*x} )) || fail "not landscape"; fi
  shot "$name-start"
  move e2 e4; last "move 52-36"
  tap "$(sq e7)"; shot "$name-legal-moves"; tap "$(sq e5)"; last "move 12-28"
  local n; n=$(count); move e1 e3; [[ $(count) -eq $n ]] || fail "illegal king move accepted"; echo "ok: illegal move refused"
  tap 64; last undo
  tap 65; last restart
  move f2 f3; last "move 53-45"
  move e7 e5; last "move 12-28"
  move g2 g4; last "move 54-38"
  move d8 h4; last "move 3-39 checkmate"
  shot "$name-checkmate"
}

# Android shows "Viewing full screen" over the top of the first full-screen app and it takes
# every tap there until dismissed. Report it, then mark it as seen, as a player's "Got it" does.
adb shell dumpsys window windows | tr -d '\r' | grep -i -m1 'ImmersiveModeConfirmation' && echo "full-screen notice was showing" || echo "no full-screen notice"
adb shell settings put secure immersive_mode_confirmations confirmed
adb shell cmd connectivity airplane-mode enable
play portrait 0
play landscape 1
adb shell pidof "$pkg" >/dev/null || fail "game is not running at the end"
if adb logcat -d | grep -E "SCRIPT ERROR|FATAL EXCEPTION|ANR in $pkg"; then fail "errors in the log"; fi
echo "Gameplay checks passed"
