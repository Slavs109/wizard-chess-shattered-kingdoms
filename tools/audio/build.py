#!/usr/bin/env python3
"""Render, master and encode the whole soundtrack.  python3 tools/audio/build.py [music|amb|sfx|voice|sting|manifest ...]
Deterministic: every file has a fixed seed. Needs numpy, scipy, numba and ffmpeg with libvorbis."""
import csv
import os
import re
import subprocess
import sys
import zlib
from concurrent.futures import ProcessPoolExecutor

os.environ.setdefault("NUMBA_CACHE_DIR", "/tmp/wizard_audio_numba")
sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "assets", "audio")
sys.path.insert(0, HERE)
import numpy as np
from dsp import SR, db, limiter, lufs, momentary, true_peak

CEIL = -1.3  # decoded true peak limit, dBTP


def seed(name):
    return zlib.crc32(name.encode()) & 0x3fffffff


def ff(args, data=None):
    p = subprocess.run(["ffmpeg", "-v", "error", "-y", *args], input=data, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if p.returncode or p.stderr:
        raise RuntimeError(p.stderr.decode())
    return p.stdout


def decode(path, ch):
    return np.frombuffer(ff(["-i", path, "-f", "f32le", "-ac", str(ch), "-"]), np.float32).reshape(-1, ch).T.astype(float)


def encode(name, x, rate):
    """Encode, decode again, and back off if the codec pushed a peak over the ceiling."""
    x = np.atleast_2d(x)
    path = os.path.join(OUT, name + ".ogg")
    for _ in range(5):
        ff(["-f", "f32le", "-ar", str(SR), "-ac", str(len(x)), "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", *rate,
            "-fflags", "+bitexact", "-flags:a", "+bitexact", "-serial_offset", str(seed(name) & 0xffff), path], x.T.astype("<f4").tobytes())
        y = decode(path, len(x))
        # a loop must keep its exact length; ffmpeg misreads the end trim of a one-shot that fits in a single Ogg page
        assert y.shape[1] == x.shape[1] or (len(x) == 1 and abs(y.shape[1] - x.shape[1]) < 2048), (name, y.shape, x.shape)
        over = true_peak(y) - CEIL
        if over <= 0:
            break
        x = x * db(-over - .1)
    print(f"{name:30s} {x.shape[1] / SR:7.2f}s {lufs(y):7.1f} LUFS {momentary(y):7.1f} max-M {true_peak(y):6.2f} dBTP {os.path.getsize(path) // 1024:5d} kB", flush=True)


def one_shot(name, x, target, rate):
    """Match the loudest 400 ms to the target. Peaks are held by a limiter instead of being clipped."""
    x = np.atleast_2d(x)
    x = x - x.mean()
    for _ in range(4):
        x = limiter(x * db(np.clip(target - momentary(x), -40, 40)), -2.2, .0015, .03, False)
    k = min(24, x.shape[1] // 8)
    x[:, :k] *= np.linspace(0, 1, k)
    encode(name, x, rate)


def job(j):
    kind, a = j
    if kind == "music":
        import music
        for n, x in music.TRACKS[a]()[0].items():
            encode(n, x, ["-q:a", "3.2"])
    elif kind == "amb":
        import ambience
        encode("amb_" + a, ambience.BEDS[a](), ["-q:a", "1.5"])
    elif kind == "sfx":
        import sfx
        fn, takes, level, _ = sfx.F[a]
        for i in range(takes):
            n = f"sfx_{a}_{i + 1}" if takes > 1 else f"sfx_{a}"
            one_shot(n, sfx.render(a, i, seed(n)), level, ["-q:a", "4"])
    else:
        import voices
        army, rank = a
        for what, (_, level) in voices.KIND.items():
            for i in range(3):
                n = "_".join(filter(None, ("voice", army, rank, what, str(i + 1))))
                one_shot(n, voices.render(army, rank, what, i, seed(n)), level, ["-q:a", "4"])


def manifest():
    rows = []
    for f in sorted(os.listdir(OUT)):
        if f.endswith(".ogg"):
            src = {"mus": "music.py", "sti": "music.py", "amb": "ambience.py", "sfx": "sfx.py", "voi": "voices.py"}[f[:3]]
            rows.append(["assets/audio/" + f, f"tools/audio/{src} via tools/audio/build.py", "Wizard Chess project (original)", "Project-owned original work",
                         "none required", "Procedural synthesis with fixed seeds; no samples; encoded to Ogg Vorbis",
                         "original; measured by tools/audio/verify.py; not reviewed by ear"])
    with open(os.path.join(ROOT, "tools", "manifest_audio.csv"), "w", newline="") as h:
        w = csv.writer(h, lineterminator="\n")
        w.writerow("path,source,author,license,attribution,modifications,verification_status".split(","))
        w.writerows(rows)


def imports():
    """Godot import settings: music and ambience loop, everything else does not. Keeps uids that already exist."""
    for f in os.listdir(OUT):
        if not f.endswith(".ogg"):
            continue
        loop = "true" if f.startswith(("music_", "amb_")) else "false"
        path = os.path.join(OUT, f + ".import")
        if os.path.exists(path):
            old = open(path).read()
            new = re.sub(r"(?m)^loop=\w+$", "loop=" + loop, old)
        else:
            old = ""
            new = (f'[remap]\n\nimporter="oggvorbisstr"\ntype="AudioStreamOggVorbis"\n\n[deps]\n\nsource_file="res://assets/audio/{f}"\n\n'
                   f"[params]\n\nloop={loop}\nloop_offset=0\nbpm=0\nbeat_count=0\nbar_beats=4\n")
        if new != old:
            with open(path, "w") as h:
                h.write(new)


def main():
    want = set(sys.argv[1:]) or {"music", "sting", "amb", "sfx", "voice"}
    os.makedirs(OUT, exist_ok=True)
    import ambience
    import music
    import sfx
    import voices
    jobs = []
    st = ("victory", "defeat", "story")
    if "music" in want:
        jobs += [("music", k) for k in music.TRACKS if k not in st]
    if "sting" in want:
        jobs += [("music", k) for k in st]
    if "amb" in want:
        jobs += [("amb", k) for k in ambience.BEDS]
    if "sfx" in want:
        jobs += [("sfx", k) for k in sfx.F]
    if "voice" in want:
        jobs += [("voice", (a, r)) for a in voices.ARMY for r in voices.RANK]
    jobs += [("music", k) for k in want if k in music.TRACKS and ("music", k) not in jobs]
    jobs += [("sfx", k[4:]) for k in want if k.startswith("sfx_")]
    with ProcessPoolExecutor(int(os.environ.get("JOBS", 2))) as p:
        list(p.map(job, jobs))
    manifest()
    imports()


if __name__ == "__main__":
    main()
