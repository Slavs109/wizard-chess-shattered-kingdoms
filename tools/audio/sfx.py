"""Sound effects. Stone is built from dozens of short irregular modes plus grit, steel from dense
detuned modes, magic from resonant noise and inharmonic glass, all placed in a small stone room."""
import numpy as np
from dsp import *


class K:
    """One effect take: a mono canvas with placement helpers and its own random stream."""

    def __init__(s, seed, secs):
        s.r = np.random.default_rng(seed)
        s.n = int(secs * SR)
        s.x = np.zeros(s.n)

    def add(s, y, at=0.0, g=1.0):
        i = int(max(at, 0) * SR)
        m = min(len(y), s.n - i)
        if m > 0:
            s.x[i:i + m] += y[:m] * g
        return s

    def u(s, a, b):
        return s.r.uniform(a, b)

    # ---- materials
    def rock(s, size=1.0, dur=.2, hard=1.0):
        """One stone knock. size 1 = fist, 4 = boulder."""
        k = 26
        f = np.exp(s.r.uniform(np.log(170), np.log(6500), k)) / size ** .8
        d = np.clip(dur * (f * size / 400) ** -.6 * s.r.uniform(.4, 1.2, k), .004, dur * 1.5)
        a = s.r.uniform(.3, 1, k) * (f * size / 400) ** (-.45 + .25 * (hard - 1))
        n = int((dur * 1.6 + .02) * SR)
        x = modal(n, f, a / 3, d, s.r.uniform(0, 6, k), 0., .01)
        m = int(.02 * SR)
        x[:m] += filt(s.r.standard_normal(m), "band", (900 / size ** .5, 9000), 1) * expd(m, .0025) * hard
        return x

    def thud(s, f=70, dur=.25, drop=.6):
        n = int(dur * 1.5 * SR)
        x = modal(n, f * np.array([1, 1.7, 2.6, 3.4]), np.array([1, .55, .3, .18]), dur * np.array([1, .7, .5, .35]), s.r.uniform(0, .3, 4), drop, .025)
        return x + filt(s.r.standard_normal(n), "band", (f, f * 6), 1) * expd(n, dur * .16) * .9

    def grit(s, dur, count, size=.35, decay=.35, lo=1.0):
        """Debris: many tiny stone knocks thinning out over time."""
        n = int(dur * SR)
        bank = [s.rock(size * s.u(.5, 1.8) * lo, s.u(.015, .06), .8) for _ in range(24)]
        t = np.minimum(s.r.exponential(decay, count) + s.r.uniform(0, .02, count), dur * .97)
        out = np.zeros(n)
        g = s.r.uniform(.1, 1, count) ** 2 * np.exp(-t / (decay * 2.2))
        lens = np.array([len(b) for b in bank])
        scatter(out, (t * SR).astype(np.int64), np.concatenate(bank), np.concatenate([[0], np.cumsum(lens)[:-1]]), lens,
                s.r.integers(0, 24, count), g, False)
        return out

    def dust(s, dur, lo=300, hi=3500, a=.02):
        n = int(dur * SR)
        lump = np.abs(filt(s.r.standard_normal(n), "low", 40, 1))
        lump /= lump.max()
        return filt(s.r.standard_normal(n), "band", (lo, hi), 1) * env(n, [(0, 0), (a, 1), (dur * .4, .35), (dur, 0)]) * (.4 + lump)

    def steel(s, f0=900, dur=1.0, k=40, bright=1.0):
        """Blade or plate: split mode pairs, uneven decays."""
        f = f0 * np.sort(np.exp(s.r.uniform(0, np.log(13), k)))
        f = np.concatenate([f, f * (1 + s.r.uniform(.0008, .004, k))])
        a = np.tile(s.r.uniform(.2, 1, k) * (f[:k] / f0) ** (-.45 / bright), 2)
        d = np.tile(np.clip(dur * (f[:k] / f0) ** -.6 * s.r.uniform(.35, 1.2, k), .02, dur * 1.2), 2)
        n = int(dur * 1.35 * SR)
        x = modal(n, f, a / 6, d, s.r.uniform(0, 6, 2 * k), 0., .01)
        m = int(.02 * SR)
        x[:m] += filt(s.r.standard_normal(m), "high", 2500, 1) * expd(m, .002) * .9
        return x

    def whoosh(s, dur, f0, f1, f2, q=1.6, peak=.5, body=.5):
        """Air displaced by a moving object: noise through a band that rises and falls."""
        n = int(dur * SR)
        fc = env(n, [(0, f0), (dur * peak, f1), (dur, f2)])
        e = env(n, [(0, 0), (dur * peak, 1), (dur, 0)]) ** 1.5
        w = s.r.standard_normal(n)
        fl = 1 + .35 * filt(s.r.standard_normal(n), "low", 35, 1) * 12
        return (svf_sweep(w, fc, q) + svf_sweep(w, fc * .42, q) * body + svf_sweep(w, fc * 2.3, q) * .25) * e * np.clip(fl, .2, 2) * 2

    def crackle(s, dur, rate, lo=900, hi=9000):
        n = int(dur * SR)
        x = np.zeros(n)
        t = s.r.integers(0, n, int(rate * dur))
        x[t] = s.r.standard_normal(len(t)) * s.r.uniform(.05, 1, len(t)) ** 3 * 14
        return filt(x, "band", (lo, hi), 1)

    def glass(s, f, dur=.8, g=1.0):
        r = np.array([1, 2.32, 2.76, 4.25, 5.4, 6.63, 8.9]) * s.r.uniform(.985, 1.015, 7)
        f = f * np.concatenate([r, r * 1.0027])
        a = np.tile([1, .5, .35, .3, .2, .14, .08], 2) * s.r.uniform(.5, 1.2, 14)
        d = dur * np.tile([1, .7, .65, .45, .35, .28, .18], 2)
        n = int(dur * 1.3 * SR)
        x = modal(n, f, a / 4, d, s.r.uniform(0, 6, 14), 0., .01)
        m = int(.008 * SR)
        x[:m] += filt(s.r.standard_normal(m), "high", 3000, 1) * expd(m, .0015) * .25
        return x * g

    def sparkle(s, dur, count, lo, hi, decay=.5, rise=0.0):
        """Cloud of tiny glass grains, optionally climbing."""
        n = int(dur * SR)
        out = np.zeros(n)
        for t in np.sort(s.r.uniform(0, dur * .8, count)):
            c = np.log(lo) + (np.log(hi) - np.log(lo)) * np.clip(t / dur * rise + s.r.uniform(0, 1 - rise * .7), 0, 1)
            y = s.glass(np.exp(c), s.u(.12, decay), s.u(.15, 1) ** 1.5)
            i = int(t * SR)
            m = min(len(y), n - i)
            out[i:i + m] += y[:m]
        return out

    def breath(s, dur, chain, pts, buzz=0.0, f0=110):
        """Resonant magical air. chain: list of (f_start, f_end, q, gain)."""
        n = int(dur * SR)
        w = s.r.standard_normal(n)
        if buzz:
            t = np.arange(n) / SR
            wob = np.cumsum(filt(s.r.standard_normal(n), "low", 6, 1)) * .012
            for d in (-.008, .005, .011):
                p = (f0 * (1 + d) * t + wob * .3 + s.r.random()) % 1
                w = w + buzz * (2 * p - 1)
        out = np.zeros(n)
        for a, b, q, g in chain:
            wander = 1 + .06 * filt(s.r.standard_normal(n), "low", 5, 1) * 40
            out += svf_sweep(w, np.geomspace(a, b, n) * np.clip(wander, .7, 1.4), q) * g
        return out * env(n, pts)

    def done(s, room=.18, t60=.7, low=45, sat=1.0, bright=.5):
        x = s.x
        if room:
            ir = reverb_ir(int(s.r.integers(1e6)), t60, bright, .006, .5)[0]
            w = conv(x, ir)
            x = np.pad(x, (0, len(w) - len(x))) + w * room * 1.4
        x = filt(x, "high", low, 2)
        x = x / (np.abs(x).max() + 1e-9)
        if sat > 1:
            x = np.tanh(x * sat) / np.tanh(sat)
        return x


