"""Sculpted statues and reusable set pieces. Fronts face +z, bases stand on y=0."""
from kit import *
def _ang(p): return np.arctan2(p[..., 0], p[..., 2]), np.hypot(p[..., 0], p[..., 2])
def _knight(p):
    a, r = _ang(p); y = p[..., 1]; k = np.clip(y / 2, 0, 1)
    robe = np.maximum((r - (.64 - .27 * k) - .045 * np.cos(a * 9) * (1 - k * .7)) * .75, np.maximum(-y, y - 2.05)); d = su(robe, ell(p, (0, 2.45, 0), (.47, .62, .34)), .10); d = su(d, ell(p, (0, 2.68, .08), (.42, .36, .32)), .05)
    zb = p - np.array([0, 0, -.12]); ab, rb = _ang(zb); t = np.clip(y / 3, 0, 1); cape = np.abs(rb - (.86 - .34 * t) - .05 * np.cos(ab * 11) * (1 - t)) - .05; cape = np.maximum(np.maximum(cape * .7, p[..., 2] + .12), np.maximum(-y, y - 3.0)); d = su(d, cape, .06)
    d = su(d, cub(p, (0, 2.02, 0), (.40, .07, .33), .05), .03)
    for s in (-1, 1):
        d = su(d, sph(p, (s * .56, 2.96, 0), .27), .04); d = su(d, ell(p, (s * .63, 2.74, 0), (.22, .16, .24)), .02); d = su(d, cap(p, (s * .60, 2.8, .02), (s * .54, 2.22, .2), .15, .12), .04); d = su(d, cap(p, (s * .54, 2.22, .2), (s * .08, 1.98, .54), .125, .10), .03); d = su(d, sph(p, (s * .08, 1.98 + .06 * s, .56), .115), .03)
    helm = ell(p, (0, 3.42, 0), (.25, .34, .29)); helm = sd(helm, cub(p, (0, 3.45, .30), (.19, .026, .12), .01), .02); helm = sd(helm, cub(p, (0, 3.27, .30), (.020, .14, .12), .01), .02); d = su(d, helm, .04); d = su(d, ell(p, (0, 3.74, -.06), (.045, .22, .36)), .03); d = su(d, cap(p, (-.2, 3.13, 0), (.2, 3.13, 0), .15), .05)
    sw = np.minimum(cub(p, (0, .98, .58), (.10, .92, .04), .02), cub(p, (0, 1.90, .58), (.36, .055, .06), .03)); sw = np.minimum(sw, np.minimum(cap(p, (0, 1.95, .58), (0, 2.34, .58), .05), sph(p, (0, 2.40, .58), .09))); return np.minimum(d, sw)
def _reaper(p):
    a, r = _ang(p); y = p[..., 1]; k = np.clip(y / 2.9, 0, 1); d = np.maximum((r - (.80 - .46 * k ** .8) - .06 * np.cos(a * 7 + y * .5) * (1 - k)) * .7, np.maximum(-y, y - 3.0)); d = su(d, ell(p, (0, 2.78, 0), (.55, .30, .34)), .12)
    hood = ell(p, (0, 3.32, -.03), (.35, .46, .40)); hood = su(hood, cap(p, (0, 3.6, -.1), (0, 3.86, -.34), .16, .04), .12); hood = sd(hood, ell(p, (0, 3.22, .30), (.20, .33, .32)), .05); d = su(d, hood, .08)
    face = ell(p, (0, 3.27, .10), (.16, .21, .16)); face = su(face, cub(p, (0, 3.08, .15), (.085, .09, .08), .03), .04)
    for s in (-1, 1): face = sd(face, sph(p, (s * .068, 3.28, .265), .055), .015)
    face = sd(face, sph(p, (0, 3.19, .28), .03), .01); d = np.minimum(d, face)
    for s in (-1, 1): d = su(d, cap(p, (s * .48, 2.72, .02), (s * .56, 2.05, .22), .17, .21), .06); sl = cap(p, (s * .56, 2.05, .22), (s * .22, 2.08, .62), .20, .17); d = su(d, sl, .05); d = su(d, cap(p, (s * .24, 2.10, .6), (s * .16, 2.14, .74), .075, .06), .02)
    bowl = sd(ell(p, (0, 2.26, .80), (.30, .20, .30)), ell(p, (0, 2.42, .80), (.27, .22, .27)), .02); return np.minimum(d, bowl)
