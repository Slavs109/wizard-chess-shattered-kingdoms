"""The six arenas. python3 arenas.py [id ...]"""
import sys
from props import *
TOP = -.36   # ground level under the board
def lim(x, z):
    """highest y that keeps an orbiting camera clear at this spot"""
    if math.hypot(x, z) >= 17: return 99.
    return .10 + .5 * max(0, max(abs(x), abs(z)) - 5.5)
class A(Scene):
    def __init__(s): super().__init__(); s.marks = {}
    def many(s, parts, x=0, y=0, z=0, ry=0., layer='near', k=1.):
        for m, p in parts: s.add(m, (p.sc(k) if k != 1 else p).rot('y', ry).at(x, y, z), layer)
    def mark(s, name, x, y, z, size): s.marks.setdefault(name, []).append((x, y, z, size))
    def save(s, id, **k):
        for n, l in s.marks.items():
            for i, (x, y, z, q) in enumerate(l): o = bpy.data.objects.new(f'{n}_{i}', None); o.location = (x, -z, y); o.scale = (q, q, q); bpy.context.collection.objects.link(o)
        for (layer, m), ps in s.b.items():
            V = join(ps).V; r = np.hypot(V[:, 0], V[:, 2]); q = np.maximum(np.abs(V[:, 0]), np.abs(V[:, 2])); bad = ((q < 5.5) & (V[:, 1] > .001) & (np.hypot(r, V[:, 1]) < 17)) | ((np.hypot(r, V[:, 1]) < 17) & (r < 16.9) & (q >= 5.5) & (V[:, 1] > .75 + .5 * (q - 5.5)))
            if bad.any() and m not in ('beam',): i = np.argmax(bad * V[:, 1]); print('  CLEARANCE', id, layer, m, bad.sum(), V[i].round(2))
        return s.export(f'{ROOT}/assets/models/arenas/{id}.glb', **k)
def polar(r, a): return r * math.sin(a), r * math.cos(a)
def slab_ring(s, mat, r0, r1, n, y, h, gap=.05, seed=0, layer='near', skip=(), jit=.10):
    g = np.random.default_rng(seed)
    for k in range(n):
        if k in skip: continue
        a0, a1 = TAU * k / n + gap / r1, TAU * (k + 1) / n - gap / r1; m = 4; t0, t1 = np.linspace(a0, a1, m), np.linspace(a0, a1, m); pts = [polar(r1, t) for t in t1] + [polar(r0, t) for t in t0[::-1]]; s.add(mat, plate(pts, y + g.uniform(-.02, .02) * min(1, h / .2), h, .035).t(.5 + g.uniform(-jit, jit)), layer)
def dais(s, mat, band_mat, steps, band=0):
    """square stepped platform: steps = [(half width, top y, height)]"""
    for w, y, h in steps: s.add(mat, box(w * 2, .13, w * 2, .035).at(0, y - .13, 0)); s.add(band_mat, box(w * 2 - .12, h - .13, w * 2 - .12, .01, band=band).at(0, y - h, 0))

