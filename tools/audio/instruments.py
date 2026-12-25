"""Orchestra. Each preset renders one note to stereo, plus the bus treatment (body, formants, room send)."""
import numpy as np
from dsp import *


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


# players, attack, release, detune, vib cents, vib Hz, cut0, cut1, noise, src, scoop, timing spread, width, pan, swell
SEC = {
    "violins":  (9, .14, .28, 7, 14, 5.7, 900, 7000, .05, 0, 0, .030, .55, -.35, .18),
    "violas":   (7, .15, .30, 7, 13, 5.4, 700, 5200, .05, 0, 0, .030, .45, .15, .18),
    "celli":    (6, .15, .30, 6, 13, 5.2, 500, 4200, .05, 0, 0, .028, .40, .40, .18),
    "basses":   (4, .16, .30, 5, 8, 4.8, 320, 2400, .06, 0, 0, .028, .30, .45, .12),
    "tremolo":  (9, .10, .30, 9, 6, 6.5, 900, 5200, .10, 0, 0, .040, .60, -.1, .15),
    "spicc_hi": (8, .012, .10, 6, 3, 5.5, 1100, 8500, .16, 0, 6, .012, .55, -.3, 0),
    "spicc_lo": (6, .013, .12, 5, 3, 5.2, 600, 5600, .16, 0, 6, .012, .45, .35, 0),
    "horns":    (4, .075, .22, 4, 5, 4.8, 330, 2300, .015, 0, 22, .020, .30, -.4, .14),
    "trumpets": (3, .038, .14, 4, 7, 5.3, 800, 6800, .015, 0, 28, .014, .25, .25, .10),
    "trombones": (4, .055, .18, 4, 4, 4.8, 330, 4000, .015, 0, 24, .016, .35, .3, .10),
    "choir_f":  (10, .22, .45, 9, 22, 5.6, 1500, 4500, .10, 1, 14, .055, .70, -.1, .20),
    "choir_m":  (10, .22, .45, 9, 18, 5.2, 1200, 4000, .09, 1, 14, .055, .70, .1, .20),
    "chant_m":  (12, .045, .20, 10, 9, 5.2, 1500, 5200, .12, 1, 40, .035, .75, .0, 0),
}
VOWEL = {
    "f_ah": [(800, 90, 0), (1180, 100, -5), (2850, 150, -14), (3900, 200, -18), (4950, 260, -26)],
    "f_oo": [(370, 70, 0), (900, 90, -13), (2700, 160, -26), (3800, 220, -28)],
    "f_oh": [(480, 80, 0), (960, 100, -8), (2800, 160, -20), (3850, 220, -22)],
    "m_ah": [(640, 80, 0), (1080, 95, -5), (2450, 130, -11), (2900, 150, -13), (3500, 200, -20)],
    "m_oh": [(420, 65, 0), (800, 85, -7), (2350, 130, -15), (2800, 150, -16), (3400, 220, -24)],
    "m_oo": [(320, 60, 0), (760, 85, -12), (2250, 130, -20), (2750, 160, -22)],
}
_IR = {}


def body(name, *a, **k):
    if name not in _IR:
        _IR[name] = body_ir(*a, **k)
    return _IR[name]


def sec(name):
    P = SEC[name]

    def play(m, dur, vel, seed):
        pl, at, re, de, vc, vr, c0, c1, nz, src, sc, hu, wi, pa, sw = P
        hold = int(dur * SR)
        tot = hold + int((re * 1.6 + .05) * SR)
        at2 = min(at, dur * .5)
        return ensemble(seed & 0x7fffffff, pl, hz(m), hold, tot, at2, re, vel, de, vc, vr,
                        c0 * 1.5 + hz(m) * 1.2, c1 * 1.6, nz, src, sc, hu, wi, pa, sw)
    return play


def st(x, pan=0.0, spread=0.0, rng=None):
    p = (np.clip(pan, -1, 1) + 1) * np.pi / 4
    return np.stack([x * np.cos(p), x * np.sin(p)]) * 1.2