def _colossus(p):
    y = p[..., 1]; q = p.copy(); q[..., 0] = np.abs(q[..., 0]); d = ell(q, (0, 2.6, .20), (.98, 1.30, .88)); d = su(d, ell(q, (0, 1.52, .72), (.42, .30, .34)), .2); d = su(d, ell(q, (.52, 2.15, .62), (.34, .36, .34)), .15)
    d = sd(d, ell(q, (.40, 2.80, 1.10), (.30, .17, .22)), .06); d = su(d, ell(q, (.40, 2.80, .88), (.23, .12, .15)), .02); d = su(d, cap(q, (.10, 3.04, 1.06), (.72, 3.10, .78), .11, .09), .05); d = su(d, cap(q, (0, 3.0, 1.02), (0, 2.42, 1.22), .10, .17), .06); d = su(d, sph(q, (.15, 2.38, 1.10), .11), .05)
    d = su(d, cap(q, (0, 2.06, 1.06), (.30, 2.02, .93), .085, .05), .03); d = su(d, cap(q, (0, 1.90, 1.04), (.24, 1.92, .93), .09, .05), .03); d = su(d, np.maximum(np.abs(length((q - np.array([1.04, 2.45, .15]))[..., 1:]) - .24) - .10, np.abs(q[..., 0] - 1.04) - .14), .04)
    lap = cub(q, (1.12, 1.55, -.10), (.24, 1.55, .50), .06) + .022 * np.cos(y * 22); d = su(d, lap, .05); d = su(d, cub(q, (0, .5, -.05), (.75, .6, .62), .1), .12)
    for yy, hx, hy, hz in ((3.62, 1.30, .17, .98), (4.0, 1.12, .24, .82), (4.45, .86, .24, .64), (4.85, .58, .20, .46)): d = su(d, cub(q, (0, yy, -.05), (hx, hy, hz), .05), .02)
    disc = np.maximum(length((q - np.array([0, 4.1, 0]))[..., :2]) - .42, np.abs(q[..., 2] - .82) - .10); d = su(d, disc, .02); d = sd(d, np.maximum(np.abs(length((q - np.array([0, 4.1, 0]))[..., :2]) - .28) - .03, -(q[..., 2] - .86)), .02); return np.maximum(d, -y)
def _dragon(p):
    q = p.copy(); q[..., 0] = np.abs(q[..., 0]); d = ell(q, (0, 1.5, -.4), (.78, .62, .85)); d = su(d, cap(q, (0, 1.35, .1), (0, 1.12, 1.75), .52, .30), .15); d = su(d, cap(q, (.2, 1.5, .3), (.12, 1.38, 1.8), .16, .12), .08); d = sd(d, cub(q, (0, .72, 1.0), (.8, .22, 1.3), .1), .05)
    jaw = su(cap(q, (.42, .62, -.5), (.2, .22, 1.0), .24, .16), cap(q, (0, .18, .9), (0, .2, 1.5), .24, .17), .1); d = su(d, jaw, .08); d = sd(d, sph(q, (.56, 1.62, .32), .20), .05); d = su(d, sph(q, (.46, 1.60, .28), .15), .01); d = su(d, cap(q, (.22, 1.95, .62), (.80, 2.05, -.05), .13, .16), .06); d = sd(d, sph(q, (.17, 1.36, 2.06), .075), .03)
    for z in np.arange(.35, 1.85, .28): t = (z - .3) / 1.6; d = su(d, cap(q, (.36 - .12 * t, .98, z), (.35 - .12 * t, .50 + .1 * t, z + .05), .085, .012), .02); d = su(d, cap(q, (.30 - .1 * t, .30, z - .05), (.30 - .1 * t, .66, z - .02), .07, .012), .02) if z < 1.6 else d
    pts = [(.48, 1.85, -.7), (.92, 2.3, -1.35), (1.16, 2.95, -1.65), (1.08, 3.6, -1.45), (.86, 4.0, -1.05)]; rad = [.27, .23, .17, .10, .02]
    for i in range(4): d = su(d, cap(q, pts[i], pts[i + 1], rad[i], rad[i + 1]) + .018 * np.cos((q[..., 1] - q[..., 2]) * 16), .05)
    d = su(d, cap(q, (.70, 1.2, -.7), (1.25, 1.35, -1.35), .18, .02), .06); d = su(d, cap(q, (.62, .75, -.6), (1.05, .65, -1.15), .15, .02), .06)
    for z in (-.9, -.5, -.1, .3): d = su(d, cap(q, (0, 1.95 - .15 * (z + .9) * .5, z), (0, 2.35 - .2 * (z + .9), z - .22), .11, .015), .05)
    return su(d, cub(q, (0, 1.2, -1.2), (.7, .8, .5), .2), .2)
