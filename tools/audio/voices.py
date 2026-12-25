"""Creature voices by formant synthesis: a jittering glottal source, breath and growl through a moving vocal tract.
Legion = full human chest voice with a faint marble resonance. Undead = hollow, rasping, whispered, long tract."""
import numpy as np
from numba import njit
from dsp import *

# f1 f2 f3 f4 f5, neutral adult male tract
V = dict(ah=(730, 1090, 2440, 3400, 4300), uh=(560, 1000, 2350, 3300, 4200), oh=(480, 850, 2400, 3300, 4200), oo=(330, 800, 2250, 3200, 4100),
         eh=(560, 1720, 2480, 3500, 4300), ee=(300, 2250, 2950, 3600, 4400), rr=(420, 1200, 1600, 3100, 4100), hm=(260, 950, 2200, 3200, 4100))
BW = np.array([90, 110, 160, 230, 320.])
G = np.array([1, 1.15, 1.7, 1.6, 1.2])  # shouted voice: strong 2-4 kHz


@njit(cache=True)
def tract(seed, f0, amp, br, rasp, F, jit, sub):
    """F is (5, n) formant tracks. Source: glottal flow derivative with cycle jitter, shimmer and subharmonic roughness."""
    np.random.seed(seed)
    n = len(f0)
    out = np.zeros(n)
    y1 = np.zeros(5)
    y2 = np.zeros(5)
    ph = 0.0
    j = sh = 1.0
    cyc = 0
    pn = 0.0
    lp = 0.0
    for i in range(n):
        ph += f0[i] * j / SR
        if ph >= 1:
            ph -= 1
            cyc += 1
            j = 1 + np.random.normal() * (jit + .05 * rasp[i])
            sh = max(.2, 1 + np.random.normal() * (.06 + .4 * rasp[i]) - (sub * rasp[i] if cyc & 1 else 0))
        o = .58
        s = np.sin(np.pi * ph / o) * (1 - 1.75 * ph / o) if ph < o else -.95 * np.exp(-(ph - o) * 20)
        w = np.random.random() * 2 - 1
        gate = .35 + .65 * (ph if ph < o else 1.0)
        nz = w - .6 * pn
        pn = w
        x = (s * sh * (1 - .75 * br[i]) + nz * gate * (br[i] * 1.1 + rasp[i] * .35)) * amp[i]
        x = np.tanh(x * (1 + 2.5 * rasp[i])) / (1 + .8 * rasp[i])
        y = 0.0
        for k in range(5):
            r = np.exp(-np.pi * BW[k] * (1 + br[i]) / SR)
            a1 = 2 * r * np.cos(TAU * F[k, i] / SR)
            v = x * (1 - r) * 2 + a1 * y1[k] - r * r * y2[k]
            y2[k] = y1[k]
            y1[k] = v
            y += v * G[k] * (1 if k % 2 == 0 else -1)
        out[i] = y + .10 * x
    return out


def track(n, seq, tract_len):
    """seq: (time 0..1, vowel). Glides between mouth shapes."""
    t = np.linspace(0, 1, n)
    xs = [s[0] for s in seq]
    P = np.array([V[s[1]] for s in seq], float) / tract_len
    return np.stack([np.interp(t, xs, P[:, k]) for k in range(5)])


def curve(n, pts):
    return np.exp(np.interp(np.linspace(0, 1, n), [p[0] for p in pts], [np.log(p[1]) for p in pts]))


def sm(n, pts):
    return np.interp(np.linspace(0, 1, n), [p[0] for p in pts], [p[1] for p in pts])


ARMY = dict(legion=dict(f=1.0, L=1.0, br=.10, rasp=.10, jit=.010, sub=.25), undead=dict(f=.74, L=1.13, br=.42, rasp=.62, jit=.030, sub=.6))
RANK = {"": (1.0, 1.0, 0), "king": (.74, 1.10, 0), "queen": (1.62, .86, .05)}  # pitch, tract length, extra breath

GRUNT = [dict(d=.30, p=[(0, 118), (.2, 165), (1, 96)], v=[(0, "uh"), (.4, "ah"), (1, "uh")]), dict(d=.38, p=[(0, 105), (.3, 142), (1, 84)], v=[(0, "hm"), (.25, "uh"), (1, "oh")]),
         dict(d=.26, p=[(0, 150), (.25, 178), (1, 110)], v=[(0, "eh"), (.5, "ah"), (1, "uh")])]
CRY = [dict(d=.95, p=[(0, 150), (.15, 215), (.6, 232), (1, 160)], v=[(0, "hm"), (.1, "uh"), (.25, "ah"), (.8, "ah"), (1, "uh")]),
       dict(d=1.15, p=[(0, 135), (.12, 190), (.35, 176), (.45, 235), (.8, 240), (1, 150)], v=[(0, "oo"), (.12, "oh"), (.4, "rr"), (.5, "ah"), (.85, "ah"), (1, "oh")]),
       dict(d=.85, p=[(0, 180), (.3, 250), (.7, 228), (1, 140)], v=[(0, "ee"), (.2, "eh"), (.45, "ah"), (1, "ah")])]
