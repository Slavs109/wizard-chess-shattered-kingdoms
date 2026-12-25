"""Original tileable PBR textures (periodic numpy noise). Usage: python3 textures.py [id ...]"""
import os, sys, numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree
from PIL import Image
N = 512
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../../assets/textures')
Y, X = np.mgrid[0:N, 0:N] / N
c3 = lambda *c: np.array(c, float)

def norm(a): return (a - a.min()) / (np.ptp(a) + 1e-9)
def eq(a):
    """rank-equalise to a uniform 0..1 distribution"""
    r = np.empty(a.size); r[np.argsort(a, axis=None)] = np.linspace(0, 1, a.size); return r.reshape(a.shape)
def noise(seed, lo=2, beta=2.0, hi=256, ax=1.0, ay=1.0, uniform=False):
    """periodic spectral noise. ax/ay > 1 stretch the grain along that axis"""
    g = np.random.default_rng(seed)
    f = np.fft.fft2(g.standard_normal((N, N)))
    k = np.fft.fftfreq(N) * N
    kx, ky = np.meshgrid(k, k)
    r = np.sqrt((kx * ax) ** 2 + (ky * ay) ** 2)
    amp = np.where((r >= lo) & (r <= hi), np.maximum(r, 1e-6) ** (-.9 * beta - .5), 0)
    a = np.fft.ifft2(f * amp).real
    a = (a - a.mean()) / a.std()
    return eq(a) if uniform else np.clip(a / 5 + .5, 0, 1)
def warp(img, dx, dy):
    return map_coordinates(img, [(Y + dy) * N, (X + dx) * N], order=1, mode='grid-wrap')
def worley(n, seed, wx=0, wy=0, jitter=1.0, sx=1, sy=1):
    """periodic Voronoi: F1, F2, id, delta to seed, seeds. sx, sy integer cell densities"""
    g = np.random.default_rng(seed)
    nx, ny = n * sx, n * sy
    iy, ix = np.mgrid[0:ny, 0:nx]
    p = np.stack([(ix + .5 + (g.random((ny, nx)) - .5) * jitter) / nx, (iy + .5 + (g.random((ny, nx)) - .5) * jitter) / ny], -1).reshape(-1, 2) % 1
    S = np.array([nx, ny], float) / n
    q = np.stack([(X + wx) % 1, (Y + wy) % 1], -1).reshape(-1, 2)
    box = S
    d, i = cKDTree(p * S, boxsize=box).query(np.minimum(q, 1 - 1e-9) * S, k=2, workers=2)
    dl = q - p[i[:, 0]]; dl -= np.round(dl)
    return d[:, 0].reshape(N, N) * n, d[:, 1].reshape(N, N) * n, i[:, 0].reshape(N, N), dl.reshape(N, N, 2) * S * n, len(p)
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t):
    if np.ndim(t) == 2: t = t[..., None]
    return a * (1 - t) + b * t
def ramp(t, *stops):
    ps = [s[0] for s in stops]; return np.stack([np.interp(t, ps, [s[1][k] for s in stops]) for k in range(3)], -1)
def blur(a, s): return gaussian_filter(a, s, mode='wrap')
def ridge(seed, lo, w, beta=2.2, wa=.05):
    a = warp(noise(seed, lo, beta), (noise(seed + 1, 3, 2.4) - .5) * wa * 4, (noise(seed + 2, 3, 2.4) - .5) * wa * 4)
    b = np.abs(a - .5)
    g = np.hypot(np.roll(a, -1, 1) - np.roll(a, 1, 1), np.roll(a, -1, 0) - np.roll(a, 1, 0)) / 2 + 1e-5
    return np.exp(-(b / blur(g, 6) / w) ** 2)  # constant pixel width