F = {}


def fx(name, takes=1, lufs=-18, cat="fx"):
    def d(fn):
        F[name] = (fn, takes, lufs, cat)
        return fn
    return d


# lufs is the loudest 400 ms after normalisation
@fx("step", 3, -25, "step")
def step(k, i):
    k.add(k.thud(k.u(85, 105), .09), 0, .8).add(k.rock(1.5, .06), .002, .7).add(k.rock(.8, .04), k.u(.045, .06), .4)
    return k.add(k.grit(.25, 26, .25, .05), .01, .5).add(k.dust(.16, 700, 5000), .015, .22).done(.12, .5)


@fx("step_heavy", 3, -20, "step")
def step_heavy(k, i):
    k.add(k.thud(k.u(46, 54), .32), 0, 1.3).add(k.rock(3.2, .16), .003, .9).add(k.rock(2, .1), k.u(.07, .09), .45)
    return k.add(k.grit(.5, 50, .4, .1), .02, .5).add(k.dust(.35, 200, 2600), .02, .35).done(.2, .8, 32, 1.6)


@fx("gallop", 3, -19, "step")
def gallop(k, i):
    t = 0.0
    for b in range(3):
        for off, g in ((0, .8), (.095, .7), (.19, 1)):
            at = t + off + k.u(-.008, .008)
            k.add(k.rock(k.u(1.1, 1.5), .07, 1.2), at, g).add(k.thud(k.u(88, 110), .08), at, g * .8).add(k.rock(.6, .03), at + .018, g * .35)
        k.add(k.grit(.3, 18, .25, .07), t + .1, .4)
        t += .40
    return k.done(.16, .7)