def harp(m, dur, vel, seed):
    n = int(min(3.2, .8 + 160 / hz(m)) * SR)
    x = pluck(seed, hz(m), n, vel, min(4.5, 500 / hz(m) ** .8 * 2.2), .82, .27)
    return st(x * env(n, [(0, 1), (n / SR * .7, 1), (n / SR, 0)]), (m - 66) / 40)


def lute(m, dur, vel, seed):
    out = np.zeros(int(1.9 * SR))
    for c, d in ((-3, 0), (4, .007)):  # paired courses
        o = int(d * SR)
        out[o:] += pluck(seed + int(d * 1000), hz(m + c / 100), len(out) - o, vel, 1.6, .7, .13)
    return st(out * env(len(out), [(0, 1), (1.2, 1), (1.9, 0)]), -.2)


def _modes(m, ratios, amps, decs, vel, seed, n, pan, pair=.0012):
    rng = np.random.default_rng(seed)
    f0 = hz(m)
    r = np.array(ratios)
    a = np.array(amps) * vel ** (.6 + .25 * np.log2(np.maximum(r, 1)))
    f = np.concatenate([f0 * r * (1 - pair), f0 * r * (1 + pair * rng.uniform(.6, 1.4, len(r)))])
    d = np.tile(np.array(decs, float), 2)
    x = modal(n, f, np.tile(a, 2) * .5, d, rng.uniform(0, .5, len(f)), 0., .01)
    k = int(.012 * SR)
    x[:k] += noise(rng, k) * expd(k, .0025) * .1 * vel
    y = st(x, pan)
    y[1] = np.roll(y[1], int(.0004 * SR))
    return y


def celesta(m, dur, vel, seed):
    return _modes(m, [1, 2.0, 4.02, 6.9, 10.2], [1, .18, .3, .09, .05], [2.2, 1.4, .8, .35, .2], vel, seed, int(2.6 * SR), (m - 80) / 40)


def tubular(m, dur, vel, seed):
    return _modes(m, [.5, 1, 1.19, 1.51, 2.0, 2.66, 3.38, 4.2, 5.4], [.35, .8, .35, .3, .7, .35, .25, .16, .08],
                  [6, 5.5, 4, 3.4, 3.6, 2.4, 1.8, 1.1, .7], vel, seed, int(6.5 * SR), .2)


def glassy(m, dur, vel, seed):
    """Bowed glass: slowly beating partials with friction noise."""
    rng = np.random.default_rng(seed)
    n = int((dur + 1.4) * SR)
    t = np.arange(n) / SR
    out = np.zeros((2, n))
    e = env(n, [(0, 0), (min(.9, dur * .5), 1), (dur, .85), (dur + 1.4, 0)])
    for r, a in ((1, 1), (2.32, .28), (4.25, .14), (6.63, .06), (2.0, .2)):
        for ch in range(2):
            am = 1 + .35 * np.sin(TAU * rng.uniform(.2, .9) * t + rng.uniform(0, 6)) + .12 * np.sin(TAU * rng.uniform(3, 6) * t)
            c = np.cumsum(filt(noise(rng, n), "low", 3, 1)) * 2e-4
            out[ch] += a * am * np.sin(TAU * hz(m) * r * (1 + rng.normal(0, .0011)) * t + c + rng.uniform(0, 6))
    fr = np.stack([filt(noise(rng, n), "band", (hz(m) * 1.9, hz(m) * 2.8), 1) for _ in (0, 1)])
    return (out + fr * .25) * e * vel * .5


