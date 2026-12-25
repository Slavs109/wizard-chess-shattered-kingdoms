"""Stereo ambience beds. Every layer is generated on a ring buffer, so the loop has no seam."""
import numpy as np
from dsp import *
from sfx import K

SEC = 26


class Bed:
    def __init__(s, seed, secs=SEC):
        s.r = np.random.default_rng(seed)
        s.n = sfft.next_fast_len(int(secs * SR))
        s.dry = np.zeros((2, s.n))
        s.wet = np.zeros((2, s.n))
        s.k = K(seed + 1, 1)

    def slow(s, period, lo, hi):
        """Periodic random curve between lo and hi."""
        m = max(3, int(s.n / SR / period))
        p = s.r.uniform(0, 1, m)
        x = np.arange(s.n) / s.n * m
        i = x.astype(int)
        u = .5 - .5 * np.cos(np.pi * (x - i))
        return lo + (hi - lo) * (p[i % m] * (1 - u) + p[(i + 1) % m] * u)

    def wind(s, lo, hi, g, period=3., depth=.7, wet=.3):
        """Noise band with independent left and right gusts."""
        for ch in (0, 1):
            y = filt(s.r.standard_normal(s.n), "band", (lo, hi), 1, True)
            y *= s.slow(period, 1 - depth, 1) ** 1.7 * s.slow(period * .37, .6, 1) / y.std()
            s.dry[ch] += y * g * (1 - wet)
            s.wet[ch] += y * g * wet

    def whistle(s, lo, hi, q, g, period=2.5):
        """Wind through a gap: narrow band that wanders."""
        for ch in (0, 1):
            fc = lo * (hi / lo) ** s.slow(period, 0, 1)
            w = s.r.standard_normal(s.n)
            p = SR
            y = svf_sweep(np.concatenate([w[-p:], w]), np.concatenate([fc[-p:], fc]), q)[p:]
            y *= s.slow(period * .8, 0, 1) ** 1.6 / y.std()
            s.dry[ch] += y * g * .5
            s.wet[ch] += y * g * .6

    def at(s, y, t, pan=0., g=1., wet=.4):
        i = int(t * SR) % s.n
        p = (np.clip(pan, -1, 1) + 1) * np.pi / 4
        idx = (i + np.arange(len(y))) % s.n
        for ch, c in ((0, np.cos(p)), (1, np.sin(p))):
            s.dry[ch][idx] += y * c * g * (1 - wet)
            s.wet[ch][idx] += y * c * g * wet

    def many(s, fn, count, g=(.2, 1), wet=.4, width=.9):
        T = s.n / SR
        for j in range(count):
            t = (j + s.r.uniform(.05, .95)) * T / count
            s.at(fn(), t, s.r.uniform(-width, width), 3.6 * s.r.uniform(*g), wet)

    def fire(s, g, rate=14, pan=0., wet=.3):
        x = np.zeros(s.n)
        t = s.r.integers(0, s.n, int(rate * s.n / SR))
        x[t] = s.r.standard_normal(len(t)) * s.r.uniform(.05, 1, len(t)) ** 3 * 20
        x = filt(x, "band", (700, 7000), 1, True) + filt(s.r.standard_normal(s.n), "band", (90, 500), 1, True) * s.slow(.35, .2, .8) * .5
        s.at(x, 0, pan, g, wet)

    def done(s, room, target, tilt=0.):
        x = s.dry + conv_circ(s.wet, reverb_ir(int(s.r.integers(1e6)), **room))
        x = filt(x, "high", 45, 2, True)
        x *= db(target - lufs(x))
        x = limiter(x, -6)
        return x - x.mean(-1, keepdims=True)


def drip(b):
    def f():
        k = K(int(b.r.integers(1e9)), .35)
        f0 = k.u(700, 1500)
        n = int(.12 * SR)
        y = np.sin(TAU * np.cumsum(f0 * (1 + 1.3 * np.linspace(0, 1, n) ** 1.5)) / SR) * expd(n, .02, .003)
        k.add(filt(k.r.standard_normal(500), "high", 2000, 1) * expd(500, .002), 0, .5).add(y, .012, 1).add(y * .4, .055, .5)
        return k.x
    return f


