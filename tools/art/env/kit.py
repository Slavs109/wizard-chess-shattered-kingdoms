"""Mesh kit for the environment art: numpy parts, SDF sculpting, AO bake and glb export through bpy. Y is up, 1 unit = 1 square."""
import os, math, hashlib, numpy as np, bpy
from scipy.ndimage import gaussian_filter
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../..')
TAU = 2 * math.pi
SCALE = dict(marble=4, obsidian=3.5, granite=2.4, sandstone=4, crystal=3, bronze=1.5, steel=1.5, gold=1.6, magic=4, bone=1.0, cloth=.9, wood=1.6, stonebrick=3.2, floor_tiles=4.2, lava_rock=5, ice=5, moss=2.6, earth=4.5, leather=1, bark=2.4, snow=5, water=7, lava=9)
def vnoise(p, seed=0):
    """smooth value noise of (n,3) points, -1..1"""
    p = np.asarray(p, float) + seed * 17.13; i = np.floor(p).astype(np.int64); f = p - i; f = f * f * (3 - 2 * f); out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                h = ((i[:, 0] + dx) * 73856093) ^ ((i[:, 1] + dy) * 19349663) ^ ((i[:, 2] + dz) * 83492791); h = (h ^ (h >> 13)) * 1274126177 & 0x7fffffff
                out = out + (h % 65536) / 32768 * (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
    return out - 1
def fbm(p, seed=0, o=4): return sum(vnoise(np.asarray(p) * 2 ** k, seed + k) * .5 ** k for k in range(o)) / 1.6
class Part:
    """polygon soup with per-corner uv. uw: >0 = uv.x wraps a circumference of that length, 0 = metric uv, -1 = final uv"""
    def __init__(s, V, F, uv=None, uw=0.):
        s.V = np.asarray(V, float).reshape(-1, 3); u = np.zeros(len(V), bool); u[np.concatenate([np.asarray(f, int) for f in F]) if len(F) else []] = True; ix = np.cumsum(u) - 1; s.V = s.V[u]; F = [ix[np.asarray(f, int)] for f in F]; s.lt = np.array([len(f) for f in F], int); s.lv = np.concatenate([np.asarray(f, int) for f in F]) if len(F) else np.zeros(0, int)
        s.uv = s.box_uv() if uv is None else np.asarray(uv, float).reshape(-1, 2); s.uw = np.full(len(s.lv), float(uw)); s.tint = np.full(len(s.V), .5); s.glow = np.zeros(len(s.V))
    def fn(s):
        st = np.concatenate([[0], np.cumsum(s.lt)[:-1]]); a = s.V[s.lv]; nx = np.arange(len(s.lv)) + 1; e = st + s.lt - 1; nx[e] = st
        c = np.cross(a, a[nx]); n = np.add.reduceat(c, st); return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-12)
    def box_uv(s):
        ax = np.repeat(np.abs(s.fn()).argmax(1), s.lt); p = s.V[s.lv]
        return np.where((ax == 0)[:, None], p[:, [2, 1]], np.where((ax == 1)[:, None], p[:, [0, 2]], p[:, [0, 1]])) * [1, -1]
    def copy(s): q = object.__new__(Part); q.__dict__ = {k: v.copy() for k, v in s.__dict__.items()}; return q
    def at(s, x=0, y=0, z=0): q = s.copy(); q.V = q.V + [x, y, z]; return q
    def sc(s, x, y=None, z=None):
        q = s.copy(); y = x if y is None else y; z = x if z is None else z; q.V = q.V * [x, y, z]; m = (abs(x) + abs(y) + abs(z)) / 3; k = q.uw >= 0; q.uv[k] *= m; q.uw[q.uw > 0] *= m
        return q.flip() if x * y * z < 0 else q
    def flip(s):
        q = s.copy(); st = np.concatenate([[0], np.cumsum(q.lt)[:-1]]) if len(q.lt) else []; idx = np.concatenate([np.arange(a, a + l)[::-1] for a, l in zip(st, q.lt)]); q.lv = q.lv[idx]; q.uv = q.uv[idx]; q.uw = q.uw[idx]; return q
    def rot(s, ax, a):
        c, n = math.cos(a), math.sin(a); R = dict(x=[[1, 0, 0], [0, c, -n], [0, n, c]], y=[[c, 0, n], [0, 1, 0], [-n, 0, c]], z=[[c, -n, 0], [n, c, 0], [0, 0, 1]])[ax]; q = s.copy(); q.V = q.V @ np.array(R).T; return q
    def t(s, v): q = s.copy(); q.tint[:] = v; return q
    def g(s, v=1.): q = s.copy(); q.glow[:] = v; return q
    def bend(s, f): q = s.copy(); q.V = f(q.V.copy()); return q
    def rough(s, amp, freq=1.5, seed=0): return s.bend(lambda V: V + amp * np.stack([vnoise(V * freq, seed), vnoise(V * freq, seed + 5), vnoise(V * freq, seed + 9)], -1))