def organ(m, dur, vel, seed):
    rng = np.random.default_rng(seed)
    n = int((dur + .25) * SR)
    t = np.arange(n) / SR
    out = np.zeros((2, n))
    for r, a in ((.5, .5), (1, 1), (2, .6), (3, .3), (4, .32), (6, .14), (8, .1)):
        for h in range(1, 6):
            f = hz(m) * r * h
            if f > 11000:
                break
            ph = rng.uniform(0, 6)
            f *= 1 + rng.normal(0, .0009)
            w = np.sin(TAU * f * t + ph + .4 * np.sin(TAU * .8 * t + ph)) * a / h ** 1.7
            p = rng.uniform(.25, .75)
            out[0] += w * p
            out[1] += w * (1 - p)
    ch = filt(noise(rng, n), "band", (hz(m) * 2, min(hz(m) * 5, 15000)), 1)
    out += ch * (.05 + .5 * np.exp(-t / .03))
    return out * env(n, [(0, 0), (.05, 1), (dur, 1), (dur + .25, 0)]) * vel * .4


# ---- percussion: note argument selects size ----
MEM = np.array([1, 1.594, 2.136, 2.296, 2.653, 2.918, 3.156, 3.501, 3.6, 4.06, 4.6, 5.13])


def drum(f0, t60, drop, click, tone, players=1, spread=.0, sat=1.6, wide=.4):
    def play(m, dur, vel, seed):
        rng = np.random.default_rng(seed)
        n = int((t60 * 1.3 + .1) * SR)
        out = np.zeros((2, n))
        for p in range(players):
            f = f0 * 2 ** (m / 12) * (1 + rng.normal(0, .03 if players > 1 else .008))
            a = MEM ** -tone * rng.uniform(.5, 1.2, 12)
            a[0] = 1
            d = t60 * MEM ** -.75 * rng.uniform(.8, 1.2, 12)
            x = modal(n, f * MEM, a, d, rng.uniform(0, .4, 12), drop * vel, .035)
            k = int(.05 * SR)
            hit = filt(noise(rng, k), "band", (click * .3, click), 1) * expd(k, .006)
            x[:k] += hit * 1.3 * vel
            skin = filt(noise(rng, n), "band", (f * 1.5, f * 7), 1) * expd(n, t60 * .13)
            x += skin * .5
            x = np.tanh(x * sat * (.5 + vel)) * vel
            o = int(rng.random() * spread * SR)
            y = st(x, rng.uniform(-wide, wide))
            out[:, o:] += y[:, :n - o] / np.sqrt(players)
        return out
    return play


taiko = drum(62, 1.1, .5, 2600, .9, 3, .012)
odaiko = drum(44, 2.0, .45, 1500, 1.1, 2, .008, 1.8, .2)
frame = drum(98, .55, .25, 5200, .75, 1, 0, 1.2, .15)
doum = drum(120, .38, .5, 6500, .7, 1, 0, 1.3, .15)


def tek(m, dur, vel, seed):
    rng = np.random.default_rng(seed)
    n = int(.22 * SR)
    f = np.array([420, 690, 980, 1420, 2100, 3300]) * rng.uniform(.97, 1.03, 6)
    x = modal(n, f, np.array([.6, .8, .7, .5, .4, .3]), np.array([.12, .1, .09, .07, .05, .04]), rng.uniform(0, 6, 6), 0., .01)
    x += filt(noise(rng, n), "band", (1800, 9000), 1) * expd(n, .014) * .9
    return st(x * vel, .15)


def timpani(m, dur, vel, seed):
    rng = np.random.default_rng(seed)
    n = int(2.4 * SR)
    r = np.array([1, 1.504, 1.742, 2.0, 2.245, 2.494, 2.8, 2.98, 3.46])
    x = modal(n, hz(m) * r, np.array([1, .8, .3, .5, .2, .3, .1, .15, .08]) * rng.uniform(.8, 1.1, 9),
              np.array([2.2, 1.9, .9, 1.4, .7, 1.0, .5, .7, .4]), rng.uniform(0, .3, 9), .02, .05)
    k = int(.08 * SR)
    x[:k] += filt(noise(rng, k), "band", (90, 1400), 1) * expd(k, .012) * 1.6 * vel
    return st(np.tanh(x * 1.1) * vel, -.15)


