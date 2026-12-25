#!/bin/sh
# shot.sh arena board quality angles mode [pieces]   -> /tmp/shots/<arena>_<mode>_<angle>.jpg   (PROJ = Godot project to render from)
G=${GODOT:-/home/claude/godot/Godot_v4.3-stable_linux.x86_64}; P=${PROJ:-$(cd "$(dirname "$0")/../../.." && pwd)}; mkdir -p /tmp/shots
xvfb-run -a -s "-screen 0 2000x2000x24" $G --path $P --audio-driver Dummy --rendering-driver opengl3 --resolution 1600x900 --script "$(dirname "$0")/shot.gd" -- $1 $2 $3 /tmp/shots/$1 $4 $5 $6 2>&1 | grep -vE "^$|Godot Engine|OpenGL API|WARNING: .*vsync"