def _skull(p):
    d = ell(p, (0, .62, -.05), (.40, .40, .50)); d = su(d, cub(p, (0, .30, .22), (.22, .22, .18), .08), .10)
    for s in (-1, 1): d = su(d, sph(p, (s * .27, .42, .26), .12), .05); d = sd(d, sph(p, (s * .16, .52, .43), .13), .03)
    d = sd(d, cub(p, (0, .36, .46), (.05, .08, .1), .02), .02); return sd(d, cub(p, (0, .175, .36), (.17, .012, .1), .01), .01)
def knight(): return sculpt('knight', _knight, (-1.05, -.05, -1.1), (1.05, 4.1, .85), .042, 1700)
def reaper(): return sculpt('reaper', _reaper, (-1.0, -.05, -1.0), (1.0, 4.05, 1.25), .042, 1300)
def colossus(): return sculpt('colossus', _colossus, (-1.6, -.05, -1.2), (1.6, 5.2, 1.55), .05, 4200)
def dragon(): return sculpt('dragon', _dragon, (-1.5, -.2, -2.0), (1.5, 4.2, 2.3), .05, 4200)
def skull(t=170): return sculpt('skull', _skull, (-.55, 0, -.7), (.55, 1.1, .6), .04, t)
def statue(S, body, mat, h, plinth, layer='near', pm='marble', rm='relief', cell=1):
    """statue on a carved plinth; returns [(material, part)]"""
    w = 1.75 * h / 4; return [(pm, join([box(w * 1.12, .16, w * 1.12, .04), box(w * 1.08, .14, w * 1.08, .04).at(0, plinth - .14, 0)])), (rm, box(w * .94, plinth - .30, w * .94, .03, cell=cell).at(0, .16, 0)), (mat, body.sc(h / 4).at(0, plinth, 0))]
def column(h, r, flutes=14, seg=2, cap_leaves=8):
    """fluted column: (shaft parts, gilded parts)"""
    b = [box(r * 2.9, r * .45, r * 2.9, r * .08), lathe([(r * 1.36, r * .45), (r * 1.42, r * .60), (r * 1.34, r * .76), (r * 1.12, r * .84), (r * 1.10, r * .98), (r * 1.22, r * 1.06), (r * 1.20, r * 1.2), (r, r * 1.3)], 16, cap=False)]
    y0, y1 = r * 1.3, h - r * 1.9; ys = np.linspace(0, 1, seg + 1); b.append(lathe([(r * (1 - .14 * t ** 1.6), y0 + (y1 - y0) * t) for t in ys], flutes * 3, lambda t, v: 1 - .075 * (np.abs(np.sin(t * flutes / 2)) > .1), cap=False).bend(lambda V: V))
    q = r * .86; g = [lathe([(q * 1.02, y1), (q * 1.16, y1 + r * .08), (q * 1.02, y1 + r * .2)], 16, cap=False), lathe([(q * 1.0, y1 + r * .2), (q * 1.08, y1 + r * .55), (q * 1.32, y1 + r * .95), (q * 1.75, y1 + r * 1.30), (q * 1.55, y1 + r * 1.34)], cap_leaves * 3, lambda t, v: 1 + .16 * v * np.abs(np.cos(t * cap_leaves / 2)), cap=False)]
    b.append(box(r * 3.1, r * .55, r * 3.1, r * .1).at(0, h - r * .55, 0)); return join(b), join(g)