def snare(m, dur, vel, seed):
    rng = np.random.default_rng(seed)
    n = int(.3 * SR)
    x = modal(n, np.array([182, 331, 405, 560.]), np.array([.7, .5, .3, .25]), np.array([.13, .1, .08, .06]), rng.uniform(0, 1, 4), .2, .01)
    w = filt(noise(rng, n), "band", (1300, 9500), 1) * expd(n, .035 + .045 * vel)
    out = np.stack([x, x]) * .6
    out[0] += w * .8 * vel
    out[1] += np.roll(w, 9) * .8 * vel
    return np.tanh(out * 1.2) * vel


def shaker(m, dur, vel, seed):
    rng = np.random.default_rng(seed)
    n = int(.13 * SR)
    x = filt(noise(rng, n), "band", (4500, 12500), 1) * env(n, [(0, 0), (.028, 1), (.05, .4), (.13, 0)])
    return st(x * vel, .45)


def metal(seed, n, lo, hi, count, t60, slope=.3, bloom=0.0):
    rng = np.random.default_rng(seed)
    f = np.exp(rng.uniform(np.log(lo), np.log(hi), count))
    a = rng.uniform(.3, 1, count) * (f / lo) ** -slope
    d = t60 * (f / lo) ** -.45 * rng.uniform(.6, 1.3, count)
    x = modal(n, f, a, d, rng.uniform(0, 6, count), 0., .01)
    return x / np.sqrt(count) * 1.5


def cymbal(m, dur, vel, seed):
    rng = np.random.default_rng(seed)
    n = int(3.2 * SR)
    out = np.stack([metal(seed + c, n, 330, 15000, 260, 3.4, .1) for c in (0, 1)])
    w = filt(noise(rng, n, 2), "high", 3500, 1) * expd(n, .5)
    hit = filt(noise(rng, n, 2), "high", 1800, 1) * expd(n, .03)
    return (out * 1.1 + w * .45 + hit * .5) * vel * .7


def swell(m, dur, vel, seed):
    """Suspended cymbal roll that peaks at the end of its duration."""
    rng = np.random.default_rng(seed)
    n = int((dur + 1.4) * SR)
    t = np.arange(n) / SR
    up = np.where(t < dur, (np.minimum(t / dur, 1)) ** 2.6, np.exp(-(t - dur) / .32))
    w = noise(rng, n, 2)
    roll = 1 + .3 * np.sin(TAU * 17 * t)
    x = filt(w, "band", (900, 5000), 1) * up * .6 + filt(w, "high", 5500, 1) * up ** 1.7
    r = np.stack([metal(seed + c, n, 500, 9000, 120, 60, .2) for c in (0, 1)])
    return (x * roll + r * up * .8) * vel * .5


def tamtam(m, dur, vel, seed):
    rng = np.random.default_rng(seed)
    n = int(5.5 * SR)
    t = np.arange(n) / SR
    lo = np.stack([metal(seed + c, n, 62, 900, 90, 5.5, .35) for c in (0, 1)])
    hi = np.stack([metal(seed + 5 + c, n, 900, 7000, 200, 4, .3) for c in (0, 1)]) * np.minimum(1, t / .5)
    return (lo + hi * vel) * vel * np.minimum(1, t / .006) * env(n, [(0, 1), (4, .8), (5.5, 0)])


def anvil(m, dur, vel, seed):
    rng = np.random.default_rng(seed)
    n = int(1.3 * SR)
    f = np.array([780, 1290, 1870, 2630, 3480, 4420, 5900, 7600, 9300.]) * 2 ** (m / 12)
    f = np.concatenate([f, f * 1.0031])
    x = modal(n, f, np.tile([.5, .8, 1, .8, .7, .5, .4, .25, .15], 2) * rng.uniform(.6, 1.2, 18),
              np.tile([.9, 1.1, .9, .7, .6, .45, .3, .2, .15], 2), rng.uniform(0, 6, 18), 0., .01) * .4
    k = int(.03 * SR)
    x[:k] += filt(noise(rng, k), "high", 1500, 1) * expd(k, .004) * 1.5
    lo = modal(n, np.array([150, 238.]), np.array([1, .6]), np.array([.12, .08]), np.zeros(2), .3, .02)
    return st((x + lo * .7) * vel, .3)