DEATH = [dict(d=1.05, p=[(0, 215), (.12, 240), (.5, 150), (1, 72)], v=[(0, "ah"), (.4, "ah"), (.75, "uh"), (1, "oo")]),
         dict(d=.8, p=[(0, 170), (.2, 200), (.6, 118), (1, 70)], v=[(0, "eh"), (.3, "uh"), (1, "hm")]),
         dict(d=1.3, p=[(0, 195), (.1, 228), (.35, 170), (.5, 182), (1, 66)], v=[(0, "ah"), (.35, "oh"), (.5, "ah"), (1, "oo")])]
KIND = dict(grunt=(GRUNT, -20), cry=(CRY, -16), death=(DEATH, -18))


def render(army, rank, what, i, seed):
    A, (pf, pl, pb) = ARMY[army], RANK[rank]
    q = KIND[what][0][i]
    r = np.random.default_rng(seed)
    dur = q["d"] * (1.18 if army == "undead" else 1) * (1.12 if rank == "king" else 1) * r.uniform(.95, 1.05)
    n = int(dur * SR)
    voices = 1
    out = np.zeros(n)
    for layer in range(2 if army == "undead" else 1):  # the undead carry a second, lower throat
        f = curve(n, q["p"]) * A["f"] * pf * (1 if layer == 0 else .505)
        wob = filt(r.standard_normal(n + 4000), "low", 9, 1)[4000:]
        f = f * (1 + np.clip(wob * (1.6 if army == "legion" else 4), -.12, .12))
        if army == "undead" and what != "grunt":
            f *= 1 + .05 * np.sin(TAU * 6.5 * np.arange(n) / SR)
        a = sm(n, [(0, 0), (.05, .9), (.2, 1), (.6 if what != "death" else .4, .85), (.85, .35), (1, 0)])
        strain = sm(n, [(0, .3), (.25, 1), (.7, .9), (1, .5)] if what == "cry" else [(0, 1), (.3, .6), (1, 1)])
        br = np.clip(sm(n, [(0, .75), (.08, 0), (.6, 0), (1, .6)]) + A["br"] + pb, 0, 1)
        rasp = np.clip(A["rasp"] * strain * (1.25 if what == "cry" else 1), 0, 1)
        out += tract(int(r.integers(1e9)), f, a, br, rasp, track(n, q["v"], A["L"] * pl), A["jit"], A["sub"]) * (1 if layer == 0 else .55)
    if army == "undead":  # rattling whisper and a hollow ribcage
        w = r.standard_normal(n)
        rat = np.clip(.5 + .5 * np.sign(np.sin(TAU * np.cumsum(sm(n, [(0, 26), (1, 15)])) / SR)), .15, 1)
        fr = track(n, q["v"], 1.0)
        wh = sum(svf_sweep(w, fr[k] * 1.02, 7) * g for k, g in ((0, .5), (1, 1), (2, .8), (3, .5)))
        out = out / np.abs(out).max() + wh / np.abs(wh).max() * filt(rat, "low", 200, 1) * sm(n, [(0, 0), (.1, 1), (.7, .8), (1, 0)]) * .55
        tail = np.zeros(n + int(.5 * SR))
        tail[:n] = out
        t = np.arange(int(.25 * SR)) / SR
        box = sum(np.sin(TAU * fq * t) * np.exp(-t / d) * g for fq, d, g in ((148, .03, .3), (311, .03, .6), (497, .018, .45), (905, .018, .6)))
        x = tail + conv(tail, box)[:len(tail)] * .012
        ir, wet = reverb_ir(seed, 1.4, .5, .012, .9)[0], .26
    else:  # marble: short bright ring following the voice
        tail = np.zeros(n + int(.35 * SR))
        tail[:n] = out / np.abs(out).max()
        t = np.arange(int(.12 * SR)) / SR
        ring = sum(np.sin(TAU * fq * t) * np.exp(-t / d) * g for fq, d, g in ((1370, .02, .5), (2210, .016, .5), (3340, .012, .4), (4720, .008, .3)))
        x = tail + conv(tail, ring)[:len(tail)] * .010
        ir, wet = reverb_ir(seed, .9, .6, .01, .7)[0], .16
    ir = filt(ir, "high", 220, 1)
    w = conv(x, ir)[:len(x) + int(.4 * SR)]
    x = np.pad(x, (0, len(w) - len(x))) + w * wet * 1.3
    x = peak_eq(filt(x, "high", 62 if rank != "queen" else 110, 2), 2700, 3, 1)
    x /= np.abs(x).max()
    x = np.tanh(x * 1.7) / np.tanh(1.7)
    e = np.maximum.accumulate(np.abs(x[::-1]))[::-1]
    x = x[:min(len(x), int(np.searchsorted(-e, -.008)) + 200)].copy()
    f = min(int(.08 * SR), len(x) // 4)
    x[-f:] *= .5 + .5 * np.cos(np.linspace(0, np.pi, f))
    return x