def join(ps):
    ps = [p for p in ps if p is not None]; q = object.__new__(Part); o = np.cumsum([0] + [len(p.V) for p in ps])
    q.V = np.concatenate([p.V for p in ps]); q.lv = np.concatenate([p.lv + a for p, a in zip(ps, o)])
    for k in ('lt', 'uv', 'uw', 'tint', 'glow'): setattr(q, k, np.concatenate([getattr(p, k) for p in ps]))
    return q
def box(sx, sy, sz, b=.04, top=1., band=None, cell=None):
    """chamfered box standing on y=0. band: trim ornament on the sides, cell: relief panel on the sides"""
    h = np.array([sx, sy, sz]) / 2; b = min(b, h.min() * .8); V = []; idx = {}
    for c in np.ndindex(2, 2, 2):
        s = np.array(c) * 2 - 1
        for a in range(3): v = s * (h - b); v[a] = s[a] * h[a]; idx[c, a] = len(V); V.append(v)
    F = []
    for a in range(3):
        o = [k for k in range(3) if k != a]
        for s in (0, 1):
            q = []
            for u, w in ((0, 0), (1, 0), (1, 1), (0, 1)): c = [0, 0, 0]; c[a] = s; c[o[0]] = u; c[o[1]] = w; q.append(idx[tuple(c), a])
            F.append(q)
        for u, w in ((0, 0), (1, 0), (1, 1), (0, 1)):
            c0 = [0, 0, 0]; c0[o[0]] = u; c0[o[1]] = w; c1 = list(c0); c1[a] = 1; F.append([idx[tuple(c0), o[0]], idx[tuple(c1), o[0]], idx[tuple(c1), o[1]], idx[tuple(c0), o[1]]])
    F += [[idx[c, 0], idx[c, 1], idx[c, 2]] for c in np.ndindex(2, 2, 2)]; V = np.array(V)
    for k, f in enumerate(F):
        p = V[f]; n = np.cross(p[1] - p[0], p[2] - p[0])
        if n @ p.mean(0) < 0: F[k] = f[::-1]
    uv = None; uw = 0
    if band is not None or cell is not None:
        uw = -1; uv = []; b0, b1 = (band / 8, (band + (2 if band == 6 else 1)) / 8) if band is not None else (0, 1)
        for f in F:
            p = V[f]; n = np.abs(np.cross(p[1] - p[0], p[2] - p[0])); a = n.argmax(); v = 1 - (p[:, 1] / h[1] * .5 + .5); u = p[:, 0 if a == 2 else 2]
            if cell is not None:
                w = h[0 if a == 2 else 2]; uu = u / w * .5 + .5; cx, cy = cell % 2, cell // 2
                uv += [((cx + q) / 2, (cy + r) / 2) for q, r in zip(uu, v)] if a != 1 else [((cx + .012) / 2, (cy + .3 + .3 * q) / 2) for q in uu]
            else:
                per = 8 * sy / (2 if band == 6 else 1); L = 2 * h[0 if a == 2 else 2]; per = L / max(.5, round(L / per * 8) / 8)
                uv += [(q / per, b0 + (b1 - b0) * (.03 + .94 * r)) for q, r in zip(u, v)] if a != 1 else [(q / per, b0 + (b1 - b0) * .06) for q in u]
    V[V[:, 1] > 0] *= [top, 1, top]; V[:, 1] += h[1]; return Part(V, F, uv, uw)