def brazier(h, r, legs=3):
    b = [lathe([(r * .75, 0), (r * .78, h * .05), (r * .45, h * .10), (r * .20, h * .16), (r * .16, h * .42), (r * .30, h * .47), (r * .16, h * .52), (r * .20, h * .68), (r * .55, h * .76), (r * .98, h * .92), (r * 1.06, h * .985), (r * 1.0, h), (r * .88, h * .97), (r * .5, h * .9), (.001, h * .9)], 14)]
    b += [sweep([(r * .95, h * .95, 0), (r * 1.35, h * 1.02, 0), (r * 1.38, h * .90, 0), (r * 1.15, h * .84, 0)], [.05 * r / .5, .06 * r / .5, .05 * r / .5, .02], 6).rot('y', TAU * k / 4) for k in range(4)]; g = np.random.default_rng(1); c = [rock(k, 0, 5, .24 * r, .2 * r, .24 * r).at(*(g.uniform(-.5, .5) * r, h * .95, g.uniform(-.5, .5) * r)).g(.6 + .4 * g.random()) for k in range(9)]; return join(b), join(c)
def candles(n, seed, spread=.35, hmax=.55):
    g = np.random.default_rng(seed); ps = []; fl = []
    for _ in range(n):
        x, z = g.normal(size=2) * spread * .6; h = g.uniform(.15, hmax); r = g.uniform(.05, .085); ps.append(lathe([(r * 1.35, 0), (r * 1.05, .04), (r, h * .7), (r * 1.05, h), (r * .5, h - .015), (.001, h - .02)], 7, cap=False).bend(lambda V, h=h: V).at(x, 0, z)); p = ps[-1]; p.glow = np.clip((p.V[:, 1] - h * .45) / (h * .55), 0, 1); fl.append((x, h, z))
    return join(ps), fl
def sarcophagus(L=2.4, W=1.05, H=.95, open_=0.):
    st = [box(W * 1.25, .14, L * 1.12, .04), box(W * 1.12, .10, L * 1.05, .03).at(0, .14, 0), box(W * 1.1, .10, L * 1.04, .03).at(0, H - .22, 0)]; rl = [box(W * .98, H - .46, L * .96, .03, band=6).at(0, .24, 0)]
    lid = [box(W * 1.18, .13, L * 1.08, .05), box(W * .92, .14, L * .9, .06, top=.72).at(0, .11, 0)]; fig = [box(.30, .10, 1.2, .04).at(0, .23, .15), lathe([(.001, 0), (.19, .05), (.17, .14), (.001, .19)], 10).at(0, .22, -.68), extrude([(-.05, -.55), (.05, -.55), (.05, .35), (.24, .35), (.24, .45), (.05, .45), (.05, .65), (-.05, .65), (-.05, .45), (-.24, .45), (-.24, .35), (-.05, .35)], .06, .02).rot('x', -math.pi / 2).rot('y', math.pi).at(0, .36, .12)]
    q = join(lid + fig).rot('y', open_ * .5).at(open_ * .45, H - .12, 0); 
    if open_: q = q.rot('z', -.05 * open_)
    return join(st + [q]), join(rl)
def pile(n, r, h, seed, tri=140):
    """heap of skulls on a mound"""
    g = np.random.default_rng(seed); s = skull(tri); ps = []
    for k in range(n): t = k / n; a = k * 2.4; q = r * math.sqrt(1 - t) * g.uniform(.7, 1); ps.append(s.sc(g.uniform(.36, .44)).rot('x', g.uniform(-.5, .4)).rot('y', a + g.uniform(-.6, .6)).at(q * math.sin(a), h * t - .05, q * math.cos(a)).t(g.uniform(.3, .65)))
    return join(ps)
