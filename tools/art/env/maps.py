"""Campaign map backgrounds: a small terrain built with the kit, rendered in Cycles with a tilted orthographic camera, then painted over in numpy.
python3 maps.py [legion undead] ; prints the normalised road stops (campaign nodes)."""
import sys
from props import *
from PIL import Image
from scipy.ndimage import gaussian_filter, uniform_filter, map_coordinates
W, H, TILT = 32., 18., math.radians(38); D = H / math.cos(TILT) + 5; NX, NZ = 640, 460
# road stops in map units (x right, z towards the viewer)
STOPS = dict(legion=[(-13, 8), (-10.2, 5.2), (-12.2, 1.2), (-9.2, -3.2), (-5.8, -.6), (-6.2, 4.8), (-2.2, 7.4), (.4, 3.4), (-1.6, -1.6), (-3, -6.6), (2, -7.6), (4.6, -3), (6.2, 2.6), (9.6, 5.8), (12.4, -2)],
             undead=[(13, 7.6), (9.6, 8.4), (6.4, 5.2), (10.4, 2.0), (12.6, -2.6), (8.6, -6.4), (4.6, -3.4), (2.2, 1.6), (.2, 6.8), (-4.2, 7.6), (-6.6, 3.2), (-3.0, -.8), (-4.4, -6.0), (-9.4, -5.6), (-12.2, .4)])
def spline(P, n=24):
    P = np.array(P, float); Q = np.r_[[2 * P[0] - P[1]], P, [2 * P[-1] - P[-2]]]; t = np.linspace(0, 1, n, endpoint=False)[:, None]; o = []
    for i in range(1, len(Q) - 2): a, b, c, d = Q[i - 1:i + 3]; o.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.concatenate(o + [P[-1:]])
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def dist(P, X, Z):
    from scipy.spatial import cKDTree
    return cKDTree(P).query(np.c_[X.ravel(), Z.ravel()])[0].reshape(X.shape)