def royal():
    s = A(); g = np.random.default_rng(1); F = -1.05
    dais(s, 'marble', 'trim', [(5.75, TOP, .25), (6.3, TOP - .23, .25), (6.85, TOP - .46, .25)], 1)
    s.add('marble', ground([6.5, 14, 22, 37], 24, lambda x, z: 0 * x + F - .06).t(.35), 'ground')
    for r0, r1, m, b in ((8.9, 9.02, 'gold', None), (9.02, 9.62, 'trim@gold', 0), (9.62, 9.74, 'gold', None), (14.6, 14.72, 'gold', None), (14.72, 15.5, 'trim@gold', 6), (15.5, 15.62, 'gold', None)): s.add(m, ring(r0, r1, F, .035 if b is None else .02, 64, b), 'inlay')
    for k in range(16):   # star inlay: dark blades with gilded outlines
        a = TAU * k / 16 + TAU / 32; L = 14.35 if k % 2 else 12.9; ls = [(0, .100), (.12, .128), (.28, .135), (.48, .108), (.72, .058)]; bl = lambda e: [polar(9.85 - e + (L - 9.85) * t, a - w - e * .09) for t, w in ls] + [polar(L + e * 2.4, a)] + [polar(9.85 - e + (L - 9.85) * t, a + w + e * .09) for t, w in ls[::-1]]
        s.add('gold', plate(bl(.09), F + .022, .06, .008), 'inlay'); s.add('marble_dark', plate(bl(0), F + .034, .06, .008).t(.5 if k % 2 else .3), 'inlay')
    slab_ring(s, 'marble', 15.5, 18.6, 32, F + .012, .1, .05, 3, 'ground', jit=.12); slab_ring(s, 'marble', 18.65, 24.2, 32, F + .012, .1, .05, 4, 'ground', jit=.12); slab_ring(s, 'marble', 6.6, 9.0, 24, F + .012, .1, .04, 5, 'ground', jit=.09); slab_ring(s, 'marble', 9.5, 12.1, 32, F + .012, .1, .04, 6, 'ground', jit=.09); slab_ring(s, 'marble', 12.14, 14.75, 32, F + .012, .1, .04, 7, 'ground', jit=.09)
    for z0, z1 in ((6.9, 23), (-23, -6.9)):   # carpets
        s.add('cloth@red', box(2.7, .05, abs(z1 - z0), .02).at(0, F + .02, (z0 + z1) / 2), 'inlay')
        for x in (-1.30, .98): s.add('trim@gold', hstrip(x, x + .32, z0, z1, F + .078, 0), 'inlay')
    for w, y in ((5.7, 0),): pass
    B, C = brazier(2.5, .62)
    for x in (-1, 1):
        for z in (-1, 1): X, Z = x * 8.9, z * 8.9; s.many([('gold', B), ('glow', C)], X, F, Z); s.mark('flame', X, F + 2.35, Z, 1.25); s.add('marble', lathe([(.85, 0), (.85, .12), (.78, .16), (.001, .16)], 8).at(X, F, Z))
    shaft, gild = column(12.5, .82); zs = [-21, -14, -7, 0, 7, 14, 21]
    for x in (-1, 1):
        for i, z in enumerate(zs):
            X = x * 18.6; s.add('marble', shaft.at(X, F, z).t(.5 + g.uniform(-.05, .05))); s.add('gold', gild.at(X, F, z)); s.add('trim@gold', lathe([(.86, 0), (.86, .55)], 20, band=0, cap=False).at(X, F + 2.6, z))
            if i % 2 == 0: q = join([banner(1.7, 5.2, i + 3 * x, 8, 10, .6)]).rot('y', -x * math.pi / 2); s.add('cloth@red' if i % 4 == 0 else 'cloth@red', q.at(X - x * 1.02, F + 9.4, z)); s.add('gold', join([sweep([(-1.05, 0, 0), (1.05, 0, 0)], .06, 8), emblem('crown', .85).at(0, -1.7, .16), emblem('blade', .75).at(0, -3.4, .16)]).rot('y', -x * math.pi / 2).at(X - x * 1.02, F + 9.42, z))
            else: b, c = brazier(.6, .32); s.many([('gold', b.at(0, 0, .55)), ('gold', join([sweep([(0, -.3, 0), (0, -.25, .4), (0, .02, .55)], .06, 6), box(.4, .7, .1, .04).at(0, -.6, 0)])), ('glow', c.at(0, 0, .55))], X - x * .78, F + 4.2, z, -x * math.pi / 2); s.mark('flame', X - x * 1.33, F + 4.72, z, .95)
            if i < 6: s.add('marble', arch(5.4, 1.3, .55, 'gothic', 12, .05, .05, i).rot('y', math.pi / 2).at(X, F + 12.5, z + 3.5), 'far'); s.add('trim', box(7, .8, 1.5, .05, band=6).rot('y', math.pi / 2).at(X, F + 17.6, z + 3.5), 'far')
        for i in range(6):   # window bays in the outer wall
            z = zs[i] + 3.5; X = x * 24.5; fr, gl, tr = window(3.4, 11.2, .7, i); s.many([('marble', fr), ('glass', gl), ('gold', tr)], X, F + 2.6, z, -x * math.pi / 2, 'far')
            s.add('beam', beam_((X - x * .4, F + 12, z), (x * 12.5, F + .2, z + 2.5), 2.6, 4.2, 2), 'detail') if x < 0 and i in (1, 2, 3, 4) else None
            s.add('relief@gold', box(1.75, 1.75, .3, .04, cell=1 if i % 2 else 0).rot('y', -x * math.pi / 2).at(X - x * .05, F + .45, z), 'far'); s.add('marble', box(1.2, 16, .8, .1).rot('y', math.pi / 2).at(X, F, zs[i]), 'far')
        s.add('stonebrick', box(1, 19, 50, .05).at(x * 25.2, F, 0).t(.55), 'far'); s.add('trim', box(50, 1.1, 1.0, .06, band=1).rot('y', math.pi / 2).at(x * 24.7, F + 15.4, 0), 'far'); s.add('marble', box(.9, .5, 50, .1).at(x * 24.6, F, 0), 'far')
    kn = knight()
    for x in (-1, 1):
        for z in (-10.6, 0, 10.6): s.many(statue(s, kn, 'marble', 3.5, .85, cell=1), x * 14.9, F, z, -x * math.pi / 2)
    for d in (-1, 1): s.add('stonebrick', box(50, 19, 1, .05).at(0, F, d * 25.2).t(.55), 'far'); s.add('trim', box(50, 1.1, 1.0, .06, band=1).at(0, F + 15.4, d * 24.7), 'far')
    # throne
    for k in range(4): w = 9 - k * 1.3; s.add('marble', box(w, .32, 7 - k * 1.1, .05).at(0, F + k * .32, -20.6 - k * .5)); s.add('trim@gold', box(w - .3, .18, .05, .01, band=0).at(0, F + k * .32 + .06, -20.6 - k * .5 + (7 - k * 1.1) / 2))
    T = F + 1.28; s.add('cloth@red', box(2.0, .05, 3.4, .02).at(0, T, -20.9)); th = [box(2.3, .5, 1.7, .08), box(.42, 1.5, 1.6, .08).at(-1.05, .3, 0), box(.42, 1.5, 1.6, .08).at(1.05, .3, 0), extrude([(-1.2, 0), (1.2, 0), (1.3, 4.2), (.75, 4.6), (0, 5.9), (-.75, 4.6), (-1.3, 4.2)], .4, .07).at(0, .2, -.8)]
    s.add('gold', join(th + [emblem('crown', 1.1).at(0, 4.3, -.5)] + [lathe([(.16, 0), (.26, .2), (.16, .42), (.001, .5)], 12).at(x * 1.05, 1.8, .62) for x in (-1, 1)]).at(0, T, -22.4)); s.add('cloth@red', join([box(1.5, .2, 1.3, .08).at(0, .5, .1), box(1.5, 2.6, .12, .05).at(0, .9, -.56)]).at(0, T, -22.4))
    for x in (-1, 1): s.many(statue(s, kn, 'gold', 5.2, 1.2, rm='relief@gold', cell=1), x * 6.2, F, -21.4, 0); s.many([('gold', B), ('glow', C)], x * 3.9, T, -20.2, 0, k=.9); s.mark('flame', x * 3.9, T + 2.1, -20.2, 1.1); s.add('cloth@red', banner(2.4, 8.5, 5 + x, 9, 12, .8).at(x * 9.8, F + 13.5, -24.2), 'far'); s.add('gold', join([sweep([(-1.4, 0, 0), (1.4, 0, 0)], .09, 8), emblem('crown', 1.2).at(0, -2.6, .22), emblem('blade', 1.2).at(0, -5.4, .22)]).at(x * 9.8, F + 13.5, -24.2), 'far')
    fr, gl, tr = window(6.5, 13, .9, 9); s.many([('marble', fr), ('glass', gl), ('gold', tr)], 0, F + 4.6, -24.6, 0, 'far')
    # great door
    dr = [box(3.1, 9, .4, .06).at(x * 1.6, 0, 0) for x in (-1, 1)]; ir = [box(2.9, .35, .5, .05).at(x * 1.6, y, 0) for x in (-1, 1) for y in (1.2, 3.6, 6)] + [lathe([(.14, -.1), (.22, .0), (.001, .2)], 8).rot('x', math.pi / 2).at(x * (.5 + k * .55), y + .17, .28) for x in (-1, 1) for y in (1.2, 3.6, 6) for k in range(5)]
    s.many([('wood', join(dr)), ('iron', join(ir)), ('marble', join([arch(6.6, 1.6, .8, 'gothic', 14, .06).at(0, 7, .2)] + [box(.9, 7, 1.6, .08).at(x * 3.75, 0, .2) for x in (-1, 1)]))], 0, F, 24.6, math.pi, 'far')
    for x in (-1, 1): s.many(statue(s, kn, 'marble', 4.6, 1.2, cell=1), x * 7.5, F, 21.6, math.pi); s.add('cloth@red', banner(2.4, 8, 15 + x, 9, 12, .8).rot('y', math.pi).at(x * 7.5, F + 13, 24.2), 'far'); s.add('gold', join([sweep([(-1.4, 0, 0), (1.4, 0, 0)], .09, 8), emblem('crown', 1.2).at(0, -3, .22)]).rot('y', math.pi).at(x * 7.5, F + 13, 24.2), 'far')
    for k in range(4):   # candle stands on the steps
        c, fl = candles(6, k, .5, .6); a = TAU * k / 4 + math.pi / 4 + .32; x, z = polar(11.3, a); s.add('wax', c.at(x, F + .02, z))
        for q in fl: s.mark('flame', x + q[0], F + q[1], z + q[2], .22)
    return s.save('royal', ao_dist=2.2)