def bones(n, r, seed):
    g = np.random.default_rng(seed); ps = []
    for _ in range(n): L = g.uniform(.25, .5); b = sweep([(-L / 2, 0, 0), (-L * .42, 0, 0), (-L * .25, 0, 0), (L * .25, 0, 0), (L * .42, 0, 0), (L / 2, 0, 0)], [.02, .06, .03, .03, .06, .02], 4); a = g.uniform(0, TAU); q = r * math.sqrt(g.random()); ps.append(b.rot('z', g.uniform(-.2, .2)).rot('y', g.uniform(0, TAU)).at(q * math.sin(a), .05, q * math.cos(a)).t(g.uniform(.35, .65)))
    return join(ps)
def chain(a, b, sag, link=.34, r=.045, n=None):
    a, b = np.array(a, float), np.array(b, float); L = np.linalg.norm(b - a); n = n or int(L / (link * .72)); ps = []; f = lambda t: a + (b - a) * t - np.array([0, sag * 4 * t * (1 - t), 0]); t0 = np.linspace(0, TAU, 7); ringp = Part([], []) if 0 else None
    base = sweep([(math.cos(t) * link * .5, math.sin(t) * link * .28, 0) for t in t0], r, 4)
    for k in range(n):
        p0, p1 = f(k / n), f((k + 1) / n); d = p1 - p0; yaw = math.atan2(-d[2], d[0]); pit = math.atan2(d[1], math.hypot(d[0], d[2])); c = (p0 + p1) / 2; ps.append((base.rot('x', math.pi / 2) if k % 2 else base).rot('z', pit).rot('y', yaw).at(*c))
    return join(ps)
def emblem(kind, s=1.):
    """flat raised heraldic shapes"""
    if kind == 'crown': return join([extrude([(-.5, -.25), (.5, -.25), (.62, .42), (.27, .08), (0, .55), (-.27, .08), (-.62, .42)], .07, .02), box(1.06, .12, .10, .03).at(0, -.44, 0)] + [lathe([(.07, -.06), (.07, .06)], 8).at(x, y, 0) for x, y in ((-.62, .47), (0, .62), (.62, .47))]).sc(s)
    if kind == 'sun': return join([lathe([(.30, -.04), (.30, .04), (.001, .08)], 20).rot('x', math.pi / 2)] + [extrude([(-.08, .36), (.08, .36), (0, .72 if k % 2 else .56)], .05, .015).rot('z', TAU * k / 12) for k in range(12)]).sc(s)
    if kind == 'blade': return extrude([(-.05, .8), (.05, .8), (.05, .55), (.32, .5), (.32, .40), (.09, .38), (.09, -.7), (0, -.95), (-.09, -.7), (-.09, .38), (-.32, .40), (-.32, .5), (-.05, .55)], .07, .02).sc(s)
    if kind == 'flake': return join([box(.09, 1.3, .06, .02).at(0, -.65, 0).rot('z', math.pi * k / 3) for k in range(3)] + [box(.07, .3, .05, .015).rot('z', a).at(0, .35, 0).rot('z', TAU * k / 6) for k in range(6) for a in (-.9, .9)]).sc(s)