def grid_faces(m, n, closed=False, flip=False):
    k = n if closed else n - 1; a = np.arange(m - 1)[:, None] * n + np.arange(k)[None]; b = np.arange(m - 1)[:, None] * n + (np.arange(k)[None] + 1) % n
    F = np.stack([a, a + n, b + n, b], -1).reshape(-1, 4); return F[:, ::-1] if flip else F
def lathe(prof, n=16, mod=None, band=None, cap=True, arc=TAU, start=0.):
    """profile [(radius, y), ...] bottom to top"""
    P = np.array(prof, float); m = len(P); closed = arc >= TAU - 1e-6; k = n + 1; t = start + np.linspace(0, arc, k); r = np.repeat(P[:, :1], k, 1)
    if mod: r = r * mod(t[None], (P[:, 1:] - P[0, 1]) / (np.ptp(P[:, 1]) + 1e-9))
    V = np.stack([r * np.sin(t), np.repeat(P[:, 1:], k, 1), r * np.cos(t)], -1).reshape(-1, 3); F = grid_faces(m, k)[:, ::-1]
    if closed: V = V.reshape(m, k, 3); V[:, -1] = V[:, 0]; V = V.reshape(-1, 3)
    L = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P, axis=0).T))]); C = arc * P[:, 0].max()
    if band is not None: hh = L[-1]; w = 2 if band == 6 else 1; rep = max(1, round(C / (8 * hh / w))); uv = np.stack([np.repeat(np.linspace(0, rep, k)[None], m, 0), np.repeat((band + w * (1 - L / hh))[:, None] / 8, k, 1)], -1); uw = -1
    else: uv = np.stack([np.repeat(np.linspace(0, C, k)[None], m, 0), np.repeat(-L[:, None], k, 1)], -1); uw = C
    uv = uv.reshape(-1, 2)[F.reshape(-1)]
    lv = F.copy()
    if closed: lv = np.where(lv % k == k - 1, lv - (k - 1), lv)
    p = Part(V, lv, uv, uw); ps = [p]
    if cap and closed:
        for row, up in ((0, 0), (m - 1, 1)):
            if P[row, 0] > 1e-3: c = V[row * k:row * k + n]; ps.append(Part(c, [list(range(n)) if up else list(range(n))[::-1]], None if band is None else np.full((n, 2), [.02, (band + .06) / 8]), 0 if band is None else -1))
    q = join(ps); return q
def ring(r0, r1, y, h=.05, n=48, band=None):
    """flat annular inlay or curb with bevelled edges; band draws the ornament on its top face"""
    if band is None: return lathe([(r0, y), (r0 + .02, y + h), (r1 - .03, y + h), (r1, y + h - .03), (r1, y - .3)], n, cap=False)
    t = np.linspace(0, TAU, n + 1); V = np.concatenate([np.stack([r * np.sin(t), np.full(n + 1, y + h), r * np.cos(t)], -1) for r in (r1, r0)]); F = grid_faces(2, n + 1); w = 2 if band == 6 else 1
    rep = max(1, round(TAU * (r0 + r1) / 2 / (8 * (r1 - r0) / w))); uv = np.concatenate([np.stack([np.linspace(0, rep, n + 1), np.full(n + 1, q / 8)], -1) for q in (band + w * .97, band + w * .03)]); p = Part(V, F, uv[F.reshape(-1)], -1)
    return p if p.fn()[0, 1] > 0 else p.flip()