def save(name, col, h, rough, metal=0., strength=4., ao=1., emit=None):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength * 8
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength * 8
    n = np.stack([-dx, dy, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    occ = np.ones_like(h)
    for s, w in ((3, 6), (10, 4), (28, 2)): occ *= np.clip(1 - np.clip(blur(h, s) - h, 0, 1) * w * ao, .25, 1)
    full = lambda v: np.broadcast_to(v, h.shape)
    Q = dict(albedo=2, normal=3, orm=6, emit=4)  # light quantisation keeps the PNG sources small; invisible after ETC2/ASTC
    w = lambda suf, a: Image.fromarray((np.round(np.clip(a, 0, 1) * 255 / Q[suf]) * Q[suf]).clip(0, 255).astype('uint8')).save(f'{OUT}/{name}_{suf}.png', optimize=True)
    w('albedo', col * (.55 + .45 * occ[..., None])); w('normal', n * .5 + .5); w('orm', np.stack([occ, full(rough), full(metal)], -1))
    if emit is not None: w('emit', np.repeat(emit[..., None], 3, -1))
    print(name, flush=True)

def vein(seed, f, w):
    """long diagonal veins: iso-lines of a periodic plane wave bent by noise"""
    p = f * (X + Y * (1 if seed % 20 else -1)) + (noise(seed, 1, 2.6) - .5) * 4.5 * f ** .5 + (noise(seed + 1, 5, 2.0) - .5) * .9
    a = np.abs((p % 1) - .5); g = np.hypot(np.gradient(p, axis=0), np.gradient(p, axis=1)); g[0], g[-1], g[:, 0], g[:, -1] = g[1], g[-2], g[:, 1], g[:, -2]
    m = np.abs(np.sin(np.pi * (np.floor(p) % f) * .37 + seed)) * .6 + .4
    return np.exp(-(a / (g + 2e-3) / w) ** 2) * m * ss(.18, .55, noise(seed + 2, 3, 2.2, uniform=True))
def marble():
    cloud = blur(noise(1, 2, 2.6, uniform=True), 2); fine = noise(2, 20, 1.2)
    mask = noise(5, 2, 2.6, uniform=True)
    v1 = vein(10, 3, 2.6); v2 = vein(20, 7, 1.2); v3 = vein(30, 12, .8)
    halo = blur(v1, 9)
    col = ramp(cloud, (0, c3(.72, .71, .71)), (.35, c3(.88, .87, .85)), (1, c3(.955, .94, .915)))
    col = mix(col, c3(.60, .58, .56), np.clip(halo * 1.4, 0, 1) * .6)
    g = mix(np.full((N, N, 3), c3(.40, .39, .39)), c3(.66, .50, .27), ss(.3, .7, noise(6, 2, 2.4, uniform=True)))
    col = mix(col, g, v1 * .85 * ss(.15, .5, mask)); col = mix(col, g * .95, v2 * .6 * ss(.35, .7, mask)); col = mix(col, c3(.6, .58, .55), v3 * .4)
    col *= .97 + .06 * fine[..., None]
    h = .5 + .02 * fine - .03 * v1 - .02 * v2 + .05 * cloud
    save('marble', col, h, .24 + .14 * cloud + .10 * v1 + .05 * fine, 0, 1.6)
def flakes(seed, n, rip=9, tilt=.5):
    w = (noise(seed, 3, 2.6) - .5) * .10; w2 = (noise(seed + 1, 3, 2.6) - .5) * .10
    f1, f2, i, d, m = worley(n, seed, w, w2)
    g = np.random.default_rng(seed); t = (g.random((m, 2)) - .5) * 2 * tilt; o = (g.random((m, 2)) - .5) * 1.6
    pl = (d * t[i]).sum(-1); r = np.hypot(d[..., 0] - o[i][..., 0], d[..., 1] - o[i][..., 1])
    scoop = r * r * .22
    rp = np.sin(r * rip * 2 + g.random(m)[i] * 6) * .012 * ss(.1, 1, r)
    return pl + scoop + rp, f2 - f1, i, m, r
def obsidian():
    h, e, i, m, r = flakes(40, 5); h2, e2, i2, m2, _ = flakes(44, 13, 5, .4)
    H = h * .5 + h2 * .07
    lum = np.random.default_rng(3).random(m)[i]; sm = noise(4, 3, 2.4, uniform=True)
    v = vein(50, 3, 1.4) * ss(.35, .7, noise(9, 2, 2.4, uniform=True))
    col = ramp(.5 * lum + .5 * sm, (0, c3(.028, .026, .036)), (.6, c3(.058, .052, .074)), (1, c3(.10, .088, .125)))
    edge = np.exp(-(e / .035) ** 2)
    col = mix(col, c3(.20, .18, .25), edge * .55); col = mix(col, c3(.36, .17, .58), v * .7 + blur(v, 5) * .5)
    save('obsidian', col, H, .10 + .12 * sm + .22 * edge + .1 * lum, 0, 2.0, .35)
def granite():
    col = np.full((N, N, 3), c3(.52, .50, .49)); wx = (noise(60, 20, 1.5) - .5) * .03; wy = (noise(61, 20, 1.5) - .5) * .03
    pal = [c3(.62, .60, .58), c3(.45, .44, .44), c3(.70, .66, .62), c3(.30, .29, .30), c3(.58, .50, .46), c3(.54, .53, .53)]
    H = np.zeros((N, N))
    for n, a in ((48, 1.), (90, .6)):
        f1, f2, i, d, m = worley(n, 60 + n, wx, wy); g = np.random.default_rng(n)
        k = g.integers(0, 6, m)[i]; t = g.random(m)[i]
        col = mix(col, np.array(pal)[k], a * (t > (.25 if a == 1 else .6)) * 1.); H += (t - .5) * a
    big = noise(66, 2, 2.4, uniform=True)
    col *= (.80 + .32 * big)[..., None]; pits = ss(.68, .8, noise(67, 24, 1.3))
    col *= 1 - .35 * pits[..., None]
    h = .5 + blur(H, 1) * .05 + .12 * noise(68, 5, 2.0) - .10 * pits
    save('granite', col, h, .62 + .2 * big + .1 * blur(H, 1), 0, 2.4)
def sandstone():
    wy = (noise(70, 2, 2.8) - .5) * .14; yy = (Y + wy)
    s = sum(a * np.sin(2 * np.pi * (f * yy) + p) for f, a, p in ((3, 1, 0), (7, .7, 2), (13, .5, 1), (29, .35, 4), (47, .2, 3)))
    s = norm(s); gr = noise(71, 60, .4); big = noise(72, 2, 2.4, uniform=True); pit = ss(.74, .9, noise(73, 20, 1.2, ax=.5))
    col = ramp(s, (0, c3(.55, .38, .24)), (.45, c3(.72, .55, .36)), (.8, c3(.82, .66, .46)), (1, c3(.88, .75, .56)))
    col *= (.82 + .2 * big + .16 * (gr - .5) * 2)[..., None]; col *= 1 - .3 * pit[..., None]
    save('sandstone', col, .5 + .13 * blur(s, 1) + .06 * gr + .12 * noise(74, 4, 2.2) - .13 * pit, .82 + .1 * gr, 0, 2.6)
def crystal():
    h, e, i, m, r = flakes(80, 4, 0, .9); h2, e2, i2, m2, r2 = flakes(84, 9, 0, .7)
    g = np.random.default_rng(1); l = g.random(m)[i]; l2 = g.random(m2)[i2]
    t = np.clip(.45 * l + .3 * l2 + .35 * norm(h), 0, 1)
    col = ramp(t, (0, c3(.10, .30, .52)), (.4, c3(.24, .56, .78)), (.75, c3(.52, .80, .93)), (1, c3(.86, .96, 1.)))
    ed = np.exp(-(e / .03) ** 2); ed2 = np.exp(-(e2 / .035) ** 2); mil = noise(86, 3, 2.4, uniform=True)
    col = mix(col, c3(.93, .98, 1), ed * .75 + ed2 * .22); col = mix(col, c3(.62, .60, .92), ss(.6, 1, mil) * .35)
    save('crystal', col, h * .5 + h2 * .12, .07 + .10 * mil + .15 * ed, 0, 1.6, .3)
def dents(seed, n):
    f1, f2, i, d, m = worley(n, seed, (noise(seed, 6, 2) - .5) * .05, (noise(seed + 3, 6, 2) - .5) * .05); return f1 * f1, i, m
def scratches(seed): return np.maximum(ss(.70, .85, noise(seed, 8, .9, ax=.06, ay=1)), ss(.72, .86, noise(seed + 1, 8, .9, ax=1, ay=.07)))
def bronze():
    d, i, m = dents(90, 15); big = noise(91, 2, 2.3, uniform=True); f = noise(92, 16, 1.5); sc = scratches(93)
    pat = ss(.55, 1.05, noise(94, 5, 1.7, uniform=True) * .7 + .3 * noise(95, 18, 1.2, uniform=True) + .15 * d) * .8
    col = ramp(big * .5 + f * .5, (0, c3(.42, .24, .11)), (.5, c3(.62, .39, .18)), (1, c3(.78, .54, .28)))
    col = mix(col, c3(.88, .66, .38), sc * .4); col = mix(col, ramp(f, (0, c3(.13, .28, .24)), (1, c3(.30, .50, .42))), pat * .75)
    save('bronze', col, .5 + d * .10 + .05 * f - .02 * sc + .03 * pat, .32 + .14 * f + .38 * pat, 1 - .75 * pat, 1.8, .6)
def steel():
    d, i, m = dents(100, 11); big = noise(101, 4, 1.8, uniform=True); br = noise(102, 10, .7, ax=.05); sc = scratches(103)
    col = ramp(.5 * big + .5 * br, (0, c3(.42, .44, .47)), (.5, c3(.58, .60, .63)), (1, c3(.74, .76, .78)))
    col = mix(col, c3(.86, .87, .88), sc * .5); ru = ss(.78, 1, big) * noise(105, 12, 1.2); col = mix(col, c3(.32, .24, .19), ru * .8)
    save('steel', col, .5 + d * .07 + .02 * br - .03 * sc, .28 + .18 * br + .10 * big + .3 * ru, 1 - .6 * ru, 1.7, .6)
def gold():
    d, i, m = dents(110, 17); big = noise(111, 2, 2.3, uniform=True); f = noise(112, 20, 1.3); sc = scratches(113)
    col = ramp(big * .6 + f * .4, (0, c3(.80, .53, .16)), (.5, c3(.95, .71, .28)), (1, c3(1., .84, .46)))
    gr = ss(.5, .95, d) * .35 + ss(.75, 1, noise(115, 5, 2, uniform=True)) * .3; col = mix(col, c3(.36, .20, .07), gr * .7); col = mix(col, c3(1, .92, .66), sc * .4)
    save('gold', col, .5 - d * .09 + .02 * f - .02 * sc, .22 + .12 * f + .25 * gr, 1., 1.7, .6)
def cracks(seed, n, w, wa=.10):
    a = (noise(seed, 5, 2.2) - .5) * wa * 2; b = (noise(seed + 1, 5, 2.2) - .5) * wa * 2
    f1, f2, i, d, m = worley(n, seed, a, b); e = f2 - f1
    return np.exp(-(e / w) ** 2), e, i, m
def magic():
    c, e, i, m = cracks(120, 4, .055, .05); c2, e2, _, _ = cracks(124, 11, .06); k = noise(126, 2, 2.3, uniform=True)
    c2 = c2 * ss(.75, 1., k); g = noise(127, 6, 1.8); t = np.random.default_rng(2).random(m)[i]
    col = ramp(g * .7 + t * .3, (0, c3(.06, .07, .10)), (1, c3(.22, .22, .29)))
    pulse = .35 + .65 * ss(.2, .8, k); em = np.clip(c * pulse + c2 * .55 + blur(c * pulse, 7) * .38, 0, 1)
    col = mix(col, c3(.55, .85, 1.), np.clip(c * pulse + c2 * .5, 0, 1) * .8)
    save('magic', col, .4 + .10 * g + .12 * t + .22 * ss(0, .35, e) - .06 * c2, .52 + .2 * g - .2 * c, 0, 2.4, .8, em)
def bone():
    big = noise(130, 2, 2.4, uniform=True); po = ss(.72, .84, noise(131, 34, .8, ay=.45)) * ss(.45, .9, noise(136, 3, 2, uniform=True)); gr = noise(132, 8, 1.4, ay=.12)
    cr = ridge(133, 5, 1.1, 2.2, .06) * ss(.5, .8, noise(137, 3, 2, uniform=True))
    col = ramp(.55 * big + .45 * gr, (0, c3(.62, .51, .36)), (.4, c3(.80, .71, .55)), (1, c3(.93, .88, .76)))
    col *= 1 - (.45 * po + .55 * cr)[..., None].clip(0, .8)
    save('bone', col, .5 + .07 * gr + .10 * noise(135, 4, 2.4) - .10 * po - .10 * cr, .50 + .15 * gr + .2 * po, 0, 2.4)
def cloth():
    k = 40; u = X * k + (noise(140, 4, 2) - .5) * .8; v = Y * k + (noise(141, 4, 2) - .5) * .8
    iu, iv = np.floor(u), np.floor(v); over = ((iu + iv) % 2 == 0)
    fu, fv = u - iu, v - iv; H = np.where(over, np.sqrt(np.clip(1 - (2 * fu - 1) ** 2, 0, 1)) * (1 - .45 * (2 * fv - 1) ** 2), np.sqrt(np.clip(1 - (2 * fv - 1) ** 2, 0, 1)) * (1 - .45 * (2 * fu - 1) ** 2))
    fib = np.where(over, noise(142, 40, .4, ax=1, ay=.2), noise(143, 40, .4, ax=.2, ay=1)); big = noise(144, 2, 2.4, uniform=True)
    col = ramp(.45 * H + .35 * fib + .2 * big, (0, c3(.34, .33, .31)), (1, c3(.86, .84, .80)))   # neutral so it can be tinted
    save('cloth', col, .3 + .22 * blur(H, .7) + .08 * fib + .15 * big, .86 + .08 * fib, 0, 1.5, .5)
def wood():
    wx = (noise(150, 1, 2.6, ay=.35) - .5) * .085
    kx, ky = .72, .30; dx = (X - kx + .5) % 1 - .5; dy = (Y - ky + .5) % 1 - .5; kn = np.exp(-((dx / .05) ** 2 + (dy / .09) ** 2)); push = .055 * np.sin(np.clip(dx / .16, -1, 1) * np.pi) * np.exp(-(dy / .13) ** 2)
    r = (X + wx - push) * 13; f = r - np.floor(r); ring = ss(0, .75, f) * (1 - ss(.86, 1, f)); fib = noise(151, 8, 1.0, ax=.3, ay=5); big = noise(152, 2, 2.4, uniform=True, ay=.3)
    t = .32 * (1 - ring) + .53 * fib + .15 * big
    col = ramp(t, (0, c3(.21, .11, .055)), (.45, c3(.40, .235, .12)), (1, c3(.62, .41, .23))); col = mix(col, c3(.15, .075, .035), np.clip(kn * 1.1, 0, 1) * .8)
    por = ss(.70, .80, noise(153, 12, .7, ax=.2, ay=2.5)); col *= 1 - .4 * por[..., None]
    save('wood', col, .5 + .05 * (1 - ring) + .06 * fib - .08 * por - .06 * kn, .46 + .2 * fib + .12 * ring, 0, 2.2)
def blocks(rows, cols, off, gap, seed, wob=.012):
    u = X + (noise(seed, 6, 2.2) - .5) * wob * 2; v = (Y + (noise(seed + 1, 6, 2.2) - .5) * wob * 2) % 1
    r = np.floor(v * rows).astype(int) % rows; uu = (u + (r % 2) * off / cols) % 1; c = np.floor(uu * cols).astype(int) % cols
    fu, fv = uu * cols % 1, v * rows % 1; ex = np.minimum(fu, 1 - fu) / cols; ey = np.minimum(fv, 1 - fv) / rows
    rad = .018; qx = np.clip(rad + gap - ex, 0, None); qy = np.clip(rad + gap - ey, 0, None)
    d = rad - np.hypot(qx, qy); return np.minimum(d, np.minimum(ex, ey) - gap), r * cols + c, rows * cols, fu - .5, fv - .5
def masonry(name, rows, cols, off, gap, pal, seed, rough, mossy, bump=1.):
    d, i, m, fu, fv = blocks(rows, cols, off, gap, seed); g = np.random.default_rng(seed)
    t, a, b = g.random(m)[i], (g.random(m)[i] - .5), (g.random(m)[i] - .5)
    chip = noise(seed + 4, 8, 1.9); d = d - np.clip(chip - .85, 0, 1) * .10
    body = ss(-.002, .016, d); big = noise(seed + 5, 2, 2.4, uniform=True); f = noise(seed + 6, 24, 1.0); med = noise(seed + 7, 6, 1.9)
    col = ramp(.55 * t + .25 * med + .2 * f, *pal); mort = pal[0][1] * .42
    col = mix(mort * (.8 + .4 * f[..., None]), col, body); rim = np.exp(-((d - .012) / .006) ** 2); col = mix(col, col * 1.28, rim * .6)
    cr = ridge(seed + 9, 4, .9, 2.4, .02) * ss(.55, .8, noise(seed + 8, 3, 2, uniform=True)) * body; col *= 1 - .55 * cr[..., None]
    mo = ss(.62, .9, big) * (1 - body * .55) * mossy; col = mix(col, c3(.19, .25, .10) * (.7 + .6 * f[..., None]), mo)
    h = .25 + .32 * body * (.85 + .15 * t) + (.10 * a * fu + .10 * b * fv) * body + .10 * med + .04 * f - .08 * cr
    save(name, col, h, rough + .15 * f + .15 * (1 - body), 0, 2.4 * bump, .8)
def stonebrick(): masonry('stonebrick', 6, 3, .5, .004, ((0, c3(.30, .285, .27)), (.5, c3(.47, .445, .415)), (1, c3(.63, .60, .55))), 160, .72, .8)
def floor_tiles(): masonry('floor_tiles', 3, 3, .5, .003, ((0, c3(.38, .36, .34)), (.5, c3(.54, .52, .49)), (1, c3(.68, .66, .61))), 180, .48, .3, .7)
def lava_rock():
    c, e, i, m = cracks(200, 4, .06, .06); c2, e2, i2, m2 = cracks(204, 14, .10, .09); k = noise(206, 2, 2.3, uniform=True); g = noise(207, 5, 1.7); pit = ss(.62, .75, noise(208, 26, 1.0)); t = np.random.default_rng(5).random(m)[i]
    heat = ss(.25, .75, k); col = ramp(.6 * g + .4 * t, (0, c3(.055, .045, .045)), (1, c3(.22, .18, .17))); col *= 1 - .5 * pit[..., None]
    em = np.clip(c * heat + c2 * .5 * ss(.8, 1., k) + blur(c * heat, 6) * .4, 0, 1); col = mix(col, c3(1, .42, .10), np.clip(em * 1.1, 0, 1))
    save('lava_rock', col, .3 + .28 * g + .10 * t + .20 * ss(0, .4, e) + .07 * ss(0, .4, e2) - .08 * pit, .85 - .3 * em, 0, 3.0, 1, em)
def ice():
    c, e, i, m = cracks(210, 4, .022, .12); r1 = ridge(214, 5, 1.2, 2.4, .02); k = noise(215, 2, 2.5, uniform=True); fr = noise(216, 14, 1.4); t = np.random.default_rng(5).random(m)[i]
    fros = ss(.6, 1.05, noise(217, 4, 1.8, uniform=True) * .8 + fr * .3) * .8
    col = ramp(.45 * k + .2 * t + .35 * fr, (0, c3(.30, .50, .66)), (.5, c3(.50, .71, .84)), (1, c3(.78, .90, .96))); col = mix(col, c3(.92, .97, 1), np.clip(c * .8 + blur(c, 5) * .7 + r1 * .35 + fros * .75, 0, 1))
    save('ice', col, .5 + .05 * k + .05 * t + .06 * fros * fr - .05 * c, .10 + .5 * fros + .2 * c, 0, 2.0, .5)
def moss():
    f1, f2, i, d, m = worley(22, 220, (noise(220, 8, 2) - .5) * .08, (noise(221, 8, 2) - .5) * .08); f = noise(222, 40, .3); big = noise(223, 2, 2.3, uniform=True); med = noise(224, 8, 1.8)
    cl = np.clip(1 - f1, 0, 1); t = .4 * cl + .3 * f + .3 * med
    col = ramp(t, (.1, c3(.06, .09, .03)), (.5, c3(.20, .29, .08)), (.9, c3(.43, .52, .17))); col = mix(col, col * c3(1.35, 1.0, .55), ss(.55, .95, big) * .6)
    save('moss', col, .3 + .2 * cl + .16 * f + .25 * med, .92, 0, 2.6, .8)
def earth():
    big = noise(230, 2, 2.2, uniform=True); f = noise(231, 24, .9); med = noise(232, 6, 1.8)
    f1, f2, i, d, m = worley(20, 233, (noise(234, 16, 2) - .5) * .03, (noise(235, 16, 2) - .5) * .03); g = np.random.default_rng(4); rad = np.where(g.random(m) > .62, .18 + .25 * g.random(m), 0)[i]; st = ss(0, .16, rad - f1) * (rad > 0); t = g.random(m)[i]
    col = ramp(.4 * big + .35 * med + .25 * f, (0, c3(.17, .11, .07)), (.5, c3(.31, .215, .14)), (1, c3(.46, .35, .24))); col = mix(col, ramp(t, (0, c3(.30, .27, .24)), (1, c3(.55, .50, .44))) * (.8 + .4 * f[..., None]), st)
    save('earth', col, .3 + .14 * f + .2 * med + .16 * st, .9 - .15 * st, 0, 2.6, .9)
def leather():
    f1, f2, i, d, m = worley(38, 240, (noise(240, 6, 2) - .5) * .06, (noise(241, 6, 2) - .5) * .06); e = ss(-.15, .4, f2 - f1); big = noise(242, 2, 2.4, uniform=True); cr = ridge(243, 3, 1.6, 2.4, .03) * ss(.4, .8, noise(249, 3, 2, uniform=True)); f = noise(244, 40, .5)
    col = ramp(.5 * big + .3 * e + .2 * f, (0, c3(.16, .085, .045)), (.5, c3(.31, .18, .10)), (1, c3(.47, .30, .18))); col *= (.80 + .20 * e)[..., None] * (1 - .35 * cr[..., None])
    save('leather', col, .4 + .09 * e + .10 * noise(245, 4, 2.2) - .08 * cr + .02 * f, .55 + .15 * f + .12 * big - .1 * e, 0, 2.2)

# ---- carved ornament sheets used by the environment kit ------------------------------------------
def _canvas(draw):
    from PIL import ImageDraw
    im = Image.new('L', (N * 4, N * 4), 0); draw(ImageDraw.Draw(im)); return np.asarray(im.resize((N, N), Image.LANCZOS)) / 255.
def _carve(m, r=3.): return .5 * blur(m, 1.) + .5 * blur(m, r)
def _stone(m, h, seed, lo, hi):
    f = noise(seed, 16, 1.3); big = noise(seed + 1, 3, 2.2, uniform=True); wear = ss(.6, .9, noise(seed + 2, 6, 1.8, uniform=True))
    h = h * (1 - .45 * wear) + .05 * f; col = mix(np.array(lo), np.array(hi), np.clip(.25 + .45 * blur(m, 1.5) + .2 * f + .15 * big, 0, 1)); return col, h, .55 + .15 * f + .1 * (1 - m)
def trim():
    """8 horizontal bands of 64 px, each tiling in u: 0 key, 1 leaf dart, 2 guilloche, 3 runes, 4 rope and beads, 5 triangles, 6-7 vine scroll"""
    U = N * 4; B = U // 8; g = np.random.default_rng(8)
    def d(D):
        W = 255
        for b in range(7):
            for e in (0, 1): y = b * B + (8 if e == 0 else B - 24) if b < 6 else (6 * B + 8 if e == 0 else 8 * B - 24); D.rectangle([0, y, U, y + 16], fill=200)
        w = B; P = w * 2 // 2
        for k in range(8):   # greek key
            x = k * B; q = [(0, 200), (0, 56), (200, 56), (200, 160), (96, 160), (96, 112)]; D.line([(x + 28 + a, bb) for a, bb in q], fill=W, width=26, joint='curve'); D.line([(x + 28, 200), (x - 28, 200)], fill=W, width=26)
        for k in range(8):   # leaf and dart
            x = k * B + B // 2; y = B; D.polygon([(x + 96 * np.sin(t) * (np.cos(t / 2) ** .6 if abs(t) < 3.1 else 0), y + 130 - 92 * np.cos(t)) for t in np.linspace(-3.1, 3.1, 40)], fill=W)
            D.line([(x, y + 60), (x, y + 210)], fill=70, width=12); X2 = x + B // 2
            for o in (0, -U): D.polygon([(X2 + o, y + 215), (X2 + o - 22, y + 60), (X2 + o, y + 40), (X2 + o + 22, y + 60)], fill=200)
        for k in range(-1, 9):   # guilloche
            x = k * B + B // 2; y = 2 * B + B // 2; D.ellipse([x - 116, y - 84, x + 116, y + 84], outline=W, width=30); D.ellipse([x - 28, y - 28, x + 28, y + 28], fill=W)
        for k in range(12):   # runes, invented glyphs
            x = 85 + k * U / 12; y = 3 * B; D.line([(x, y + 48), (x, y + 208)], fill=W, width=24)
            for _ in range(int(g.integers(1, 4))):
                a, c = g.choice([48, 88, 128, 168, 208], 2, replace=False); s_ = g.choice([-1, 1]); D.line([(x, y + int(a)), (x + 52 * s_, y + int(c))], fill=W, width=22)
        for k in range(-1, 33):   # rope
            x = k * U / 32; y = 4 * B; D.line([(x, y + 118), (x + 60, y + 42)], fill=W, width=40)
            if k % 2 == 0: D.ellipse([x + 20, y + 146, x + 88, y + 214], fill=W)
        for k in range(8):   # triangles
            x = k * B; y = 5 * B; D.polygon([(x + 16, y + 208), (x + 240, y + 208), (x + 128, y + 52)], fill=W); D.ellipse([x + 98, y + 134, x + 158, y + 194], fill=60)
            for o in (0, U): D.ellipse([x - 30 + o, y + 58, x + 30 + o, y + 118], fill=W)
        cy = 7 * B; t = np.linspace(0, U, 600); D.line([(a, cy + 110 * np.sin(a / U * 8 * np.pi)) for a in t], fill=W, width=26)
        for k in range(8):   # vine scrolls and leaves
            x = (k + .5) * U / 8; s_ = 1 if k % 2 == 0 else -1; yy = cy + 110 * s_
            for o in (-U, 0, U):
                D.line([(x + o + (110 - 20 * a) * np.cos(a * 1.3 + 1.57) * .9, yy - s_ * 105 + s_ * (110 - 20 * a) * np.sin(a * 1.3 + 1.57)) for a in np.linspace(0, 4.8, 40)], fill=W, width=22)
                D.ellipse([x + o - 26, yy - s_ * 105 - 26, x + o + 26, yy - s_ * 105 + 26], fill=W)
                for a in (-1, 1): D.polygon([(x + o + a * 60, yy), (x + o + a * 120, yy + s_ * 70), (x + o + a * 40, yy + s_ * 96), (x + o + a * 20, yy + s_ * 20)], fill=W)
    m = _canvas(d); col, h, r = _stone(m, _carve(m) * .5, 300, (.42, .40, .37), (.82, .79, .73)); save('trim', col, h, r, 0, 2.6, 1.0)
def relief():
    """2x2 carved panels: rosette, crowned shield, skull, star eye"""
    H = N * 2; T = 2 * np.pi
    def d(D):
        W = 255
        for cx, cy in ((0, 0), (1, 0), (0, 1), (1, 1)):
            x, y = cx * H, cy * H; D.rectangle([x + 40, y + 40, x + H - 40, y + H - 40], outline=210, width=34); D.rectangle([x + 100, y + 100, x + H - 100, y + H - 100], outline=150, width=14)
            for a in (0, 1):
                for b in (0, 1): q, w = x + (150 if a == 0 else H - 150), y + (150 if b == 0 else H - 150); D.ellipse([q - 34, w - 34, q + 34, w + 34], fill=W)
        c = H // 2
        for n, r0, r1, wd, f in ((12, 150, 370, 70, 170), (8, 70, 270, 84, 255)):
            for k in range(n):
                a = T * k / n; p = lambda r, o: (c + r * np.cos(a) - o * np.sin(a), c + r * np.sin(a) + o * np.cos(a)); D.polygon([p(r0, 0), p((r0 + r1) * .5, wd), p(r1 * .92, wd * .7), p(r1, 0), p(r1 * .92, -wd * .7), p((r0 + r1) * .5, -wd)], fill=f, outline=20); D.line([p(r0, 0), p(r1 * .85, 0)], fill=60, width=10)
        D.ellipse([c - 84, c - 84, c + 84, c + 84], fill=W); D.ellipse([c - 44, c - 44, c + 44, c + 44], fill=110)
        x = H + c   # shield and crown
        D.polygon([(x - 210, 440), (x + 210, 440), (x + 200, 640), (x + 110, 790), (x, 860), (x - 110, 790), (x - 200, 640)], fill=170, outline=255, width=30); D.polygon([(x - 34, 500), (x + 34, 500), (x + 34, 580), (x + 120, 580), (x + 120, 645), (x + 34, 645), (x + 34, 790), (x, 815), (x - 34, 790), (x - 34, 645), (x - 120, 645), (x - 120, 580), (x - 34, 580)], fill=W)
        D.polygon([(x - 190, 390), (x - 225, 200), (x - 110, 290), (x, 150), (x + 110, 290), (x + 225, 200), (x + 190, 390)], fill=W)
        for o, yy in ((-225, 195), (0, 145), (225, 195)): D.ellipse([x + o - 34, yy - 34, x + o + 34, yy + 34], fill=W)
        y = H + c   # skull
        D.ellipse([c - 250, y - 320, c + 250, y + 130], fill=215); D.polygon([(c - 160, y + 60), (c + 160, y + 60), (c + 130, y + 280), (c - 130, y + 280)], fill=215)
        for s_ in (-1, 1): D.ellipse([c + s_ * 110 - 74, y - 120, c + s_ * 110 + 74, y + 40], fill=20); D.line([(c + s_ * 190, y - 175), (c + s_ * 40, y - 120)], fill=255, width=34)
        D.polygon([(c, y + 30), (c - 40, y + 115), (c + 40, y + 115)], fill=20)
        for k in range(-3, 4): D.line([(c + k * 38, y + 170), (c + k * 36, y + 285)], fill=40, width=12)
        for k in range(16):   # star eye
            a = T * k / 16; r1 = 390 if k % 2 == 0 else 300; p = lambda r, o: (x + r * np.cos(a) - o * np.sin(a), y + r * np.sin(a) + o * np.cos(a)); D.polygon([p(200, 40), p(r1, 0), p(200, -40)], fill=230)
        D.ellipse([x - 205, y - 205, x + 205, y + 205], outline=255, width=30); D.polygon([(x + 160 * np.cos(t), y + 90 * np.sin(t) * abs(np.sin(t)) ** .3) for t in np.linspace(0, T, 60)], fill=200); D.ellipse([x - 70, y - 70, x + 70, y + 70], fill=255); D.ellipse([x - 30, y - 30, x + 30, y + 30], fill=40)
    m = _canvas(d); rnd = _carve(m, 4) * .6 + .25 * blur(m, 9); col, h, r = _stone(m, rnd, 310, (.40, .385, .36), (.80, .77, .71)); save('relief', col, h, r, 0, 2.8, 1.0)
def glass():
    """gothic leaded window: albedo doubles as the emission colour"""
    g = np.random.default_rng(12); f1, f2, i, dl, m = worley(9, 320, 0, 0, .75); u = np.abs(X - .5) * 2; v = Y
    pal = np.array([(.95, .62, .18), (.16, .34, .80), (.72, .12, .14), (.30, .62, .86), (.96, .84, .50), (.24, .48, .40)])
    k = g.integers(0, 6, m)[i]; col = pal[k] * (.7 + .5 * g.random(m)[i][..., None]); rr = np.hypot((X - .5) * 1, (Y - .30) * 1.9)
    for lo, hi, a, b in ((0, .11, 4, 4), (.11, .20, 0, 0), (.20, .235, 4, 4)):
        s_ = (rr >= lo) & (rr < hi); sec = (np.floor((np.arctan2(Y - .30, X - .5) / (2 * np.pi) + .5) * 12) % 2).astype(int); col[s_] = np.where(sec[..., None] == 0, pal[a], pal[2 if lo else b])[s_]
    lead = np.exp(-((f2 - f1) / .07) ** 2) * (rr > .235); lead = np.maximum(lead, sum(np.exp(-((rr - q) / .008) ** 2) for q in (.11, .20, .235)))
    bars = np.maximum(np.exp(-((X - .5) / .010) ** 2) * (rr > .235), sum(np.exp(-((v - q) / .008) ** 2) for q in (.62, .82))); lead = np.clip(np.maximum(lead, bars), 0, 1)
    col = col * (.75 + .5 * noise(321, 3, 1.8, uniform=True))[..., None]; col = mix(col, c3(.03, .03, .035), lead); save('glass', col, .4 + .2 * lead + .03 * noise(322, 8, 1.6), .15 + .5 * lead, 0, 1.6, .2)
def water():
    h = .55 * noise(330, 3, 2.8) + .45 * np.sqrt((noise(331, 5, 2.8) - .5) ** 2 + .004); save('water', ramp(norm(h), (0, c3(.05, .16, .20)), (1, c3(.25, .45, .50))), h, .08, 0, 2.2, 0)
def snow():
    b = noise(340, 3, 2.3); f = noise(341, 30, .7); m = noise(342, 8, 1.8); t = np.clip(.5 * b + .3 * m + .3 * f, 0, 1); save('snow', ramp(t, (.2, c3(.74, .82, .92)), (.6, c3(.92, .95, .98)), (1, c3(1, 1, 1))), .3 + .3 * b + .16 * m + .05 * f, .75 + .15 * f, 0, 2.0, .3)
def bark():
    r = 1 - np.abs(noise(350, 7, 1.7, ax=.45, ay=2.2) - .5) * 5; r = np.clip(r, 0, 1); f = noise(351, 12, 1.1, ax=.6, ay=2); b = noise(352, 3, 2.2, uniform=True); mo = ss(.6, .95, b)
    col = ramp(.6 * (1 - r) + .4 * f, (0, c3(.10, .075, .055)), (.5, c3(.27, .20, .15)), (1, c3(.46, .37, .28))); col = mix(col, c3(.20, .26, .09) * (.6 + .8 * f[..., None]), mo * .7); save('bark', col, .35 + .35 * (1 - r) + .1 * f, .9, 0, 3.0, 1)
def fx():
    """smooth grey noise for the effect shaders and a soft particle dot"""
    n = norm(.7 * noise(400, 3, 2.3) + .3 * noise(401, 9, 2.0)); E = os.path.join(OUT, '../env'); os.makedirs(E, exist_ok=True); Image.fromarray((n * 255).astype('uint8')).convert('RGB').resize((256, 256), Image.LANCZOS).save(E + '/noise.png', optimize=True)
    yy, xx = np.mgrid[0:64, 0:64] / 31.5 - 1; d = np.clip(1 - np.hypot(xx, yy), 0, 1) ** 1.6; Image.fromarray(np.dstack([np.full((64, 64, 3), 255), d * 255]).astype('uint8')).save(E + '/dot.png', optimize=True)
    t = np.clip((1 - np.abs(yy) - np.abs(xx) ** .7 * .9 - .1) * 6, 0, 1); Image.fromarray(np.dstack([np.repeat((200 + 55 * (np.abs(xx) > .06))[..., None], 3, -1), t * 255]).astype('uint8')).save(E + '/leaf.png', optimize=True); print('fx')
ALL = 'marble obsidian granite sandstone crystal bronze steel gold magic bone cloth wood stonebrick floor_tiles lava_rock ice moss earth leather trim relief glass water snow bark'.split()
def sheet(path, ids):
    """lit 2x2 tiled previews"""
    S = 340; cols = 5; W = Image.new('RGB', (S * cols, S * -(-len(ids) // cols)))
    L = c3(-.45, .55, .7); L /= np.linalg.norm(L); H = L + c3(0, 0, 1); H /= np.linalg.norm(H)
    for k, n in enumerate(ids):
        rd = lambda s: np.tile(np.asarray(Image.open(f'{OUT}/{n}_{s}.png').convert('RGB')) / 255., (2, 2, 1))
        a, nn, o = rd('albedo') ** 2.2, rd('normal') * 2 - 1, rd('orm'); dif = np.clip(nn @ L, 0, 1)[..., None]
        p = 4 / (o[..., 1] ** 2 + .02); sp = (np.clip(nn @ H, 0, 1) ** p * (p + 8) / 30)[..., None]; F = .04 * (1 - o[..., 2:]) + a * o[..., 2:]
        c = a * (1 - .7 * o[..., 2:]) * (dif * 1.0 + .35 * o[..., :1]) + F * sp * .8
        if os.path.exists(f'{OUT}/{n}_emit.png'): c = c + rd('emit') * (c3(1, .35, .06) if n == 'lava_rock' else c3(.2, .7, 1))
        im = Image.fromarray((np.clip(c, 0, 1) ** (1 / 2.2) * 255).astype('uint8')).resize((S - 4, S - 4), Image.LANCZOS); W.paste(im, (k % cols * S, k // cols * S))
    W.save(path, quality=88)
if __name__ == '__main__':
    ids = sys.argv[1:] or ALL; os.makedirs(OUT, exist_ok=True)
    for n in ids: globals()[n]()
    if not sys.argv[1:]: fx()
    ids = [i for i in ids if i != 'fx']
    if ids: sheet('/tmp/tex.jpg', ids)
