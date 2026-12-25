"""Original score. Chords, melodies and arrangements for every track, rendered by instruments.py.
Calm and battle stems share one harmony, bar grid and sample length, so they can be cross-faded at any time."""
import itertools
import re
import sys
import numpy as np
from dsp import *
from instruments import NOTE, SOLO, SEND, treat, hz

PC = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
Q = {"": (0, 4, 7), "m": (0, 3, 7), "5": (0, 7), "sus4": (0, 5, 7), "sus2": (0, 2, 7), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10),
     "maj7": (0, 4, 7, 11), "add9": (0, 2, 4, 7), "dim": (0, 3, 6)}


def pcname(s):
    return (PC[s[0]] + s.count("#") - s[1:].count("b")) % 12


def midi(s):
    m = re.fullmatch(r"([A-G][#b]?)(\d)", s)
    v = PC[s[0]] + (1 if "#" in s else -1 if "b" in s[1:] else 0)
    return 12 * (int(m[2]) + 1) + v


def chord(s):
    s, _, bass = s.partition("/")
    m = re.fullmatch(r"([A-G][#b]?)(.*)", s)
    r = pcname(m[1])
    pcs = [(r + i) % 12 for i in Q[m[2]]]
    return pcs, (pcname(bass) if bass else r)


BANDS = np.array([31, 63, 125, 250, 500, 1000, 2000, 4000, 8000, 16000.])
ORCH = np.array([-14, -7, -2.5, 0, -1, -4.5, -9, -15, -23, -35.])  # octave energies of a concert mix, phone friendly


def octaves(x):
    f = sfft.rfftfreq(x.shape[-1], 1 / SR)
    p = (np.abs(sfft.rfft(x, axis=-1, workers=2)) ** 2).sum(0)
    return np.array([10 * np.log10(p[(f >= b / 2 ** .5) & (f < b * 2 ** .5)].sum() + 1e-9) for b in BANDS])


def balance(x, bright=0.0):
    """Mastering EQ: pull the long-term octave balance most of the way to a concert-hall curve."""
    want = ORCH + bright * np.clip((np.arange(10) - 4) / 3, 0, 1)
    d = want - octaves(x)
    d -= d[2:7].mean()
    g = np.clip(d * .8, -6, 8)
    f = sfft.rfftfreq(x.shape[-1], 1 / SR)
    curve = np.interp(np.log2(np.maximum(f, 20)), np.log2(BANDS), g)
    return sfft.irfft(sfft.rfft(x, axis=-1, workers=2) * db(curve), x.shape[-1], axis=-1, workers=2)