@fx("snort", 3, -21, "voice")
def snort(k, i):
    n = int(.62 * SR)
    t = np.arange(n) / SR
    fl = .55 + .45 * np.sign(np.sin(TAU * np.cumsum(env(n, [(0, 34), (.62, 19)])) / SR)) * env(n, [(0, .2), (.15, 1), (.62, 1)])
    fl = filt(fl, "low", 220, 1)
    x = formants(k.r.standard_normal(n), [(430, 160, 0), (1150, 260, -3), (2100, 420, -7), (3300, 700, -11)]) * fl * env(n, [(0, 0), (.035, 1), (.25, .7), (.62, 0)])
    k.add(x, 0, 5).add(formants(k.r.standard_normal(n), [(180, 60, 0), (320, 90, -4)]) * fl * env(n, [(0, 0), (.05, 1), (.5, 0)]), 0, 5)
    return k.add(k.grit(.3, 10, .3, .1), .05, .15).done(.2, .8, 70)


@fx("sword_swing", 3, -22, "whoosh")
def sword_swing(k, i):
    return k.add(k.whoosh(k.u(.30, .36), 420, k.u(2200, 2800), 650, 2.2, .55, .6)).add(k.steel(1700, .5, 24), .1, .05).done(.12, .6, 120)


@fx("sword_hit", 3, -15, "metal")
def sword_hit(k, i):
    k.add(k.steel(k.u(780, 980), .75, 46, 1.4), 0, 1).add(k.steel(k.u(1500, 1900), .4, 30), .012, .5).add(k.rock(1.6, .12, 1.4), 0, .9).add(k.thud(105, .11), 0, .7)
    return k.add(k.grit(.4, 34, .3, .08), .01, .6).done(.18, .9, 60, 1.6)


