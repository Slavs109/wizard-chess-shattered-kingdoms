"""Chess boards. python3 boards.py [id ...]"""
import sys
from kit import *
def sqframe(prof, seg=10, band=None):
    """mitred square moulding; profile [(half width, y)] listed from the inside over the top to the outside"""
    P = np.array(prof, float); L = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P, axis=0).T))]); ps = []; m = len(P); s = np.linspace(-1, 1, seg + 1); w = 2 if band == 6 else 1
    for k in range(4):
        V = np.stack([P[:, :1] * s, np.repeat(P[:, 1:], seg + 1, 1), np.repeat(P[:, :1], seg + 1, 1)], -1).reshape(-1, 3); F = grid_faces(m, seg + 1)
        if band is None: uv = np.stack([V[:, 0], np.repeat(L, seg + 1)], -1); uw = 0
        else: rep = max(1, round(P[:, 0].mean() * 2 / (8 * L[-1] / w) * 4) / 4); uv = np.stack([np.tile((s + 1) / 2 * rep, m), np.repeat((band + w * (.04 + .92 * (1 - L / L[-1]))) / 8, seg + 1)], -1); uw = -1
        p = Part(V, F, uv[F.reshape(-1)], uw); p = p if p.fn()[:, 1].mean() + p.fn()[:, 2].mean() > 0 else p.flip(); ps.append(p.rot('y', k * math.pi / 2))
    return join(ps)
STYLE = dict(  # band on the slope, outer band, corner kind
    marble=(6, 1, 'rosette'), obsidian_gold=(0, 4, 'pyramid'), wood=(2, 4, 'strap'), crystal=(5, 2, 'shard'), runes=(3, 0, 'rune'), sandstone=(5, 1, 'sun'))
def corner(kind, k):
    pet = lathe([(.5, 0), (.46, .22), (.30, .42), (.001, .5)], 10, cap=False); tor = lathe([(.46, .40), (.46, .43), (.435, .455), (.40, .455), (.375, .43), (.375, .40)], 32, cap=False)
    if kind == 'rosette': return [('frame', box(.98, .40, .98, .05)), ('metal', join([tor] + [pet.sc(.125, .10, .19).at(0, .395, .215).rot('y', TAU * j / 8) for j in range(8)] + [pet.sc(.07, .07, .11).at(0, .405, .10).rot('y', TAU * (j + .5) / 8) for j in range(8)] + [pet.sc(.15, .17, .15).at(0, .40, 0)] + [pet.sc(.09).at(a * .40, .40, b * .40) for a in (-1, 1) for b in (-1, 1)]))]
    if kind == 'pyramid': return [('frame', box(.98, .40, .98, .05)), ('metal', box(.80, .05, .80, .02).at(0, .39)), ('dark', lathe([(.44, 0), (.44, .02), (.001, .10)], 4, start=math.pi / 4).at(0, .43)), ] + [('metal', lathe([(.05, 0), (.05, .03), (.02, .055)], 10).at(.33 * a, .43, .33 * b)) for a in (-1, 1) for b in (-1, 1)]
    if kind == 'strap': return [('frame', box(.96, .38, .96, .06)), ('metal', box(1.0, .05, .30, .02).at(0, .355, .30)), ('metal', box(.30, .05, 1.0, .02).at(.30 , .355, 0))] + [('metal', lathe([(.055, 0), (.05, .03), (.001, .05)], 10).at(x, .40, z)) for x, z in ((.3, .3), (-.1, .3), (-.38, .3), (.3, -.1), (.3, -.38))]
    if kind == 'shard': return [('frame', box(.98, .38, .98, .08)), ('metal', lathe([(.42, .38), (.42, .41), (.36, .43), (.30, .39)], 6)), ('dark', lathe([(.28, 0), (.31, .04), (.16, .115), (.001, .12)], 6).at(0, .37))]
    if kind == 'rune': return [('frame', lathe([(.60, 0), (.60, .36), (.54, .41), (.001, .41)], 8, start=math.pi / 8)), ('band', ring(.32, .50, .41, .012, 24, 3)), ('glow', lathe([(.17, .40), (.15, .45), (.001, .47)], 16).g())]
    if kind == 'sun': return [('frame', box(.98, .40, .98, .06)), ('metal', join([tor, pet.sc(.36, .20, .36).at(0, .39, 0)]))] + [('metal', extrude([(-.045, .19), (.045, .19), (0, .36 if j % 2 else .30)], .03, .008).rot('x', -math.pi / 2).rot('y', TAU * j / 12).at(0, .41)) for j in range(12)]
def build(id):
    s = Scene(); g = np.random.default_rng(3); b1, b2, ck = STYLE[id]; sq = box(.988, .20, .988, .030)
    for r in range(8):
        for f in range(8):
            q = sq.copy(); q.uv = q.uv + g.uniform(0, 8, 2); q = q.at(f - 3.5, -.20, r - 3.5).t(.5 + g.uniform(-.13, .13)); s.add('light' if (r + f) % 2 == 0 else 'dark', q)
    s.add('dark', plate([(-4, -4), (4, -4), (4, 4), (-4, 4)], -.06, .1, .01).t(0))
    s.add('metal', sqframe([(4.005, -.06), (4.005, .012), (4.02, .025), (4.075, .025), (4.09, .010), (4.09, -.05)], 16))
    s.add('frame', sqframe([(4.09, -.05), (4.09, .0), (4.13, .035), (4.19, .035), (4.21, .02)], 16)); s.add('band', sqframe([(4.21, .018), (4.62, .018)], 16, b1))
    s.add('frame', sqframe([(4.62, .02), (4.64, .045), (4.72, .055), (4.79, .03), (4.82, -.02), (4.82, -.05)], 16)); s.add('band', sqframe([(4.825, -.05), (4.825, -.24)][::-1], 16, b2)); s.add('frame', sqframe([(4.82, -.05), (4.85, -.05)], 4)); s.add('frame', sqframe([(4.80, -.24), (4.90, -.25), (4.95, -.29), (4.95, -.36)], 16))
    for k in range(4):
        for m, p in corner(ck, k): s.add(m, p.at(4.455, -.36, 4.455).rot('y', k * math.pi / 2))
    if ck in ('rosette', 'pyramid', 'sun', 'shard'):   # mid-side clasps
        for k in range(4): s.add('metal', join([extrude([(-.30, -.06), (.30, -.06), (.20, .06), (0, .13), (-.20, .06)], .10, .025).at(0, -.02, 4.86), lathe([(.10, 0), (.09, .02), (.001, .045)], 14).at(0, .05, 4.70)]).rot('y', k * math.pi / 2))
    s.export(f'{ROOT}/assets/models/boards/{id}.glb', ao_dist=.35, samples=48)
if __name__ == '__main__':
    for i in sys.argv[1:] or STYLE: build(i)
