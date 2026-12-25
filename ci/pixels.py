#!/usr/bin/env python3
"""Checks a raw `adb exec-out screencap`: is the 3D board really drawn?
A failed shader leaves flat areas, so the board's part of the screen must hold many colours and detail."""
import struct, sys
raw = open(sys.argv[1], 'rb').read()
w, h = struct.unpack('<II', raw[:8])
data = raw[len(raw) - w * h * 4:]
box = (int(w * .12), int(h * .36), int(w * .88), int(h * .70)) if h > w else (int(w * .3), int(h * .2), int(w * .7), int(h * .85))
colours, edges, count = set(), 0, 0
for y in range(box[1], box[3], 3):
    last = None
    for x in range(box[0], box[2], 3):
        i = (y * w + x) * 4
        c = data[i:i + 3]
        colours.add(bytes(v >> 2 for v in c))
        light = sum(c)
        if last is not None and abs(light - last) > 24:
            edges += 1
        last = light
        count += 1
share = 100 * edges / count
print(f"board pixels: {len(colours)} colours, {share:.1f}% edges, {w}x{h}")
sys.exit(0 if len(colours) > 1500 and share > 4 else 1)