@fx("hammer", 3, -12, "impact")
def hammer(k, i):
    k.add(k.thud(k.u(42, 50), .55, .9), 0, 1.7).add(k.rock(3.5, .3, 1.5), 0, 1.2).add(k.rock(1.8, .15, 1.4), .006, .8).add(k.steel(310, .5, 26, .8), 0, .35)
    return k.add(k.grit(.9, 110, .45, .16), .02, .8).add(k.dust(.6, 150, 2200), .01, .5).done(.28, 1.2, 30, 2.4)


@fx("spear_thrust", 3, -18, "metal")
def spear(k, i):
    k.add(k.whoosh(.2, 700, 3000, 1500, 2, .7, .4), 0, .7)
    return k.add(k.steel(k.u(1250, 1500), .35, 30, 1.2), .14, .55).add(k.rock(1.2, .09, 1.5), .14, 1).add(k.thud(120, .08), .14, .6).add(k.grit(.3, 26, .25, .06), .15, .6).done(.15, .7, 70, 1.4)


@fx("lance_charge", 3, -14, "impact")
def lance(k, i):
    k.add(k.whoosh(.55, 260, 1700, 900, 1.6, .85, .9), 0, 1)
    for j in range(4):
        k.add(k.rock(1.4, .07), .02 + .115 * j, .3 + .12 * j).add(k.thud(95, .08), .02 + .115 * j, .3 + .12 * j)
    k.add(k.thud(58, .4, .8), .48, 1.5).add(k.rock(2.4, .22, 1.5), .48, 1.2).add(k.steel(620, .7, 34, 1.1), .48, .55)
    return k.add(k.grit(.8, 90, .4, .15), .5, .9).done(.25, 1.1, 35, 2)


@fx("staff_cast", 3, -18, "magic")
def staff(k, i):
    k.add(k.breath(.9, [(260, 1500, 9, 1), (520, 3100, 10, .8), (1100, 5200, 8, .5)], [(0, 0), (.45, 1), (.62, .5), (.9, 0)], .5, 98), 0, 1)
    k.add(k.sparkle(.9, 26, 900, 4200, .5, .7), .1, .5).add(k.rock(1.8, .12), 0, .35)
    return k.add(k.whoosh(.35, 600, 3200, 900, 2, .4, .6), .45, .6).done(.4, 1.6, 80, 1, .8)


@fx("magic_bolt", 3, -17, "magic")
def bolt(k, i):
    k.add(k.breath(.5, [(3600, 520, 7, 1), (1900, 240, 6, .9), (6200, 1300, 6, .5)], [(0, 0), (.02, 1), (.2, .6), (.5, 0)], .9, k.u(130, 160)), 0, 1.4)
    return k.add(k.crackle(.45, 260) * env(int(.45 * SR), [(0, 1), (.45, 0)]), 0, .8).add(k.sparkle(.5, 12, 1500, 6000, .3), .02, .4).add(k.thud(90, .16), 0, .5).done(.35, 1.4, 70, 1.4, .8)


@fx("magic_impact", 3, -14, "magic")
def mimpact(k, i):
    k.add(k.thud(k.u(55, 66), .45, 1), 0, 1.4).add(k.breath(.9, [(2600, 300, 5, 1), (900, 160, 5, 1.1), (5200, 1600, 5, .5)], [(0, 1), (.12, .7), (.9, 0)], .7, 74), 0, 1.2)
    return k.add(k.sparkle(.9, 34, 1100, 5200, .7), .01, .7).add(k.rock(1.6, .15, 1.3), 0, .8).add(k.crackle(.6, 200) * env(int(.6 * SR), [(0, 1), (.6, 0)]), .02, .6).done(.42, 1.8, 38, 1.8, .8)


@fx("explosion", 3, -11, "impact")
def explosion(k, i):
    n = int(1.9 * SR)
    w = k.r.standard_normal(n)
    roar = svf_sweep(w, np.geomspace(1500, 90, n), .8) * expd(n, .42, .004) + filt(w, "low", 130, 2) * expd(n, .55, .003) * 2
    k.add(np.tanh(roar * 2.5), 0, 1.5).add(k.thud(38, .8, 1.2), 0, 1.6).add(k.rock(4, .3, 1.6), 0, 1)
    return k.add(k.grit(1.9, 220, .5, .45), .04, 1).add(k.crackle(1.3, 140, 600, 6000) * env(int(1.3 * SR), [(0, 1), (1.3, 0)]), .03, .5).done(.3, 1.8, 28, 2.8)


