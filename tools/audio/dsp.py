"""DSP core: circular (loop safe) processing, reverb, oscillators, modal and formant synthesis.
Everything is original synthesis. No samples are used anywhere."""
import numpy as np
from numba import njit
from scipy import fft as sfft
from scipy.ndimage import maximum_filter1d, minimum_filter1d, uniform_filter1d
from scipy.signal import butter, sosfilt, lfilter, resample_poly

SR = 44100
TAU = 2 * np.pi


# ---------- helpers ----------
def db(x):
    return 10 ** (x / 20.0)


def circ(fn, x, pre=1.0):
    """Run a causal filter on a loop so its state is already settled at sample 0."""
    n = x.shape[-1]
    p = min(int(pre * SR), n)
    return fn(np.concatenate([x[..., -p:], x], -1))[..., p:]


def filt(x, kind, f, order=2, loop=False):
    sos = butter(order, np.clip(np.asarray(f) / (SR / 2), 1e-5, 0.98), kind, output="sos")
    g = lambda y: sosfilt(sos, y, axis=-1)
    return circ(g, x) if loop else g(x)


def peak_eq(x, f, gain_db, q=1.0, loop=False):
    a = 10 ** (gain_db / 40)
    w = TAU * f / SR
    al = np.sin(w) / (2 * q)
    b = np.array([1 + al * a, -2 * np.cos(w), 1 - al * a])
    c = np.array([1 + al / a, -2 * np.cos(w), 1 - al / a])
    g = lambda y: lfilter(b / c[0], c / c[0], y, axis=-1)
    return circ(g, x) if loop else g(x)


def shelf(x, f, gain_db, high=True, loop=False):
    lo = filt(x, "low", f, 1, loop)
    hi = x - lo
    return lo + hi * db(gain_db) if high else lo * db(gain_db) + hi


def formants(x, table, loop=False):
    """Parallel resonators. table: (freq, bandwidth, gain_db)."""
    out = np.zeros_like(x)
    for i, (f, bw, g) in enumerate(table):
        r = np.exp(-np.pi * bw / SR)
        th = TAU * f / SR
        a = [1, -2 * r * np.cos(th), r * r]
        b = np.array([1, 0, -1]) * (1 - r)
        h = lambda y: lfilter(b, a, y, axis=-1)
        out += (circ(h, x) if loop else h(x)) * db(g) * (1 if i % 2 == 0 else -1)
    return out


def conv_circ(x, ir):
    n = x.shape[-1]
    ir = np.pad(ir, ((0, 0), (0, max(0, n - ir.shape[-1]))))[:, :n]
    return sfft.irfft(sfft.rfft(x, axis=-1, workers=2) * sfft.rfft(ir, axis=-1, workers=2), n, axis=-1, workers=2)


def conv(x, ir):
    """Linear convolution, 1D."""
    n = len(x) + len(ir) - 1
    m = sfft.next_fast_len(n)
    return sfft.irfft(sfft.rfft(x, m) * sfft.rfft(ir, m), m)[:n]