def sweep(path, rad, n=8, flat=1.):
    """tube along a polyline"""
    P = np.array(path, float); m = len(P); R = np.broadcast_to(np.array(rad, float), (m,)); T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True) + 1e-9; u = np.array([0, 1, 0.]) if abs(T[0, 1]) < .9 else np.array([1., 0, 0]); V = []
    for k in range(m): a = np.cross(T[k], u); a /= np.linalg.norm(a) + 1e-9; u = np.cross(a, T[k]); t = np.linspace(0, TAU, n + 1); V.append(P[k] + R[k] * (np.cos(t)[:, None] * a + flat * np.sin(t)[:, None] * u))
    V = np.concatenate(V); F = grid_faces(m, n + 1)[:, ::-1]; L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); C = TAU * R.max(); uv = np.stack([np.tile(np.linspace(0, C, n + 1), m), np.repeat(L, n + 1)], -1)[F.reshape(-1)]
    lv = np.where(F % (n + 1) == n, F - n, F); p = Part(V, lv, uv, C); c = [Part(V[:n], [list(range(n))]), Part(V[-n - 1:-1], [list(range(n))[::-1]])]; q = join([p] + c); f = p.fn(); o = (V[lv].mean(1) - np.repeat((P[:-1] + P[1:]) / 2, n, 0)); return q.flip() if (f * o).sum() < 0 else q
def extrude(poly, d, b=.03, back=True):
    """polygon in xy extruded along z with chamfered front and back"""
    P = np.array(poly, float); a = np.sum(P[:, 0] * np.roll(P[:, 1], -1) - np.roll(P[:, 0], -1) * P[:, 1]); P = P if a > 0 else P[::-1]; n = len(P)
    e = np.roll(P, -1, 0) - P; e /= np.linalg.norm(e, axis=1, keepdims=True) + 1e-9; q = np.stack([e[:, 1], -e[:, 0]], -1); m = q + np.roll(q, 1, 0); m /= np.maximum((m * m).sum(1, keepdims=True) / 2, .5); I = P - m * b
    z = lambda A, zz: np.c_[A, np.full(n, zz)]; V = np.concatenate([z(I, -d / 2), z(P, -d / 2 + b), z(P, d / 2 - b), z(I, d / 2)]); F = [list(range(3 * n, 4 * n))] + ([list(range(n))[::-1]] if back else [])
    for k in range(0 if back else 1, 3):
        for i in range(n): j = (i + 1) % n; F.append([k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i])
    return Part(V, F)
def arc_pts(w, kind='round', n=9):
    """arch centreline from (-w/2,0) over the top to (w/2,0)"""
    if kind == 'round': t = np.linspace(math.pi, 0, n); return np.c_[np.cos(t), np.sin(t)] * w / 2
    R = w * (1.0 if kind == 'gothic' else .8); k = n // 2 + 1; a1 = math.acos(np.clip((R - w / 2) / R, -1, 1)); t = np.linspace(math.pi, math.pi - a1, k); L = np.c_[-w / 2 + R + R * np.cos(t), R * np.sin(t)]; return np.concatenate([L, (L * [-1, 1])[::-1][1:]])
def arch(w, d, th, kind='round', n=11, b=.03, tint=.12, seed=0):
    """voussoirs, springing at y=0"""
    c = arc_pts(w, kind, n + 1); g = np.random.default_rng(seed); T = np.gradient(c, axis=0); T[0] = c[1] - c[0]; T[-1] = c[-1] - c[-2]
    if kind != 'round': T[n // 2 + (n % 2)] = (1, 0) if (n + 1) % 2 else T[n // 2]
    N_ = np.c_[-T[:, 1], T[:, 0]]; N_ /= np.linalg.norm(N_, axis=1, keepdims=True); ps = []
    for k in range(len(c) - 1):
        o = g.uniform(0, .04) * th; q = [c[k], c[k + 1], c[k + 1] + N_[k + 1] * (th + o), c[k] + N_[k] * (th + o)]; ps.append(extrude(q, d + g.uniform(-.02, .02), b).t(.5 + g.uniform(-tint, tint)))
    return join(ps)
def ico(sub):
    p = (1 + 5 ** .5) / 2; V = np.array([[-1, p, 0], [1, p, 0], [-1, -p, 0], [1, -p, 0], [0, -1, p], [0, 1, p], [0, -1, -p], [0, 1, -p], [p, 0, -1], [p, 0, 1], [-p, 0, -1], [-p, 0, 1]]); V /= np.linalg.norm(V[0])
    F = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]; V = list(V)
    for _ in range(sub):
        c = {}; G = []
        def mid(a, b):
            k = (min(a, b), max(a, b))
            if k not in c: v = V[a] + V[b]; V.append(v / np.linalg.norm(v)); c[k] = len(V) - 1
            return c[k]
        for a, b, d in F: x, y, z = mid(a, b), mid(b, d), mid(d, a); G += [[a, x, z], [b, y, x], [d, z, y], [x, y, z]]
        F = G
    return np.array(V), F