def build(kind):
    s = Scene(); g = np.random.default_rng(7 if kind == 'legion' else 9); un = kind == 'undead'; road = spline(STOPS[kind]); x = np.linspace(-W / 2 - 2, W / 2 + 2, NX); z = np.linspace(-D / 2 - 3, D / 2 + 1, NZ); X, Z = np.meshgrid(x, z); P = np.stack([X, 0 * X, Z], -1).reshape(-1, 3); f = lambda k, sd, o=5: fbm(P * k, sd, o).reshape(X.shape); so = 3 if un else 1
    dr = dist(road, X, Z); rg = 1 - np.abs(f(.17, so, 5)) * 2.2; rg2 = 1 - np.abs(f(.42, so + 40, 5)) * 2.0; zone = f(.07, so + 20, 3)
    if un: m = ss(-.05, .32, zone + .25 * np.exp(-((X + 5) ** 2 + (Z + 8) ** 2) / 26) + .45 * np.exp(-((X - 2) ** 2 + (Z + 9) ** 2) / 20)); sea = ss(1.8, -1.2, Z * 0 + 17.0 - X - 1.2 * f(.25, 77) * 4 + 0) * 0; rift = np.abs(X * .42 + Z - 1.6 + 2.2 * f(.12, 55, 4)); lake = ss(.55, .10, rift) * ss(1.0, 1.8, dr + .8)
    else: m = ss(.0, .30, zone + .55 * np.exp(-((X + 1) ** 2 / 60 + (Z + 11) ** 2 / 9)) + .35 * np.exp(-((X - 9) ** 2 + (Z + 4.5) ** 2) / 22)); lake = ss(.4, 2.2, (Z - 7.6) + .16 * X + 3.0 * f(.13, 60, 4) + 1.4) * ss(.9, 2.2, dr); rift = np.abs(X - 3.2 + .22 * Z + 2.4 * f(.16, 90, 4)); lake = np.maximum(lake, ss(.34, .12, rift) * ss(-7.5, -5.5, Z))
    m = m * ss(.5, 2.2, dr); h = .25 + .30 * f(.3, so + 9, 5) + m * (np.clip(rg, 0, 1) ** 1.5 * 2.1 + np.clip(rg2, 0, 1) ** 2 * .9); flat = np.exp(-(dr / .55) ** 2); h = h * (1 - .55 * flat) + .18 * flat; h = h * (1 - lake) - .32 * lake
    gz, gx = np.gradient(h, z[1] - z[0], x[1] - x[0]); sl = np.hypot(gx, gz); n1 = f(.9, 30, 4); n2 = f(3.5, 31, 3)
    if un: lo, mid, rockc, top, wat = [(.17, .135, .165), (.26, .20, .23), (.21, .19, .25), (.50, .48, .58), (1., .26, .035)]; patch = (.20, .25, .13)
    else: lo, mid, rockc, top, wat = [(.17, .28, .075), (.40, .41, .15), (.36, .32, .28), (.93, .95, 1.), (.06, .27, .36)]; patch = (.60, .48, .20)
    mx = lambda a, b, t: np.array(a) * (1 - t[..., None]) + np.array(b) * t[..., None]; C = mx(lo, mid, ss(-.5, .5, n1 + .3 * n2)); C = mx(C, patch, ss(.15, .5, f(.22, 44, 4)) * .75); C = mx(C, rockc, ss(.55, 1.25, sl + .3 * n2)); C = mx(C, top, ss(1.45, 1.95, h + .35 * n1 - .15 * sl)); C = mx(C, (.72, .60, .42) if not un else (.42, .36, .38), ss(.2, .02, np.abs(lake - .35)) * 0 + ss(.05, .3, lake) * ss(.6, .3, lake)); C = mx(C, (.63, .50, .33) if not un else (.50, .43, .44), ss(.24, .13, dr + .05 * n2)); C = C * (1 + .20 * n2[..., None]); C = mx(C, wat, ss(.45, .7, lake)); 
    if not un: C = mx(C, (.45, .68, .70), ss(.45, .6, lake) * ss(.95, .6, lake) * .8)
    vis = s.b.setdefault(('m', 'terrain'), []); V = np.stack([X, h, Z], -1).reshape(-1, 3); F = grid_faces(NZ, NX); p = Part(V, F, np.c_[V[F.reshape(-1), 0], V[F.reshape(-1), 2]], 0); p = p if p.fn()[:, 1].mean() > 0 else p.flip(); em = (ss(.45, .8, lake) * (.6 + .8 * np.clip(n1 + .4, 0, 1))) if un else 0 * h; lw = 0 if un else 1
    parts = [(p, np.clip(C, 0, 1).reshape(-1, 3), em.ravel(), (ss(.5, .8, lake) * lw).ravel())]; hh = lambda a, b: float(map_coordinates(h, [[(b - z[0]) / (z[1] - z[0])], [(a - x[0]) / (x[1] - x[0])]], order=1)[0]); lk = lambda a, b: float(map_coordinates(np.maximum(lake, ss(.95, .6, dr) * 1.0) + (sl > 1.1), [[(b - z[0]) / (z[1] - z[0])], [(a - x[0]) / (x[1] - x[0])]], order=1)[0])
    def put(q, a, b, col, y=None, e=0., k=1.): parts.append((q.sc(k).at(a, hh(a, b) - .03 if y is None else y, b), np.tile(col, (len(q.V), 1)) * (.75 + q.tint[:, None] * .5), np.full(len(q.V), e), np.zeros(len(q.V))))
    dens = fbm(np.c_[g.uniform(-W / 2 - 1, W / 2 + 1, 5200), np.zeros(5200), g.uniform(-D / 2 - 1, D / 2, 5200)] * .22, 70, 3) if 0 else None; cnt = 0
    for _ in range(9000):
        a, b = g.uniform(-W / 2 - 1, W / 2 + 1), g.uniform(-D / 2 - 1.5, D / 2 + .5)
        if fbm([[a * .20, 0, b * .20]], 70, 3)[0] < .08 or lk(a, b) > .15 or cnt > 1500: continue
        cnt += 1; r = g.uniform(.13, .22); t = g.uniform(.2, .8)
        if un: put(join([sweep([(0, 0, 0), (.02, r * 1.6, 0), (.05, r * 3.0, .02)], [r * .22, r * .14, .008], 4)] + [sweep([(0, r * q, 0), (r * .9 * math.sin(w), r * (q + .9), r * .9 * math.cos(w))], [r * .10, .006], 3) for q, w in ((1.1, g.uniform(0, 6)), (1.6, g.uniform(0, 6)), (2., g.uniform(0, 6)))]).t(t), a, b, (.12, .09, .10))
        elif g.random() < .55: put(join([lathe([(r * (1 - i * .24), r * (.5 + i * .8)), (r * (.30 - i * .09), r * (1.5 + i * .8))], 6) for i in range(3)]).t(t), a, b, (.07, .17, .07))
        else: put(rock(int(g.integers(40)), 1, 6, r * 1.1, r * 1.0, r * 1.1).at(0, r * .9, 0).t(t), a, b, (.20, .30, .07) if g.random() < .85 else (.46, .28, .07))
    stone = (.62, .56, .47) if not un else (.24, .22, .27); roof = (.12, .22, .50) if not un else (.30, .07, .10)
    def tower(a, b, r, ht, c=None, rf=None): c = c or stone; put(lathe([(r * 1.2, 0), (r, ht * .15), (r * .95, ht * .8), (r * 1.25, ht * .86), (r * 1.25, ht)], 10), a, b, c); put(lathe([(r * 1.4, ht), (r * .8, ht + r * 1.6), (.004, ht + r * (4.2 if un else 3.2))], 10), a, b, rf or roof); put(box(r * .35, r * .7, r * .2, .01).at(0, ht * .55, r * .98), a, b, (1, .62, .2) if not un else (.3, 1., .5), e=1.6)
    def castle(a, b, k=1., rf=None):
        for dx, dz, r, q in ((-.55, -.45, .17, 1.0), (.55, -.45, .17, 1.0), (-.55, .45, .16, .85), (.55, .45, .16, .85), (0, -.15, .24, 1.55), (.28, -.3, .13, 1.75)): tower(a + dx * k, b + dz * k, r * k, q * k, None, rf)
        for dx, dz, sx, sz in ((0, .45, 1.1, .14), (0, -.45, 1.1, .14), (-.55, 0, .14, .9), (.55, 0, .14, .9)): put(crenel(sx, .5, sz, 0, .10) if sx > sz else crenel(sz, .5, sx, 0, .10).rot('y', math.pi / 2), a + dx * k, b + dz * k, stone, k=k)
        put(box(.24, .32, .1, .02), a, b + .52 * k, (.20, .12, .07), k=k)
    S = STOPS[kind]
    for i, (a, b) in enumerate(S):
        put(lathe([(.42, 0), (.42, .07), (.36, .10), (.001, .10)], 20), a, b, (.80, .70, .50) if not un else (.42, .38, .48)); put(ring(.24, .32, .10, .03, 20), a, b, (.85, .58, .16) if not un else (.35, .85, .55), e=0 if not un else .5)
        if i in (0, 4, 8, 11, 14): castle(a + (.1 if i != 14 else -.1), b - 1.35, (1.05, .9, 1.0, .95, 1.35)[(0, 4, 8, 11, 14).index(i)], (.50, .08, .07) if (i == 14) != un else None)
        elif i % 3 == 1: tower(a + .75, b - .45, .15, .85); tower(a + 1.05, b - .60, .10, .55)
        else:
            for j in range(5): w = g.uniform(0, TAU); q = g.uniform(.65, 1.0); u, v = a + q * math.sin(w), b - .35 - abs(q * math.cos(w)) * .8; ry = g.uniform(0, 3); put(join([box(.24, .15, .18, .01)]).rot('y', ry), u, v, stone); put(extrude([(-.13, 0), (.13, 0), (0, .13)], .27, .005).rot('y', math.pi / 2 + ry).at(0, .15, 0), u, v, (.45, .16, .09) if not un else (.16, .12, .17))
    V = []; F = []; col = []; E_ = []; Wt = []; o = 0; me = bpy.data.meshes.new('map'); q = join([p for p, *_ in parts]); me.vertices.add(len(q.V)); me.vertices.foreach_set('co', np.c_[q.V[:, 0], -q.V[:, 2], q.V[:, 1]].astype('f4').ravel()); me.loops.add(len(q.lv)); me.loops.foreach_set('vertex_index', q.lv.astype('i4')); st = np.r_[0, np.cumsum(q.lt)[:-1]].astype('i4'); me.polygons.add(len(st)); me.polygons.foreach_set('loop_start', st); me.polygons.foreach_set('loop_total', q.lt.astype('i4')); me.update(calc_edges=True); me.polygons.foreach_set('use_smooth', np.ones(len(st), bool)); me.set_sharp_from_angle(angle=.7)
    for nm, i in (('Col', 1), ('Fx', 0)): A_ = me.color_attributes.new(nm, 'FLOAT_COLOR', 'POINT'); d = np.concatenate([c for _, c, _, _ in parts]) if i else np.stack([np.concatenate([e for *_, e, _ in parts]), np.concatenate([w for *_, w in parts]), np.zeros(len(q.V))], -1); A_.data.foreach_set('color', np.c_[d, np.ones(len(d))].astype('f4').ravel())
    ob = bpy.data.objects.new('map', me); bpy.context.collection.objects.link(ob); mt = bpy.data.materials.new('m'); mt.use_nodes = True; N = mt.node_tree.nodes; L = mt.node_tree.links; B = N['Principled BSDF']; c = N.new('ShaderNodeVertexColor'); c.layer_name = 'Col'; e = N.new('ShaderNodeVertexColor'); e.layer_name = 'Fx'; sp = N.new('ShaderNodeSeparateColor'); L.new(e.outputs[0], sp.inputs[0]); L.new(c.outputs[0], B.inputs['Base Color']); L.new(c.outputs[0], B.inputs['Emission Color']); L.new(sp.outputs[0], B.inputs['Emission Strength']); ma = N.new('ShaderNodeMapRange'); ma.inputs[3].default_value = .85; ma.inputs[4].default_value = .18; L.new(sp.outputs[1], ma.inputs[0]); L.new(ma.outputs[0], B.inputs['Roughness']); me.materials.append(mt)
    cam = bpy.data.cameras.new('c'); cam.type = 'ORTHO'; cam.ortho_scale = W; co = bpy.data.objects.new('c', cam); bpy.context.collection.objects.link(co); co.rotation_euler = (TILT, 0, 0); co.location = (0, -40 * math.sin(TILT), 40 * math.cos(TILT)); sc = bpy.context.scene; sc.camera = co
    su_ = bpy.data.lights.new('s', 'SUN'); su_.energy = 3.6 if not un else 2.3; su_.angle = .05; su_.color = (1, .86, .66) if not un else (.72, .74, 1.); so_ = bpy.data.objects.new('s', su_); so_.rotation_euler = (.25, -.95, -.5); bpy.context.collection.objects.link(so_); w = bpy.data.worlds.new('w'); w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.45, .58, .85, 1) if not un else (.36, .24, .46, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .75; sc.world = w
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 40; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 3; sc.render.resolution_x, sc.render.resolution_y = 2048, 1152; sc.render.threads_mode = 'FIXED'; sc.render.threads = 2; sc.view_settings.view_transform = 'Standard'; sc.render.filepath = f'/tmp/map_{kind}.png'; bpy.ops.render.render(write_still=True)
    print(kind, 'stops', [(round(a / W + .5, 3), round(.5 + (b * math.cos(TILT) - hh(a, b) * math.sin(TILT)) / H, 3)) for a, b in S])
def paint(kind):
    im = np.asarray(Image.open(f'/tmp/map_{kind}.png').convert('RGB')).astype('f4') / 255; hh, ww = im.shape[:2]; r = 3; best = None; bv = None   # Kuwahara brush
    for dy in (-r, r):
        for dx in (-r, r):
            sh = lambda a: np.roll(uniform_filter(a, (2 * r + 1, 2 * r + 1, 0) if a.ndim == 3 else 2 * r + 1), (dy, dx), (0, 1)); m = sh(im); l = im.mean(-1); v = sh(l * l) - sh(l) ** 2
            if best is None: best, bv = m.copy(), v
            else: k = v < bv; best[k] = m[k]; bv = np.minimum(v, bv)
    out = best * .72 + im * .28; l = out.mean(-1); out = out + (l - gaussian_filter(l, 14))[..., None] * .35; g = np.random.default_rng(3); n = gaussian_filter(g.standard_normal((hh, ww)), 1.1); n /= n.std(); n2 = gaussian_filter(g.standard_normal((hh, ww)), 38); n2 /= n2.std(); n3 = gaussian_filter(g.standard_normal((hh, ww)), 7); n3 /= n3.std()
    par = np.array((.80, .68, .47)) if kind == 'legion' else np.array((.60, .52, .46)); out = out * (1 + .025 * n[..., None]); out = out * .90 + .10 * par * (out.mean(-1, keepdims=True) * .6 + .5)
    y, x = np.mgrid[0:hh, 0:ww]; d = np.minimum(np.minimum(x, ww - 1 - x), np.minimum(y, hh - 1 - y)).astype(float); dn = d + n2 * 9 + n3 * 5; page = par * (1 + .05 * n2 + .035 * n3 + .02 * n)[..., None]; page = page * (.42 + .58 * np.clip(d / 46, 0, 1) ** .6)[..., None]; k = np.clip((dn - 62) / 26, 0, 1)[..., None]; k = k * k * (3 - 2 * k); out = page * (1 - k) + out * k; edge = np.exp(-((dn - 66) / 7) ** 2)[..., None] * .55; out = out * (1 - edge) + np.array((.20, .12, .06)) * edge
    for a, b in ((22, 27), (32, 34)): t = ((d >= a) & (d < b))[..., None] * .75; out = out * (1 - t) + np.array((.30, .19, .09) if kind == 'legion' else (.16, .11, .15)) * t
    for cx in (0, 1):   # corner knots
        for cy in (0, 1):
            X, Y = (x if cx == 0 else ww - 1 - x) - 46, (y if cy == 0 else hh - 1 - y) - 46; rr = np.hypot(X, Y); an = np.arctan2(Y, X); t = ((np.abs(rr - 26 - 6 * np.cos(an * 8)) < 3) | (np.abs(rr - 12) < 3) | (rr < 5))[..., None] * .8; bg = (rr < 40)[..., None] * .9; out = out * (1 - bg) + par * .82 * bg; out = out * (1 - t) + np.array((.42, .26, .08) if kind == 'legion' else (.22, .12, .22)) * t
    vg = 1 - .28 * (((x / ww - .5) * 2) ** 2 * ((y / hh - .5) * 2) ** 2 + .35 * ((x / ww - .5) ** 2 + (y / hh - .5) ** 2) * 2); out = np.clip(out * vg[..., None], 0, 1); q = 4; Image.fromarray((np.round(out * 255 / q) * q).clip(0, 255).astype('uint8')).save(f'{ROOT}/assets/env/map_{kind}.png', optimize=True)
if __name__ == '__main__':
    for k in sys.argv[1:] or ['legion', 'undead']: build(k); paint(k)
