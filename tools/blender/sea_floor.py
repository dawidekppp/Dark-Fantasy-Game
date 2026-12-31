"""Everything that stands, grows or drifts in the sea and has no skeleton: fish, plants, corals, rocks, the sunken ship.
  blender -b --factory-startup -P tools/blender/sea_floor.py -- assets/models/sea [names]
Fish face -Y (Godot +Z) with the middle at the origin and carry vertex colours (alpha = glow); shaders/fish.gdshader moves them.
Plants use materials called sea_<colour>_<sway %>; src/ocean/sea_models.gd turns them into shaders/sea_plant.gdshader.
"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import organic as O, numpy as np
from sea_kit import fin
from kit import *
A = np.array; OUT = sys.argv[sys.argv.index('--') + 1]; ONLY = sys.argv[sys.argv.index('--') + 2:]; os.makedirs(OUT, exist_ok=True)
rnd = random.uniform; R = {}
def model(f): R[f.__name__] = f; return f

# ------------------------------------------------------------------ painted meshes (fish, jellyfish)
def painted(name, parts, glow=None):
    """parts: Body or Hard. One object, vertex colours, no skeleton."""
    v, n, f, c = [], [], [], []
    for p in parts:
        if isinstance(p, O.Body): a, b, q = p.mesh(); k = p.colour(a, b, p.dists(a)); q = q.tolist()
        else: a, b, q, k = A(p.p.v), A(p.p.n), p.p.f, A(p.p.c)[:, :3] ** 2
        o = len(v); v += A(a).tolist(); n += A(b).tolist(); f += [[i + o for i in t] for t in q]; c += A(k).tolist()
    v = A(v); g = np.zeros(len(v)) if glow is None else glow(v); me = bpy.data.meshes.new(name); me.from_pydata(v.tolist(), [], f); me.validate(); ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', np.column_stack([np.sqrt(np.clip(A(c), 0, 1)), g]).ravel()); me.color_attributes.render_color_index = 0; me.color_attributes.active_color = ca
    me.materials.append(bpy.data.materials.new('sea_jelly' if name == 'jelly' else 'sea_fish')); me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); me.use_auto_smooth = True
    if len(me.vertices) == len(n): me.normals_split_custom_set_from_vertices(n)
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/{name}.glb', export_format='GLB', export_animations=False, export_yup=True, export_colors=True, export_normals=True); print('MODEL', name, sum(len(p.vertices) - 2 for p in me.polygons), 'tris')

def fish(name, L, hgt, wid, top, side, belly, tris, tail=.22, stripes=None, glow=None, eye=.05, dorsal=.16, jaw=0.):
    r = O.Rig(); r.bone('x', (0, 0, 0), (0, 0, 1)); b = O.Body(r, 'sea_fish', L / 46, tris, L * .05); h, w = hgt / 2, wid / 2; b.ao = L * .05
    b.ball('x', (0, -L * .12, 0), (w, L * .30, h)).ball('x', (0, -L * .32, -h * .05), (w * .8, L * .18, h * .72)).cone('x', (0, L * .05, 0), (0, L * .40, 0), h * .62, h * .16, sq=(w / h, 1, 1))
    if jaw: b.ball('x', (0, -L * .44, -h * .35), (w * .55, L * .09, h * .22), k=L * .015)
    def paint(v, N, c):
        z = v[:, 2] / h; q = O.mix(O.mix(A(belly), A(side), O.ss(-.75, -.1, z)), A(top), O.ss(.0, .7, z))
        if stripes is not None: q = O.mix(q, A(stripes), .8 * O.ss(.2, .7, np.sin(v[:, 1] / L * 34 + z)) * O.ss(-.5, .2, z))
        return q * (.8 + .4 * O.fbm(v / L, 14, 3))[:, None]
    b.paint = paint; H = O.Hard('sea_fish'); W = lambda k: {'x': 1}; T = L * tail
    for s in (1, -1): fin(H, [((0, L * .36, s * h * .02), (0, L * .42, 0)), ((0, L * .44, s * T * .5), (0, L * .47, s * T * .22)), ((0, L * .55, s * T), (0, L * .57, s * T * .92))], L * .008, W, paint, False, nc=4, ns=4)
    fin(H, [((0, -L * .16, h * .8), (0, L * .22, h * .45)), ((0, -L * .04, h + L * dorsal * .7), (0, L * .20, h * .5 + L * dorsal * .5)), ((0, L * .08, h + L * dorsal), (0, L * .18, h * .6 + L * dorsal * .8))], L * .008, W, paint, False, nc=4, ns=4); fin(H, [((0, L * .10, -h * .6), (0, L * .28, -h * .3)), ((0, L * .20, -h * .6 - L * dorsal * .7), (0, L * .28, -h * .5 - L * dorsal * .4))], L * .007, W, paint, False, nc=4, ns=3)
    fin(H, [((w * .85, -L * .17, -h * .2), (w * .8, -L * .10, -h * .35)), ((w * 1.9, -L * .02, -h * .5), (w * 1.7, L * .03, -h * .6))], L * .006, W, paint, nc=4, ns=3); H.ball('x', (w * .62, -L * .355, h * .18), L * eye * .5, (.01, .01, .01), seg=6); painted(name, [b, H], glow)

@model
def sprat(): fish('sprat', .24, .055, .03, (.05, .10, .13), (.50, .56, .58), (.75, .76, .74), 300, .16, eye=.06, dorsal=.08)
@model
def cod(): fish('cod', .95, .23, .15, (.10, .095, .055), (.23, .21, .13), (.55, .53, .45), 700, .15, dorsal=.10, jaw=1.)
@model
def redfin(): fish('redfin', .48, .20, .085, (.30, .05, .03), (.45, .11, .06), (.55, .40, .30), 480, .20, stripes=(.10, .02, .02), dorsal=.17, eye=.07)
@model
def lanternfish(): fish('lanternfish', .34, .12, .07, (.012, .014, .02), (.03, .035, .05), (.05, .06, .08), 480, .13, dorsal=.08, eye=.12, jaw=1., glow=lambda v: O.ss(.3, .9, np.sin(v[:, 1] * 95)) * O.ss(-.012, -.03, v[:, 2]) * O.ss(-.055, -.04, v[:, 2]))
@model
def jelly():
    H = O.Hard('sea_fish'); n = 18; prof = [(0, .34), (.14, .33), (.27, .27), (.37, .16), (.41, .02), (.38, -.03), (.33, .04), (.22, .16), (.0, .22)]; vs, ns, fs = [], [], []
    for i, (rr, z) in enumerate(prof):
        for j in range(n): a = 2 * pi * j / n; k = 1 + (.05 * math.cos(a * 9) if 3 <= i <= 6 else 0); vs.append((rr * k * math.cos(a), rr * k * math.sin(a), z)); s = 1 if i < 5 else -1; ns.append((math.cos(a) * rr * s, math.sin(a) * rr * s, (.4 - rr) * s + .02))
    for i in range(len(prof) - 1): fs += [(i * n + j, (i + 1) * n + j, (i + 1) * n + (j + 1) % n, i * n + (j + 1) % n) for j in range(n)]
    v = A(vs); H.p.add(v, ns, fs, O.mix(A([.30, .16, .28]), A([.55, .38, .45]), O.ss(.2, .4, np.hypot(v[:, 0], v[:, 1]))), {'x': 1})
    for i in range(14):
        a = i * 2 * pi / 14; q = .35; L = rnd(1.1, 2.0); H.tube('x', [(math.cos(a) * q * (1 - .15 * k), math.sin(a) * q * (1 - .15 * k), -.02 - L * k / 6) for k in range(7)], [.007 - .0009 * k for k in range(7)], (.45, .25, .35), sides=3, mirror=False)
    for i in range(4): a = i * pi / 2 + .4; H.tube('x', [(math.cos(a) * .09, math.sin(a) * .09, .18 - .16 * k) for k in range(6)], [.05, .06, .055, .045, .03, .008], (.60, .40, .42), sides=5, mirror=False)
    painted('jelly', [H], lambda v: .35 + .65 * O.ss(.15, .4, v[:, 2]))

# ------------------------------------------------------------------ plants and corals
def ribbon(g, p, d, side, L, W, mat, curl=.25, n=4):
    """Leaf: a strip that widens and closes again."""
    vs, fs, us = [], [], []; d = d.normalized(); side = side.normalized(); up = side.cross(d)
    for i in range(n + 1): t = i / n; c = p + d * L * t + up * curl * L * t * t * .5 + V((0, 0, 1)) * .15 * L * t * t; w = W * (.35 + 1.6 * t * (1 - t) * 1.6) * (1 if i < n else .1); vs += [c - side * w / 2, c + side * w / 2]
    for i in range(n): fs.append((2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2)); us.append([(0, i / n), (1, i / n), (1, (i + 1) / n), (0, (i + 1) / n)])
    g.add(vs, fs, us, mat)
def kelp(name, H, stalks, seed):
    random.seed(seed); g = Geo()
    for s in range(stalks):
        a = s * 2.4; x, y = math.cos(a) * .28 * math.sqrt(s), math.sin(a) * .28 * math.sqrt(s); h = H * rnd(.62, 1.); ph = rnd(0, 6); pts = [V((x + math.sin(ph + i * .7) * .16 * i / 3, y + math.cos(ph * 1.3 + i * .6) * .16 * i / 3, h * i / 9)) for i in range(10)]
        g.tube(pts, [.035 - .0026 * i for i in range(10)], 'sea_5a4d1c_90', 3); m = int(h * 2.6)
        for i in range(m): t = .10 + .9 * (i + .5) / m; k = t * 9; j = min(8, int(k)); p = pts[j].lerp(pts[j + 1], k - j); w = i * 2.4 + ph; d = V((math.cos(w), math.sin(w), .55)); ribbon(g, p, d, d.cross(Z), rnd(.65, 1.15) * (.75 + .5 * t), .17, 'sea_6b6424_90', n=3)
    g.build(name); export(OUT, name)
@model
def kelp_a(): kelp('kelp_a', 13., 5, 3)
@model
def kelp_b(): kelp('kelp_b', 6.5, 4, 8)
@model
def seagrass():
    random.seed(4); g = Geo()
    for i in range(24): a = i * 2.4; q = .085 * math.sqrt(i); d = V((math.cos(a) * rnd(.05, .35), math.sin(a) * rnd(.05, .35), 1)); ribbon(g, V((math.cos(a) * q, math.sin(a) * q, -.05)), d, V((-math.sin(a + i), math.cos(a + i), 0)), rnd(.45, 1.05), .032, random.choice(['sea_3d5a26_70', 'sea_4b6330_70']), n=3)
    g.build('seagrass'); export(OUT, 'seagrass')
def branch(g, p, d, L, r, depth, mat, plane=None, spread=.6, k=2):
    q = p + d * L; g.tube([p, p.lerp(q, .5) + V((rnd(-1, 1), rnd(-1, 1), rnd(-1, 1))) * L * .06, q], [r, r * .9, r * .72], mat, 4 if r > .02 else 3)
    if depth == 0: return
    for i in range(k + (random.random() < .45)):
        a = (i - (k - 1) / 2) * spread * 1.5 + rnd(-.25, .25); ax = plane if plane else V((rnd(-1, 1), rnd(-1, 1), rnd(-.3, .3))).normalized(); e = (Quaternion(ax, a if plane else rnd(.3, .9)) @ d); e = (e + Z * .18).normalized(); branch(g, q, e, L * rnd(.68, .92), r * .72, depth - 1, mat, plane, spread, k)
@model
def coral_fan():
    random.seed(9); g = Geo(); g.tube([V((0, 0, -.15)), V((0, 0, .12))], [.06, .04], 'sea_7a2a3e_35', 5)
    for a in (-.9, -.45, 0, .45, .9): branch(g, V((0, 0, .1)), V((math.sin(a), 0, math.cos(a))), .28, .022, 4, 'sea_7a2a3e_35', V((0, 1, 0)), .45)
    g.build('coral_fan'); export(OUT, 'coral_fan')
@model
def coral_horn():
    random.seed(12); g = Geo()
    for i in range(6): a = i * 1.05; branch(g, V((math.cos(a) * .1, math.sin(a) * .1, -.1)), V((math.cos(a) * .8, math.sin(a) * .8, .8)).normalized(), .26, .05, 3, 'sea_a8794a_0')
    g.build('coral_horn'); export(OUT, 'coral_horn')
@model
def sponge():
    random.seed(5); g = Geo()
    for i in range(8):
        a = i * 2.4; q = .13 * math.sqrt(i); h = rnd(.35, 1.0); r = rnd(.07, .11); p = V((math.cos(a) * q, math.sin(a) * q, -.08)); d = V((math.cos(a) * .22, math.sin(a) * .22, 1)); g.tube([p, p + d * h * .4, p + d * h * .85, p + d * h, p + d * h * .98, p + d * h * .6], [r * .7, r, r * 1.12, r * 1.05, r * .72, r * .6], 'sea_9a7a22_8', 9)
    g.build('sponge'); export(OUT, 'sponge')
@model
def anemone():
    random.seed(6); g = Geo(); g.tube([V((0, 0, -.06)), V((0, 0, .10)), V((0, 0, .16)), V((0, 0, .14))], [.13, .11, .15, .02], 'sea_6d2430_5', 10)
    for i in range(44): a = i * 2.4; q = .022 * math.sqrt(i); d = V((math.cos(a) * q * 5, math.sin(a) * q * 5, 1)).normalized(); p = V((math.cos(a) * q, math.sin(a) * q, .14)); L = rnd(.13, .22); g.tube([p, p + d * L * .5, p + d * L + V((math.cos(a), math.sin(a), 0)) * .03], [.012, .010, .005], 'sea_c98a7a_60', 3)
    g.build('anemone'); export(OUT, 'anemone')
@model
def starfish():
    g = Geo(); vs = [V((0, 0, .045))]; n = 40
    for i in range(n): a = 2 * pi * i / n; r = .055 + .13 * max(0, math.cos(a * 5 / 2) ** 2) ** 1.6; vs.append(V((math.cos(a) * r, math.sin(a) * r, .0)))
    for i in range(n): a = 2 * pi * i / n; r = (.055 + .13 * max(0, math.cos(a * 5 / 2) ** 2) ** 1.6) * .62; vs.append(V((math.cos(a) * r, math.sin(a) * r, .035)))
    f = [(0, n + 1 + i, n + 1 + (i + 1) % n) for i in range(n)] + [(1 + i, 1 + (i + 1) % n, n + 1 + (i + 1) % n, n + 1 + i) for i in range(n)]; g.add(vs, f, [[(0, 0)] * len(q) for q in f], 'sea_b3502a_0'); g.build('starfish'); export(OUT, 'starfish')
@model
def clam():
    """Giant clam, open. The pearl lies in the middle at 0.42 m."""
    g = Geo(); n, m = 40, 7
    for s in (1, -1):
        for inner in (0, 1):
            vs, fs = [], []
            for j in range(m + 1):
                t = j / m
                for i in range(n + 1): a = pi * i / n; w = 1 + .10 * math.cos(i / n * pi * 2 * 6) * t; r = math.sin(t * pi / 2) * w; op = .62 + .16 * math.cos(i / n * pi * 2 * 6) * t; x = math.cos(a) * .95 * r; y = math.sin(a) * .75 * r; z = (1 - math.cos(t * pi / 2)) * .32 + inner * .05; vs.append(V((x, s * (y * math.cos(op * 1.45) + z * .9 - .12), .10 + y * math.sin(op * 1.45) - z * .15)))
            for j in range(m):
                for i in range(n): q = (j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i); fs.append(q if (s > 0) == (inner == 0) else q[::-1])
            g.add(vs, fs, [[(0, 0)] * 4 for _ in fs], 'sea_8f8672_0' if not inner else 'sea_5c3a6a_0')
    g.build('clam'); export(OUT, 'clam')

# ------------------------------------------------------------------ rock
def rockmesh(name, field, lo, hi, h, tris, mat='rock'):
    ax = [np.arange(lo[i], hi[i] + h, h) for i in range(3)]; P = np.stack(np.meshgrid(*ax, indexing='ij'), -1); D = field(P); D[0], D[-1], D[:, 0], D[:, -1], D[:, :, 0], D[:, :, -1] = 1, 1, 1, 1, 1, 1
    v, f, _, _ = O.marching_cubes(D, 0, spacing=(h,) * 3); v = v + A(lo)
    if len(f) > tris: v, f = O.fast_simplification.simplify(v.astype(np.float32), f.astype(np.int32), target_count=tris, agg=4)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); e = h * .5; c = v[f].mean(1); g = np.stack([field(c + np.eye(3)[i] * e) - field(c - np.eye(3)[i] * e) for i in range(3)], -1); flip = np.einsum('ij,ij->i', fn, g).sum() < 0; f = f[:, ::-1] if flip else f
    me = bpy.data.meshes.new(name); me.from_pydata(v.tolist(), [], f.tolist()); me.validate(); me.uv_layers.new(name='UVMap'); me.materials.append(bpy.data.materials.new(mat)); me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); me.use_auto_smooth = True; me.auto_smooth_angle = .9
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob); export(OUT, name)
def nz(P, f, s, o=4): return np.asarray(O.fbm(P.reshape(-1, 3) + 50, f, s, o)).reshape(P.shape[:-1]) - .5
def ell(P, c, r): q = (P - A(c)) / A(r); k = np.linalg.norm(q, axis=-1); return k * (k - 1) / np.maximum(np.linalg.norm(q / A(r), axis=-1), 1e-6)
def cap(P, a, b, r): a, b = A(a, float), A(b, float); d = b - a; t = np.clip((P - a) @ d / (d @ d), 0, 1); return np.linalg.norm(P - a - t[..., None] * d, axis=-1) - r
def sm(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)
@model
def grotto():
    """A hollow dome of rock. The way in is a low tunnel on the -Y side; above 4.2 m the inside holds air, and a slope at +Y leads up to a dry ledge."""
    def f(P):
        o = ell(P, (0, 0, -1), (13.5, 13, 13.)) + 4.5 * nz(P, .16, 1) + 1.2 * nz(P, .7, 5); i = np.minimum(ell(P, (0, 0, 0), (8.6, 8.4, 9.4)), cap(P, (0, -3, 1.6), (2.5, -17, 1.4), 2.3)) + 1.6 * nz(P, .3, 3) + .5 * nz(P, 1., 8)
        ledge = P[..., 2] - np.clip(4.55 + (P[..., 1] - 2.6) * .55, 0., 4.55) + .25 * nz(P, .8, 4)   # a slope up out of the water, flat at 4.55 m
        return np.maximum(o, -np.where(P[..., 1] > -5, np.maximum(i, -ledge), i))
    rockmesh('grotto', f, (-16, -18, -2.5), (16, 16, 15), .42, 10000)
@model
def sea_arch():
    def f(P): a = np.linalg.norm(np.stack([np.hypot(P[..., 0], P[..., 2]) - 8.5, P[..., 1]], -1), axis=-1) - 2.2 - 1.3 * np.clip(1 - P[..., 2] / 7, 0, 1); return a + 3.4 * nz(P, .22, 2) + 1. * nz(P, .8, 6)
    rockmesh('sea_arch', f, (-14, -6, -3), (14, 6, 13), .36, 4200)
@model
def sea_spire():
    def f(P): r = 3.6 * (1 - np.clip(P[..., 2] / 17, 0, 1)) ** .7 + .5; return np.maximum(np.hypot(P[..., 0] - .8 * np.sin(P[..., 2] * .3), P[..., 1]) - r, P[..., 2] - 16) + 3. * nz(P * A([1, 1, .6]), .3, 4) + .9 * nz(P, .9, 7)
    rockmesh('sea_spire', f, (-7, -7, -3), (7, 7, 18), .32, 3400)
@model
def reef():
    def f(P): return ell(P, (0, 0, -.6), (6.5, 4.5, 2.6)) + 3.0 * nz(P, .3, 5) + 1.5 * nz(P, .85, 2)
    rockmesh('reef', f, (-9, -7, -2), (9, 7, 4), .26, 3600)
@model
def smoker():
    def f(P): r = 1.5 * np.exp(-np.clip(P[..., 2], 0, 9) * .55) + .42; c = np.hypot(P[..., 0] - .35 * np.sin(P[..., 2] * .8), P[..., 1]); return np.maximum(np.maximum(c - r, P[..., 2] - 5.4), -(c - .24)) + .9 * nz(P, .7, 4) + .3 * nz(P, 2.2, 6)
    rockmesh('smoker', f, (-3, -3, -1), (3, 3, 6), .14, 2600, 'rock_red')

# ------------------------------------------------------------------ the ship
@model
def sunken_ship():
    """A three-master broken in two. Bow and stern lie apart, the hold is open at the break. Stern cabin floor: (0, 8.3, 3.3)."""
    random.seed(21); g = Geo(); L = 30.
    def sec(t):  # half width at deck, depth of the keel, deck height
        b = 4.1 * min(1, (max(t, 0) / .22) ** .55) * (1 - .30 * max(0, (t - .7) / .3) ** 2); return b, 4.2 + 1.6 * max(0, (t - .72) / .28) ** 1.4 + 1.2 * max(0, (.2 - t) / .2) ** 2
    def pt(t, u, s):  # u 0 keel .. 1 rail
        b, h = sec(t); a = u * pi / 2; w = b * (math.sin(a) ** .62) * (.93 if u > .85 else 1); return V((s * w, (t - .5) * L, h * (1 - math.cos(a)) ** .9))
    def move(p, bow): return (Matrix.Rotation(-.16, 3, 'X') @ Matrix.Rotation(.30, 3, 'Y') @ Matrix.Rotation(.14, 3, 'Z') @ p + V((1.4, -2.2, -.7))) if bow else (Matrix.Rotation(.10, 3, 'X') @ Matrix.Rotation(-.20, 3, 'Y') @ p + V((0, 1.6, -1.0)))
    NS, NU = 30, 11
    for bow in (True, False):
        ts = [i / NS for i in range(NS + 1) if (i / NS <= .46 if bow else i / NS >= .50)]
        for s in (1, -1):
            for u in range(NU):
                u0, u1 = u / NU, (u + .97) / NU
                for a, b in zip(ts, ts[1:]):
                    edge = (a > .36 if bow else a < .60); hole = random.random() < (.55 if edge else .10 if 3 < u < 9 else .02)
                    if hole or (u == 7 and int(a * NS) % 4 == 1 and .15 < a < .8): continue
                    q = [move(pt(a, u0, s), bow), move(pt(b, u0, s), bow), move(pt(b, u1, s), bow), move(pt(a, u1, s), bow)]; n = (q[1] - q[0]).cross(q[3] - q[0]); q = q if n.dot(V((s, 0, -.2))) > 0 else [q[1], q[0], q[3], q[2]]; g.quad(q, 'planks_dark', .5, .10)
        for i, t in enumerate(ts):
            if i % 2: continue
            for s in (1, -1): k = 1. if random.random() < .7 else rnd(.5, .8); g.tube([move(pt(t, j / 8 * k, s * .95), bow) for j in range(9)], [.15, .15, .14, .14, .13, .13, .12, .11, .10], 'planks_dark', 5)
        for i, (a, b) in enumerate(zip(ts, ts[1:])):  # deck
            w = sec(a)[0] * .93; z = sec(a)[1] * .80
            for j in range(8):
                if random.random() < (.6 if (a > .38 if bow else a < .58) else .16) or (not bow and .60 < a < .68 and 2 < j < 5): continue
                x0, x1 = -w + 2 * w * j / 8, -w + 2 * w * (j + .96) / 8; g.quad([move(V((x0, (a - .5) * L, z)), bow), move(V((x1, (a - .5) * L, z)), bow), move(V((x1, (b - .5) * L, z)), bow), move(V((x0, (b - .5) * L, z)), bow)], 'planks', .5, .09)
        g.tube([move(V((0, (t - .5) * L, -.12)), bow) for t in ts], [.24] * len(ts), 'planks_dark', 6)
    st = lambda x, y, z: move(V((x, y, z)), False)
    for x in (-1, 1): g.quad([st(x * 3.1, 8.2, 3.9), st(x * 2.9, 14.6, 4.9), st(x * 2.8, 14.8, 7.0), st(x * 3.0, 8.4, 6.2)], 'planks_dark', .5, .14)
    for j in range(7):
        if j not in (2, 5): x0 = -3 + j * .86; g.quad([st(x0, 8.2, 6.3), st(x0 + .82, 8.2, 6.3), st(x0 + .80, 14.8, 7.1), st(x0, 14.8, 7.1)], 'planks', .5, .1)
    for j in range(5): x0 = -2.8 + j * 1.15; g.quad([st(x0, 14.75, 4.7), st(x0 + .35, 14.75, 4.7), st(x0 + .35, 14.95, 7.0), st(x0, 14.95, 7.0)], 'planks_dark', .5, .12)
    g.tube([move(V((0, -14.5, 5.0)), True), move(V((0, -21.5, 7.6)), True)], [.26, .13], 'planks_dark', 7); g.tube([st(0, 2.6, 2.), st(.3, 2.9, 9.5)], [.38, .30], 'planks_dark', 9); g.tube([V((3.5, -6, 3.2)), V((8.6, -1, .5)), V((14., 5.5, .15))], [.34, .28, .16], 'planks_dark', 8); g.tube([V((7.4, 3.2, .3)), V((12.6, -2.2, .5))], [.15, .10], 'planks_dark', 6)
    for i in range(24): p = V((rnd(-6, 7), rnd(-6, 6), .05)); g.box(p, (rnd(.18, .3), rnd(1., 3.), .08), 'planks_dark', Matrix.Rotation(rnd(0, 6), 3, 'Z') @ Matrix.Rotation(rnd(-.2, .2), 3, 'X'), .5)
    for i in range(5): p = V((rnd(-3, 5), rnd(-5, 4), .3)); d = V((math.cos(i * 1.9), math.sin(i * 1.9), .1)); g.tube([p - d, p - d * .9, p + d * .8, p + d], [.24, .22, .15, .19], 'iron', 9, .5, True)
    g.build('sunken_ship'); export(OUT, 'sunken_ship')
@model
def anchor():
    g = Geo(); g.tube([V((0, 0, 0)), V((.3, 0, 3.0))], [.13, .10], 'rust', 7, .5, True); g.tube([V((-1.25, 0, .85)), V((-.8, 0, .18)), V((0, 0, -.12)), V((.8, 0, .18)), V((1.25, 0, .85))], [.03, .12, .15, .12, .03], 'rust', 7); g.tube([V((.24, -1.1, 2.6)), V((.24, 1.1, 2.6))], [.11, .11], 'planks_dark', 6, .5, True)
    g.tube([V((.3 + .28 * math.cos(a), 0, 3.25 + .28 * math.sin(a))) for a in np.linspace(0, 2 * pi, 11)], [.05] * 11, 'rust', 5); g.build('anchor'); export(OUT, 'anchor')

for n, f in R.items():
    if not ONLY or n in ONLY: O.clear(); f()