@fx("stone_crack", 3, -16, "stone")
def crack(k, i):
    t = 0.0
    for j in range(k.r.integers(4, 7)):
        k.add(k.rock(k.u(.7, 1.8), k.u(.04, .12), 1.7), t, k.u(.5, 1.1))
        t += k.u(.006, .055)
    return k.add(k.thud(80, .14), 0, .6).add(k.grit(.6, 60, .3, .14), .02, .8).add(k.crackle(.25, 500, 1200, 10000) * env(int(.25 * SR), [(0, 1), (.25, 0)]), 0, .7).done(.2, 1, 55, 1.7)


@fx("stone_shatter", 3, -12, "stone")
def shatter(k, i):
    for j in range(6):
        k.add(k.rock(k.u(1, 3.2), k.u(.1, .25), 1.6), abs(k.r.normal(0, .014)), k.u(.6, 1.2))
    k.add(k.thud(k.u(50, 60), .45, .8), 0, 1.2).add(k.grit(1.7, 330, .5, .32), .015, 1.5).add(k.dust(.9, 250, 4500), .01, .5)
    for j in range(7):
        k.add(k.rock(k.u(1.2, 2.6), k.u(.06, .14)), .15 + k.r.exponential(.35), k.u(.2, .6))
    return k.done(.26, 1.3, 35, 2.2)


@fx("rubble", 3, -21, "stone")
def rubble(k, i):
    k.add(k.grit(1.8, 150, .7, .5), 0, 1).add(k.dust(1.4, 180, 2800, .08), 0, .35)
    for j in range(9):
        k.add(k.rock(k.u(1, 2.6), k.u(.05, .13)), min(k.r.exponential(.45), 1.5), k.u(.25, .7))
    return k.done(.18, .9, 50, 1.3)


@fx("shield_block", 3, -15, "metal")
def block(k, i):
    return k.add(k.steel(k.u(330, 400), .7, 44, 1.1), 0, 1).add(k.thud(k.u(110, 130), .16), 0, 1).add(k.rock(1.8, .12, 1.4), 0, .8).add(k.steel(1100, .25, 24), .004, .4).add(k.grit(.3, 18, .3, .08), .01, .4).done(.22, 1, 60, 1.7)


def chime(k, notes, gap, dur, g=.8):
    for j, m in enumerate(notes):
        k.add(k.glass(440 * 2 ** ((m - 69) / 12), dur, g), j * gap + k.u(0, .008))


@fx("heal", 1, -19, "magic")
def heal(k, i):
    chime(k, [74, 78, 81, 86, 90], .11, 1.3, .55)
    k.add(k.breath(1.6, [(580, 640, 14, 1), (870, 930, 14, .8), (1170, 1300, 12, .6), (2350, 2700, 9, .3)], [(0, 0), (.5, 1), (1.6, 0)], .5, 146.8), 0, .9)
    return k.add(k.sparkle(1.4, 30, 1800, 7000, .5, .8), .1, .25).done(.55, 2.2, 90, 1, .8)


@fx("mana", 1, -21, "magic")
def mana(k, i):
    k.add(k.breath(.8, [(420, 980, 12, 1), (900, 2100, 12, .8), (2100, 4300, 9, .4)], [(0, 0), (.4, 1), (.8, 0)], .4, 110), 0, 1)
    chime(k, [81, 88, 93], .09, .9, .45)
    return k.add(k.sparkle(.7, 16, 2000, 7000, .35, .8), .1, .25).done(.45, 1.8, 90, 1, .8)