def tree(h, r, seed, leaves=1500, crown=5., roots=7, blobs=7, twist=.8):
    """gnarled giant: (bark, leaves)"""
    g = np.random.default_rng(seed); lean = g.uniform(-.6, .6, 2); f = lambda t: np.array([lean[0] * t * t * 3 + .35 * math.sin(t * 5 + seed), h * t, lean[1] * t * t * 3 + .35 * math.cos(t * 4 + seed)]); ts = np.linspace(0, 1, 9); prof = [r * (1.0 - .55 * t + .9 * max(0, .16 - t) / .16) for t in ts]
    n = 18; tr = sweep([f(t) for t in ts], prof, n); a = np.arctan2(tr.V[:, 0], tr.V[:, 2]); ps = [tr.bend(lambda V: V + (.13 * r * np.cos(a * 5 + V[:, 1] * twist) * np.clip(1.2 - V[:, 1] / h, .2, 1.2))[:, None] * np.c_[np.sin(a), 0 * a, np.cos(a)])]
    for k in range(roots):
        q = TAU * k / roots + g.uniform(-.25, .25); L = r * g.uniform(2.2, 3.6); w = g.uniform(-.5, .5); ps.append(sweep([((r * .4 + L * t) * math.sin(q + w * t), r * 1.15 * (1 - t) ** 2.2 - .25 * t, (r * .4 + L * t) * math.cos(q + w * t)) for t in np.linspace(0, 1, 6)], [r * .42 * (1 - .8 * t) for t in np.linspace(0, 1, 6)], 7))
    C = []
    for k in range(blobs):
        q = TAU * k / blobs + g.uniform(-.3, .3); t = g.uniform(.62, .95); s = f(t); L = crown * g.uniform(.55, 1.); e = s + np.array([L * math.sin(q), crown * g.uniform(.10, .5), L * math.cos(q)]); m = (s + e) / 2 + np.array([0, -.3, 0]); ps.append(sweep([s, m, e], [r * .32, r * .2, r * .08], 6)); C.append((e, crown * g.uniform(.38, .55)))
    C.append((f(1.) + np.array([0, crown * .25, 0]), crown * .6)); W = np.array([c[1] ** 2 for c in C]); W /= W.sum(); L = []
    for (c, R), w in zip(C, W):
        m = int(leaves * w); d = g.normal(size=(m, 3)); d /= np.linalg.norm(d, axis=1, keepdims=True); d[:, 1] = np.where(d[:, 1] < -.35, -d[:, 1] * .6, d[:, 1]); rad = R * g.uniform(.72, 1.05, (m, 1)); pc = c + d * rad * [1, .62, 1]; lf = cards(pc, d + g.normal(size=(m, 3)) * .35, R * .20, seed + m, 1.9); lf.tint = np.clip(np.repeat(.42 + .38 * d[:, 1] + g.uniform(-.16, .16, m), 4), .02, 1); lf.glow[:] = 1; L.append(lf)
    return join(ps).t(.5), join(L)
def fern(n, L, seed):
    """arching fronds with a serrated silhouette"""
    g = np.random.default_rng(seed); ps = []
    for k in range(n):
        a = TAU * k / n + g.uniform(-.3, .3); l = L * g.uniform(.75, 1.15); t = np.linspace(0, 1, 9); w = .17 * l * np.sin(np.pi * np.clip(t * .92 + .06, 0, 1)) ** .7 * np.where(np.arange(9) % 2, 1.25, .55); y = l * (1.35 * t - 1.0 * t ** 2.3); x = l * .80 * t; V = np.r_[np.c_[-w, y - .3 * w, x], np.c_[0 * w, y, x], np.c_[w, y - .3 * w, x]]; F = grid_faces(3, 9); p = Part(V, F); p = (p if p.fn()[:, 1].mean() > 0 else p.flip()).rot('y', a); p.tint = np.tile(.30 + .55 * t, 3) + g.uniform(-.1, .1); p.glow = np.tile(t, 3) * .6; ps.append(p)
    return join(ps)
def bush(r, n, seed, tint=.0):
    g = np.random.default_rng(seed); d = g.normal(size=(n, 3)); d /= np.linalg.norm(d, axis=1, keepdims=True); d[:, 1] = np.abs(d[:, 1]); lump = 1 + .25 * vnoise(d * 2.2, seed)[:, None]; p = cards(d * r * lump * g.uniform(.75, 1.05, (n, 1)) * [1, .85, 1], d + g.normal(size=(n, 3)) * .3, r * .24, seed, 1.9); p.tint = np.clip(np.repeat(.22 + tint + .5 * d[:, 1] + g.uniform(-.14, .14, n), 4), .02, 1); p.glow[:] = .5; return p
def mushroom(h, r, seed=0):
    g = np.random.default_rng(seed); c = lathe([(r * .15, h * .80), (r * .95, h * .72), (r, h * .78), (r * .8, h * .97), (r * .4, h * 1.1), (.001, h * 1.14)], 11, cap=False); c.glow[:] = np.clip(1.3 - (c.V[:, 1] - h * .72) / (h * .3), 0, 1); return lathe([(r * .30, 0), (r * .17, h * .4), (r * .2, h * .82)], 7, cap=False).rot('z', g.uniform(-.1, .1)), c