def bird(b, base):
    """Songbird phrase: fast FM syllables with breathy side bands."""
    def f():
        k = K(int(b.r.integers(1e9)), 1.3)
        t = 0.
        shape = k.r.integers(0, 3)
        for j in range(k.r.integers(3, 8)):
            d = k.u(.045, .13)
            n = int(d * SR)
            a, c, e = base * k.u(.85, 1.2), base * k.u(.9, 1.45), base * k.u(.8, 1.2)
            fr = np.interp(np.linspace(0, 1, n), [0, .4, 1], [a, c, e]) * (1 + (.05 if shape == 1 else .015) * np.sin(TAU * k.u(28, 60) * np.arange(n) / SR))
            ph = np.cumsum(fr) / SR * TAU
            y = np.sin(ph) + .16 * np.sin(2 * ph + 1) + .05 * np.sin(3 * ph)
            y += svf_sweep(k.r.standard_normal(n), fr, 12) * .35
            k.add(y * env(n, [(0, 0), (d * .25, 1), (d, 0)]), t, k.u(.4, 1))
            t += d + k.u(.015, .07)
        return k.x
    return f


def bubble(b):
    def f():
        k = K(int(b.r.integers(1e9)), .5)
        for j in range(k.r.integers(1, 4)):
            d = k.u(.08, .2)
            n = int(d * SR)
            f0 = k.u(70, 190)
            y = np.sin(TAU * np.cumsum(np.geomspace(f0, f0 * k.u(1.5, 2.3), n)) / SR) + filt(k.r.standard_normal(n), "band", (150, 1300), 1) * .8
            k.add(y * env(n, [(0, 0), (d * .5, 1), (d * .8, .8), (d, 0)]), k.u(0, .25), k.u(.4, 1))
        return k.x
    return f


def one(b, secs, fn):
    def f():
        k = K(int(b.r.integers(1e9)), secs)
        fn(k)
        return k.x
    return f


H = dict(t60=2.8, bright=.45, pre=.03, size=1.3)


def royal():
    b = Bed(9100)
    b.wind(70, 420, .30, 5, .4); b.wind(500, 2600, .05, 4, .6); b.fire(.10, 12, -.7); b.fire(.08, 9, .75)
    b.many(one(b, .9, lambda k: k.add(k.dust(.8, 250, 1500, .3))), 6, (.05, .14), .5)            # banners
    b.many(one(b, 1.2, lambda k: k.add(k.steel(520, .8, 24, .7))), 3, (.02, .05), .85)           # armour far away
    b.many(one(b, .4, lambda k: k.add(k.rock(1.8, .08)).add(k.thud(90, .1))), 5, (.05, .14), .85)
    return b.done(H, -27)


