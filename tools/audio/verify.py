#!/usr/bin/env python3
"""Objective checks on the encoded files (decoded with ffmpeg).  python3 tools/audio/verify.py [--spec DIR]
Checks level, true peak, DC, clipping, loop seams, stem length and sync, onset, brightness and 'bare oscillator' tonality."""
import os
import re
import subprocess
import sys

sys.dont_write_bytecode = True
os.environ.setdefault("NUMBA_CACHE_DIR", "/tmp/wizard_audio_numba")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from build import OUT, decode
from dsp import SR, lufs, momentary, true_peak

# category: (centroid low, centroid high) in Hz, latest allowed onset in s
RANGE = {"music": (250, 3500, 9), "amb": (80, 5000, 9), "sting": (250, 4000, .6), "voice": (250, 3500, .15), "step": (90, 3500, .05), "metal": (400, 7000, .25),
         "whoosh": (700, 6000, .3), "impact": (60, 3000, .6), "stone": (150, 5000, .3), "magic": (150, 6000, 1.2), "ui": (150, 9000, .12), "paper": (1200, 8000, .3)}


def ebur128(path):
    e = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", path, "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True).stderr
    e = e[e.rindex("Summary:"):]
    return [float(re.search(p, e)[1]) for p in (r"I:\s+(-?[\d.]+)", r"LRA:\s+(-?[\d.]+)", r"Peak:\s+(-?[\d.]+)")]


def spectrum(x):
    m = x.mean(0)
    p = np.abs(np.fft.rfft(m * np.hanning(len(m)) if len(m) < 5 * SR else m)) ** 2
    return np.fft.rfftfreq(len(m), 1 / SR), p


def main():
    import sfx
    bad, total, stems, table = [], 0, {}, {}
    files = sorted(f for f in os.listdir(OUT) if f.endswith(".ogg"))
    for f in files:
        n = f[:-4]
        path = os.path.join(OUT, f)
        total += os.path.getsize(path)
        kind = n.split("_")[0]
        stereo = kind in ("music", "amb", "sting")
        x = decode(path, 2 if stereo else 1)
        cat = sfx.F[re.sub(r"_\d$", "", n[4:])][3] if kind == "sfx" else kind
        lo, hi, late = RANGE["voice" if cat == "voice" else cat]
        fr, p = spectrum(x)
        cen = float((fr * p).sum() / p.sum())
        # share of power inside the strongest 1/12-octave slot: near 1 means a bare tone
        slot = np.bincount(np.clip((np.log2(np.maximum(fr, 20) / 20) * 12).astype(int), 0, 130), p)
        tone = float(slot.max() / slot.sum())
        e = np.abs(x).max(0)
        on = float(np.argmax(e > .1 * e.max()) / SR)
        tp, dc = true_peak(x), float(np.abs(x.mean(-1)).max())
        r = dict(sec=x.shape[1] / SR, tp=tp, dc=dc, cen=cen, tone=tone, on=on)
        err = []
        if tp > -1:
            err.append("true peak")
        if dc > 2e-3:
            err.append("dc")
        if (np.abs(x) >= .999).any():
            err.append("clipped")
        if not lo <= cen <= hi:
            err.append(f"centroid {cen:.0f}")
        if on > late:
            err.append(f"onset {on:.2f}")
        if tone > (.62 if cat != "impact" else .75):
            err.append(f"tonality {tone:.2f}")
        if kind in ("music", "sting", "amb"):
            r["lufs"], r["lra"], _ = ebur128(path)
        else:
            r["lufs"] = momentary(x)
        if kind == "music" and abs(r["lufs"] + 18) > 1.6:
            err.append("loudness")
        if kind in ("music", "amb"):
            d = np.abs(np.diff(x, axis=-1)).max(0)
            r["seam"] = float(np.abs(x[:, 0] - x[:, -1]).max() / np.quantile(d, .999))
            w = int(.1 * SR)
            rms = lambda y: 10 * np.log10((y ** 2).mean() + 1e-12)
            r["step"] = rms(x[:, :w]) - rms(x[:, -w:])
            r["corr"] = float(np.corrcoef(x)[0, 1])
            if r["seam"] > 1.5:
                err.append(f"seam {r['seam']:.2f}")
            m = re.match(r"music_(\w+)_(calm|battle)$", n)
            if m:
                stems.setdefault(m[1], {})[m[2]] = x.shape[1]
        table[n] = r
        if err:
            bad.append((n, err))
        print(f"{n:32s}" + " ".join(f"{k} {v:.3g}" if k in ("dc", "tone") else f"{k} {v:.2f}" for k, v in r.items()) + ("  <-- " + ", ".join(err) if err else ""))
        if "--spec" in sys.argv:
            os.makedirs(sys.argv[-1], exist_ok=True)
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", path, "-lavfi", "showspectrumpic=s=900x360:legend=0:fscale=log:drange=90", os.path.join(sys.argv[-1], n + ".png")])
    for a, s in stems.items():
        if len(set(s.values())) != 1 or len(s) != 2:
            bad.append((a, ["stem length"]))
    print(f"\n{len(files)} files, {total / 1e6:.2f} MB")
    for k in ("music", "amb", "sting", "sfx", "voice"):
        v = [r for n, r in table.items() if n.startswith(k)]
        if v:
            print(k, len(v), "files", *(f"{q} {min(r[q] for r in v):.2f}..{max(r[q] for r in v):.2f}" for q in ("lufs", "tp", "cen", "tone", "sec", *(("seam",) if "seam" in v[0] else ()))))
    print(f"problems: {len(bad)}")
    for n, e in bad:
        print("  ", n, *e)
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