def crypt():
    s = A(); g = np.random.default_rng(2); F = -.85
    s.add('stonebrick', box(12.2, .5, 12.2, .08).at(0, TOP - .5, 0).t(.42)); s.add('trim@dark', box(12.0, .36, 12.0, .02, band=3).at(0, TOP - .72, 0)); s.add('stonebrick', box(13.2, .3, 13.2, .06).at(0, F - .05, 0).t(.36))
    hf = lambda x, z: F - .03 + .04 * vnoise(np.stack([x, 0 * x, z], -1).reshape(-1, 3) * .8).reshape(np.shape(x))
    s.add('floor_tiles', ground([6.6, 7.0, 7.4, 7.8, 8.3, 8.9, 9.55], 72, hf).t(.40), 'ground'); s.add('floor_tiles', ground([12.0, 13.5, 15, 17, 19, 22], 56, hf).t(.36), 'ground')
    s.add('water', ground([9.2, 10.1, 11.2, 12.3], 48, lambda x, z: 0 * x + F - .42), 'ground'); s.add('stonebrick', ground([9.4, 12.2], 32, lambda x, z: 0 * x + F - 1.2).t(.2), 'ground')
    for r, o in ((9.45, 1), (12.05, -1)): p = lathe([(r, F - 1.2), (r, F + .02)], 56, cap=False); s.add('stonebrick', p if o == 1 else p.flip(), 'ground')
    slab_ring(s, 'stonebrick', 9.05, 9.62, 36, F + .10, .22, seed=1); slab_ring(s, 'stonebrick', 11.92, 12.6, 44, F + .10, .22, seed=2)
    for k in range(4):   # bridges
        a = TAU * k / 4; x, z = polar(10.75, a); s.many([('stonebrick', join([box(2.6, .24, 3.6, .06).at(0, -.10, 0), arch(2.6, 2.3, .28, 'round', 9).sc(1, .3, 1).rot('y', math.pi / 2).at(0, -.85, 0)] + [box(.24, .34, 3.4, .05).at(q * 1.2, .13, 0) for q in (-1, 1)] + [box(.42, .62, .42, .06).at(q * 1.2, .1, r) for q in (-1, 1) for r in (-1.75, 1.75)])), ('bone', join([skull(300).sc(.62).at(q * 1.2, .66, r).rot('y', 0) for q in (-1, 1) for r in (-1.75, 1.75)]))], x, F + .06, z, a + math.pi)
    st, rl = sarcophagus(2.6, 1.15, 1.0); st2, rl2 = sarcophagus(2.6, 1.15, 1.0, 1.)
    for k in range(8):
        a = TAU * (k + .5) / 8; x, z = polar(14.6, a); o = k in (1, 6); s.many([('marble', st2 if o else st), ('trim@dark', rl2 if o else rl)], x, F, z, a)
        if o: s.add('glow', plate(ngon(4, .55, math.pi / 4), F + .80, .06, .01).g(.8).rot('y', 0).sc(1).at(0, 0, 0).bend(lambda V, x=x, z=z: V + [x, 0, z]))
        c, fl = candles(5, k, .32, .5); X, Z = polar(13.6, a + .13); s.add('wax', c.at(X, F, Z)); [s.mark('flame', X + q[0], F + q[1], Z + q[2], .24) for q in fl]
    for k in range(6): a = TAU * k / 6 + .4; x, z = polar(8.35, a); c, fl = candles(5, 20 + k, .22, .38); s.add('wax', c.at(x, F, z)); [s.mark('flame', x + q[0], F + q[1], z + q[2], .20) for q in fl]
    rp = reaper(); R = 21.5; n = 16
    for k in range(n):
        a = TAU * k / n; x, z = polar(R, a); fy = a + math.pi; bay = k % 2 == 0
        s.many([('stonebrick', join([box(1.5, 12, 1.7, .10), box(1.9, .9, 2.1, .10), box(1.9, .6, 2.1, .10).at(0, 7.2, 0)]).t(.44)), ('trim@dark', box(1.55, .7, 1.75, .02, band=3).at(0, 3.2, 0)), ('bone', join([skull(240).sc(1.5).at(0, 8.0, .85)]))], *[v * 1.0 for v in (x * .955, F, z * .955)], fy)
        am = a + TAU / n / 2; mx, mz = polar(R - .1, am); w = TAU * R / n - 1.9; fm = am + math.pi
        s.many([('stonebrick', arch(w, 1.2, .6, 'gothic', 12, .05, .1, k).at(0, 3.6, .2).t(.5))], mx, F, mz, fm, 'far')
        # alcoves: burial niches or iron gate with green light
        if bay: s.many([('stonebrick', join([box(w, .3, 1.5, .04).at(0, y, -.4) for y in (0.1, 1.9, 3.7)]).t(.4)), ('bone', join([pile(4, 1.1, .4, k * 3 + i, 100).sc(1.5, 1.2, .55).at(g.uniform(-.5, .5), y + .3, .1) for i, y in enumerate((.1, 1.9, 3.7))]))], mx, F, mz, fm, 'far')
        else: s.many([('glow', (lambda q: (setattr(q, 'glow', .30 * np.clip(1 - q.V[:, 1] / 7.6, 0, 1) ** 1.6 + .015), q)[1])(Part(*(lambda ys: (np.concatenate([[(-w * .46, y, -.7), (w * .46, y, -.7)] for y in ys]), [[2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2] for i in range(5)]))(np.linspace(0, 7.6, 6))))), ('iron', join([sweep([(q, 0, 0), (q, 7.4 - abs(q) * 1.2, 0)], .06, 5) for q in np.linspace(-w * .42, w * .42, 8)] + [box(w, .14, .14, .03).at(0, y, 0) for y in (.8, 3.4)]))], mx, F, mz, fm, 'far')
        # vault ribs
        s.add('stonebrick', sweep([(0, 11.5, 0), (0, 13.6, .7), (0, 15.4, 2.2), (0, 16.6, 4.2)], [.55, .5, .46, .42], 6).rot('y', fy).at(x * .955, F, z * .955).t(.35), 'far')
        if bay: X, Z = polar(18.0, a); s.many(statue(s, rp, 'marble', 4.6, 1.1, pm='marble', rm='relief@dark', cell=2), X, F, Z, fy); q = 4.6 / 4; hx, hz = polar(18.0 - .8 * q, a); s.mark('wisp', hx, F + 1.1 + 2.25 * q, hz, .75)
        else: X, Z = polar(18.6, a); s.many([('bone', pile(11, .85, .95, 50 + k)), ('bone', bones(8, 1.6, k))], X, F, Z, a); s.add('iron', chain((X, 14, Z), (X, 7.2, Z), 0, .5, .06), 'detail'); b, c = brazier(.7, .55); s.many([('iron', b), ('glow', c)], X, 6.0, Z, 0, 'far'); s.mark('flame', X, 6.65, Z, 1.1)
    s.add('stonebrick', lathe([(R + .8, F), (R + .8, 9), (R + .2, 14), (R - 2.0, 17)], 32, cap=False).flip().t(.30), 'far'); s.add('trim@dark', lathe([(R - .3, F + 11.2), (R - .3, F + 12.3)], 32, band=6, cap=False).flip(), 'far')
    for k in range(12): a = g.uniform(0, TAU); r = g.uniform(7.2, 8.6) if k % 2 else g.uniform(12.9, 16.5); x, z = polar(r, a); s.add('stonebrick', rock(k, 1, 9, .28, .2, .25).rot('y', k).at(x, F + .1, z).t(.4)); s.add('bone', bones(3, .5, 90 + k).at(x + .5, F, z))
    s.add('beam', join([beam_((3, 17, -11), (1 + 2 * k, F, -6.5 + 2.4 * k), 2.2, 4.0, 2) for k in (-1, 1)]), 'detail')
    return s.save('crypt', ao_dist=2.4)