def reverb_ir(seed, t60=2.4, bright=0.5, pre=0.02, size=1.0, tail=None):
    """Stereo room from shaped noise: sparse early reflections, then a diffuse tail in which each
    octave band has its own decay time (high bands die sooner, as in air and stone)."""
    rng = np.random.default_rng(seed)
    n = int((tail or t60 * 1.15) * SR)
    t = np.arange(n) / SR
    out = np.zeros((2, n))
    edges = [40, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
    rel = [1.05, 1.15, 1.1, 1.0, 0.9, 0.68 + .25 * bright, 0.42 + .35 * bright, 0.22 + .3 * bright]
    lev = [0.7, 0.9, 1, 1, .85, .6 + .3 * bright, .3 + .4 * bright, .12 + .3 * bright]
    spec = sfft.rfft(rng.standard_normal((2, n)), axis=-1)
    fr = sfft.rfftfreq(n, 1 / SR)
    for i in range(8):
        lo, hi = edges[i], edges[i + 1]
        w = np.clip(np.interp(np.log2(np.maximum(fr, 1)), np.log2([lo * .75, lo * 1.25, hi * .75, hi * 1.25]), [0, 1, 1, 0]), 0, 1)
        band = sfft.irfft(spec * w, n, axis=-1)
        out += band * lev[i] * np.exp(-6.91 * t / (t60 * rel[i]))
    build = 1 - np.exp(-t / (0.025 * size))
    out *= build
    late = np.sqrt((out ** 2).sum(-1, keepdims=True).mean())
    out /= late
    for ch in range(2):
        for _ in range(14):
            d = int((0.006 + 0.07 * size * rng.random() ** 1.3) * SR)
            if d < n - 40:
                k = np.hanning(9 + int(18 * rng.random()))
                out[ch, d:d + len(k)] += rng.choice([-1, 1]) * k / k.sum() ** .8 * 0.22 * np.exp(-d / SR / .06)
    out = np.pad(out, ((0, 0), (int(pre * SR), 0)))
    out = filt(out, "high", 90, 1)
    fade = np.minimum(1, (out.shape[1] - np.arange(out.shape[1])) / (0.2 * SR))
    out *= fade
    return out / np.sqrt((out ** 2).sum(-1).mean())


def body_ir(seed, lo=180, hi=6500, modes=70, q=22, direct=0.35):
    """Instrument body: dense wooden modes. Vibrato through these peaks gives real string shimmer."""
    rng = np.random.default_rng(seed)
    n = int(0.09 * SR)
    t = np.arange(n) / SR
    out = np.zeros((2, n))
    f = np.geomspace(lo, hi, modes) * np.exp(rng.normal(0, .035, modes))
    for k in range(modes):
        g = (f[k] / 800.0) ** -0.12 * rng.uniform(.4, 1.3) * rng.choice([-1, 1])
        for ch in range(2):
            ff = f[k] * (1 + rng.normal(0, .004))
            out[ch] += g * np.sin(TAU * ff * t + rng.uniform(-.4, .4)) * np.exp(-np.pi * ff / q * t)
    out /= np.sqrt((out ** 2).sum(-1).mean())
    out[:, 0] += direct * 3
    return out


# ---------- loudness and mastering ----------
def kweight(x):
    b1, a1 = [1.53090959966, -2.65116903469, 1.16916686] , [1, -1.66363794728, 0.71238064688]
    b2, a2 = [1, -2, 1], [1, -1.98916967210, 0.98919903]
    return lfilter(b2, a2, lfilter(b1, a1, x, axis=-1), axis=-1)


def blocks(x, win=0.4, hop=0.1):
    x = np.atleast_2d(x)
    w, h = int(win * SR), int(hop * SR)
    if x.shape[1] < w + h:
        x = np.pad(x, ((0, 0), (0, w + h - x.shape[1])))
    c = np.cumsum(np.pad((kweight(x) ** 2).sum(0), (1, 0)))
    s = np.arange(0, x.shape[1] - w + 1, h)
    return (c[s + w] - c[s]) / w


def lufs(x):
    p = blocks(x)
    l = -0.691 + 10 * np.log10(p + 1e-15)
    g = p[l > -70]
    if not len(g):
        return -99.0
    th = -0.691 + 10 * np.log10(g.mean()) - 10
    return -0.691 + 10 * np.log10(p[(l > -70) & (l > th)].mean())


def momentary(x):
    """Loudest 400 ms, for short effects."""
    return -0.691 + 10 * np.log10(blocks(x, .4, .02).max() + 1e-15)


def true_peak(x):
    return 20 * np.log10(np.abs(resample_poly(np.atleast_2d(x), 4, 1, axis=-1)).max() + 1e-12)


def limiter(x, ceil_db=-2.0, look=0.004, rel=0.08, loop=True):
    mode = "wrap" if loop else "nearest"
    x = np.atleast_2d(x)
    pk = np.abs(x).max(0)
    g = np.minimum(1, db(ceil_db) / np.maximum(pk, 1e-9))
    w = int(look * SR) | 1
    g = minimum_filter1d(g, 2 * w + 1, mode=mode)
    slow = minimum_filter1d(g, int(rel * SR) | 1, mode=mode)
    slow = uniform_filter1d(slow, int(rel * SR) | 1, mode=mode)
    g = np.minimum(uniform_filter1d(g, w, mode=mode), slow)
    return x * g


def glue(x, thresh_db=-20, ratio=2.0, win=0.12, loop=True):
    mode = "wrap" if loop else "nearest"
    p = uniform_filter1d((x ** 2).mean(0), int(win * SR), mode=mode)
    l = 10 * np.log10(np.maximum(p, 1e-12))
    g = -np.maximum(0, l - thresh_db) * (1 - 1 / ratio)
    g = uniform_filter1d(g, int(win * SR), mode=mode)
    return x * db(g)


# ---------- oscillators ----------
@njit(cache=True, fastmath=True)
def _blep(p, d):
    if p < d:
        t = p / d
        return t + t - t * t - 1
    if p > 1 - d:
        t = (p - 1) / d
        return t * t + t + t + 1
    return 0.0


@njit(cache=True, fastmath=True)
def ensemble(seed, players, f0, hold, tot, att, rel, vel, det, vibc, vibr, cut0, cut1, noise, src, scoop, hum, width, pan, swell):
    """A section of independent players: own tuning, drift, vibrato, timing and seat.
    src 0 bowed/brass saw, 1 glottal pulse (sung), 2 reed. Low-pass follows loudness."""
    np.random.seed(seed)
    out = np.zeros((2, tot))
    amp = vel / np.sqrt(players)
    for p in range(players):
        dly = int(np.random.random() * hum * SR)
        a = max(att * (0.75 + 0.5 * np.random.random()), 0.002)
        ka = 1 - np.exp(-1 / (a * 0.45 * SR))
        kr = 1 - np.exp(-1 / (rel * (0.8 + .4 * np.random.random()) * 0.3 * SR))
        cents = np.random.normal() * det
        vr = vibr * (0.88 + 0.24 * np.random.random())
        vd = vibc * (0.6 + 0.8 * np.random.random())
        vo = 0.12 + 0.35 * np.random.random()
        vp = np.random.random() * TAU
        ph = np.random.random()
        drift = 0.0
        flut = 0.0
        e1 = e = 0.0
        l1 = l2 = l3 = 0.0
        pos = pan + width * ((p + 0.5) / players * 2 - 1) if players > 1 else pan
        pos = min(max(pos, -1.0), 1.0)
        gl = np.cos((pos + 1) * np.pi / 4)
        gr = np.sin((pos + 1) * np.pi / 4)
        inc = f0 / SR
        kc = 0.1
        sh = 1.0
        for i in range(dly, tot):
            j = i - dly
            tgt = 1.0 if j < hold else 0.0
            k = ka if j < hold else kr
            e1 += (tgt - e1) * k
            e += (e1 - e) * k
            if j & 31 == 0:
                t = j / SR
                drift += -drift * 0.004 + np.random.normal() * 0.22
                flut += -flut * 0.05 + np.random.normal() * 0.02
                v = vd * min(1.0, max(0.0, (t - vo) / 0.35))
                c = cents + drift + v * np.sin(vp + TAU * vr * t) - scoop * np.exp(-t / 0.045)
                inc = f0 * 2 ** (c / 1200) / SR
                sh = 1 + swell * np.sin(np.pi * min(1.0, j / max(hold, 1))) + flut
                fc = min(cut0 + cut1 * e * e * vel * sh, 15000.0)
                kc = 1 - np.exp(-TAU * fc / SR)
            ph += inc
            if ph >= 1:
                ph -= 1
            if src == 0:
                s = 2 * ph - 1 - _blep(ph, inc)
            elif src == 1:
                # rounded glottal flow derivative with breath gated by the open phase
                o = 0.62
                s = np.sin(np.pi * ph / o) * (1 - 1.6 * ph / o) * 1.4 if ph < o else -0.9 * np.exp(-(ph - o) * 14)
            else:
                q = ph + 0.38
                if q >= 1:
                    q -= 1
                s = (2 * ph - 1 - _blep(ph, inc)) - 0.85 * (2 * q - 1 - _blep(q, inc))
            nz = np.random.random() * 2 - 1
            s += nz * noise * (1.0 if src != 1 else (0.4 + ph))
            l1 += (s - l1) * kc
            l2 += (l1 - l2) * kc
            y = l2 * e * sh * amp
            out[0, i] += y * gl
            out[1, i] += y * gr
    return out


@njit(cache=True, fastmath=True)
def line(seed, st, en, fr, ve, n, glide, att, rel, vibc, vibr, kind, breath, cut0, cut1):
    """Monophonic legato player. The bow, reed or air never fully stops between joined notes."""
    np.random.seed(seed)
    out = np.zeros(n)
    m = len(st)
    k = -1
    lf = np.log2(fr[0])
    tg = lf
    e = e1 = 0.0
    ph = np.random.random()
    kg = 1 - np.exp(-1 / (glide * SR))
    ka = 1 - np.exp(-1 / (att * .45 * SR))
    kr = 1 - np.exp(-1 / (rel * .35 * SR))
    drift = flut = 0.0
    l1 = l2 = 0.0
    s1 = s2 = 0.0
    age = 0
    inc = fr[0] / SR
    vph = 0.0
    amp = 0.0
    kc = .1
    g = .05
    for i in range(n):
        while k + 1 < m and i >= st[k + 1]:
            k += 1
            nf = np.log2(fr[k])
            if k == 0 or i - en[k - 1] > 0.09 * SR:
                lf = nf - 0.03
            else:
                e1 *= 0.72
            tg = nf
            age = 0
        age += 1
        on = k >= 0 and i < en[k]
        tr = ve[k] if on else 0.0
        kk = ka if on else kr
        e1 += (tr - e1) * kk
        e += (e1 - e) * kk
        lf += (tg - lf) * kg
        if i & 31 == 0:
            t = age / SR
            drift += -drift * .004 + np.random.normal() * .2
            flut += -flut * .04 + np.random.normal() * .018
            dp = min(1.0, max(0.0, (t - .16) / .4))
            vph += TAU * vibr * (1 + .15 * dp) * 32 / SR
            v = np.sin(vph) * dp
            inc = 2 ** (lf + (drift + vibc * v) / 1200) / SR
            amp = 1 + .16 * v * (1 if kind == 1 else .5) + flut
            fc = min(cut0 + cut1 * e * e, 14000.0)
            kc = 1 - np.exp(-TAU * fc / SR)
            g = np.tan(np.pi * min(inc * (1.0 if kind == 1 else 2.0), .4))
        ph += inc
        if ph >= 1:
            ph -= 1
        nz = np.random.random() * 2 - 1
        if kind == 1:  # flute: few soft harmonics that grow with breath, air noise tuned to the bore
            x = TAU * ph
            s = np.sin(x) + (.12 + .45 * e) * np.sin(2 * x + .4) + (.05 + .28 * e * e) * np.sin(3 * x + 1.1) \
                + .13 * e * e * np.sin(4 * x + .2) + .06 * e * e * np.sin(5 * x) + .03 * e * e * np.sin(6 * x)
        elif kind == 0:
            s = 2 * ph - 1 - _blep(ph, inc)
        else:
            q = ph + 0.42
            if q >= 1:
                q -= 1
            s = (2 * ph - 1 - _blep(ph, inc)) - .9 * (2 * q - 1 - _blep(q, inc))
        # resonant noise
        r = .12
        hp = (nz - (2 * r + g) * s1 - s2) / (1 + g * (g + 2 * r))
        bp = g * hp + s1
        s1 = g * hp + bp
        lp = g * bp + s2
        s2 = g * bp + lp
        air = breath * (bp * .8 + nz * .12) * (1 + 2.2 * np.exp(-age / (0.03 * SR)))
        s += air
        l1 += (s - l1) * kc
        l2 += (l1 - l2) * kc
        out[i] = l2 * e * amp
    return out


@njit(cache=True, fastmath=True)
def pluck(seed, f, n, vel, t60, bright, pos):
    """Karplus-Strong string with pick position and fractional tuning."""
    np.random.seed(seed)
    per = SR / f
    damp = .5 - .45 * bright
    L = int(per - damp - .25)
    fr = per - damp - L
    ap = (1 - fr) / (1 + fr)
    buf = np.zeros(L)
    lp = 0.0
    k = .12 + .75 * vel * bright
    for i in range(L):
        lp += ((np.random.random() * 2 - 1) - lp) * k
        buf[i] = lp
    d = max(1, int(L * pos))
    exc = np.zeros(L)
    for i in range(L):
        exc[i] = buf[i] - buf[i - d]
    m = 0.0
    for i in range(L):
        m += exc[i]
    m /= L
    for i in range(L):
        exc[i] -= m
    out = np.zeros(n)
    g = 10 ** (-3 * per / SR / t60)
    x1 = y1 = 0.0
    j = 0
    pr = 0.0
    for i in range(n):
        v = exc[j]
        out[i] = v
        s = g * ((1 - damp) * v + damp * pr)
        pr = v
        y = ap * s + x1 - ap * y1
        x1 = s
        y1 = y
        exc[j] = y
        j += 1
        if j == L:
            j = 0
    return out * vel


@njit(cache=True, fastmath=True)
def modal(n, f, a, d, ph, drop, tdrop):
    """Struck object: decaying modes, with an optional tension pitch drop for skins."""
    out = np.zeros(n)
    for k in range(len(f)):
        if f[k] > 19000 or f[k] < 15:
            continue
        p = ph[k]
        w = TAU * f[k] / SR
        dec = np.exp(-6.91 / (d[k] * SR))
        e = a[k]
        m = min(n, int(d[k] * SR * 1.35))
        q = 1.0
        dq = np.exp(-1 / (tdrop * SR))
        if drop > 0:
            for i in range(m):
                out[i] += e * np.sin(p)
                p += w * (1 + drop * q)
                q *= dq
                e *= dec
        else:
            c, s = np.cos(w) * dec, np.sin(w) * dec
            x, y = e * np.cos(p), e * np.sin(p)
            for i in range(m):
                out[i] += y
                x, y = x * c - y * s, x * s + y * c
    return out


@njit(cache=True, fastmath=True)
def svf_sweep(x, fc, q):
    """Band-pass with a moving centre."""
    s1 = s2 = 0.0
    out = np.empty_like(x)
    r = 1 / q
    for i in range(len(x)):
        g = np.tan(np.pi * min(fc[i] / SR, .45))
        hp = (x[i] - (r + g) * s1 - s2) / (1 + g * (g + r))
        bp = g * hp + s1
        s1 = g * hp + bp
        lp = g * bp + s2
        s2 = g * bp + lp
        out[i] = bp * r
    return out


@njit(cache=True, fastmath=True)
def scatter(out, times, src, offs, lens, which, gains, wrap):
    n = len(out)
    for i in range(len(times)):
        o = offs[which[i]]
        for j in range(lens[which[i]]):
            t = times[i] + j
            if t >= n:
                if not wrap:
                    break
                t %= n
            out[t] += src[o + j] * gains[i]


def noise(rng, n, ch=None):
    return rng.standard_normal(n if ch is None else (ch, n))


def env(n, pts):
    """Piecewise envelope from (seconds, value) with cosine easing."""
    t = np.arange(n) / SR
    xs = np.array([p[0] for p in pts], float)
    ys = np.array([p[1] for p in pts], float)
    i = np.clip(np.searchsorted(xs, t, "right") - 1, 0, len(xs) - 2)
    u = np.clip((t - xs[i]) / np.maximum(xs[i + 1] - xs[i], 1e-9), 0, 1)
    return ys[i] + (ys[i + 1] - ys[i]) * (.5 - .5 * np.cos(np.pi * u))


def expd(n, tau, att=0.0008):
    t = np.arange(n) / SR
    return np.exp(-t / tau) * np.minimum(1, t / att)