def crypt():
    b = Bed(9200)
    b.wind(45, 210, .5, 6, .5); b.whistle(240, 520, 14, .09, 4); b.many(drip(b), 13, (.05, .30), .6)
    b.many(one(b, 1.6, lambda k: k.add(k.steel(900, .25, 18), .1).add(k.steel(760, .22, 18), .32, .8).add(k.steel(1050, .2, 16), .47, .6)), 3, (.03, .08), .8)
    def whisper(k):
        n = int(1.5 * SR)
        w = k.r.standard_normal(n)
        syl = np.clip(np.sin(TAU * k.u(3, 4.5) * np.arange(n) / SR + 1), 0, 1) ** .7
        f2 = np.repeat(k.r.uniform(1100, 2300, 8), n // 8 + 1)[:n]
        k.add((svf_sweep(w, filt(f2, "low", 12, 1) + 300, 6) + svf_sweep(w, f2 * 0 + 3300, 5) * .5) * syl * env(n, [(0, 0), (.4, 1), (1.5, 0)]))
    b.many(one(b, 1.6, whisper), 4, (.04, .10), .75, 1.)
    b.many(one(b, .8, lambda k: k.add(k.grit(.7, 14, .5, .2))), 4, (.1, .3), .7)
    return b.done(dict(t60=4.5, bright=.3, pre=.04, size=1.5), -26)


def forest():
    b = Bed(9300)
    b.wind(180, 1200, .16, 4, .6, .1); b.wind(1800, 7500, .045, 2.4, .75, .05); b.wind(60, 200, .15, 5, .5)
    b.many(bird(b, 3100), 6, (.05, .16), .45); b.many(bird(b, 4300), 5, (.03, .10), .5); b.many(bird(b, 2100), 3, (.03, .09), .7)
    b.many(one(b, .5, lambda k: k.add(k.crackle(.4, 40, 500, 5000) * expd(int(.4 * SR), .1))), 5, (.04, .12), .3)
    for pan, f in ((-.8, 4500), (.7, 4900)):  # insects: noisy pulses, gently gated
        t = np.arange(b.n) / SR
        pul = np.clip(np.sin(TAU * round(23 * b.n / SR) * SR / b.n * t), 0, 1) ** 2 * b.slow(1.7, 0, 1) ** 2
        b.at(circ(lambda y: svf_sweep(y, np.full(len(y), float(f)), 16), b.r.standard_normal(b.n)) * pul, 0, pan, .05, .1)
    return b.done(dict(t60=1.4, bright=.4, pre=.02, size=1.2), -28)


def volcano():
    b = Bed(9400)
    b.wind(35, 120, .8, 3, .5, .2); b.wind(120, 480, .22, 1.6, .6, .3); b.wind(1500, 6000, .025, 3, .9, .2)
    b.fire(.16, 26, -.5); b.fire(.14, 20, .6); b.many(bubble(b), 34, (.08, .34), .3)
    b.many(one(b, 1.4, lambda k: k.add(k.dust(1.2, 1800, 7500, .1))), 5, (.05, .14), .4)          # steam vents
    b.many(one(b, 1.5, lambda k: k.add(k.grit(1.3, 40, .9, .35)).add(k.thud(45, .4))), 4, (.1, .3), .6)
    return b.done(dict(t60=2.6, bright=.3, pre=.03, size=1.3), -25)


def temple():
    b = Bed(9500)
    b.wind(110, 700, .22, 5, .6, .2); b.wind(2500, 8500, .035, 2.5, .8, .05); b.whistle(500, 900, 11, .03, 4)
    def chimes(k):
        for t in np.cumsum(k.r.exponential(.16, 6)):
            k.add(k.glass(k.r.choice([880, 932, 1109, 1175, 1319, 1397]) * 1.5, k.u(.5, 1.2), k.u(.2, .8)), t)
    b.many(one(b, 2.4, chimes), 5, (.025, .07), .6)
    b.many(one(b, .8, lambda k: k.add(k.dust(.7, 2500, 9000, .2))), 6, (.06, .16), .2)              # sand over stone
    b.many(one(b, .5, lambda k: k.add(k.grit(.45, 9, .4, .12))), 5, (.1, .25), .6); b.many(bird(b, 1700), 2, (.02, .05), .85)
    return b.done(dict(t60=2.8, bright=.4, pre=.03, size=1.3), -27)


def citadel():
    b = Bed(9600)
    b.wind(150, 900, .28, 3.5, .75, .3); b.wind(1200, 5000, .07, 2.2, .85, .2); b.whistle(420, 1250, 16, .10, 2.6); b.whistle(900, 2100, 18, .045, 2.)
    b.many(one(b, 1.4, lambda k: [k.add(k.glass(k.u(1500, 4200), k.u(.3, .9), k.u(.2, .8)), t) for t in k.r.uniform(0, .5, 3)]), 8, (.02, .06), .7)
    b.many(one(b, .9, lambda k: k.add(k.rock(2.5, .15, 1.6)).add(k.thud(70, .25), 0, .7).add(k.crackle(.4, 60, 900, 8000) * expd(int(.4 * SR), .1))), 5, (.08, .22), .75)
    return b.done(dict(t60=3.6, bright=.8, pre=.04, size=1.5), -26)


def menu():
    b = Bed(9700)
    b.wind(60, 330, .32, 5, .5); b.wind(700, 3200, .05, 3.4, .7); b.whistle(330, 620, 12, .03, 4); b.fire(.13, 13, .55)
    b.many(one(b, .6, lambda k: k.add(k.grit(.5, 10, .5, .14))), 5, (.08, .2), .75); b.many(one(b, 1.3, lambda k: k.add(k.steel(480, .9, 24, .7))), 2, (.02, .05), .9)
    return b.done(H, -28)


BEDS = dict(royal=royal, crypt=crypt, forest=forest, volcano=volcano, temple=temple, citadel=citadel, menu=menu)