@fx("freeze", 1, -17, "magic")
def freeze(k, i):
    k.add(k.breath(1.1, [(5200, 2600, 5, 1), (8200, 5200, 4, .6), (900, 500, 4, .5)], [(0, 0), (.08, 1), (.4, .4), (1.1, 0)]), 0, .9)
    for t in np.cumsum(k.r.exponential(.028, 30)):
        k.add(k.rock(k.u(.25, .6), .025, 1.8), t, k.u(.15, .7)).add(k.glass(k.u(1700, 5200), k.u(.1, .45)), t, k.u(.1, .4))
    return k.add(k.thud(85, .2), 0, .5).done(.4, 2, 70, 1.4, .95)


@fx("fire", 1, -15, "magic")
def fire(k, i):
    n = int(1.5 * SR)
    fl = np.clip(1 + filt(k.r.standard_normal(n), "low", 11, 1) * 28, .15, 2.2)
    w = k.r.standard_normal(n)
    k.add((filt(w, "band", (70, 480), 1) * 1.8 + filt(w, "band", (480, 2400), 1) * .55) * fl * env(n, [(0, 0), (.09, 1), (.6, .55), (1.5, 0)]), 0, 1)
    return k.add(k.whoosh(.55, 180, 1300, 380, 1.1, .35, 1), 0, 1.2).add(k.crackle(1.4, 90, 700, 8000) * env(int(1.4 * SR), [(0, .4), (.3, 1), (1.4, 0)]), .05, 1.1).done(.2, 1.1, 40, 1.8)


@fx("poison", 1, -19, "magic")
def poison(k, i):
    for t in np.sort(k.u(0, 1) * 0 + k.r.uniform(0, .95, 20)):
        d = k.u(.05, .13)
        n = int(d * SR)
        f = k.u(210, 620)
        x = svf_sweep(k.r.standard_normal(n) * .35 + np.sin(TAU * np.cumsum(np.geomspace(f, f * k.u(1.7, 2.6), n)) / SR), np.geomspace(f, f * 2.2, n), 3)
        k.add(x * env(n, [(0, 0), (d * .2, 1), (d, 0)]), t, k.u(.15, .7))
    return k.add(k.breath(1.2, [(2800, 1700, 4, .6), (4800, 3600, 3, .5), (420, 260, 6, .7)], [(0, 0), (.15, 1), (1.2, 0)], .3, 62), 0, .8).done(.3, 1.3, 70, 1.2)


@fx("summon", 1, -15, "magic")
def summon(k, i):
    k.add(k.breath(1.7, [(110, 300, 6, 1.3), (230, 780, 7, 1), (700, 2600, 7, .6)], [(0, 0), (1.05, 1), (1.25, .5), (1.7, 0)], 1., 55), 0, 1.1)
    k.add(k.grit(1.2, 90, .7, .6)[::-1].copy(), 0, .7).add(k.thud(48, .6, .8), 1.1, 1.4).add(k.rock(3, .25, 1.3), 1.1, 1).add(k.sparkle(.9, 20, 700, 3000, .6), 1.08, .4)
    return k.done(.42, 2, 32, 1.8)


@fx("push", 1, -18, "impact")
def push(k, i):
    n = int(.6 * SR)
    grind = filt(k.r.standard_normal(n), "band", (180, 1900), 1) * np.clip(np.abs(filt(k.r.standard_normal(n), "low", 70, 1)) * 22, 0, 2) * env(n, [(0, 0), (.1, 1), (.4, .6), (.6, 0)])
    return k.add(k.whoosh(.4, 200, 900, 260, 1.2, .3, 1), 0, 1).add(k.thud(65, .25), .03, .9).add(grind, .08, 1.1).add(k.grit(.6, 60, .4, .2), .1, .6).done(.2, .9, 45, 1.5)