def forest():
    s = A(); g = np.random.default_rng(3)
    def hf(x, z):
        x, z = np.asarray(x, float), np.asarray(z, float); r = np.hypot(x, z); n = fbm(np.stack([x, 0 * x, z], -1).reshape(-1, 3) * .16, 3).reshape(x.shape); m = vnoise(np.stack([x, 0 * x, z], -1).reshape(-1, 3) * .7, 8).reshape(x.shape); y = -.78 + np.clip((r - 7) / 5, 0, 1) * (n * .55 + .08 * m) + np.clip((r - 17) / 16, 0, 1) ** 1.5 * (3.6 + 2 * n)
        d = np.abs(z - (11.2 + 1.5 * np.sin(x * .22) + 0 * x)); y -= 1.15 * np.exp(-(d / 1.35) ** 2) * (r > 7); dc = np.hypot(x + 15.0, z - 11.6); return y - 1.0 * np.exp(-(dc / 3.4) ** 2)
    R = [5.8, 6.6, 7.5, 8.3, 9.1, 9.9, 10.7, 11.5, 12.3, 13.1, 14, 15, 16, 17.2, 18.6, 20.2, 22, 24.5, 28, 33, 40]; gp = ground(R, 80, hf, jitter=.004); rr = np.hypot(gp.V[:, 0], gp.V[:, 2]); s.add('earth', gp.t(.55), 'ground')
    s.add('water', ground([6.8, 9, 11, 13, 15, 17, 19, 21], 40, lambda x, z: 0 * x - 1.42), 'ground')
    s.add('stonebrick', box(12.4, .8, 12.4, .10).at(0, TOP - .8, 0).t(.45)); s.add('trim', box(12.55, .30, 12.55, .02, band=3).at(0, TOP - .48, 0))
    for k in range(36):   # broken paving around the plinth
        side = k % 4; t = -6.9 + 13.8 * ((k // 4) + .5) / 9; d = 7.0 + g.uniform(-.1, .25); x, z = [(t, d), (t, -d), (d, t), (-d, t)][side]
        if g.random() < .84: s.add('floor_tiles', box(1.42, .24, 1.35, .07).rot('x', g.uniform(-.04, .04)).rot('z', g.uniform(-.05, .05)).rot('y', g.uniform(-.06, .06)).at(x, -.86 + g.uniform(-.04, .05), z).t(g.uniform(.38, .58)))
    for k in range(20): a = 2.35 + .035 * math.sin(k) ; r = 8.6 + k * .85; x, z = polar(r, a + .05 * math.sin(r * .5)); s.add('floor_tiles', rock(200 + k, 1, 10, .75, .16, .62).rot('y', k * 1.7).at(x, float(hf(x, z)) + .06, z).t(g.uniform(.4, .6)))
    for k in range(11):   # rune stones
        a = TAU * k / 11 + .22; r = 12.4 + .9 * math.sin(k * 2.2); x, z = polar(r, a)
        if abs(z - 11.2 - 1.5 * math.sin(x * .22)) < 2.0: r -= 3.0; x, z = polar(r, a)
        y = float(hf(x, z)); h = min(3.6, lim(x, z) - y + .2); w = 1.15; p = extrude([(-w / 2, -.4), (w / 2, -.4), (w * .47, h * .55), (w * .36, h * .93), (w * .1, h), (-w * .33, h * .90), (-w * .5, h * .5)], .55, .12).rough(.05, 2, k); tl = g.uniform(-.09, .09); s.many([('granite', p.rot('z', tl)), ('glow', join([box(.042, .25 if u == 0 else .15, .05, .01).rot('z', q).at(u * .06, h * .26 + v * .34 + (0 if u == 0 else g.uniform(.04, .14)), .275).g(.9) for v in range(int(h * 1.7)) for u, q in ((0, 0), (1, -.8), (g.choice([-1, 1]), 0.9 * g.choice([-1, 1])))]).rot('z', tl))], x, y, z, a + math.pi)
        for _ in range(3): q = g.uniform(0, TAU); s.add('leaf', fern(6, g.uniform(.5, .8), int(g.integers(1e6))).at(x + .8 * math.sin(q), y, z + .8 * math.cos(q)))
    for k, (a, r, h, rad, cr) in enumerate([(.55, 20.5, 13, 1.5, 6), (1.35, 19.5, 12, 1.2, 5.5), (2.2, 21, 14, 1.6, 6.5), (2.9, 19.8, 12, 1.25, 5.5), (3.65, 21, 13, 1.5, 6), (4.4, 19.6, 12.5, 1.35, 6), (5.05, 21.5, 14, 1.6, 6.5)]):
        x, z = polar(r, a); b, l = tree(h, rad, 11 + k, 800, cr); y = float(hf(x, z)); s.add('bark', b.at(x, y - .1, z)); s.add('leaf2' if k in (1, 4) else 'leaf', l.at(x, y, z), 'far')
    for k in range(18): a = TAU * k / 18 + g.uniform(-.1, .1); r = g.uniform(27, 36); x, z = polar(r, a); y = float(hf(x, z)); b, l = tree(g.uniform(14, 19), g.uniform(.8, 1.3), 40 + k, 130, 6.5, 0, 3); s.add('bark', b.at(x, y - .3, z), 'detail'); s.add('leaf', l.at(x, y, z), 'detail')
    # cliff with waterfall over the stream source
    cx, cz = -19.5, 12.2; q = Part([], []) if 0 else None
    for k in range(16): t = (k % 4) / 3 - .5; lv = k // 4; side = -1 if k % 2 else 1; s.add('cliff', rock(300 + k, 2, 16, g.uniform(1.8, 2.6), g.uniform(1.7, 2.3), g.uniform(1.6, 2.4)).at(cx - 1.6 - lv * 1.0 + g.uniform(-.4, .4), -1.0 + lv * 2.4, cz + (t * 11 if abs(t) > .3 else side * 2.9)).t(g.uniform(.38, .58)))
    s.add('cliff', rock(333, 2, 14, 2.6, 5.2, 3.4).at(cx - 4.2, 1.4, cz).t(.4)); s.add('fall', join([fall(2.6, [(0, 7.0), (.9, 6.6), (1.4, 5.5), (1.7, 2.5), (1.9, -1.4)]), fall(1.4, [(.3, 7.0), (1.3, 6.5), (1.8, 4.5), (2.2, -1.4)])]).rot('y', math.pi / 2).at(cx - 2.4, 0, cz), 'far')
    for k in range(46):   # boulders, ferns, mushrooms, flowers
        a = g.uniform(0, TAU); r = g.uniform(8.6, 19); x, z = polar(r, a)
        if abs(a - 2.35) < .16: continue
        y = float(hf(x, z)); q = g.uniform(.18, .6)
        if k % 2 == 0: s.add('granite', rock(400 + k, 1, 10, q * 1.2, q * .8, q).rot('y', a * 7).at(x, y + q * .2, z).t(g.uniform(.4, .6)))
        s.add('leaf', fern(7, g.uniform(.5, .95), 500 + k).at(x + q, y, z + .2))
        if k % 4 == 1:
            for j in range(4): st, c = mushroom(g.uniform(.25, .7), g.uniform(.14, .32), k * 9 + j); u, v = g.normal(size=2) * .4; s.many([('bone', st), ('glow', c)], x + u, y, z + v)
    for k in range(26):   # undergrowth closing the clearing
        a = TAU * k / 26 + g.uniform(-.08, .08); r = g.uniform(17.3, 23); x, z = polar(r, a); q = g.uniform(1.1, 2.1); s.add('leaf2' if k % 7 == 3 else 'leaf', bush(q, 95, 900 + k, g.uniform(-.1, .12)).at(x, float(hf(x, z)) - .15, z), 'far')
    for k in range(34): a = TAU * k / 34 + g.uniform(-.1, .1); r = g.uniform(24, 35); x, z = polar(r, a); q = g.uniform(1.6, 2.7); s.add('leaf', bush(q, 60, 950 + k, g.uniform(-.1, .1)).at(x, float(hf(x, z)) - .3, z), 'detail')
    lg = sweep([(-2.4, .1, 0), (-1.2, .16, .05), (0, .14, 0), (1.2, .2, .06), (2.5, .25, 0)], [.48, .46, .42, .40, .34], 12).rough(.05, 2); x, z = 10.6, -7.5; s.add('bark', lg.rot('y', .9).at(x, float(hf(x, z)) + .15, z))
    n = 1500; a = g.uniform(0, TAU, n); r = np.sqrt(g.uniform(8.2 ** 2, 21 ** 2, n)); x, z = r * np.sin(a), r * np.cos(a); y = hf(x, z); k = (y > -1.35) & (np.abs(a - 2.35) > .08); x, y, z = x[k], y[k], z[k]; m = len(x); h = g.uniform(.16, .42, m); w = .055; t = g.uniform(0, TAU, m); bx, bz = np.cos(t) * w, np.sin(t) * w; ox, oz = g.normal(size=(2, m)) * .10
    V = np.stack([np.c_[x - bx, y - .02, z - bz], np.c_[x + bx, y - .02, z + bz], np.c_[x + ox, y + h, z + oz]], 1).reshape(-1, 3); gr = Part(V, np.arange(3 * m).reshape(-1, 3), np.tile([[0, 0], [.1, 0], [.05, .3]], (m, 1))); gr.tint = np.tile([.22, .22, .75], m); gr.glow = np.tile([0, 0, .8], m); s.add('leaf', gr, 'detail')
    s.add('beam', join([beam_((5 + 4 * k, 16, -20 + 3 * k), (-2 + 4.5 * k, -.8, -9 + 1.5 * k), 1.6, 3.4, 2) for k in range(-2, 3)]), 'detail')
    return s.save('forest', ao_dist=3.0, samples=32)

def volcano():
    s = A(); g = np.random.default_rng(4); L = -3.6
    s.add('lava', ground([4, 8, 11, 14, 17, 20, 24, 30, 40, 60], 48, lambda x, z: 0 * x + L), 'ground')
    # hexagonal-prism island (columnar basalt)
    q = .62; k = 0
    for i in range(-17, 18):
        for j in range(-17, 18):
            x = q * 1.732 * (i + .5 * (j % 2)); z = q * 1.5 * j; m = max(abs(x), abs(z)); r = math.hypot(x, z)
            if m < 5.9 or m > 9.0 + .9 * float(vnoise([[x * .35, 0, z * .35]], 4)[0]): continue
            e = np.clip((m - 6.3) / 3.2, 0, 1); y = TOP - .32 - .9 * e ** 1.4 * g.uniform(.4, 1.5) - .1 * g.random(); y = min(y, -.42); p = lathe([(q * .98, L - .3), (q * .97, y - .07), (q * .88, y), (.001, y)], 6, cap=False).at(x, 0, z).t(g.uniform(.32, .62)); s.add('basalt', p)
    s.add('obsidian', box(12.0, .34, 12.0, .07).at(0, TOP - .34, 0).t(.75)); s.add('trim@dark', box(12.1, .8, 12.1, .02, band=0).at(0, TOP - 1.1, 0)); s.add('lava_rock', box(11.7, 2.4, 11.7, .1).at(0, L, 0))
    for kx in range(4):   # corner spikes with bowls
        a = math.pi / 4 + kx * math.pi / 2; x, z = polar(11.0, a); y = -1.6; s.add('basalt', rock(kx, 2, 14, 1.7, 1.7, 1.7).at(x, y - 1.3, z)); b, c = brazier(1.7, .75); s.many([('iron', b), ('glow', c)], x, y - .1, z); s.mark('flame', x, y + 1.45, z, 1.5)
        for j in range(4): t = TAU * j / 4 + .3; s.add('obsidian', shard(g.uniform(1.4, 2.3), .20, 5, j + 9 * kx, .75).rot('z', .45).rot('y', -t).at(x + .95 * math.cos(t), y - .4, z + .95 * math.sin(t)).t(.8))
    # bridges to the fortress
    for kx in range(4):
        a = TAU * kx / 4; ps = []; tr = []
        for i in range(8): ps.append(box(2.9 + g.uniform(-.15, .1), .42, 1.12, .07).rot('z', g.uniform(-.02, .02)).at(g.uniform(-.05, .05), -1.35 - .10 * math.sin(i / 7 * math.pi), 9.2 + i * 1.18).t(g.uniform(.38, .6)))
        for i in (1, 3, 5, 7):
            for d in (-1, 1): ps.append(box(.42, .95, .42, .07, .75).at(d * 1.38, -1.0, 9.2 + i * 1.18)); tr.append(lathe([(.16, 0), (.12, .15), (.001, .5)], 5).at(d * 1.38, -.06, 9.2 + i * 1.18))
        ps.append(arch(9.0, 2.3, .6, 'round', 11, .05).sc(1, .42, 1).rot('y', math.pi / 2).at(0, L - .1, 13.3)); s.many([('basalt', join(ps)), ('iron', join(tr))], 0, 0, 0, a)
    # fortress ring
    R = 21.5; n = 12; dr = dragon()
    for k in range(n):
        a = TAU * k / n; x, z = polar(R, a); fy = a + math.pi; gate = k % 3 == 0
        am = a + TAU / n / 2; mx, mz = polar(R + .3, am); w = 2 * R * math.sin(math.pi / n) - 2.2; s.many([('basalt', join([box(w + 1, 7.5, 1.8, .12), crenel(w + .6, .7, 2.0, k).at(0, 7.5, 0)]).t(.45)), ('trim@dark', box(w + .8, .9, 1.9, .02, band=5).at(0, 5.6, 0)), ('lavafall', fall(1.1, [(1.0, 5.0), (1.35, 4.7), (1.5, 3), (1.7, 0.2)]) if k % 2 else box(.9, 2.6, .1, .02).at(0, 1.6, .9)), ('iron', join([box(1.5, .3, .8, .06).at(0, 5.0, 1.0)] + [box(.09, 2.6, .14, .02).at(u, 1.6, .98) for u in (-.3, 0, .3)] + [arch(1.0, .4, .22, 'gothic', 7).at(0, 4.0, .95)]))], mx, L, mz, am + math.pi, 'far')
        h = 13.5 if gate else 9.5 + 2.5 * (k % 2); r = 2.0 if gate else 1.45; tw = [lathe([(r * 1.35, 0), (r * 1.18, 1.4), (r, 2.2), (r * .94, h * .72), (r * 1.22, h * .80), (r * 1.25, h * .88), (r * 1.1, h * .885)], 8, cap=False)] + [box(.55, 1.0, .5, .08).at(r * 1.15 * math.sin(t), h * .87, r * 1.15 * math.cos(t)).rot('y', 0) for t in np.arange(8) * TAU / 8]; sp = [lathe([(r * .8, h * .88), (r * .55, h * 1.1), (.02, h * 1.75)], 6)] + [shard(r * 1.7, r * .22, 5, j, .85).rot('z', -.55).rot('y', TAU * j / 5).bend(lambda V, j=j: V + [r * 1.05 * math.cos(TAU * j / 5), h * .74, -r * 1.05 * math.sin(TAU * j / 5)]) for j in range(5)]
        s.many([('basalt', join(tw).t(.42)), ('obsidian', join(sp).t(.85)), ('glow', join([box(.28, 1.3, .12, .03).at(0, h * q, r * .97).g(1) for q in (.38,)] + [box(.30, .95, .12, .03).at(0, h * .60, r * .97).rot('y', d).g(.8) for d in (-.42, .42)]))], x, L, z, fy, 'near' if gate else 'far')
        if gate:   # dragon spouts
            X, Z = polar(R - 1.2, a); s.many([('obsidian', dr.sc(2.0).t(.95)), ('glow', join([lathe([(.001, -.15), (.22, 0), (.001, .15)], 8).at(d * 1.03, 3.25, .78).g(1) for d in (-1, 1)])), ('lavafall', fall(1.0, [(1.2, 1.1), (3.5, 1.0), (4.0, .2), (4.2, -1.6), (4.25, -4.6)], 5))], X, .9, Z, fy)
    for kx in range(4):
        a = math.pi / 4 + kx * math.pi / 2; x0, z0 = polar(11.6, a); x1, z1 = polar(20.2, a + (.02)); s.add('iron', chain((x0, -.9, z0), (x1, 6.2, z1), 1.6, .95, .11), 'detail')
    for k in range(26): a = g.uniform(0, TAU); r = g.uniform(12.5, 19); x, z = polar(r, a); q = g.uniform(.5, 1.5); s.add('lava_rock', rock(500 + k, 1, 10, q, q * .7, q).rot('y', a).at(x, L + .05, z).t(g.uniform(.4, .6))) if min(abs(x), abs(z)) > 2.4 else None
    for k in range(22): a = TAU * k / 22 + g.uniform(-.1, .1); r = g.uniform(27, 38); x, z = polar(r, a); h = g.uniform(7, 19); s.add('basalt', rock(600 + k, 2, 18, 3.2, h, 3.2, .5).bend(lambda V, h=h: V * np.c_[1.15 - .55 * np.clip(V[:, 1] / h, 0, 1), np.ones(len(V)), 1.15 - .55 * np.clip(V[:, 1] / h, 0, 1)]).at(x, L, z).t(g.uniform(.25, .45)), 'detail')
    return s.save('volcano', ao_dist=2.6)

def temple():
    s = A(); g = np.random.default_rng(5); F = -.95
    dais(s, 'sandstone', 'trim', [(5.8, TOP, .28), (6.5, TOP - .28, .28)], 5)
    s.add('floor_tiles', ground([6.45, 6.9, 7.3, 7.8, 8.3, 8.7, 9.0], 72, lambda x, z: 0 * x + F).t(.6), 'ground')
    hf = lambda x, z: F + .03 * vnoise(np.stack([x, 0 * x, z], -1).reshape(-1, 3) * .6).reshape(np.shape(x)); s.add('floor_tiles', ground([12.8, 14, 15.5, 17, 19, 22, 26], 64, hf).t(.58), 'ground')
    s.add('water', ground([8.8, 9.9, 10.9, 11.9, 13.1], 64, lambda x, z: 0 * x + F - .32), 'ground'); s.add('sandstone', ground([8.8, 13.0], 48, lambda x, z: 0 * x + F - 1.3).t(.25), 'ground')
    for r, o in ((9.0, 1), (12.8, -1)): p = lathe([(r, F - 1.3), (r, F + .02)], 64, cap=False, band=0); s.add('trim', p if o == 1 else p.flip(), 'ground')
    slab_ring(s, 'sandstone', 8.62, 9.18, 40, F + .13, .24, seed=1); slab_ring(s, 'sandstone', 12.62, 13.3, 52, F + .13, .24, seed=2)
    s.add('trim', ring(15.6, 16.5, F, .03, 64, 6), 'ground')
    for k in range(4):
        a = TAU * k / 4; s.many([('sandstone', join([box(3.2, .3, 4.6, .07).at(0, -.12, 10.9), arch(3.6, 2.8, .32, 'round', 9).sc(1, .32, 1).rot('y', math.pi / 2).at(0, -.95, 10.9)] + [box(.55, .75, .55, .07).at(d * 1.5, .12, r) for d in (-1, 1) for r in (8.75, 13.05)] + [box(.28, .28, 3.8, .05).at(d * 1.5, .16, 10.9) for d in (-1, 1)])), ('bronze', join([lathe([(.10, 0), (.24, .10), (.27, .26), (.20, .30), (.001, .24)], 10).at(d * 1.5, .86, r) for d in (-1, 1) for r in (8.75, 13.05)]))], 0, F + .08, 0, a)
        for d in (-1, 1): x, z = d * 1.5, 13.05; X = x * math.cos(a) + z * math.sin(a); Z = -x * math.sin(a) + z * math.cos(a); s.mark('flame', X, F + 1.15, Z, .55)
    for k in range(34):   # lotus pads and flowers
        a = g.uniform(0, TAU)
        if abs(((a + math.pi / 4) % (math.pi / 2)) - math.pi / 4) < .20: continue
        r = g.uniform(9.6, 12.2); x, z = polar(r, a); q = g.uniform(.22, .42); p = lathe([(.001, 0), (q * .9, .012), (q, .05)], 12, cap=False, arc=TAU * .93).rot('y', g.uniform(0, 6)).at(x, F - .29, z); p.tint[:] = g.uniform(.45, .8); s.add('leaf', join([p, p.flip()]))
        if k % 3 == 0: s.add('marble', join([extrude([(-.05, 0), (.05, 0), (.075, .13), (0, .26), (-.075, .13)], .02, .006).rot('x', .5 + .35 * (j % 2)).at(0, 0, .05).rot('y', TAU * j / 9) for j in range(9)]).at(x + .1, F - .20, z).t(.95))
    sh, gd = column(9.5, .95, 12, 3, 8); n = 16
    for k in range(n):
        a = TAU * (k + .5) / n; x, z = polar(18.4, a); br = k in (2, 7, 12); fy = a + math.pi
        if br:   # broken shaft and fallen drums
            q = .95; m = join([box(q * 2.9, q * .45, q * 2.9, q * .08), lathe([(q * 1.36, q * .45), (q * 1.42, q * .6), (q * 1.12, q * .84), (q * 1.2, q * 1.15), (q, q * 1.3)], 16, cap=False), lathe([(q, q * 1.3), (q * .97, 2.6), (q * .95, 3.6), (q * .55, 3.75), (.001, 3.5)], 36, lambda t, v: 1 - .075 * (np.abs(np.sin(t * 6)) > .1))]); m.V[:, 1] += np.where(m.V[:, 1] > 3.3, .55 * np.sin(np.arctan2(m.V[:, 0], m.V[:, 2]) + k) * np.minimum(1, np.hypot(m.V[:, 0], m.V[:, 2])), 0); s.add('sandstone', m.at(x, F, z))
            for j in range(3): X, Z = polar(15.6 - j * .3, a + .16 * (j - 1)); s.add('sandstone', lathe([(.82, -.6), (.9, -.55), (.9, .55), (.82, .6)], 40, lambda t, v: 1 - .06 * np.abs(np.sin(t * 6))).rot('z', math.pi / 2).rot('y', a + j).at(X, F + .78, Z).t(g.uniform(.42, .6)))
        else: s.add('sandstone', sh.at(x, F, z).t(g.uniform(.45, .58))); s.add('bronze', gd.at(x, F, z)); s.add('trim', lathe([(.97, 0), (.97, 1.0)], 24, band=3, cap=False).at(x, F + 1.9, z))
        b0, b1 = br, ((k + 1) % n) in (2, 7, 12)
        if not b0 and not b1: am = TAU * (k + 1) / n; X, Z = polar(18.4 * math.cos(math.pi / n), am); w = 2 * 18.4 * math.sin(math.pi / n) + .5; s.add('sandstone', join([box(w, .55, 2.2, .06), box(w + .2, .4, 2.7, .08).at(0, 1.55, 0)]).rot('y', am + math.pi).at(X, F + 9.5, Z), 'far'); s.add('trim', box(w, 1.0, 2.25, .02, band=6).rot('y', am + math.pi).at(X, F + 10.05, Z), 'far')
    co = colossus(); pyr = [(24.5 - i * .0, 0) for i in range(1)]
    for k in range(4):   # colossi and stepped gate towers
        a = TAU * k / 4; x, z = polar(24.6, a); fy = a + math.pi; s.many([('sandstone', join([box(9 - i * 1.1, 2.0, 5.5 - i * .7, .10).at(0, i * 2.0, -1.2 - i * .1) for i in range(4)]).t(.5)), ('trim', join([box(9.05 - i * 1.1, .7, 5.55 - i * .7, .02, band=(5, 3, 0, 1)[i]).at(0, i * 2.0 + 1.1, -1.2 - i * .1) for i in range(4)]))], x, F, z, fy, 'far'); s.many([('sandstone', co.sc(1.75))], *[polar(22.2, a)[0], F + .0, polar(22.2, a)[1]], fy)
        for d in (-1, 1): X, Z = polar(21.6, a + d * .20); s.many([('sandstone', join([box(1.5, .5, 1.5, .08), lathe([(.62, .5), (.46, 7.6), (.001, 8.5)], 4, start=math.pi / 4)])), ('relief', box(1.0, 1.0, 1.0, .02, cell=3).at(0, .5, 0))], X, F, Z, fy); b, c = brazier(1.5, .6); X, Z = polar(19.4, a + d * .10); s.many([('bronze', b), ('glow', c)], X, F, Z); s.mark('flame', X, F + 1.38, Z, 1.15)
    for k in range(4):   # palms and planting between the gates
        a0 = TAU * k / 4 + math.pi / 4
        for j, (da, r, h) in enumerate(((-.16, 22.5, 9), (.08, 24.5, 11), (.2, 21.8, 7.5))):
            x, z = polar(r, a0 + da); bx = g.uniform(-.8, .8); tr = sweep([(bx * t * t, h * t, .4 * t * t) for t in np.linspace(0, 1, 9)], [.34 - .12 * t + .05 * (i % 2) for i, t in enumerate(np.linspace(0, 1, 9))], 8); s.add('bark', tr.at(x, F - .1, z)); fr = []
            for i in range(11):
                q = TAU * i / 11 + g.uniform(-.2, .2); Lf = g.uniform(3.0, 4.2); t = np.linspace(0, 1, 8); w = .46 * np.sin(np.pi * np.clip(t * .93 + .06, 0, 1)) ** .6; y = Lf * (.35 * t - .75 * t * t) + (.5 if i % 2 else 0) * t; V = np.r_[np.c_[-w, y - .22 * w * 2, Lf * .85 * t], np.c_[0 * w, y, Lf * .85 * t], np.c_[w, y - .22 * w * 2, Lf * .85 * t]]; p = Part(V, grid_faces(3, 8)).rot('y', q); p.tint = np.tile(.35 + .35 * t, 3) + g.uniform(-.1, .12); p.glow = np.tile(t, 3); fr.append(p)
            s.add('leaf', join(fr).at(x + bx, F + h - .1, z + .4), 'far')
        for j in range(9): x, z = polar(g.uniform(19.5, 24), a0 + g.uniform(-.28, .28)); s.add('leaf', fern(8, g.uniform(.9, 1.7), k * 50 + j).at(x, F, z))
        # lion-less fountain wall pouring into the garden
        x, z = polar(26.5, a0); s.many([('sandstone', join([box(8, 7.5, 1.6, .12), box(8.6, .6, 2.1, .1).at(0, 7.5, 0)]).t(.45)), ('relief', join([box(2.0, 2.0, .3, .04, cell=c).at(u, 4.4, .75) for u, c in ((-2.8, 0), (0, 3), (2.8, 0))])), ('trim', box(8.05, .9, 1.65, .02, band=5).at(0, 2.6, 0)), ('fall', fall(1.5, [(.9, 3.9), (1.5, 3.7), (1.8, 2.4), (1.95, 0)]))], x, F, z, a0 + math.pi, 'far')
    s.add('earth', ground([24, 27, 31, 38, 50, 70], 40, lambda x, z: F - .05 + 1.6 * np.clip((np.hypot(x, z) - 26) / 14, 0, 1) * (.6 + fbm(np.stack([x, 0 * x, z], -1).reshape(-1, 3) * .09, 2).reshape(np.shape(x)))).t(.95), 'ground')
    for a, r, w in ((.35, 58, 17), (1.9, 66, 22), (2.75, 52, 13), (4.0, 62, 19), (5.3, 56, 15)): x, z = polar(r, a); s.add('sandstone', join([box(w * (1 - .15 * i), w * .11, w * (1 - .15 * i), .12).at(0, i * w * .11, 0).t(.5 + .06 * (i % 2)) for i in range(6)] + [box(w * .16, w * .68, w * .55, .1).at(0, 0, w * .2)]).rot('y', a + .5).at(x, F, z), 'detail')
    for k in range(18): a = g.uniform(0, TAU); r = g.uniform(13.7, 17); x, z = polar(r, a); q = g.uniform(.15, .42); s.add('sandstone', rock(700 + k, 1, 9, q * 1.3, q, q).rot('y', a * 5).at(x, F + q * .3, z).t(g.uniform(.4, .6)))
    return s.save('temple', ao_dist=2.6)

def citadel():
    s = A(); g = np.random.default_rng(6); F = -1.0
    dais(s, 'stonebrick', 'trim', [(5.85, TOP, .30), (6.55, TOP - .32, .32)], 0)
    hs = lambda x, z: F + (.10 * vnoise(np.stack([x, 0 * x, z], -1).reshape(-1, 3) * .55, 2) + .05 * vnoise(np.stack([x, 0 * x, z], -1).reshape(-1, 3) * 1.6, 5)).reshape(np.shape(x)) * np.clip((np.hypot(x, z) - 9) / 4, 0, 1)
    s.add('ice', ground([6.5, 6.9, 7.3, 7.8, 8.4, 9, 10, 11, 12.2], 72, lambda x, z: 0 * x + F).t(.55), 'ground'); s.add('trim', ring(9.1, 9.9, F, .03, 64, 0), 'inlay'); s.add('steel', join([ring(8.95, 9.1, F, .05, 64), ring(9.9, 10.05, F, .05, 64)]), 'inlay')
    s.add('floor_tiles', ground([12.0, 13, 14.2, 15.5, 17, 19, 21.5], 72, hs).t(.55), 'ground'); slab_ring(s, 'stonebrick', 11.85, 12.55, 44, F + .10, .2, seed=4)
    for k in range(8): a = TAU * k / 8 + TAU / 16; s.add('steel', plate([polar(10.2, a - .05), polar(11.7, a), polar(10.2, a + .05), polar(10.5, a)], F + .03, .05, .01), 'inlay')
    for k in range(8):   # crystal clusters
        a = TAU * k / 8 + .39; x, z = polar(13.9, a); m = lim(x, z) - F
        for j in range(8): t = TAU * j / 7; q = 0 if j == 7 else 1; h = min(m, 3.6) * (g.uniform(.35, .7) if q else .98); p = shard(h, .13 + h * .085, 6, k * 9 + j, .35).rot('z', q * g.uniform(.25, .55)).rot('y', -t); p.glow[:] = np.clip(1 - p.V[:, 1] / max(h, .1), 0, 1); s.add('crystal@glow', p.at(x + q * .42 * math.cos(t), F - .1, z + q * .42 * math.sin(t)).t(g.uniform(.4, .65)))
        for j in range(3): t = g.uniform(0, TAU); s.add('ice', rock(k * 5 + j, 1, 10, .5, .35, .45).at(x + 1.0 * math.cos(t), F + .05, z + 1.0 * math.sin(t)).t(.55))
        b, c = brazier(1.65, .5); X, Z = polar(10.95, a + TAU / 16); 
        if k % 2: s.many([('steel', b), ('glow', c)], X, F, Z); s.mark('wisp', X, F + 1.5, Z, 1.05)
    R = 20.3; n = 8; kn = knight()
    for k in range(n):   # curtain wall and towers
        a = TAU * (k + .5) / n; x, z = polar(R + 1.2, a); fy = a + math.pi; am = TAU * k / n; w = 2 * (R + .6) * math.sin(math.pi / n) - 3.0; X, Z = polar((R + .6) * math.cos(math.pi / n), am); gate = k == 4
        wl = [box(w + 1.2, 5.2, 1.7, .10), crenel(w + 1.0, .6, 1.9, k, .95).at(0, 5.2, 0)] + [box(1.1, 5.0, .7, .10).at(u, 0, 1.0) for u in (-w * .36, w * .36)]; s.many([('stonebrick', join(wl).t(.52)), ('trim', box(w + 1, .75, 1.85, .02, band=0).at(0, 4.1, 0)), ('snow', join([box(w + .9, .16, 1.5, .07).at(0, 5.75, 0)])), ('ice', join([lathe([(.001, -L_), (.09, -.2), (.11, 0)], 5, cap=False).at(u, 4.12, .98) for u, L_ in zip(np.linspace(-w * .45, w * .45, 13), g.uniform(.3, 1.3, 13))]))], X, F, Z, am + math.pi)
        fr, gl, tr = window(1.5, 3.2, .4, k, 6); s.many([('marble', fr), ('glass', gl), ('steel', tr)], *polar((R + .6) * math.cos(math.pi / n) - .92, am)[:1], F + .5, polar((R + .6) * math.cos(math.pi / n) - .92, am)[1], am + math.pi, 'far')
        h = (13, 10.5)[k % 2]; r = 2.15; tw = lathe([(r * 1.3, -1), (r * 1.15, 1.1), (r, 1.9), (r * .95, h - 1.6), (r * 1.2, h - .8), (r * 1.22, h)], 16, cap=False); rf = lathe([(r * 1.42, h - .1), (r * 1.38, h + .15), (r * .92, h + 2.2), (r * .42, h + 4.8), (.05, h + 7.2)], 16, cap=False); wn = [];
        for t, y in ((0, h * .45), (0, h * .72), (-.75, h * .6), (.75, h * .6)): wn.append((window(.7, 1.6, .3, 1, 5), t, y))
        s.many([('stonebrick', tw.t(.55)), ('roof', rf), ('trim', lathe([(r * 1.24, h - .75), (r * 1.26, h - .1)], 16, band=5, cap=False)), ('steel', join([lathe([(.05, 0), (.16, .25), (.05, .5), (.03, 1.1), (.001, 1.6)], 8).at(0, h + 7, 0)]))] + [('snow', lathe([(r * 1.45, h - .02), (r * 1.41, h + .24), (r * 1.18, h + 1.15)], 16, lambda t, v: 1 + .0 * t, cap=False))], x, F, z, fy)
        for (a_, b_, c_), t, y in wn: s.many([('marble', a_.at(0, y, r * .97).rot('y', t)), ('glass', b_.at(0, y, r * 1.02).rot('y', t))], x, F, z, fy, 'far')
        if k % 2 == 0: s.many(statue(s, kn, 'ice', 4.0, 1.0, pm='marble', rm='relief', cell=1), *[polar(17.6, a)[0], F, polar(17.6, a)[1]], fy)
        s.many([('cloth@blue', banner(1.7, 3.6, k, 8, 9, .5)), ('steel', join([sweep([(-1.0, 0, 0), (1.0, 0, 0)], .06, 6), emblem('flake', .8).at(0, -1.6, .16)]))], *[v for v in (polar((R + .6) * math.cos(math.pi / n) - 1.45, am + .17)[0], F + 4.0, polar((R + .6) * math.cos(math.pi / n) - 1.45, am + .17)[1])], am + math.pi, 'near')
    # keep above the rear wall
    for x, z, h, r in ((0, -29, 17, 3.6), (-7, -31, 13, 2.4), (7.5, -31, 14.5, 2.6), (30, 6, 14, 3), (-30, -4, 15, 3), (4, 31, 15, 3)): s.add('stonebrick', lathe([(r * 1.2, -3), (r, 3), (r * .95, h - 2), (r * 1.2, h - 1), (r * 1.2, h)], 12, cap=False).at(x, F, z).t(.45), 'detail'); s.add('roof', lathe([(r * 1.4, h), (r * .8, h + 3), (.05, h + 9)], 12, cap=False).at(x, F, z), 'detail'); s.add('glow', join([box(.4, 1.1, .2, .02).at(0, h * q, r * .97).rot('y', t + math.atan2(-x, -z)).at(x, F, z).g(.55) for q in (.5, .72) for t in (-.6, 0, .6)]), 'detail')
    for k in range(26): a = g.uniform(0, TAU); r = g.uniform(12.9, 18); x, z = polar(r, a); q = g.uniform(.5, 1.3); s.add('snow', rock(800 + k, 2, 3, q * 1.4, q * .34, q, .8).rot('y', a * 3).at(x, F - .03, z).t(.55))
    s.add('snow', ground([22, 26, 31, 38, 50, 70], 56, lambda x, z: -3.5 + (np.hypot(x, z) - 22) * -.12 + 7 * np.clip((np.hypot(x, z) - 30) / 30, 0, 1) * np.abs(fbm(np.stack([x, 0 * x, z], -1).reshape(-1, 3) * .07, 2).reshape(np.shape(x)))).t(.45), 'ground')
    for k in range(20): a = TAU * k / 20 + g.uniform(-.1, .1); r = g.uniform(34, 48); x, z = polar(r, a); h = g.uniform(6, 15); s.add('cliff', rock(900 + k, 2, 16, h * .8, h, h * .8, .45).at(x, -5, z).t(.5), 'detail')
    return s.save('citadel', ao_dist=2.4)
if __name__ == '__main__':
    for i in sys.argv[1:] or ['royal', 'crypt', 'forest', 'volcano', 'temple', 'citadel']: globals()[i]()