def hstrip(x0, x1, z0, z1, y, band):
    """flat ornament strip lying along z"""
    w = 2 if band == 6 else 1; L = abs(z1 - z0); W = abs(x1 - x0); n = max(1, round(L / 1.6)); zs = np.linspace(z0, z1, n + 1); V = np.r_[np.c_[np.full(n + 1, x0), np.full(n + 1, y), zs], np.c_[np.full(n + 1, x1), np.full(n + 1, y), zs]]; F = grid_faces(2, n + 1); u = zs / (8 * W / w); uv = np.r_[np.c_[u, np.full(n + 1, (band + w * .03) / 8)], np.c_[u, np.full(n + 1, (band + w * .97) / 8)]]; p = Part(V, F, uv[F.reshape(-1)], -1); return p if p.fn()[0, 1] > 0 else p.flip()
def beam_(a, b, w0, w1, planes=2):
    """crossed light shaft planes from a to b"""
    a, b = np.array(a, float), np.array(b, float); d = b - a; d /= np.linalg.norm(d); ps = []
    for k in range(planes): s = np.cross(d, [math.sin(k * math.pi / planes + .4), 0.2, math.cos(k * math.pi / planes + .4)]); s /= np.linalg.norm(s); m = (a + b) / 2; wm = (w0 + w1) / 2; ps.append(Part([a - s * w0 / 2, a + s * w0 / 2, m - s * wm / 2, m + s * wm / 2, b - s * w1 / 2, b + s * w1 / 2], [[0, 1, 3, 2], [2, 3, 5, 4]], [(0, 0), (1, 0), (1, .5), (0, .5), (0, .5), (1, .5), (1, 1), (0, 1)], -1))
    return join(ps)
def fall(w, pts, n=6):
    """sheet following a (z, y) curve, facing +z, uv.y along the drop"""
    P = np.array(pts, float); L = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]; L /= L[-1]; u = np.linspace(0, 1, n); V = np.concatenate([np.c_[(u - .5) * w, np.full(n, y), z + .12 * w * np.sin(u * np.pi)] for z, y in P]); F = grid_faces(len(P), n); uv = np.stack([np.tile(u, len(P)), np.repeat(L, n)], -1); p = Part(V, F, uv[F.reshape(-1)], -1); return p if p.fn()[:, 2].mean() > 0 else p.flip()
def crenel(L, h, d, mat_seed=0, merlon=.8):
    n = max(1, int(L / (merlon * 1.7))); g = np.random.default_rng(mat_seed); return join([box(L, h, d, .06)] + [box(merlon, h * .55 + .25, d * 1.02, .06).at((k + .5) * L / n - L / 2, h - .02, 0).t(.5 + g.uniform(-.1, .1)) for k in range(n)])
def window(w, h, d=.5, seed=0, nv=8):
    """pointed window: (stone frame, glass, tracery). Opening width w, total height h"""
    ap = arc_pts(w, 'gothic', 11); top = ap[:, 1].max(); s = h - top; poly = np.r_[[(-w / 2, 0)], ap + [0, s], [(w / 2, 0)]]; gl = Part(np.c_[poly, np.zeros(len(poly))], [list(range(len(poly)))[::-1]], np.c_[(poly[::-1, 0] / w * .5 + .5), 1 - poly[::-1, 1] / h], -1); gl = gl if gl.fn()[0, 2] > 0 else gl.flip()
    fr = [arch(w, d, .32, 'gothic', nv, .04, seed=seed).at(0, s, .05), box(w + 1.0, .28, d + .25, .06).at(0, -.28, .1)] + [box(.32, s, d, .04).at(x * (w / 2 + .16), 0, .05) for x in (-1, 1)]; tr = [box(.11, s + w * .2, .16, .03).at(0, 0, .1)] + [box(w, .10, .14, .03).at(0, s * q, .1) for q in (.33, .66, 1.)] + [arch(w / 2, .16, .09, 'gothic', 4, .02).at(x * w / 4, s, .1) for x in (-1, 1)]; return join(fr), gl, join(tr)