@fx("hazard", 1, -15, "impact")
def hazard(k, i):
    n = int(1.5 * SR)
    k.add(filt(k.r.standard_normal(n), "band", (32, 160), 2) * np.clip(1 + filt(k.r.standard_normal(n), "low", 14, 1) * 25, .2, 2) * env(n, [(0, 0), (.35, 1), (.9, .7), (1.5, 0)]), 0, 3)
    k.add(k.grit(1.4, 140, .7, .5), .1, 1).add(k.rock(3.5, .3, 1.3), .32, 1).add(k.steel(140, 1.2, 30, .7), .32, .35)
    return k.done(.28, 1.5, 30, 2)


@fx("ui_click", 1, -26, "ui")
def click(k, i):
    return k.add(k.rock(.8, .035, .9), 0, 1).add(k.glass(1250, .09), 0, .25).add(k.thud(230, .03, .1), 0, .4).done(.08, .35, 120)


@fx("ui_back", 1, -26, "ui")
def back(k, i):
    return k.add(k.rock(1.0, .035, .8), 0, .8).add(k.rock(1.6, .05, .7), .06, 1).add(k.thud(170, .05, .1), .06, .5).done(.08, .35, 100)


@fx("select", 1, -23, "ui")
def select(k, i):
    return k.add(k.rock(1.2, .06), 0, .8).add(k.glass(587, .5), .004, .45).add(k.glass(880, .4), .03, .3).add(k.dust(.2, 800, 5000), 0, .15).done(.25, 1, 100)


@fx("illegal", 1, -22, "ui")
def illegal(k, i):
    for t in (0, .11):
        k.add(k.rock(2.2, .06, .7), t, 1).add(k.thud(120, .09, .15), t, 1).add(k.steel(240, .14, 16, .6), t, .25)
    return k.done(.1, .5, 60)


@fx("move", 3, -21, "stone")
def move(k, i):
    n = int(.3 * SR)
    grind = filt(k.r.standard_normal(n), "band", (260, 2600), 1) * np.clip(np.abs(filt(k.r.standard_normal(n), "low", 110, 1)) * 16, 0, 2) * env(n, [(0, 0), (.08, 1), (.24, .7), (.3, 0)])
    return k.add(grind, 0, .8).add(k.rock(k.u(1.5, 2), .09), .27, 1).add(k.thud(k.u(100, 125), .1), .27, .9).add(k.grit(.2, 12, .25, .05), .28, .4).done(.15, .7, 60)


@fx("capture", 3, -15, "stone")
def capture(k, i):
    return k.add(k.rock(2.4, .16, 1.5), 0, 1).add(k.thud(70, .26, .7), 0, 1.2).add(k.steel(700, .4, 26), 0, .3).add(k.grit(.8, 100, .4, .16), .01, 1).add(k.rock(1.4, .1), .07, .5).done(.22, 1, 40, 2)


@fx("check", 1, -17, "ui")
def check(k, i):
    f = np.array([1, 1.19, 1.51, 2, 2.66, 3.38, 4.2, 5.4, 6.8])
    for t, b, g in ((0, 293.7, 1), (.16, 349.2, .9)):
        x = modal(int(1.8 * SR), np.concatenate([b * f, b * f * 1.0024]), np.tile([.8, .4, .35, .7, .4, .3, .2, .14, .08], 2) * .4, 1.6 * np.tile(f ** -.6, 2), k.r.uniform(0, 6, 18), 0., .01)
        k.add(x, t, g).add(k.rock(1.2, .05, 1.2), t, .5)
    return k.add(k.thud(73, .4), 0, .8).done(.4, 2, 60, 1.3)


@fx("coin", 3, -21, "ui")
def coin(k, i):
    for t in np.cumsum(k.r.uniform(.03, .085, k.r.integers(4, 6))):
        k.add(k.steel(k.u(2700, 3700), k.u(.18, .4), 14, 1.4), t, k.u(.5, 1)).add(k.steel(k.u(4800, 6200), .12, 8), t + .004, .3)
    return k.done(.15, .7, 400)