class Song:
    def __init__(s, name, bpb, bpm, chords, melody, room, seed, tail_bars=0):
        s.name, s.bpb, s.seed = name, bpb, seed
        s.chords = [chord(c.strip()) for c in chords.replace("\n", "|").split("|") if c.strip()]
        s.bars = len(s.chords)
        n = int(round(s.bars * bpb * 60 / bpm * SR))
        s.n = sfft.next_fast_len(n)  # shifts the tempo by well under 0.1 %
        s.spb = s.n / (s.bars * bpb)
        s.room = room
        bars = [b.strip() for b in melody.replace("\n", "|").split("|") if b.strip()]
        assert len(bars) == s.bars, (name, len(bars), s.bars)
        s.mel = []
        for i, b in enumerate(bars):
            t = 0.0
            for tok in b.split():
                p, _, d = tok.partition(":")
                if p != "r":
                    s.mel.append((i * bpb + t, float(d), midi(p)))
                t += float(d)
            assert abs(t - bpb) < 1e-6, (name, "bar", i + 1, t)

    def fit(s):
        """Share of strong-beat melody notes that belong to the chord."""
        ok = [m % 12 in s.chords[int(t // s.bpb)][0] for t, d, m in s.mel if t % s.bpb == 0]
        return sum(ok) / len(ok)


class Stem:
    def __init__(s, song, seed):
        s.g, s.rng, s.bus = song, np.random.default_rng(seed), {}

    def buf(s, inst, level):
        k = (inst, level)
        if k not in s.bus:
            s.bus[k] = np.zeros((2, s.g.n), np.float32)
        return s.bus[k]

    def put(s, b, start, x):
        n = s.g.n
        i = int(start) % n
        while x.shape[1] > 0:
            m = min(x.shape[1], n - i)
            b[:, i:i + m] += x[:, :m]
            x, i = x[:, m:], 0

    def note(s, inst, level, beat, dur, m, vel, hum=.006):
        fn = NOTE[inst.split(":")[0]]
        v = float(np.clip(vel * s.rng.uniform(.9, 1.08), .05, 1.1))
        x = fn(m, dur * s.g.spb / SR, v, int(s.rng.integers(1, 2 ** 30)))
        s.put(s.buf(inst, level), beat * s.g.spb + s.rng.normal(0, hum) * SR, x)

    def voicings(s, a, b, lo, hi, nv):
        prev, out = None, []
        for i in range(a - 1, b):
            pcs, _ = s.g.chords[i]
            c = [m for m in range(lo, hi + 1) if m % 12 in pcs]
            best = None
            for k in itertools.combinations(c, min(nv, len(c))):
                cost = 9 * (min(len(pcs), nv) - len({m % 12 for m in k})) + .25 * sum(1 for x, y in zip(k, k[1:]) if y - x < 3) * 4
                cost += sum(abs(x - y) for x, y in zip(k, prev)) if prev and len(prev) == len(k) else abs(np.mean(k) - (lo + hi) / 2)
                if best is None or cost < best[0]:
                    best = (cost, k)
            prev = best[1]
            out.append(prev)
        return out

    def pad(s, inst, level, a, b, lo, hi, nv, vel=.6, every=1):
        v = s.voicings(a, b, lo, hi, nv)
        B = s.g.bpb
        for j in range(nv):
            i = 0
            while i < len(v):
                k = i + 1
                m = v[i][j] if j < len(v[i]) else None
                while k < len(v) and k - i < 2 * every and j < len(v[k]) and v[k][j] == m:
                    k += 1
                if m:
                    s.note(inst, level, (a - 1 + i) * B, (k - i) * B * 1.0, m, vel, .012)
                i = k

    def ost(s, inst, level, a, b, lo, hi, nv, pat, vel=.6, step=.5, gate=.55, accent=()):
        v = s.voicings(a, b, lo, hi, nv)
        p = pat.split()
        n = int(round(s.g.bpb / step))
        for i, vc in enumerate(v):
            for j in range(n):
                c = p[(i * n + j) % len(p)] if len(p) > n else p[j % len(p)]
                if c == ".":
                    continue
                for q in c.split("+"):
                    s.note(inst, level, (a - 1 + i) * s.g.bpb + j * step, step * gate, vc[int(q) % len(vc)] + 12 * (int(q) // len(vc)),
                           vel * (1.2 if j in accent else .9))

    def bass(s, inst, level, a, b, pat, vel=.6, step=1., octv=2, gate=.9):
        """pat: x root, 5 fifth, 8 octave, - hold, . rest"""
        p = pat.split()
        for i in range(a - 1, b):
            pcs, r = s.g.chords[i]
            base = 12 * (octv + 1) + r
            j = 0
            while j < len(p):
                if p[j] in "x58":
                    k = j + 1
                    while k < len(p) and p[k] == "-":
                        k += 1
                    m = base + {"x": 0, "5": 7 if (r + 7) % 12 in pcs else 0, "8": 12}[p[j]]
                    s.note(inst, level, i * s.g.bpb + j * step, (k - j) * step * gate, m, vel * (1.1 if j == 0 else .92))
                    j = k
                else:
                    j += 1

    def drum(s, inst, level, a, b, pat, step=.5, m=0, vel=.8, every=1, off=0):
        p = pat.replace(" ", "")
        for i in range(a - 1, b):
            if (i - a + 1) % every != off:
                continue
            for j, c in enumerate(p):
                if c != ".":
                    s.note(inst, level, i * s.g.bpb + j * step, step, m, vel * {"X": 1.0, "x": .72, "o": .45, "'": .28}[c], .004)

    def timp(s, level, a, b, pat, step=.5, vel=.8, every=1, off=0):
        for i in range(a - 1, b):
            if (i - a + 1) % every != off:
                continue
            r = s.g.chords[i][1]
            m = 36 + r + (12 if r < 4 else 0)
            for j, c in enumerate(pat.replace(" ", "")):
                if c != ".":
                    s.note("timpani", level, i * s.g.bpb + j * step, step, m, vel * {"X": 1.0, "x": .7, "o": .45}[c], .004)

    def mel(s, inst, level, a, b, tr=0, vel=.7, gate=.97, harm=None):
        g = s.g
        N = [(t, d, m) for t, d, m in g.mel if (a - 1) * g.bpb <= t < b * g.bpb]
        if harm:  # nearest chord tone at least a third below
            h = []
            for t, d, m in N:
                pcs = g.chords[int(t // g.bpb)][0]
                k = m - 3
                while k % 12 not in pcs:
                    k -= 1
                h.append((t, d, k))
            N = h
        if inst not in SOLO:
            for t, d, m in N:
                s.note(inst, level, t, d * gate, m + tr, vel * (1.08 if t % g.bpb == 0 else .95), .009)
            return
        P = SOLO[inst]
        t0 = (a - 1) * g.bpb * g.spb
        n = int((b - a + 1) * g.bpb * g.spb + .8 * SR)
        hm = s.rng.normal(0, .008, len(N)) * SR
        st = np.maximum(0, np.array([t * g.spb - t0 for t, d, m in N]) + hm).astype(np.int64)
        en = st + np.array([d * g.spb * (.99 if d < g.bpb * .7 else .94) for t, d, m in N]).astype(np.int64)
        phr = np.array([.85 + .15 * np.sin(np.pi * ((t / g.bpb) % 4) / 4) for t, d, m in N])
        x = line(int(s.rng.integers(1, 2 ** 30)), st, en, np.array([hz(m + tr) for t, d, m in N]), phr * vel * s.rng.uniform(.93, 1.05, len(N)),
                 n, *P[:9])
        p = (P[9] + 1) * np.pi / 4
        s.put(s.buf(inst, level), t0, np.stack([x * np.cos(p), x * np.sin(p)]))

    def hits(s, inst, level, bars, m=0, vel=.7, beat=0., dur=4.):
        for b in bars:
            s.note(inst, level, (b - 1) * s.g.bpb + beat, dur, m, vel, .002)

    def rise(s, level, bars, vel=.6, beats=None):
        """Cymbal swell that lands on the downbeat of each bar."""
        d = beats or s.g.bpb
        for b in bars:
            s.note("swell", level, (b - 1) * s.g.bpb - d, d, 0, vel, 0)

    def mix(s, loop=True, target=-18.0):
        g = s.g
        bright = (2.0 if target > -18 else 0.0) + g.tilt
        ir = reverb_ir(g.seed + 77, **g.room)
        dry = np.zeros((2, g.n))
        wet = np.zeros((2, g.n))
        while s.bus:  # free each bus as soon as it is mixed
            (inst, level), x = s.bus.popitem()
            base = inst.split(":")[0]
            y = treat(inst, x.astype(np.float64))
            y = filt(y, "high", 28 if base in ("odaiko", "taiko", "basses", "tamtam", "timpani", "doum", "organ") else 90, 2, True)
            y *= db(level - lufs(y))
            sd = SEND.get(base, .3) * g.room_amt
            dry += y * (1 - .45 * sd)
            wet += y * sd * 1.25
        x = dry + conv_circ(wet, ir)
        x = filt(x, "high", 30, 2, True)
        # keep the low end centred, widen the top a little
        mid, sid = (x[0] + x[1]) / 2, (x[0] - x[1]) / 2
        sid = filt(sid, "high", 130, 1, True) * 1.12
        x = np.stack([mid + sid, mid - sid])
        x = balance(x, bright)
        x *= db(-18 - lufs(x))
        x = glue(x, -19, 1.8)
        for _ in range(3):
            x *= db(target - lufs(x))
            x = limiter(x, -2.2)
        return x - x.mean(-1, keepdims=True)


R = dict(
    hall=dict(t60=2.3, bright=.55, pre=.024, size=1.1), crypt=dict(t60=4.4, bright=.25, pre=.035, size=1.4),
    wood=dict(t60=1.5, bright=.45, pre=.012, size=.8), cave=dict(t60=2.8, bright=.3, pre=.03, size=1.3),
    temple=dict(t60=2.9, bright=.4, pre=.028, size=1.2), ice=dict(t60=4.0, bright=.95, pre=.03, size=1.3))


def song(name, bpb, bpm, chords, melody, room, seed, amt=1.0, tilt=0.0):
    g = Song(name, bpb, bpm, chords, melody, R[room], seed)
    g.room_amt, g.tilt = amt, tilt
    return g


# ------------------------------------------------------------------ menu, G minor, main theme
def menu():
    g = song("music_menu", 4, 76, """Gm|Eb|Bb|F|Gm|Cm|D|D
        Gm|Eb|Bb|F|Cm|Gm|Eb|D
        Eb|F|Gm|Bb|Eb|F|Dsus4|D
        Gm|Cm|Gm|D7""", """
        G4:2 D5:1.5 Eb5:.5|D5:1 Bb4:1 G4:2|F4:1 Bb4:1 D5:1.5 C5:.5|C5:3 A4:1|Bb4:2 A4:1 G4:1|Eb5:2 D5:1 C5:1|A4:1 D5:1 F#5:2|D5:3 r:1
        G5:2 D5:1.5 Eb5:.5|D5:1 Bb4:1 G5:2|F5:1.5 D5:.5 Bb5:2|A5:2 C5:1 F5:1|Eb5:1.5 D5:.5 C5:1 G5:1|D5:2 Bb4:2|G5:1 Bb5:1 G5:1 Eb5:1|D5:2 F#5:1 A5:1
        Bb5:2 G5:1 Eb5:1|A5:1.5 G5:.5 F5:2|Bb5:1 D6:1 Bb5:1 G5:1|F5:3 D5:1|G5:1.5 F5:.5 Eb5:2|F5:1 A5:1 C6:2|A5:1 G5:1 D5:2|F#5:2 A5:2
        G4:3 D5:1|Eb5:1 D5:1 C5:2|Bb4:1 D5:1 G4:2|A4:2 F#4:2""", "hall", 100, 1.1)
    s = Stem(g, 1001)
    s.pad("celli", -25, 1, 8, 43, 62, 3, .45); s.pad("violas", -26, 5, 28, 55, 72, 3, .5)
    s.pad("choir_f:oo", -25, 1, 8, 58, 75, 3, .5); s.bass("basses", -23, 1, 28, "x - - -", .5, 1, 1)
    s.ost("harp", -23, 1, 28, 43, 82, 6, "0 1 2 3 4 5 4 3", .5, .5)
    s.mel("horns", -20, 1, 8, -12, .5); s.mel("violins", -19, 9, 24, 0, .75); s.mel("violins", -24, 17, 24, -12, .7)
    s.mel("horns", -21, 17, 24, -12, .8); s.pad("trombones", -25, 17, 24, 41, 60, 3, .6)
    s.pad("choir_f:ah", -22, 17, 24, 60, 79, 3, .7); s.pad("choir_m:ah", -23, 17, 24, 46, 64, 3, .7)
    s.mel("flute", -20, 25, 28, 12, .6); s.timp(-22, 9, 16, "X.......", .5, .6, 2); s.timp(-20, 17, 24, "X..xX...", .5, .8)
    s.drum("taiko", -23, 17, 24, "X..x..x.", .5, 0, .6); s.rise(-26, [9, 17, 25], .6); s.hits("cymbal", -26, [17, 21], vel=.6)
    s.hits("tubular", -26, [1, 9, 25], 67, .5); s.hits("tamtam", -28, [25], vel=.4)
    return {"music_menu": s.mix(target=-18)}, g


# ------------------------------------------------------------------ campaign map, A minor, journey
def cmap():
    g = song("music_map", 4, 100, """Am|F|C|G|Am|F|G|G
        Am|F|C|G|Dm|F|Esus4|E
        F|G|Am|C|F|G|D|E
        C|G|Am|F|C|G|Dm|E""", """
        A4:1.5 B4:.5 C5:1 E5:1|C5:1.5 A4:.5 F4:2|G4:1 C5:1 E5:1.5 D5:.5|D5:3 B4:1|C5:1.5 D5:.5 E5:1 A5:1|F5:1.5 E5:.5 C5:2|D5:1 B4:1 G4:1 B4:1|D5:3 r:1
        A4:1.5 B4:.5 C5:1 E5:1|C5:1.5 A4:.5 F4:2|G4:1 C5:1 E5:1.5 D5:.5|D5:3 B4:1|F5:1.5 E5:.5 D5:1 A4:1|C5:1 F5:1 A5:2|B4:2 A4:1 B4:1|G#4:3 r:1
        A5:2 F5:1 C5:1|B4:1 D5:1 G5:2|E5:1.5 C5:.5 A4:2|G5:2 E5:2|F5:1 A5:1 C6:1 A5:1|B5:1.5 A5:.5 G5:2|F#5:1 A5:1 F#5:1 D5:1|E5:2 G#5:1 B5:1
        G5:1.5 E5:.5 C5:1 E5:1|D5:2 B4:1 G4:1|C5:1 E5:1 A5:2|A5:1 G5:1 F5:1 C5:1|E5:1.5 G5:.5 C6:2|B5:1 G5:1 D5:2|F5:1 E5:1 D5:1 A4:1|B4:2 G#4:2""", "wood", 110, 1.2)
    s = Stem(g, 1101)
    s.ost("lute", -21, 1, 16, 45, 76, 5, "0 2 3 1 2 4 3 2", .6, .5); s.ost("harp", -23, 17, 32, 45, 84, 6, "0 1 2 3 4 5 4 2", .55, .5)
    s.pad("violas", -26, 5, 32, 52, 72, 3, .5); s.pad("celli", -25, 9, 32, 45, 62, 2, .5); s.bass("basses", -23, 5, 32, "x - - 5", .55, 1, 1)
    s.mel("oboe", -19.5, 1, 8, 0, .65); s.mel("violin", -19, 9, 16, 0, .7); s.mel("violins", -19, 17, 32, 0, .75)
    s.mel("horns", -21, 17, 24, -12, .7); s.mel("flute", -22, 25, 32, 12, .7); s.pad("choir_f:oh", -26, 17, 32, 60, 76, 3, .6)
    s.drum("frame", -22, 5, 32, "X..x..x.", .5, 0, .6); s.drum("shaker", -31, 9, 32, "x'o'x'o'", .5, 0, .5)
    s.timp(-23, 17, 32, "X...x...", .5, .6); s.rise(-28, [17, 25], .5); s.ost("spicc_lo", -24, 17, 32, 45, 62, 3, "0 1 2 1", .6, .5)
    return {"music_map": s.mix(target=-18)}, g


# ------------------------------------------------------------------ royal chamber, D major, noble march
def royal():
    g = song("royal", 4, 92, """D|A/C#|Bm|G|D/F#|G|Asus4|A
        D|A/C#|Bm|F#m|G|D/F#|Em7|A
        Bm|G|D|A|Bm|G|C|A
        G|A|Bm|D/F#|G|C|Asus4|A""", """
        D4:1.5 F#4:.5 A4:2|C#5:1.5 B4:.5 A4:2|B4:1 D5:1 F#5:1.5 E5:.5|D5:3 B4:1|A4:1.5 B4:.5 A4:1 F#4:1|G4:1 B4:1 D5:2|E5:1.5 D5:.5 D5:1 B4:1|C#5:3 r:1
        D5:1.5 E5:.5 F#5:2|E5:1.5 C#5:.5 A4:2|B4:1 C#5:1 D5:1 F#5:1|A5:2 F#5:1 C#5:1|D5:1.5 B4:.5 G5:2|F#5:1.5 E5:.5 D5:2|E5:1 G5:1 F#5:1 E5:1|E5:2 C#5:1 r:1
        F#5:2 D5:1 B4:1|G5:1.5 F#5:.5 D5:2|F#5:1 A5:1 F#5:1 D5:1|E5:3 C#5:1|D5:1 B4:1 F#5:2|G5:1 B5:1 A5:1 G5:1|G5:1.5 E5:.5 C5:2|E5:1 D5:1 C#5:2
        B4:.75 B4:.25 D5:1 G5:2|A4:.75 A4:.25 C#5:1 E5:2|D5:.75 D5:.25 F#5:1 B5:2|A5:1.5 F#5:.5 D5:2|B5:1 A5:1 G5:1 D5:1|E5:1.5 D5:.5 G5:2|E5:1 D5:1 E5:2|C#5:1 E5:1 A4:2""", "hall", 200)
    c = Stem(g, 2001)
    c.pad("violas", -25, 1, 32, 55, 74, 3, .5); c.pad("celli", -25, 1, 32, 43, 62, 2, .5); c.bass("basses", -23, 1, 32, "x - - -", .5, 1, 1)
    c.ost("harp", -22, 1, 32, 45, 84, 6, "0 2 1 3 2 4 3 5", .5, .5); c.mel("horns", -19.5, 1, 8, -12, .5)
    c.mel("flute", -20, 9, 16, 0, .65); c.mel("violins", -20, 17, 24, 0, .6); c.mel("horns", -20, 25, 32, -12, .6)
    c.pad("choir_f:oo", -26, 9, 32, 62, 78, 3, .5); c.timp(-26, 9, 32, "X.......", .5, .5, 2); c.hits("tubular", -28, [1, 17], 74, .4)
    calm = c.mix(target=-19)
    b = Stem(g, 2002)
    b.pad("violas", -25, 1, 32, 57, 76, 3, .7); b.ost("spicc_hi", -23, 1, 32, 62, 82, 4, "0 1 2 1 3 1 2 1", .7, .5, .5, (0, 4))
    b.ost("spicc_lo", -22, 1, 32, 45, 64, 3, "0 0 1 0 0 2 1 0", .8, .5, .5, (0, 4)); b.bass("basses", -22, 1, 32, "x - x - x - 5 -", .75, .5, 1)
    b.mel("horns", -20, 1, 24, -12, .85); b.mel("trumpets", -20, 9, 16, 0, .75); b.mel("trumpets", -19, 25, 32, 0, .85)
    b.mel("violins", -20, 17, 24, 0, .85); b.mel("trumpets", -23, 25, 32, 0, .75, harm=True); b.pad("trombones", -24, 9, 32, 45, 62, 3, .7)
    b.pad("choir_f:ah", -24, 17, 32, 62, 81, 3, .7); b.pad("choir_m:ah", -25, 17, 32, 50, 66, 3, .7)
    b.drum("snare", -24, 1, 32, "X..xx.x.X.xxx.xx", .25, 0, .6); b.timp(-20, 1, 32, "X..xX.x.", .5, .85)
    b.drum("taiko", -22, 1, 32, "X...x..x", .5, 0, .7); b.hits("cymbal", -24, [1, 9, 17, 25, 29], vel=.7); b.rise(-26, [9, 17, 25, 1], .7)
    return {"music_royal_calm": calm, "music_royal_battle": b.mix(target=-17)}, g


# ------------------------------------------------------------------ crypt, C minor and phrygian, dirge
def crypt():
    g = song("crypt", 4, 60, "Cm|Cm|Db/C|Cm|Fm/C|Cm|Ab|G\nCm|Abm|Cm|Gb|Fm|Db|Gsus4|G\nCm|Db|Cm|G7", """
        C4:3 Eb4:1|D4:1.5 Eb4:.5 C4:2|F4:2 Db4:2|Eb4:1 D4:1 C4:2|Ab4:2 G4:1 F4:1|G4:2 Eb4:2|C5:1.5 Bb4:.5 Ab4:2|G4:2 B3:2
        C4:1 G4:1 Eb5:2|Eb5:1 B4:1 Ab4:2|G4:1 C5:1 Eb5:1 D5:1|Db5:2 Bb4:1 Gb4:1|Ab4:1 C5:1 F5:2|F5:1 Eb5:1 Db5:2|D5:2 C5:2|B4:3 r:1
        Eb5:1.5 D5:.5 C5:2|Db5:1 C5:1 Ab4:2|G4:2 Eb4:2|F4:1 D4:1 B3:2""", "crypt", 300, 1.15, -2.0)
    c = Stem(g, 3001)
    c.bass("basses", -22, 1, 20, "x - - -", .45, 1, 1); c.pad("choir_m:oo", -23, 1, 20, 43, 60, 3, .5); c.pad("choir_f:oo", -25, 9, 20, 60, 75, 3, .45)
    c.mel("cello", -19, 1, 16, -12, .6); c.mel("celesta", -23, 9, 20, 12, .4); c.pad("tremolo", -29, 5, 20, 62, 79, 2, .35)
    c.hits("tamtam", -27, [1, 9, 17], vel=.35); c.hits("tubular", -26, [1, 5, 9, 13, 17], 48 + 12, .45); c.drum("odaiko", -25, 1, 20, "X.......", .5, 0, .4, 2)
    c.hits("tubular", -26, [3, 11], 60, .3, 2.)
    calm = c.mix(target=-19)
    b = Stem(g, 3002)
    b.ost("spicc_lo", -20.5, 1, 20, 36, 56, 4, "0 0 1 0 2 0 1 0 0 0 1 0 3 2 1 0", .8, .25, .6, (0, 6, 12)); b.bass("basses", -22, 1, 20, "x - - x - - x -", .75, .5, 1)
    b.pad("organ", -23, 1, 20, 48, 72, 4, .6); b.mel("trombones", -20, 1, 8, -12, .75); b.mel("horns", -20, 9, 20, -12, .85)
    b.mel("trombones", -22, 9, 20, -24, .75)
    b.ost("chant_m:ah", -20.5, 1, 20, 43, 60, 3, "0+1+2 . . 0+1+2 . . 0+1+2 .", .8, .5, .8); b.pad("choir_f:ah", -22, 9, 20, 60, 79, 3, .7)
    b.mel("violins", -22, 9, 20, 12, .7); b.pad("tremolo", -26, 1, 8, 60, 79, 3, .6)
    b.drum("taiko", -20, 1, 20, "X..x..x.X..xx.xx", .25, 0, .8); b.drum("odaiko", -21, 1, 20, "X.....x.", .5, 0, .9)
    b.hits("tubular", -23, [1, 5, 9, 13, 17], 60, .8); b.hits("cymbal", -26, [1, 9, 17], vel=.6); b.rise(-25, [1, 9, 17], .7); b.hits("tamtam", -26, [1, 13], vel=.6)
    return {"music_crypt_calm": calm, "music_crypt_battle": b.mix(target=-17)}, g


# ------------------------------------------------------------------ forest, E dorian, 6/8 dance
def forest():
    A = "E5:2 F#5:1 G5:2 F#5:1|F#5:2 E5:1 D5:3|C#5:2 D5:1 E5:2 C#5:1|B4:6|E5:2 F#5:1 G5:2 A5:1|B5:3 G5:3|A5:2 G5:1 F#5:1 E5:1 C#5:1|D5:3 B4:3|"
    A2 = "E5:2 F#5:1 G5:2 F#5:1|F#5:2 E5:1 D5:3|C#5:2 D5:1 E5:2 C#5:1|B4:3 E5:3|G5:2 F#5:1 E5:2 G5:1|B5:2 A5:1 G5:3|A5:2 E5:1 C#5:2 E5:1|F#5:3 D5:3|"
    B = "G5:3 E5:2 G5:1|A5:3 F#5:3|G5:2 F#5:1 E5:2 B4:1|D5:6|E5:2 G5:1 C6:3|A5:3 F#5:2 A5:1|E5:2 F#5:1 E5:2 C#5:1|D5:2 C#5:1 B4:3|"
    C = "B4:1 D5:1 G5:1 B5:3|A5:1 F#5:1 D5:1 A5:3|C#5:1 E5:1 A5:1 C#6:2 B5:1|B5:3 G5:3|E5:1 G5:1 C6:1 B5:2 G5:1|D5:3 B4:3|F#5:2 E5:1 D5:2 E5:1|F#5:6|"
    ca, cb, cc = "Em|D|A|Em|Em|G|A|Bm|", "C|D|Em|G|C|D|A|Bm|", "G|D|A|Em|C|G|D|D|"
    g = song("forest", 6, 228, ca + ca + cb + cc + ca + cb, A + A2 + B + C + A + B, "wood", 400, 1.25)
    c = Stem(g, 4001)
    c.ost("harp", -21, 1, 48, 48, 84, 6, "0 2 3 4 3 2", .5, 1.); c.pad("violas", -26, 9, 48, 55, 72, 3, .45); c.pad("celli", -25, 9, 48, 43, 60, 2, .45)
    c.mel("flute", -19, 1, 24, 0, .65); c.mel("violin", -19.5, 25, 32, 0, .6); c.mel("oboe", -20, 33, 40, 0, .6); c.mel("flute", -19, 41, 48, 0, .7)
    c.mel("celesta", -26, 25, 32, 12, .4); c.drum("frame", -25, 9, 48, "X..o.o", 1., 0, .5); c.pad("choir_f:oo", -26, 25, 48, 62, 78, 3, .45)
    c.bass("basses", -24, 17, 48, "x - - 5 - -", .5, 1, 1)
    calm = c.mix(target=-19)
    b = Stem(g, 4002)
    b.ost("spicc_hi", -23, 1, 48, 62, 81, 4, "0 1 2 3 2 1", .7, 1., .55, (0, 3)); b.ost("spicc_lo", -21.5, 1, 48, 43, 62, 3, "0 . 1 0 2 1", .8, 1., .55, (0, 3))
    b.bass("basses", -22, 1, 48, "x - x 5 - x", .75, 1, 1, .7); b.mel("violins", -19, 1, 32, 0, .85); b.mel("flute", -21, 9, 32, 12, .75)
    b.mel("horns", -20, 17, 24, -12, .8); b.mel("horns", -20, 33, 48, -12, .85); b.mel("violins", -20, 33, 48, 0, .85); b.mel("flute", -22, 41, 48, 12, .75)
    b.pad("trombones", -25, 17, 48, 43, 62, 3, .6); b.pad("choir_f:ah", -24, 25, 48, 62, 81, 3, .65); b.ost("lute", -23, 1, 48, 50, 74, 4, "0+1 . 2 1+3 . 2", .7, 1.)
    b.drum("frame", -21, 1, 48, "X.xx.x", 1., 0, .8); b.drum("taiko", -21, 1, 48, "X..x.x", 1., 0, .75); b.drum("tek", -25, 9, 48, "..x.xx", 1., 0, .6)
    b.drum("shaker", -30, 1, 48, "xooxoo", 1., 0, .6); b.hits("cymbal", -26, [1, 17, 25, 33, 41], vel=.6); b.rise(-27, [17, 25, 41, 1], .6)
    b.timp(-22, 17, 48, "X..x..", 1., .7)
    return {"music_forest_calm": calm, "music_forest_battle": b.mix(target=-17)}, g


# ------------------------------------------------------------------ volcanic fortress, F sharp phrygian, forge ostinato
def volcano():
    A = "F#4:1.5 G4:.5 F#4:2|C#5:1.5 B4:.5 A4:1 F#4:1|G4:1.5 B4:.5 D5:2|C#5:1 A4:1 F#4:2|F#5:1.5 G5:.5 F#5:1 C#5:1|A5:2 F#5:2|G5:1 F#5:1 D5:1 B4:1|E5:2 G5:1 E5:1|"
    B = "F#4:2 C#5:2|D5:1.5 C#5:.5 A4:2|B4:1 D5:1 F#5:2|F5:2 C#5:2|A4:2 C#5:1 F#5:1|F#5:1.5 D5:.5 A4:2|G5:1 F#5:1 D5:1 B4:1|C#5:3 r:1|"
    C = "D5:3 C#5:.5 B4:.5|B4:2 G4:1 B4:1|C#5:3 A4:1|F#4:4|D5:2 F#5:2|G5:2 D5:1 B4:1|C#5:2 F5:2|G#5:2 F5:1 C#5:1|"
    D = "F#5:2 A5:1 F#5:1|E5:1 G#5:1 B5:2|A5:2 F#5:1 C#5:1|F#5:3 r:1|D5:1 F#5:1 A5:2|G#5:1 E5:1 B4:2|G5:1 F#5:1 D5:1 B4:1|C#5:2 F5:1 G#5:1|"
    ca = "F#m|F#m|G/F#|F#m|F#m|F#m|G|Em|"
    g = song("volcano", 4, 126, ca + "F#m|D|Bm|C#|F#m|D|G|C#|Bm|G|F#m|F#m|Bm|G|C#|C#|" + ca + "D|E|F#m|F#m|D|E|G|C#", A + B + C + A + D, "cave", 500, 1.0, -1.0)
    c = Stem(g, 5001)
    c.bass("basses", -21, 1, 40, "x - - - - - x x", .6, .5, 1); c.pad("choir_m:oh", -23, 1, 40, 42, 59, 3, .55); c.pad("tremolo", -27, 9, 40, 57, 76, 3, .4)
    c.mel("horns", -20, 1, 16, -24, .5); c.mel("cello", -20, 17, 24, -12, .65); c.mel("trombones", -21, 25, 40, -24, .45)
    c.drum("odaiko", -21, 1, 40, "X.....x.", .5, 0, .6); c.drum("taiko", -25, 9, 40, "..x...o.x.....o.", .25, 0, .4); c.drum("anvil", -31, 1, 40, "....x...", .5, 0, .4, 2, 1)
    c.hits("tamtam", -27, [1, 17, 33], vel=.45); c.ost("spicc_lo", -25, 17, 40, 42, 59, 3, "0 . 0 1 . 0 2 .", .45, .5)
    calm = c.mix(target=-19)
    b = Stem(g, 5002)
    b.ost("spicc_lo", -20, 1, 40, 38, 57, 3, "0 0 0 1 0 0 1 0 0 0 2 0 1 0 1 0", .9, .25, .6, (0, 3, 6, 10, 12)); b.bass("basses", -21, 1, 40, "x . x x . x x .", .9, .5, 1, .8)
    b.ost("spicc_hi", -24, 9, 40, 61, 80, 4, "0 . 1 2 . 1 3 .", .75, .5, .5); b.mel("trombones", -19, 1, 8, -24, .9); b.mel("horns", -19, 1, 24, -12, .95)
    b.mel("trombones", -20, 9, 40, -12, .85); b.mel("trumpets", -20, 25, 40, 0, .85); b.pad("trombones", -23, 9, 40, 38, 57, 3, .8)
    b.ost("chant_m:oh", -21, 1, 40, 42, 59, 3, "0+1+2 . . 0+1+2 . . 0+1+2 0+1+2", .85, .5, .7); b.pad("choir_f:ah", -23, 17, 40, 61, 80, 3, .75)
    b.mel("violins", -21, 17, 24, 0, .85); b.mel("violins", -21, 33, 40, 0, .9)
    b.drum("taiko", -18.5, 1, 40, "X..xX.x.X.xxX.x.", .25, 0, .9); b.drum("odaiko", -20, 1, 40, "X..X..X.", .5, 0, .9); b.drum("anvil", -25, 1, 40, "..x...x.", .5, 0, .7)
    b.drum("snare", -26, 17, 40, "..x...x...x.x.xx", .25, 0, .6); b.hits("cymbal", -24, [1, 9, 17, 25, 33], vel=.75); b.rise(-25, [1, 9, 17, 25, 33], .7); b.hits("tamtam", -26, [1, 25], vel=.7)
    return {"music_volcano_calm": calm, "music_volcano_battle": b.mix(target=-17)}, g


# ------------------------------------------------------------------ ancient temple, A phrygian dominant, 7/8
def temple():
    A = "A4:3 Bb4:2 C#5:2|E5:2 C#5:1 Bb4:2 A4:2|D5:3 F5:2 D5:2|C#5:3 E5:4|E5:3 F5:1 E5:1 D5:1 C#5:1|D5:3 Bb4:2 G4:2|Bb4:3 D5:2 F5:2|E5:1 D5:1 C#5:1 Bb4:2 A4:2|"
    B = "A5:3 F5:2 D5:2|D5:1 F5:1 E5:1 D5:4|G5:3 Bb5:2 G5:2|A5:3 E5:2 C#5:2|F5:3 D5:2 Bb4:2|G4:1 Bb4:1 D5:1 G5:4|F5:2 E5:1 D5:2 Bb4:2|C#5:3 A4:4|"
    ca, cb = "A|A|Bb/A|A|A|Gm|Bb|A|", "Dm|Dm|Gm|A|Bb|Gm|Bb|A|"
    g = song("temple", 7, 200, ca + cb + ca + cb + "A5|Bb/A|Gm|A", A + B + A + B + "A4:7|Bb4:3 D5:4|D5:3 Bb4:2 G4:2|C#5:3 E5:4", "temple", 600)
    c = Stem(g, 6001)
    c.ost("lute", -20, 1, 36, 45, 69, 5, "0 2 3 1 2 1 3 0 3 2 4 2 3 1", .6, 1.); c.pad("choir_m:oo", -24, 1, 36, 45, 61, 2, .5); c.pad("celli", -25, 9, 36, 45, 62, 2, .45)
    c.mel("duduk", -18.5, 1, 16, 0, .65); c.mel("flute", -20, 17, 24, 0, .6); c.mel("duduk", -18.5, 25, 36, -12, .7)
    c.drum("doum", -23, 5, 36, "X......", 1., 0, .6); c.drum("tek", -28, 5, 36, "...o.o.", 1., 0, .5); c.drum("frame", -25, 9, 36, "X..o.o'", 1., 0, .5)
    c.bass("basses", -23, 1, 36, "x - - - - - -", .5, 1, 1); c.hits("tamtam", -29, [1, 17, 33], vel=.35); c.hits("celesta", -29, range(3, 37, 4), 93, .4, 5.)
    calm = c.mix(target=-19)
    b = Stem(g, 6002)
    b.ost("spicc_lo", -20.5, 1, 36, 45, 62, 3, "0 0 1 0 2 0 1", .85, 1., .55, (0, 3, 5)); b.ost("lute", -22, 1, 36, 57, 76, 4, "0 1 2 3 2 1 2", .75, 1.)
    b.bass("basses", -22, 1, 36, "x . x x . x .", .8, 1, 1, .8); b.mel("violins", -19.5, 1, 16, 0, .85); b.mel("violins", -23, 9, 36, -12, .8); b.mel("oboe", -21, 1, 16, 0, .85)
    b.mel("horns", -20, 9, 36, -12, .85); b.mel("trumpets", -21, 25, 36, 0, .75); b.mel("violins", -20, 17, 36, 0, .85); b.pad("trombones", -24, 9, 36, 41, 60, 3, .7)
    b.ost("chant_m:ah", -21.5, 9, 36, 45, 62, 3, "0+1+2 . . 0+1+2 . 0+1+2 .", .8, 1., .7); b.pad("choir_f:ah", -23, 25, 36, 61, 79, 3, .7)
    b.drum("doum", -20, 1, 36, "X..X.x.", 1., 0, .9); b.drum("tek", -23, 1, 36, ".xx.x.xx'x.x.x", .5, 0, .7); b.drum("taiko", -20, 1, 36, "X..x.x.", 1., 0, .85)
    b.drum("shaker", -30, 1, 36, "xoxxoxo", 1., 0, .6); b.hits("cymbal", -25, [1, 9, 17, 25, 33], vel=.6); b.rise(-26, [1, 9, 17, 25], .6, 4); b.hits("tamtam", -26, [1, 33], vel=.6)
    return {"music_temple_calm": calm, "music_temple_battle": b.mix(target=-17)}, g


# ------------------------------------------------------------------ frozen citadel, B minor, glacial waltz
def citadel():
    A = "F#5:2 B5:1|D5:2 B4:1|A5:1.5 F#5:.5 D5:1|E5:3|G5:2 E5:1|B5:2 G5:1|C#5:1 F#5:1 B5:1|A#5:3|"
    ca = "Bm|G|D|A|Em|G|F#sus4|F#|"
    g = song("citadel", 3, 88, ca + "G|A|Bm|D|Em|Bm/D|C|F#|" + ca + "Em|Bm|G|D|Em|G|C|F#|Bm|G|Em|F#",
             A + "D5:1 G5:1 B5:1|C#6:2 A5:1|B5:1.5 A5:.5 F#5:1|A5:3|G5:1 F#5:1 E5:1|F#5:2 D5:1|E5:1 G5:1 C6:1|A#5:2 F#5:1|" + A +
             "B5:2 G5:1|F#5:3|D5:1 B4:1 G5:1|F#5:2 A5:1|G5:1 B5:1 E6:1|D6:2 B5:1|C6:1.5 B5:.5 G5:1|F#5:1 A#5:1 C#6:1|D6:2 B5:1|G5:1 B5:1 D5:1|E5:1 G5:1 B5:1|A#5:1 F#5:1 C#5:1", "ice", 700, 1.1, 1.5)
    c = Stem(g, 7001)
    c.pad("glass", -23, 1, 36, 62, 80, 3, .5); c.ost("celesta", -23, 1, 36, 71, 95, 5, "0 2 4 1 3 2", .4, .5); c.mel("celesta", -20, 1, 8, 12, .6)
    c.mel("violin", -20, 9, 16, 0, .55); c.mel("flute", -20, 17, 24, 0, .55); c.mel("violins", -21, 25, 36, 0, .5); c.pad("choir_f:oo", -23, 9, 36, 60, 78, 3, .5)
    c.pad("celli", -25, 1, 36, 43, 62, 2, .4); c.bass("basses", -24, 9, 36, "x - -", .45, 1, 1); c.ost("harp", -24, 17, 36, 47, 83, 6, "0 1 2 3 4 5", .5, .5)
    c.hits("tamtam", -30, [1, 25], vel=.3); c.hits("tubular", -28, [9, 25], 71, .35)
    calm = c.mix(target=-19)
    b = Stem(g, 7002)
    b.ost("spicc_hi", -22.5, 1, 36, 59, 81, 5, "0 1 2 3 4 3 2 3 4 3 2 1", .75, .25, .6, (0, 4, 8)); b.ost("spicc_lo", -21.5, 1, 36, 43, 62, 3, "0 0 1 0 2 1", .85, .5, .55, (0, 3))
    b.bass("basses", -22, 1, 36, "x - x", .8, 1, 1); b.mel("horns", -19, 1, 36, -12, .85); b.mel("violins", -20, 9, 36, 0, .85); b.mel("trumpets", -21, 25, 36, 0, .7)
    b.pad("choir_f:ah", -21, 1, 36, 62, 81, 3, .75); b.pad("choir_m:ah", -23, 9, 36, 47, 64, 3, .7); b.pad("trombones", -24, 9, 36, 42, 60, 3, .7)
    b.ost("celesta", -26, 1, 36, 74, 98, 5, "0 2 4 1 3 2", .6, .5); b.timp(-20, 1, 36, "X..x.x", .5, .85); b.drum("taiko", -20.5, 1, 36, "X..xX.X.xx..", .25, 0, .8)
    b.drum("snare", -27, 17, 36, "x..xx.x.xxxx", .25, 0, .5); b.hits("cymbal", -24, [1, 9, 17, 25, 33], vel=.7); b.rise(-26, [1, 9, 17, 25], .7); b.hits("tubular", -26, [1, 9, 17, 25, 33], 71, .6)
    return {"music_citadel_calm": calm, "music_citadel_battle": b.mix(target=-17)}, g


# ------------------------------------------------------------------ stings (one shot, the last bars stay free for the tail)
def sting(name, bpb, bpm, ch, mel, room, seed, fn, target, secs):
    g = song(name, bpb, bpm, ch, mel, room, seed)
    s = Stem(g, seed + 1)
    fn(s)
    x = s.mix(target=target)
    e = np.abs(x).max(0)
    end = min(g.n, int(secs * SR), int(np.nonzero(e > db(-52))[0][-1] + .1 * SR))
    x = x[:, :end] * env(end, [(0, 1), (max(.1, end / SR - 2.4), 1), (end / SR, 0)])
    k = int(.004 * SR)
    x[:, :k] *= np.linspace(0, 1, k)
    return {name: x}, g


def victory():
    def f(s):
        s.mel("trumpets", -18, 1, 3, 0, .9); s.mel("trumpets", -21, 1, 3, 0, .8, harm=True); s.mel("horns", -19, 1, 3, -12, .9); s.pad("trombones", -21, 1, 3, 45, 64, 3, .85)
        s.pad("violins", -22, 1, 3, 66, 86, 3, .8); s.pad("celli", -23, 1, 3, 43, 60, 2, .8); s.pad("choir_f:ah", -21, 2, 3, 62, 81, 3, .8); s.bass("basses", -21, 1, 3, "x - x -", .8, 1, 1)
        s.timp(-19, 1, 2, "X.xxX.xx", .5, .9); s.timp(-20, 3, 3, "X.......", .5, 1); s.hits("cymbal", -22, [1, 3], vel=.8); s.rise(-25, [3], .7, 3); s.hits("tubular", -24, [3], 74, .7)
        s.drum("snare", -24, 1, 2, "X..xx.x.xxxxxxxx", .25, 0, .7)
    return sting("sting_victory", 4, 104, "D|G|D|D|D", "D5:.75 D5:.25 F#5:1 A5:1 F#5:.5 A5:.5|B5:1.5 A5:.5 G5:1 C#6:1|D6:4|r:4|r:4", "hall", 800, f, -16, 8.0)


def defeat():
    def f(s):
        s.mel("cello", -18, 1, 3, -12, .8); s.mel("horns", -20, 1, 3, -12, .55); s.pad("trombones", -22, 1, 3, 36, 58, 3, .6); s.pad("choir_m:oh", -21, 1, 3, 43, 60, 3, .6)
        s.pad("violas", -23, 1, 3, 55, 72, 3, .5); s.bass("basses", -21, 1, 3, "x - - -", .7, 1, 1); s.drum("odaiko", -20, 1, 3, "X...x...", .5, 0, .8)
        s.hits("tamtam", -23, [1], vel=.7); s.hits("tubular", -23, [1, 3], 60, .7)
    return sting("sting_defeat", 4, 72, "Cm|Fm|Cm|Cm|Cm", "G4:1.5 Eb4:.5 D4:1 C4:1|Ab4:1 F4:1 Db4:1 B3:1|C4:4|r:4|r:4", "crypt", 810, f, -17, 10.5)


def story():
    def f(s):
        for i, m in enumerate([43, 50, 55, 58, 62, 67, 70, 74, 79, 82, 86]):
            s.note("harp", -19, i * .16, 1, m, .5 + .03 * i)
        s.pad("choir_f:oo", -21, 1, 3, 60, 77, 3, .6); s.pad("violins", -23, 1, 3, 67, 84, 3, .45); s.pad("celli", -23, 1, 3, 43, 62, 2, .5); s.mel("flute", -20, 1, 3, 0, .6)
        s.hits("celesta", -23, [1, 2, 3], 91, .5, 2.); s.hits("tubular", -25, [1], 67, .5); s.bass("basses", -23, 1, 3, "x - - -", .5, 1, 1); s.rise(-29, [2], .4, 2)
    return sting("sting_story", 4, 84, "Gm|Eb|Gm|Gm|Gm", "D5:2 G5:1.5 A5:.5|Bb5:2 G5:2|D5:4|r:4|r:4", "hall", 820, f, -18, 9.0)


TRACKS = dict(menu=menu, map=cmap, royal=royal, crypt=crypt, forest=forest, volcano=volcano, temple=temple, citadel=citadel,
              victory=victory, defeat=defeat, story=story)