def rock(seed=0, sub=2, cuts=14, sx=1, sy=1, sz=1, keep=.62):
    """chiselled boulder: sphere clipped by random planes"""
    g = np.random.default_rng(seed); V, F = ico(sub); V = V * 1.25
    for _ in range(cuts): n = g.normal(size=3); n /= np.linalg.norm(n); d = g.uniform(keep, 1.0); q = V @ n; V = np.where((q > d)[:, None], V - (q - d)[:, None] * n, V)
    return Part(V, F).sc(sx, sy, sz).rough(.03 * min(sx, sy, sz), 3 / max(sx, sy, sz), seed)
def shard(h, r, n=6, seed=0, tip=.35):
    """crystal prism with an off-centre faceted tip"""
    g = np.random.default_rng(seed); k = 1 + .18 * g.uniform(-1, 1, n); prof = [(r * .75, 0), (r, h * .12), (r * .93, h * (1 - tip)), (r * .02, h)]; p = lathe(prof, n, lambda t, v: np.r_[k, k[:1]][None]); ox, oz = g.uniform(-.35, .35, 2) * r; m = p.V[:, 1] > h * .9; p.V[m] += [ox, 0, oz]; return p
def ground(rings, seg, hf, r0=0., jitter=0, seed=0):
    """polar height field. rings = list of radii"""
    g = np.random.default_rng(seed); R = np.array(rings, float); t = np.linspace(0, TAU, seg + 1)[:-1]; rr, tt = np.meshgrid(R, t, indexing='ij'); rr = rr * (1 + jitter * g.uniform(-1, 1, rr.shape)); x, z = rr * np.sin(tt), rr * np.cos(tt); y = hf(x, z); V = np.stack([x, y, z], -1).reshape(-1, 3); F = [list(f) for f in grid_faces(len(R), seg, True)[:, ::-1]]
    if r0 == 0: V = np.r_[V, [[0, float(np.ravel(hf(np.zeros(1), np.zeros(1)))[0]), 0]]]; F += [[len(V) - 1, i, (i + 1) % seg] for i in range(seg)]
    p = Part(V, F); f = p.fn(); p = p.flip() if f[:, 1].mean() < 0 else p; p.uv = p.V[p.lv][:, [0, 2]].copy(); return p
def plate(pts, y, h=.2, b=.04):
    """horizontal slab from an xz polygon"""
    return extrude([(x, -z) for x, z in pts], h, b, False).rot('x', -math.pi / 2).at(0, y - h / 2, 0)
def ngon(n, r, a0=0.): return [(r * math.sin(a0 + TAU * k / n), r * math.cos(a0 + TAU * k / n)) for k in range(n)]
def banner(w, h, seed=0, nx=9, ny=12, tail=.35, fold=.10):
    """hanging cloth, top at y=0, facing +z, two sided"""
    u = np.linspace(-1, 1, nx); v = np.linspace(0, 1, ny); vv, uu = np.meshgrid(v, u, indexing='ij'); g = np.random.default_rng(abs(int(seed))); f = g.uniform(0, 6)
    z = fold * (np.sin(uu * 5.5 + f + vv * 1.2) * (.25 + .75 * vv) + .5 * np.sin(vv * 6 + f)); y = -vv * (h - tail * (1 - np.abs(uu)))
    V = np.stack([uu * w / 2 * (1 - .04 * vv), y, z], -1).reshape(-1, 3); F = grid_faces(ny, nx); uv = np.stack([uu * w / 2, vv * h], -1).reshape(-1, 2)[F.reshape(-1)]; p = Part(V, F, uv); p = p if p.fn()[:, 2].mean() > 0 else p.flip(); b = p.flip(); b.V = b.V + [0, 0, -.02]; return join([p, b])