@fx("unlock", 1, -18, "ui")
def unlock(k, i):
    k.add(k.steel(420, .18, 26, .9), 0, .7).add(k.rock(1.4, .06), 0, .7).add(k.steel(620, .2, 26), .12, .8).add(k.rock(2.2, .1), .13, .8).add(k.thud(90, .15), .13, .6)
    chime(k, [69, 76, 81, 85], .08, 1.1, .4)
    return k.add(k.x * 0).add(k.sparkle(.8, 14, 1800, 6000, .4, .6), .3, .25).done(.35, 1.6, 70, 1.2)


def fanfare(k, notes, gap, hold):
    for j, m in enumerate(notes):
        d = hold if j == len(notes) - 1 else gap * .95
        n = int(d * SR)
        for mm, g in ((m, 1), (m - 12, .7), (m + 7 if j == len(notes) - 1 else m, .45)):
            f = 440 * 2 ** ((mm - 69) / 12)
            y = ensemble(int(k.r.integers(1e9)), 4, f, n, n + int(.25 * SR), .03, .2, .8, 5, 6, 5.2, 700 + f, 6500., .015, 0, 24, .012, .1, 0., .1).sum(0)
            k.add(y, j * gap, g * .5)


@fx("level_up", 1, -16, "ui")
def level_up(k, i):
    fanfare(k, [69, 74, 78, 81], .13, .75)
    chime(k, [81, 86, 90, 93], .13, 1.2, .3)
    return k.add(k.thud(73, .4), .39, .8).add(k.sparkle(1, 26, 2000, 7500, .5, .7), .39, .3).done(.4, 1.8, 60, 1.2)


@fx("star", 3, -19, "ui")
def star(k, i):
    m = [81, 85, 88][i]
    chime(k, [m, m + 12], .02, 1.1, .6)
    return k.add(k.sparkle(.6, 14, 2500, 8000, .35, .5), .02, .3).add(k.rock(1, .05, 1.2), 0, .6).add(k.thud(110, .12), 0, .5).done(.4, 1.7, 80, 1.1, .8)


@fx("page", 3, -24, "paper")
def page(k, i):
    d = k.u(.42, .55)
    n = int(d * SR)
    flap = np.abs(filt(k.r.standard_normal(n), "low", 55, 1)) * 24
    x = filt(k.r.standard_normal(n), "band", (1100, 7800), 1) * np.clip(flap, .1, 2.2) * env(n, [(0, 0), (d * .3, 1), (d * .6, .4), (d * .8, .8), (d, 0)])
    return k.add(x, 0, 1).add(k.crackle(d, 160, 1500, 9000) * env(n, [(0, 0), (d * .4, 1), (d, 0)]), 0, .35).add(k.thud(150, .05, .1), d * .82, .35).done(.08, .4, 150)


LEN = dict(step=.4, step_heavy=.7, gallop=1.5, snort=.8, sword_swing=.6, sword_hit=1.1, hammer=1.3, spear_thrust=.7, lance_charge=1.5, staff_cast=1.4,
           magic_bolt=.8, magic_impact=1.2, explosion=2.1, stone_crack=.9, stone_shatter=2., rubble=2.1, shield_block=1., heal=2., mana=1.3, freeze=1.6,
           fire=1.6, poison=1.3, summon=2.2, push=.9, hazard=1.7, ui_click=.12, ui_back=.2, select=.6, illegal=.35, move=.55, capture=1., check=2.,
           coin=.8, unlock=1.5, level_up=1.7, star=1.4, page=.6)


def render(name, i, seed):
    fn = F[name][0]
    x = fn(K(seed, LEN[name]), i)
    e = np.maximum.accumulate(np.abs(x[::-1]))[::-1]
    end = int(np.searchsorted(-e, -.0025)) + 200  # trim silence below -52 dB
    x = x[:min(end, len(x))]
    x = x[max(0, int(np.argmax(np.abs(x) > .01)) - 60):].copy()  # no lead-in, so taps feel immediate
    f = min(int(.03 * SR), len(x) // 4)
    x[-f:] *= .5 + .5 * np.cos(np.linspace(0, np.pi, f))
    return x - x.mean() * np.hanning(len(x)) * 2