NOTE = dict(harp=harp, lute=lute, celesta=celesta, tubular=tubular, glass=glassy, organ=organ, taiko=taiko, odaiko=odaiko,
            frame=frame, doum=doum, tek=tek, timpani=timpani, snare=snare, shaker=shaker, cymbal=cymbal, swell=swell,
            tamtam=tamtam, anvil=anvil)
NOTE.update({k: sec(k) for k in SEC})
# solo lines: glide, attack, release, vib cents, vib Hz, kind, breath, cut0, cut1, pan
SOLO = {
    "flute":  (.018, .06, .16, 16, 5.2, 1, .55, 2500, 6000, -.15),
    "violin": (.022, .07, .20, 20, 5.8, 0, .05, 1500, 9500, -.25),
    "cello":  (.030, .09, .24, 17, 5.1, 0, .05, 900, 7000, .2),
    "duduk":  (.040, .07, .20, 24, 4.9, 2, .22, 700, 2600, .1),
    "oboe":   (.016, .045, .13, 13, 5.4, 2, .10, 1500, 5200, .15),
}


def treat(name, x, loop=True):
    """Bus colour: wood body for strings, bell formant for brass, vowels for singers."""
    base = name.split(":")[0]
    if base in ("violins", "violas", "tremolo", "spicc_hi", "violin"):
        x = conv_circ(x, body("hi", 11, 230, 7000, 80, 20, .3))
        x = peak_eq(x, 3000, -2.5, .8, loop)
        return shelf(x, 6500, -5, True, loop)
    if base in ("celli", "basses", "spicc_lo", "cello"):
        x = conv_circ(x, body("lo", 12, 95, 5000, 80, 18, .3))
        return shelf(x, 5000, -5, True, loop)
    if base == "horns":
        return peak_eq(peak_eq(x, 450, 4, 1, loop), 1500, -2, 1, loop)
    if base == "trombones":
        return peak_eq(peak_eq(x, 520, 4, .9, loop), 1900, 2, 1, loop)
    if base == "trumpets":
        return peak_eq(peak_eq(x, 1200, 3.5, .9, loop), 2600, 2, 1.2, loop)
    if base in ("choir_f", "choir_m", "chant_m"):
        v = name.split(":")[1]
        y = formants(x, VOWEL[("f_" if base == "choir_f" else "m_") + v], loop)
        return y + filt(x, "high", 5000, 1, loop) * .03
    if base == "duduk":
        return formants(x, [(520, 160, 0), (1050, 200, -3), (2300, 350, -11), (3400, 500, -18)], loop) * 3 + x * .12
    if base == "oboe":
        return formants(x, [(1050, 300, 0), (2700, 500, -6), (480, 200, -6)], loop) * 2 + x * .15
    if base == "lute":
        return x * .5 + conv_circ(x, body("lute", 13, 110, 3500, 50, 14, 0)) * .8
    if base == "harp":
        return x * .7 + conv_circ(x, body("harp", 14, 90, 2500, 50, 12, 0)) * .5
    return x


SEND = dict(violins=.30, violas=.30, celli=.26, basses=.18, tremolo=.4, spicc_hi=.22, spicc_lo=.18, horns=.42, trumpets=.32,
            trombones=.3, choir_f=.5, choir_m=.5, chant_m=.38, harp=.32, lute=.22, celesta=.42, tubular=.42, glass=.5, organ=.45,
            taiko=.24, odaiko=.25, frame=.2, doum=.16, tek=.2, timpani=.3, snare=.22, shaker=.15, cymbal=.3, swell=.35, tamtam=.35,
            anvil=.35, flute=.38, violin=.34, cello=.32, duduk=.42, oboe=.35)