def cards(centers, normals, size, seed=0, leaf=2.2, tint=(.3, .7)):
    """solid leaf blades (diamond, folded) scattered with given normals"""
    g = np.random.default_rng(seed); n = len(centers); N_ = normals / (np.linalg.norm(normals, axis=1, keepdims=True) + 1e-9); r = g.normal(size=(n, 3)); a = np.cross(N_, r); a /= np.linalg.norm(a, axis=1, keepdims=True) + 1e-9; b = np.cross(N_, a); s = size * g.uniform(.7, 1.3, n)[:, None]; C = np.asarray(centers)
    V = np.stack([C - a * s * leaf / 2, C - a * s * .1 + b * s * .5 - N_ * s * .22, C + a * s * leaf / 2 - N_ * s * .35, C - a * s * .1 - b * s * .5 - N_ * s * .22], 1).reshape(-1, 3); k = np.arange(n)[:, None] * 4
    F = np.concatenate([k + [0, 1, 2], k + [0, 2, 3]]); p = Part(V, F, np.tile([[.1, .1], [.5, .3], [.9, .9]], (2 * n, 1)) * .5); p.tint = np.repeat(g.uniform(*tint, n), 4); return p
# ---- signed distance sculpting -------------------------------------------------------------------
def length(p): return np.sqrt((p * p).sum(-1))
def sph(p, c, r): return length(p - np.array(c)) - r
def ell(p, c, r): q = (p - np.array(c)) / np.array(r); k = length(q); return (k - 1) * min(r)
def cap(p, a, b, ra, rb=None): a, b = np.array(a, float), np.array(b, float); rb = ra if rb is None else rb; h = np.clip(((p - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1); return length(p - a - h[..., None] * (b - a)) - (ra + (rb - ra) * h)
def cub(p, c, h, r=.02): q = np.abs(p - np.array(c)) - np.array(h) + r; return length(np.maximum(q, 0)) + np.minimum(q.max(-1), 0) - r
def su(a, b, k=.08): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b + (a - b) * h - k * h * (1 - h)
def sd(a, b, k=.05): return -su(-a, b, k)
def sculpt(name, fn, lo, hi, res, tris):
    """polygonise an SDF, decimate, cache in /tmp"""
    import inspect
    from skimage.measure import marching_cubes
    key = hashlib.md5((inspect.getsource(fn) + 'v2' + repr((lo, hi, res, tris))).encode()).hexdigest()[:10]; path = f'/tmp/envcache/{name}_{key}.npz'
    if not os.path.exists(path):
        os.makedirs('/tmp/envcache', exist_ok=True); lo = [a - .37 * res * f for a, f in zip(lo, (1, .83, 1.21))]; ax = [np.arange(a, b, res) for a, b in zip(lo, hi)]; P = np.stack(np.meshgrid(*ax, indexing='ij'), -1); D = fn(P); D = np.pad(D, 1, constant_values=1.); V, F, _, _ = marching_cubes(D, 0); V = (V - 1) * res + np.array(lo)
        me = bpy.data.meshes.new(name); me.from_pydata(V.tolist(), [], F.tolist()); ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob); m = ob.modifiers.new('d', 'DECIMATE'); m.ratio = min(1, tris / len(F)); m.use_collapse_triangulate = True
        e = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); V = np.array([v.co for v in e.vertices]); F = np.array([list(p.vertices) for p in e.polygons]); np.savez(path, V=V, F=F); bpy.data.objects.remove(ob)
    d = np.load(path); F = d['F']; V = d['V']; ar = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1); F = F[ar > 1e-6]; F = F[np.unique(np.sort(F, 1), axis=0, return_index=True)[1]]; p = Part(V, F); c = p.V.mean(0)
    return p if ((p.V[p.lv[::3]] * p.fn()).sum(1) * 0 + ((p.V[p.lv].reshape(-1, 3, 3)[:, 0] * np.cross(p.V[p.lv].reshape(-1, 3, 3)[:, 1], p.V[p.lv].reshape(-1, 3, 3)[:, 2])).sum(1))).sum() > 0 else p.flip()
# ---- scene ---------------------------------------------------------------------------------------
class Scene:
    def __init__(s): s.b = {}; bpy.ops.wm.read_factory_settings(use_empty=True)
    def add(s, mat, part, layer='near'):
        if isinstance(part, (list, tuple)): part = join(part)
        s.b.setdefault((layer, mat), []).append(part); return part
    def tris(s): return {f'{l}/{m}': int((join(p).lt - 2).sum()) for (l, m), p in s.b.items()}
    def export(s, path, ao_dist=2.5, samples=48, smooth=38, ao=True):
        obs = {}
        for layer in sorted({l for l, _ in s.b}):
            mats = [m for l, m in s.b if l == layer]; ps = []; mi = []
            for k, m in enumerate(mats):
                p = join(s.b[layer, m]); u = p.uv.copy(); sc = SCALE.get(m.split('@')[0], 3.); met = p.uw == 0; u[met] /= sc; w = p.uw > 0
                u[w, 0] = u[w, 0] / p.uw[w] * np.maximum(1, np.round(p.uw[w] / sc)); u[w, 1] /= sc; p.uv = u; ps.append(p); mi += [k] * len(p.lt)
            p = join(ps); me = bpy.data.meshes.new(layer); V = np.c_[p.V[:, 0], -p.V[:, 2], p.V[:, 1]].astype('f4'); me.vertices.add(len(V)); me.vertices.foreach_set('co', V.ravel()); me.loops.add(len(p.lv)); me.loops.foreach_set('vertex_index', p.lv.astype('i4')); st = np.concatenate([[0], np.cumsum(p.lt)[:-1]]).astype('i4')
            me.polygons.add(len(st)); me.polygons.foreach_set('loop_start', st); me.polygons.foreach_set('loop_total', p.lt.astype('i4')); me.polygons.foreach_set('material_index', np.array(mi, 'i4')); me.update(calc_edges=True); uvl = me.uv_layers.new(name='UV'); uvl.data.foreach_set('uv', np.c_[p.uv[:, 0], 1 - p.uv[:, 1]].astype('f4').ravel())
            for m in mats: me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
            me.polygons.foreach_set('use_smooth', np.ones(len(st), bool)); me.set_sharp_from_angle(angle=math.radians(smooth)); c = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); c.data.foreach_set('color', np.ones(len(V) * 4, 'f4')); me.color_attributes.active_color = c; me.color_attributes.render_color_index = 0
            ob = bpy.data.objects.new(layer, me); bpy.context.collection.objects.link(ob); obs[layer] = (ob, p)
        if ao:
            sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = samples; w = sc.world or bpy.data.worlds.new('w'); sc.world = w; w.light_settings.distance = ao_dist; sc.render.bake.target = 'VERTEX_COLORS'; sc.render.threads_mode = 'FIXED'; sc.render.threads = 2
            for layer, (ob, p) in obs.items():
                for l2, (o2, _) in obs.items(): o2.hide_render = l2 == 'inlay' and layer != 'inlay'   # thin inlays must not black out the floor under them
                bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob; bpy.ops.object.bake(type='AO', target='VERTEX_COLORS')
        for layer, (ob, p) in obs.items():
            me = ob.data; c = me.color_attributes['Col']; a = np.empty(len(me.vertices) * 4, 'f4'); c.data.foreach_get('color', a); a = a.reshape(-1, 4); a[:, 0] = np.clip(a[:, 0] ** .8, .06, 1); a[:, 1] = np.clip(p.tint, 0, 1); a[:, 2] = np.clip(p.glow, 0, 1); a[:, 3] = 1; a = np.round(a * 255) / 255; c.data.foreach_set('color', a.ravel())
        os.makedirs(os.path.dirname(path), exist_ok=True); bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_materials='EXPORT', export_vertex_color='ACTIVE', export_normals=True, export_tangents=False, export_animations=False, export_yup=True, export_image_format='NONE'); t = s.tris(); print(os.path.basename(path), 'tris', sum(t.values()), 'surfaces', len(t), 'MB', round(os.path.getsize(path) / 1e6, 2), flush=True); return t
