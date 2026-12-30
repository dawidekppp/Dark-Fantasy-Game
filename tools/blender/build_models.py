"""Builds every 3D model used by the game. Run headless:
  blender -b --factory-startup -P tools/blender/build_models.py -- assets/models
Materials are exported by NAME only; src/core/material_library.gd maps names to Godot materials.
"""
import bpy, sys, os, math, random
from mathutils import Vector, Matrix, noise, Quaternion
OUT = sys.argv[sys.argv.index('--') + 1]; os.makedirs(OUT, exist_ok=True)
V = Vector; pi = math.pi

class Geo:
    def __init__(s): s.v, s.f, s.uv, s.m, s.w, s.mats, s.smooth = [], [], [], [], [], [], []
    def mat(s, n):
        if n not in s.mats: s.mats.append(n)
        return s.mats.index(n)
    def add(s, verts, faces, uvs, mat, smooth=True, weights=None):
        o = len(s.v); s.v += [V(p) for p in verts]; mi = s.mat(mat)
        s.w += weights if weights else [None] * len(verts)
        for f, u in zip(faces, uvs): s.f.append([o + i for i in f]); s.uv.append(u); s.m.append(mi); s.smooth.append(smooth)
    def tube(s, pts, rad, mat, sides=8, vscale=.5, cap=False, uscale=1.0, weights=None):
        """Tapered tube along pts with parallel-transported frames."""
        vs, fs, us, L = [], [], [], 0; t = (pts[1] - pts[0]).normalized(); n = t.orthogonal().normalized(); lens = []
        for i, p in enumerate(pts):
            t2 = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized(); n = (t.rotation_difference(t2) @ n).normalized(); t = t2; b = t.cross(n)
            if i: L += (p - pts[i - 1]).length
            lens.append(L)
            for k in range(sides): a = 2 * pi * k / sides; vs.append(p + (n * math.cos(a) + b * math.sin(a)) * rad[i])
        for i in range(len(pts) - 1):
            for k in range(sides):
                k2 = (k + 1) % sides; fs.append((i * sides + k, i * sides + k2, (i + 1) * sides + k2, (i + 1) * sides + k))
                u0, u1 = k / sides * uscale, (k + 1) / sides * uscale; us.append([(u0, lens[i] * vscale), (u1, lens[i] * vscale), (u1, lens[i + 1] * vscale), (u0, lens[i + 1] * vscale)])
        if cap:
            for e in (0, len(pts) - 1):
                idx = [e * sides + k for k in range(sides)]; fs.append(idx[::-1] if e == 0 else idx); us.append([(.5 + .3 * math.cos(2 * pi * k / sides), .5 + .3 * math.sin(2 * pi * k / sides)) for k in range(sides)])
        s.add(vs, fs, us, mat, True, [weights] * len(vs) if weights else None)
    def card(s, base, d, up, L, W, mat, droop=0.0, segs=2):
        """Bent alpha card growing from base along d; up is the card normal."""
        d = d.normalized(); side = d.cross(up).normalized(); vs, fs, us = [], [], []
        for i in range(segs + 1):
            t = i / segs; c = base + d * L * t - V((0, 0, 1)) * droop * L * t * t
            vs += [c - side * W / 2, c + side * W / 2]
            if i: fs.append((2 * i - 2, 2 * i - 1, 2 * i + 1, 2 * i)); t0 = (i - 1) / segs; us.append([(0, t0), (1, t0), (1, t), (0, t)])
        s.add(vs, fs, us, mat)
    def box(s, c, size, mat, rot=None, uvs=1.0, weights=None, taper=1.0):
        c, h = V(c), V(size) / 2; vs = []
        for z in (-1, 1):
            for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                k = taper if z > 0 else 1.0; p = V((x * h.x * k, y * h.y * k, z * h.z)); vs.append((rot @ p if rot else p) + c)
        q = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
        dims = [(size[0], size[1])] * 2 + [(size[0], size[2]), (size[1], size[2])] * 2; ou, ov = random.random(), random.random()
        us = []
        for a, b in dims:
            a, b = a * uvs, b * uvs; f = [(ou, ov), (ou + a, ov), (ou + a, ov + b), (ou, ov + b)]
            if mat == 'planks' and a > b * 1.5: f = [(ou, ov), (ou, ov + a), (ou + b, ov + a), (ou + b, ov)]  # grain follows length
            us.append(f)
        s.add(vs, q, us, mat, False, [weights] * 8 if weights else None)
    def quad(s, p, mat, uvs=1.0, thick=0.0):
        p = [V(x) for x in p]; n = (p[1] - p[0]).cross(p[3] - p[0]).normalized(); a, b = (p[1] - p[0]).length * uvs, (p[3] - p[0]).length * uvs
        a2 = (p[2] - p[3]).length * uvs; o = (a - a2) / 2; u = [(0, 0), (a, 0), (o + a2, b), (o, b)]
        s.add(p, [(0, 1, 2, 3)], [u], mat, False)
        if thick:
            q = [x - n * thick for x in p]; s.add(q, [(3, 2, 1, 0)], [u[::-1]], mat, False)
            for i in range(4): j = (i + 1) % 4; l = (p[j] - p[i]).length * uvs; s.add([p[j], p[i], q[i], q[j]], [(0, 1, 2, 3)], [[(0, 0), (l, 0), (l, thick * uvs), (0, thick * uvs)]], mat, False)
    def build(s, name, arm=None):
        me = bpy.data.meshes.new(name); me.from_pydata(s.v, [], s.f); ul = me.uv_layers.new(name='UVMap'); k = 0
        for p, u in zip(me.polygons, s.uv):
            for c in u: ul.data[k].uv = c; k += 1
        for m in s.mats: me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
        for p, mi, sm in zip(me.polygons, s.m, s.smooth): p.material_index = mi; p.use_smooth = sm
        ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
        if arm:
            for i, w in enumerate(s.w):
                for b, x in (w or {'hips': 1}).items():
                    if x > 0: (ob.vertex_groups.get(b) or ob.vertex_groups.new(name=b)).add([i], x, 'ADD')
            ob.parent = arm; ob.modifiers.new('Armature', 'ARMATURE').object = arm
        return ob

def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def export(name):
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/{name}.glb', export_format='GLB', export_animations=False, export_yup=True, export_apply=False)
    print('MODEL', name, sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == 'MESH' for p in o.data.polygons), 'tris')

# ------------------------------------------------------------------ trees
def pine(seed, H, spread, whorls, dead_low=.18, lean=.0):
    random.seed(seed); g = Geo(); R = H * .017 + .05; n = 8
    pts = [V((math.sin(i * .9 + seed) * .06 * i / n * H * .08 + lean * (i / n) ** 2 * H, math.cos(i * 1.3 + seed) * .05 * i / n * H * .08, H * i / n - .4)) for i in range(n + 1)]
    g.tube(pts, [R * (1.45 if i == 0 else 1) * (1 - i / n) ** .85 + .015 for i in range(n + 1)], 'bark_pine', 8, .3, uscale=2)
    at = lambda z: next(pts[i].lerp(pts[i + 1], (z - pts[i].z) / (pts[i + 1].z - pts[i].z)) for i in range(n) if z <= pts[i + 1].z + 1e-6)
    for i in range(5):  # broken dead stubs under the crown
        a = random.random() * 6.28; p = at(H * random.uniform(.08, dead_low + .08)); d = V((math.cos(a), math.sin(a), -.1)); g.tube([p, p + d * random.uniform(.4, 1.1)], [.035, .01], 'bark_pine', 4)
    for w in range(whorls):
        t = w / (whorls - 1); z = H * (dead_low + (0.965 - dead_low) * t ** .92); L = spread * ((1 - t) ** .8 * .95 + .09) * random.uniform(.82, 1.12); k = 6 if t < .5 else (5 if t < .85 else 4); a0 = random.random() * 6.28
        for j in range(k):
            a = a0 + 2 * pi * j / k + random.uniform(-.25, .25); l = L * random.uniform(.78, 1.15); tilt = -.22 + .75 * t
            d = V((math.cos(a), math.sin(a), tilt)); u = V((0, 0, 1)); s = d.cross(u).normalized(); u2 = (u + s * random.uniform(-.35, .35)).normalized()
            g.card(at(min(z, H - .5)), d, u2, l, l * .82, 'leaf_needle', .22 * (1 - t) + .05, 2)
            if t < .8: g.card(at(z) + V((0, 0, -.1)), d, (u + s * random.choice((-1.6, 1.6))).normalized(), l * .85, l * .6, 'leaf_needle', .3 * (1 - t), 1)
    top = at(H - .45)
    for j in range(2): a = j * pi / 2; g.card(top - V((0, 0, spread * .22)), V((0, 0, 1)), V((math.cos(a), math.sin(a), 0)), spread * .5, spread * .3, 'leaf_needle', 0, 1)
    return g

def broad(seed, H, R, bark, leaf, levels=3, trunk=.38, splay=.8, leaves=5, card=2.3, gnarl=.22, roots=0, leaf_levels=1, kids=(4, 4, 3), twig=None):
    random.seed(seed); g = Geo()
    def limb(p, d, L, r, lv):
        n = [6, 5, 4, 3][lv]; pts, rad = [p], [r * (1.5 if lv == 0 else 1)]; q, dd = p.copy(), d.normalized()
        for i in range(n):
            j = V((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-.6, .8))) * gnarl * (.6 if lv == 0 else 1.2); dd = (dd + j + V((0, 0, .05 * lv))).normalized(); q = q + dd * L / n; pts.append(q.copy()); rad.append(max(r * (1 - .62 * (i + 1) / n), .012))
        if lv < levels or not leaf or lv == 0: g.tube(pts, rad, bark, [9, 6, 4, 3][lv], .3, uscale=[2, 1, 1, 1][lv])  # outermost twigs are hidden by leaves
        if lv < levels:
            k = kids[min(lv, len(kids) - 1)]; a0 = random.random() * 6.28
            for c in range(k):
                t = random.uniform(.45, .95) if lv else trunk_t(c, k); i = min(int(t * n), n - 1); b = pts[i].lerp(pts[i + 1], t * n - i); ax = (pts[i + 1] - pts[i]).normalized(); o = ax.orthogonal().normalized(); o.rotate(Quaternion(ax, a0 + c * 2.399))
                limb(b, ax * (1 - splay * .55) + o * splay, L * random.uniform(.55, .8), rad[i] * .62, lv + 1)
            if lv: limb(pts[-1], dd, L * .5, rad[-1], lv + 1)
        if lv > levels - leaf_levels and leaf:
            for c in range(leaves):
                b = pts[random.randint(1, n)]; d2 = V((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-.45, .75))); s = card * random.uniform(.75, 1.2)
                g.card(b - d2.normalized() * s * .15, d2, V((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(.2, 1))), s, s, leaf, random.uniform(0, .25), 1)
        elif lv == levels and twig:
            g.card(pts[-2], dd, dd.orthogonal(), card, card * .9, twig, .05, 1)
    trunk_t = lambda c, k: .55 + .45 * (c + .5) / k
    limb(V((0, 0, -.4)), V((random.uniform(-.08, .08), random.uniform(-.08, .08), 1)), H * trunk + .4, R, 0)
    for i in range(roots):
        a = 2 * pi * i / roots + random.uniform(-.2, .2); d = V((math.cos(a), math.sin(a), 0)); l = R * random.uniform(2.6, 4.4)
        g.tube([d * R * .5 + V((0, 0, R * 1.5)), d * R * 1.25 + V((0, 0, R * .55)), d * (R + l * .5) + V((0, 0, R * .12)), d * (R + l) + V((0, 0, -.35))], [R * .42, R * .38, R * .22, R * .08], bark, 6, .3)
    return g

def bush(seed, S, leaf, n=11):
    random.seed(seed); g = Geo()
    for i in range(n):
        a = random.random() * 6.28; d = V((math.cos(a), math.sin(a), random.uniform(.35, 1.5))); g.card(V((random.uniform(-.2, .2) * S, random.uniform(-.2, .2) * S, -.12 * S)), d, V((random.uniform(-1, 1), random.uniform(-1, 1), .4)), S * random.uniform(.8, 1.15), S * random.uniform(.8, 1.1), leaf, random.uniform(0, .3), 1)
    return g
def fern(seed):
    random.seed(seed); g = Geo()
    for i in range(9):
        a = 2 * pi * i / 9 + random.uniform(-.2, .2); g.card(V((0, 0, -.03)), V((math.cos(a), math.sin(a), random.uniform(.7, 1.3))), V((-math.cos(a), -math.sin(a), 1)), random.uniform(.75, 1.1), .42, 'leaf_fern', .62, 3)
    return g
def tuft(mat, S, n=3, segs=1):
    g = Geo()
    for i in range(n): a = pi * i / n; g.card(V((0, 0, -.04)), V((0, 0, 1)), V((math.cos(a), math.sin(a), 0)), S, S, mat, 0, segs)
    return g

# ------------------------------------------------------------------ rocks and debris
def rock(seed, scale, cuts=16, sub=3, mat='rock'):
    random.seed(seed); import bmesh; bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    planes = []
    for i in range(cuts): d = V((random.gauss(0, 1), random.gauss(0, 1), random.gauss(0, 1))).normalized(); planes.append((d, random.uniform(.55, .88)))
    for v in bm.verts:
        for d, h in planes:
            e = v.co.dot(d) - h
            if e > 0: v.co -= d * e * .94
        v.co += v.co.normalized() * (noise.noise(v.co * 2.3 + V((seed, 0, 0))) * .07 + noise.noise(v.co * 6 + V((seed, 0, 0))) * .025); v.co = V((v.co.x * scale[0], v.co.y * scale[1], v.co.z * scale[2]))
    g = Geo(); bm.verts.ensure_lookup_table(); fs = [[v.index for v in f.verts] for f in bm.faces]; vs = [v.co.copy() for v in bm.verts]
    g.add(vs, fs, [[(vs[i].x * .5, vs[i].z * .5) for i in f] for f in fs], mat, True); bm.free(); return g
def log(seed):
    random.seed(seed); g = Geo(); g.tube([V((-2.6, 0, .22)), V((-1, .06, .28)), V((.8, -.05, .25)), V((2.4, .03, .16))], [.36, .32, .28, .2], 'bark_dead', 9, .3, True, 2)
    for i in range(4): x = random.uniform(-1.6, 1.8); a = random.uniform(.3, 2.8); g.tube([V((x, 0, .28)), V((x + .3, math.cos(a) * .8, .28 + math.sin(a) * .8))], [.07, .02], 'bark_dead', 5)
    return g
def stump(seed):
    g = broad(seed, .1, .42, 'bark_oak', None, 0, .1, roots=6); g.tube([V((0, 0, -.3)), V((0, 0, .25)), V((.02, 0, .62))], [.6, .43, .4], 'bark_oak', 10, .3, True, 2); return g
def mushrooms(seed):
    random.seed(seed); g = Geo()
    for i in range(6):
        a, r = random.random() * 6.28, random.uniform(.02, .32); p = V((math.cos(a) * r, math.sin(a) * r, 0)); h = random.uniform(.1, .32); c = h * random.uniform(.4, .65); t = p + V((random.uniform(-.04, .04), random.uniform(-.04, .04), h))
        g.tube([p - V((0, 0, .05)), t], [c * .2, c * .15], 'mushroom_stem', 6); g.tube([t - V((0, 0, c * .12)), t + V((0, 0, c * .1)), t + V((0, 0, c * .38)), t + V((0, 0, c * .5))], [c, c * .92, c * .5, .005], 'mushroom_cap', 9)
    return g

# ------------------------------------------------------------------ architecture
def beam(g, a, b, t=.2, mat='planks'):
    a, b = V(a), V(b); d = b - a; q = V((0, 0, 1)).rotation_difference(d.normalized()); g.box((a + b) / 2, (t, t, d.length + t * .5), mat, q.to_matrix(), .5)
def house(seed, W, D, H, roof=1.0, porch=False, sign=False):
    random.seed(seed); g = Geo(); w, d = W / 2, D / 2; F = .45
    g.box((0, 0, F / 2 - .9), (W + .35, D + .35, F + 1.8), 'masonry', None, .4)
    g.box((0, 0, F + H / 2), (W, D, H), 'plaster', None, .35)
    zt = F + H; rise = D * .5 * roof; ov = .55
    for sx in (-1, 1): g.quad([(sx * w, -d * sx, zt), (sx * w, d * sx, zt), (sx * w, .01 * sx, zt + rise), (sx * w, -.01 * sx, zt + rise)], 'planks', .5)
    for sy in (-1, 1):
        lo = V((0, sy * (d + ov), zt - ov * roof)); hi = V((0, -sy * .06, zt + rise + .1)); X = w + ov
        p = [(-X, lo.y, lo.z + .14), (X, lo.y, lo.z + .14), (X, hi.y, hi.z + .1), (-X, hi.y, hi.z + .1)]; g.quad(p if sy < 0 else [p[1], p[0], p[3], p[2]], 'shingle', .4, .13)
    g.box((0, 0, zt + rise + .16), (W + ov * 2 + .1, .24, .18), 'planks', None, .5)
    e = .04
    for x in (-w, w):
        for y in (-d, d): beam(g, (x, y, F), (x, y, zt), .24)
    for y in (-d - e, d + e):
        for z in (F + .1, F + H * .5, zt - .08): beam(g, (-w, y, z), (w, y, z), .17)
        n = max(2, int(W / 1.7))
        for i in range(1, n): x = -w + W * i / n; beam(g, (x, y, F), (x, y, zt), .15)
        beam(g, (-w, y, F + H * .5), (-w + W / n, y, zt), .13); beam(g, (w, y, F + H * .5), (w - W / n, y, zt), .13)
    for x in (-w - e, w + e):
        for z in (F + .1, F + H * .5, zt - .08): beam(g, (x, -d, z), (x, d, z), .17)
        beam(g, (x, 0, zt), (x, 0, zt + rise), .16); beam(g, (x, -d * .5, F), (x, -d * .5, zt), .15); beam(g, (x, d * .5, F), (x, d * .5, zt), .15); beam(g, (x, -d, F + .1), (x, -d * .5, F + H * .5), .13); beam(g, (x, d, F + .1), (x, d * .5, F + H * .5), .13)
        for sy in (-1, 1): beam(g, (x * 1.05, sy * (d + ov * .8), zt - ov * .8 * roof), (x * 1.05, 0, zt + rise), .16)
    # front is -Y
    y = -d - .06; dx = -W * .18; g.box((dx, y, F + 1.05), (1.1, .1, 2.1), 'planks_dark', None, .9)
    for x in (dx - .62, dx + .62): beam(g, (x, y - .02, F), (x, y - .02, F + 2.15), .16)
    beam(g, (dx - .62, y - .02, F + 2.2), (dx + .62, y - .02, F + 2.2), .18); g.box((dx + .38, y - .09, F + 1.0), (.06, .08, .22), 'iron')
    for i in range(3): g.box((dx, y - .3 - .32 * i, F - .1 - .17 * i), (1.7, .36, .17), 'masonry', None, .5)
    def window(c, ax, wd=.95, ht=.95):
        c = V(c); s = V((1, 0, 0)) if ax == 'y' else V((0, 1, 0)); z = V((0, 0, 1)); g.box(c, (wd, .1, ht) if ax == 'y' else (.1, wd, ht), 'window')
        for k in (-1, 1): beam(g, c + s * k * wd / 2 - z * ht / 2, c + s * k * wd / 2 + z * ht / 2, .14); beam(g, c - s * wd / 2 + z * k * ht / 2, c + s * wd / 2 + z * k * ht / 2, .14)
        beam(g, c - z * ht / 2, c + z * ht / 2, .12); beam(g, c - s * wd / 2, c + s * wd / 2, .12)
        for k in (-1, 1): g.box(c + s * k * (wd * .78), (wd * .48, .15, ht) if ax == 'y' else (.15, wd * .48, ht), 'planks_dark', None, .9)
    window((W * .24, y, F + H * .56), 'y', 1.3 if sign else .95); window((-w - .06, 0, F + H * .56), 'x'); window((w + .06, d * .1, F + H * .56), 'x'); window((0, d + .06, F + H * .56), 'y')
    if W > 7: window((W * .02, y, F + H * .56), 'y', .8)
    cx = w * .55; g.box((cx, d * .35, zt + rise * .75), (.9, .8, rise * 1.5 + .8), 'masonry', None, .5); g.box((cx, d * .35, zt + rise * 1.5 + .45), (1.05, .95, .18), 'masonry', None, .5)
    if porch:
        P = 2.3; zz = zt - .35; X = w * .98; g.box((0, -d - P / 2 - .1, F - .62), (W * .98, P, .95), 'planks', None, .5)
        g.quad([(-X - .3, -d - P - .5, zz - .75), (X + .3, -d - P - .5, zz - .75), (X + .3, -d + .1, zz + .28), (-X - .3, -d + .1, zz + .28)], 'shingle', .4, .12)
        for x in (-X, -X * .33, X * .33, X): beam(g, (x, -d - P, F - .5), (x, -d - P, zz - .75), .2)
        beam(g, (-X, -d - P, zz - .8), (X, -d - P, zz - .8), .2)
        for a, b in ((X * .33, X),): beam(g, (a, -d - P, F + .75), (b, -d - P, F + .75), .1); beam(g, (a, -d - P, F + .35), (b, -d - P, F + .35), .08)
        for i in range(3): g.box((X * .66, -d - .75, F + .25 + .36 * i), (2.0 - .15 * i, .8 - .2 * i, .06), 'planks', None, .8); 
        for i in range(7): g.box((X * .66 - .8 + .27 * i, -d - .75, F + .4), (.18, .3, .22 + .04 * (i % 3)), ('leather', 'cloth_red', 'planks_dark')[i % 3])
        for i in range(3): barrel(g, (-X + .5 + .1 * i, -d - .7 - .75 * i, F - .14), .9)
    if sign: beam(g, (w * .1, -d - 2.4, zt - 1.0), (w * .1, -d - 3.5, zt - 1.0), .1); g.box((w * .1, -d - 3.1, zt - 1.5), (.07, .85, .6), 'planks_dark', None, .9); g.box((w * .1, -d - 3.1, zt - 1.5), (.1, .3, .3), 'brass', Matrix.Rotation(pi / 4, 3, 'X'))
    return g
def barrel(g, c, h=1.0):
    c = V(c); z = V((0, 0, 1)); g.tube([c, c + z * h * .25, c + z * h * .5, c + z * h * .75, c + z * h], [h * .29, h * .35, h * .37, h * .35, h * .29], 'planks', 12, .8, True, 4)
    for t in (.16, .84): g.tube([c + z * h * (t - .03), c + z * h * (t + .03)], [h * .345] * 2, 'iron', 12)
def well():
    g = Geo(); n = 14
    for i in range(n):
        a = 2 * pi * i / n; g.box((math.cos(a) * 1.05, math.sin(a) * 1.05, .3), (.34, .5, 1.3), 'masonry', Matrix.Rotation(a, 3, 'Z'), .5)
    g.tube([V((0, 0, .25)), V((0, 0, .26))], [1.0, .01], 'water_dark', 14)
    for x in (-1.15, 1.15): beam(g, (x, 0, 0), (x, 0, 2.5), .18)
    beam(g, (-1.2, 0, 2.0), (1.2, 0, 2.0), .16)
    for s in (-1, 1): p = [(-1.6, s * 1.0, 2.35), (1.6, s * 1.0, 2.35), (1.6, 0, 3.1), (-1.6, 0, 3.1)]; g.quad(p if s < 0 else [p[1], p[0], p[3], p[2]], 'shingle', .4, .08)
    g.tube([V((0, 0, 1.95)), V((0, 0, 1.1))], [.02, .02], 'cloth', 4); g.tube([V((0, 0, .8)), V((0, 0, 1.12))], [.14, .18], 'planks', 10, 1, True); return g
def fence():
    g = Geo(); random.seed(4)
    for x in (-1.5, 0, 1.5): beam(g, (x, 0, -.5), (x + random.uniform(-.05, .05), random.uniform(-.05, .05), 1.15), .13)
    for z in (.4, .85): beam(g, (-1.55, .06, z), (1.55, .06, z + random.uniform(-.06, .06)), .09)
    return g
def lamp():
    g = Geo(); beam(g, (0, 0, -.5), (0, 0, 2.9), .16); beam(g, (0, 0, 2.75), (.7, 0, 2.75), .1); beam(g, (0, 0, 2.3), (.42, 0, 2.72), .08)
    g.box((.62, 0, 2.38), (.2, .2, .3), 'lamp_glow'); g.box((.62, 0, 2.57), (.3, .3, .07), 'iron'); g.box((.62, 0, 2.2), (.27, .27, .05), 'iron')
    for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)): beam(g, (.62 + x * .11, y * .11, 2.2), (.62 + x * .11, y * .11, 2.56), .025, 'iron')
    return g
def cart():
    g = Geo(); g.box((0, 0, .85), (1.3, 2.4, .1), 'planks', None, .6)
    for x in (-.65, .65): g.box((x, 0, 1.1), (.07, 2.4, .45), 'planks', None, .6); beam(g, (x * .7, -1.2, .82), (x * .6, -2.9, .45), .09)
    g.box((0, 1.2, 1.1), (1.3, .07, .45), 'planks', None, .6)
    for x in (-.82, .82):
        P = [V((x, math.cos(a) * .62, .62 + math.sin(a) * .62)) for a in [2 * pi * i / 16 for i in range(17)]]; g.tube(P, [.06] * 17, 'planks_dark', 5)
        for i in range(4): a = pi * i / 4; beam(g, (x, math.cos(a) * .6, .62 + math.sin(a) * .6), (x, -math.cos(a) * .6, .62 - math.sin(a) * .6), .055)
    for i in range(3): g.box((random.uniform(-.3, .3), -.6 + .6 * i, 1.12), (.5, .5, .42), 'planks_dark', None, .9)
    return g
def tower():
    random.seed(9); g = Geo(); n = 22; R = 4.6; H = 1.05
    for l in range(13):
        for i in range(n):
            a = 2 * pi * (i + .5 * (l % 2)) / n; top = 7.2 + 5.4 * math.cos(a - .8) + 1.8 * noise.noise(V((math.cos(a) * 2, math.sin(a) * 2, 1)))
            if (l + .5) * H > top or (l < 3 and abs(math.sin(a / 2 + pi / 4)) < .18) or (l in (5, 9) and i % 6 == 2): continue
            j = random.uniform(-.05, .05); r = R - l * .035 + j; g.box((math.cos(a) * r, math.sin(a) * r, l * H + H / 2 - .8), (1.0, 2 * pi * R / n * 1.03, H * 1.01), 'masonry', Matrix.Rotation(a + random.uniform(-.03, .03), 3, 'Z'), .45)
    for i in range(26):
        a, r = random.random() * 6.28, random.uniform(2, 10); g.box((math.cos(a) * r, math.sin(a) * r, random.uniform(-.1, .2)), (random.uniform(.4, 1.1), random.uniform(.4, 1), random.uniform(.4, .8)), 'masonry', Matrix.Rotation(random.random() * 6, 3, V((random.random(), random.random(), 1)).normalized()), .45)
    for z in (4.2, 8.2): beam(g, (-R + .4, .6, z), (R - .4, .2, z + .1), .3); beam(g, (-R + .5, -1.2, z), (1.0, -1.0, z - 1.6), .28)
    return g
def arch_ruin():
    random.seed(12); g = Geo()
    for sx in (-1, 1):
        for l in range(6 if sx < 0 else 5): g.box((sx * 2.6, 0, l * .9 + .1), (1.3, 1.5, .91), 'masonry', Matrix.Rotation(random.uniform(-.04, .04), 3, 'Z'), .45)
    for i in range(7):
        a = pi * (i + .5) / 9
        g.box((-math.cos(a) * 2.6, 0, 5.0 + math.sin(a) * 2.5), (1.0, 1.35, .95), 'masonry', Matrix.Rotation(a - pi / 2, 3, 'Y'), .45)
    for i in range(9):
        h = max(.6, 4.2 - i * .42 + random.uniform(-.6, .6)); g.box((-3.9 - i * 1.0, 0, h / 2 - .4), (1.02, 1.0, h + .8), 'masonry', None, .45)
    for i in range(16): g.box((random.uniform(-11, 5), random.uniform(-4, 4), .1), (random.uniform(.4, 1), random.uniform(.4, .9), random.uniform(.3, .7)), 'masonry', Matrix.Rotation(random.random() * 6, 3, V((random.random(), random.random(), 1)).normalized()), .45)
    return g
def cabin_ruin():
    random.seed(21); g = Geo()
    for i in range(6): z = i * .34 + .1; g.tube([V((-3.2, -2.4, z)), V((3.2, -2.4, z))], [.18, .16], 'bark_dead', 7, .3, True); g.tube([V((-3, -2.7, z + .17)), V((-3, 2.7, z + .17))], [.18, .16], 'bark_dead', 7, .3, True)
    for i in range(3): z = i * .34 + .1; g.tube([V((3, -2.7, z + .17)), V((3, 1.5 - i, z + .17))], [.18, .16], 'bark_dead', 7, .3, True); g.tube([V((-3.2, 2.4, z)), V((1 - i, 2.4, z))], [.18, .16], 'bark_dead', 7, .3, True)
    for i in range(6): beam(g, (-2.6 + i * .95, -2.5, 2.2), (-2.3 + i * 1.0, 1.4 + random.uniform(-1, 1), .15 + random.random()), .14)
    g.quad([(-3.3, -2.8, 2.3), (.4, -2.8, 2.3), (.2, .4, 1.1), (-3.2, .9, .9)], 'shingle', .4, .1)
    for l in range(5): g.box((3.1, 1.9, l * .6 + .2), (1.2 - l * .08, 1.1 - l * .06, .62), 'masonry', Matrix.Rotation(random.uniform(-.06, .06), 3, 'Z'), .5)
    return g
def shipwreck():
    random.seed(31); g = Geo(); n = 13; L = 22
    prof = lambda t: 3.1 * math.sin(pi * min(1, .12 + t * .92)) ** .6
    ring = lambda t, s, u: V((s * prof(t) * math.sin(u * pi / 2) ** .7, (t - .5) * L, 4.0 * (1 - math.cos(u * pi / 2)) + 1.6 * (2 * t - 1) ** 2))
    for i in range(n):
        t = i / (n - 1)
        for s in (-1, 1):
            m = 1.0 if s < 0 else random.uniform(.45, 1.05); P = [ring(t, s, k / 6 * m) for k in range(7)]; g.tube(P, [.17] * 6 + [.1], 'planks_dark', 5, .5)
    for s in (-1, 1):
        for k in range(8):
            for i in range(n - 1):
                if random.random() < (.13 + .05 * k if s < 0 else .3 + .09 * k): continue
                a, b, c, d = ring(i / (n - 1), s, k / 8), ring((i + 1) / (n - 1), s, k / 8), ring((i + 1) / (n - 1), s, (k + .93) / 8), ring(i / (n - 1), s, (k + .93) / 8); g.quad([a, b, c, d] if s < 0 else [b, a, d, c], 'planks', .5, .07)
    g.tube([V((0, -L * .5, 1.5)), V((0, -L * .3, .1)), V((0, L * .3, .1)), V((0, L * .5, 1.7)), V((0, L * .6, 4.4))], [.28] * 5, 'planks_dark', 6); g.tube([V((.2, 1, 0)), V((3.4, 3, 8.5))], [.3, .16], 'planks', 8, .5); g.tube([V((.9, 1.2, 5.6)), V((4.2, 4.9, 6.4))], [.12, .09], 'planks', 6); return g
def camp():
    g = Geo(); random.seed(5)
    for i in range(9): a = 2 * pi * i / 9; r = rock(50 + i, (.22, .2, .17), 8, 1); g.add([p + V((math.cos(a) * .7, math.sin(a) * .7, .06)) for p in r.v], r.f, r.uv, 'rock')
    for i in range(4): a = i * 1.7; g.tube([V((math.cos(a) * .5, math.sin(a) * .5, .05)), V((-math.cos(a) * .2, -math.sin(a) * .2, .3))], [.07, .05], 'charcoal', 6, .5, True)
    R = 2.0
    for s in (-1, 1): p = [(1.7, 1.6 * s + 3.2, 0), (4.6, 1.6 * s + 3.2, 0), (4.6, 3.2, 2.0), (1.7, 3.2, 2.0)]; g.quad(p if s < 0 else [p[1], p[0], p[3], p[2]], 'cloth', .5, .02)
    for x in (1.7, 4.6): beam(g, (x, 3.2, 0), (x, 3.2, 2.1), .08)
    g.tube([V((-1.9, -1, .22)), V((-1.4, 1.2, .24))], [.24, .22], 'bark_dead', 8, .3, True); return g

# ------------------------------------------------------------------ player character
def character():
    bpy.ops.object.armature_add(); arm = bpy.context.object; arm.name = 'Rig'; bpy.ops.object.mode_set(mode='EDIT'); eb = arm.data.edit_bones; eb.remove(eb[0])
    B = dict(hips=((0, 0, .95), (0, 0, 1.06), None), spine=((0, 0, 1.06), (0, 0, 1.24), 'hips'), chest=((0, 0, 1.24), (0, 0, 1.5), 'spine'), head=((0, 0, 1.53), (0, 0, 1.8), 'chest'),
             cloak1=((0, .13, 1.42), (0, .2, 1.02), 'chest'), cloak2=((0, .2, 1.02), (0, .27, .66), 'cloak1'), cloak3=((0, .27, .66), (0, .32, .3), 'cloak2'))
    for s, x in (('L', 1), ('R', -1)):
        B.update({'thigh.' + s: ((x * .1, 0, .95), (x * .105, -.01, .52), 'hips'), 'shin.' + s: ((x * .105, -.01, .52), (x * .11, .02, .1), 'thigh.' + s), 'foot.' + s: ((x * .11, .02, .1), (x * .11, -.15, .03), 'shin.' + s),
                  'arm.' + s: ((x * .19, 0, 1.44), (x * .27, .01, 1.18), 'chest'), 'forearm.' + s: ((x * .27, .01, 1.18), (x * .31, -.04, .93), 'arm.' + s), 'hand.' + s: ((x * .31, -.04, .93), (x * .32, -.05, .83), 'forearm.' + s)})
    for n, (h, t, p) in B.items(): b = eb.new(n); b.head, b.tail, b.roll = h, t, 0
    for n, (h, t, p) in B.items():
        if p: eb[n].parent = eb[p]
    bpy.ops.object.mode_set(mode='OBJECT'); g = Geo()
    def loft(rings, mat, wf, sides=16, uv=(2, 2), arc=None, cap=False):
        vs, ws, fs, us = [], [], [], []; m = sides if arc is None else sides + 1
        for j, (c, rx, ry) in enumerate(rings):
            for k in range(m):
                a = 2 * pi * k / sides if arc is None else arc[0] + (arc[1] - arc[0]) * k / sides; p = V(c) + V((math.sin(a) * rx, -math.cos(a) * ry, 0)); vs.append(p); ws.append(wf(p))
        for j in range(len(rings) - 1):
            for k in range(sides): k2 = (k + 1) % m; fs.append((j * m + k, j * m + k2, (j + 1) * m + k2, (j + 1) * m + k)); us.append([(k / sides * uv[0], j / len(rings) * uv[1]), ((k + 1) / sides * uv[0], j / len(rings) * uv[1]), ((k + 1) / sides * uv[0], (j + 1) / len(rings) * uv[1]), (k / sides * uv[0], (j + 1) / len(rings) * uv[1])])
        g.add(vs, fs, us, mat, True, ws)
    st = lambda a, b, x: min(1, max(0, (x - a) / (b - a)))
    def chain(z, L):  # L: descending [(z, bone)]
        for (z0, b0), (z1, b1) in zip(L, L[1:]):
            if z > z1: t = st(z1, z0, z); return {b0: t, b1: 1 - t}
        return {L[-1][1]: 1}
    def body(p):
        if p.z > .99: return chain(p.z, [(1.42, 'chest'), (1.2, 'spine'), (1.02, 'hips')])
        s = st(-.07, .07, p.x); f = st(.97, .72, p.z) * .85; return {'hips': 1 - f, 'thigh.L': f * s, 'thigh.R': f * (1 - s)}
    loft([((0, .0, .60), .235, .185), ((0, 0, .72), .215, .165), ((0, 0, .86), .19, .145), ((0, 0, .98), .168, .125), ((0, 0, 1.05), .158, .118), ((0, 0, 1.16), .17, .125), ((0, 0, 1.3), .192, .137), ((0, 0, 1.41), .19, .125), ((0, 0, 1.48), .13, .095), ((0, 0, 1.55), .062, .062)], 'cloth_tunic', body, 18, (3, 4))
    loft([((0, 0, 1.0), .178, .135), ((0, 0, 1.02), .184, .141), ((0, 0, 1.06), .182, .139), ((0, 0, 1.075), .172, .13)], 'leather', lambda p: {'hips': .6, 'spine': .4}, 18, (4, 1))
    g.box((.0, -.142, 1.04), (.07, .025, .06), 'brass', weights={'hips': .6, 'spine': .4})
    for s, x in (('L', 1), ('R', -1)):
        lw = lambda p, s=s: chain(p.z, [(.98, 'hips'), (.86, 'thigh.' + s), (.6, 'thigh.' + s), (.46, 'shin.' + s), (.16, 'shin.' + s), (.09, 'foot.' + s)])
        loft([((x * .095, 0, .96), .088, .1), ((x * .1, 0, .8), .085, .095), ((x * .105, -.005, .62), .068, .074), ((x * .105, -.012, .52), .06, .066), ((x * .108, .005, .4), .062, .068)], 'cloth_dark', lw, 12, (1, 2))
        loft([((x * .108, .004, .45), .074, .08), ((x * .108, .006, .43), .078, .084), ((x * .108, .008, .34), .069, .077), ((x * .11, .018, .2), .053, .059), ((x * .11, .012, .11), .053, .066), ((x * .11, -.02, .075), .056, .108), ((x * .112, -.035, .03), .058, .135), ((x * .112, -.035, 0), .056, .132), ((x * .112, -.035, 0), .01, .02)], 'leather', lw, 12, (1, 2))
        aw = lambda p, s=s: chain(p.z, [(1.50, 'chest'), (1.40, 'arm.' + s), (1.25, 'arm.' + s), (1.12, 'forearm.' + s), (.97, 'forearm.' + s), (.92, 'hand.' + s)])
        loft([((x * .15, 0, 1.485), .05, .05), ((x * .19, 0, 1.44), .068, .072), ((x * .225, .003, 1.33), .057, .062), ((x * .262, .01, 1.2), .049, .054), ((x * .285, -.008, 1.09), .05, .053), ((x * .3, -.025, 1.0), .052, .054), ((x * .3, -.025, .985), .03, .03)], 'cloth_tunic', aw, 11, (1, 3))
        loft([((x * .288, -.012, 1.08), .047, .05), ((x * .305, -.03, .98), .041, .043), ((x * .312, -.04, .92), .034, .038), ((x * .318, -.045, .87), .03, .05), ((x * .32, -.055, .81), .026, .046), ((x * .32, -.06, .77), .014, .025), ((x * .32, -.06, .765), .001, .001)], 'leather', aw, 10, (1, 1))
        g.box((x * .285, -.06, .87), (.028, .035, .08), 'leather', weights={'hand.' + s: 1})
    H = lambda p: {'head': 1}
    loft([((0, -.01, 1.50), .055, .058), ((0, -.012, 1.56), .06, .07), ((0, -.02, 1.6), .068, .085), ((0, -.018, 1.66), .078, .098), ((0, -.012, 1.72), .08, .1), ((0, 0, 1.78), .066, .082), ((0, 0, 1.815), .03, .04)], 'skin', H, 14)
    g.box((0, -.122, 1.655), (.022, .035, .05), 'skin', weights={'head': 1}, taper=.6)
    for x in (-.03, .03): g.box((x, -.112, 1.69), (.026, .012, .011), 'eye', weights={'head': 1})
    loft([((0, -.01, 1.5), .085, .088), ((0, -.015, 1.55), .092, .1), ((0, -.02, 1.6), .088, .108), ((0, -.02, 1.64), .084, .112), ((0, -.02, 1.645), .07, .09)], 'cloth_red', lambda p: chain(p.z, [(1.58, 'head'), (1.5, 'chest')]), 16, (3, 1))
    # hood: rings from the opening to the drooping tip
    vs, fs, us, ws = [], [], [], []; hood = [(-.135, 1.675, .098, .142), (-.15, 1.68, .113, .158), (-.07, 1.69, .13, .168), (.02, 1.685, .134, .165), (.09, 1.665, .112, .14), (.145, 1.62, .07, .09), (.2, 1.56, .012, .018)]; n = 18
    for y, z, rx, rz in hood:
        for k in range(n): a = 2 * pi * k / n; zz = z + math.cos(a) * rz * (1.0 if math.cos(a) > 0 else .92); vs.append(V((math.sin(a) * rx, y + (.03 * math.cos(a) if y < -.1 else 0), zz))); ws.append({'head': 1} if zz > 1.6 else {'head': .6, 'chest': .4})
    for j in range(len(hood) - 1):
        for k in range(n): k2 = (k + 1) % n; fs.append((j * n + k, (j + 1) * n + k, (j + 1) * n + k2, j * n + k2)); us.append([(k / n * 2, j * .3), (k / n * 2, j * .3 + .3), ((k + 1) / n * 2, j * .3 + .3), ((k + 1) / n * 2, j * .3)])
    g.add(vs, fs, us, 'cloth_cloak', True, ws)
    mw = lambda p: {'chest': 1 - .45 * st(.18, .26, abs(p.x)), ('arm.L' if p.x > 0 else 'arm.R'): .45 * st(.18, .26, abs(p.x))}
    loft([((0, .012, 1.27), .272, .2), ((0, .01, 1.35), .258, .188), ((0, .008, 1.43), .226, .162), ((0, .005, 1.49), .168, .13), ((0, 0, 1.55), .108, .108), ((0, 0, 1.6), .098, .1)], 'cloth_cloak', mw, 24, (4, 1))
    rows, cols = 12, 28; vs, fs, us, ws = [], [], [], []
    for j in range(rows + 1):
        t = j / rows; z = 1.46 - 1.2 * t
        for k in range(cols + 1):
            u = k / cols * 2 - 1; a = u * 1.95; f = (math.sin(u * 17) * .5 + math.sin(u * 29 + 1) * .25) * .055 * t; rx = .2 + .17 * t ** .7 + f; ry = .15 + .2 * t ** .8 + f; vs.append(V((math.sin(a) * rx, math.cos(a) * ry + .02 * t, z + .03 * math.cos(u * 9) * t))); 
            w = chain(z, [(1.4, 'chest'), (1.2, 'cloak1'), (.84, 'cloak2'), (.48, 'cloak3')]); ws.append(w)
    for j in range(rows):
        for k in range(cols): i = j * (cols + 1) + k; fs.append((i, i + cols + 1, i + cols + 2, i + 1)); us.append([(k / cols * 3, j / rows * 3), (k / cols * 3, (j + 1) / rows * 3), ((k + 1) / cols * 3, (j + 1) / rows * 3), ((k + 1) / cols * 3, j / rows * 3)])
    g.add(vs, fs, us, 'cloth_cloak', True, ws)
    C = {'chest': 1}; r = lambda s, c, seed: rock(seed, s, 0, 2, 'leather')
    def pack(c, h):  # rounded box
        q = rock(3, (1, 1, 1), 0, 3); P = []
        for p in q.v: e = V([math.copysign(abs(x / 1.03) ** .42, x) for x in p]); P.append(V((e.x * h[0], e.y * h[1], e.z * h[2])) + V(c))
        g.add(P, q.f, [[(P[i].x * 2, P[i].z * 2) for i in f] for f in q.f], 'leather', True, [C] * len(P))
    pack((0, .30, 1.2), (.155, .095, .2)); pack((0, .395, 1.13), (.11, .05, .1)); pack((.175, .29, 1.12), (.04, .06, .09)); pack((-.175, .29, 1.12), (.04, .06, .09))
    g.tube([V((-.24, .29, 1.46)), V((-.235, .29, 1.46)), V((.235, .29, 1.46)), V((.24, .29, 1.46))], [.05, .078, .078, .05], 'cloth_red', 12, 2, True, 2, C)
    for x in (-.13, .13):
        g.tube([V((x, .29, 1.55)), V((x, .37, 1.46)), V((x, .29, 1.375))], [.012] * 3, 'leather', 5, 1, weights=C); g.tube([V((x, .22, 1.4)), V((x * 1.02, .06, 1.515)), V((x, -.1, 1.45)), V((x * 1.05, -.155, 1.32)), V((x * 1.1, -.12, 1.15)), V((x * 1.2, .1, 1.05))], [.016] * 6, 'leather', 6, 1, weights=C)
    W = {'hips': 1}; g.tube([V((.2, -.09, 1.0)), V((.23, .12, .62)), V((.25, .24, .4))], [.024, .022, .012], 'leather', 7, 2, True, weights=W); g.tube([V((.2, -.09, 1.0)), V((.187, -.165, 1.14))], [.013, .013], 'cloth_dark', 6, 2, True, weights=W); g.box((.2, -.092, 1.005), (.03, .13, .025), 'iron', Matrix.Rotation(-.5, 3, 'X'), weights=W); g.box((.185, -.17, 1.15), (.035, .035, .035), 'brass', weights=W)
    g.box((-.21, -.05, .87), (.075, .075, .11), 'lantern_glow', weights=W); g.box((-.21, -.05, .935), (.095, .095, .025), 'iron', weights=W); g.box((-.21, -.05, .81), (.095, .095, .02), 'iron', weights=W); g.tube([V((-.21, -.05, .94)), V((-.2, -.04, 1.02))], [.008] * 2, 'iron', 5, weights=W); g.box((-.12, -.15, .95), (.09, .06, .11), 'leather', weights=W)
    g.build('Body', arm)

MODELS = {
    'pine_a': lambda: pine(1, 19, 4.3, 17), 'pine_b': lambda: pine(2, 14, 3.6, 14, .1), 'pine_c': lambda: pine(3, 24, 4.6, 19, .3),
    'oak_a': lambda: broad(4, 15, .42, 'bark_oak', 'leaf_broad', leaves=6, card=2.5), 'oak_b': lambda: broad(5, 12, .34, 'bark_oak', 'leaf_broad', leaves=6, card=2.2, splay=.95),
    'ancient_a': lambda: broad(6, 27, 1.35, 'bark_oak', 'leaf_broad_dark', trunk=.36, leaves=7, card=4.4, gnarl=.27, roots=9, splay=.95, kids=(6, 4, 3)), 'ancient_b': lambda: broad(7, 33, 1.1, 'bark_oak', 'leaf_broad_dark', trunk=.5, leaves=7, card=4.6, gnarl=.2, roots=8, kids=(6, 4, 3)),
    'dark_a': lambda: broad(8, 17, .42, 'bark_dead', 'leaf_broad_dark', trunk=.5, leaves=4, card=2.5, gnarl=.34, roots=5, splay=1.0), 'dead_a': lambda: broad(9, 12, .34, 'bark_dead', None, trunk=.5, gnarl=.36, roots=5, splay=.9, twig='leaf_dead', card=1.7), 'dead_b': lambda: broad(10, 9, .26, 'bark_dead', None, trunk=.55, gnarl=.42, roots=4, splay=1.1, twig='leaf_dead', card=1.4),
    'swamp_a': lambda: broad(11, 15, .5, 'bark_dead', 'leaf_broad_dark', trunk=.62, leaves=2, card=2.4, gnarl=.25, roots=10, splay=1.1),
    'bush_a': lambda: bush(1, 1.5, 'leaf_broad'), 'bush_b': lambda: bush(2, 1.3, 'leaf_broad_dark'), 'bush_dead': lambda: bush(3, 1.2, 'leaf_dead', 9), 'fern_a': lambda: fern(1), 'grass_a': lambda: tuft('leaf_grass', .75), 'drygrass_a': lambda: tuft('leaf_drygrass', .7), 'flower_a': lambda: tuft('leaf_flower', .7), 'reed_a': lambda: tuft('leaf_reed', 2.1),
    'rock_a': lambda: rock(1, (1, .85, .7)), 'rock_b': lambda: rock(2, (1.2, .8, .95), 20), 'rock_c': lambda: rock(3, (.8, 1.1, .5), 12, 2), 'crag_a': lambda: rock(4, (3.2, 2.6, 4.6), 22, 3), 'monolith': lambda: rock(5, (.75, .45, 2.3), 26, 3), 'log_a': lambda: log(1), 'stump_a': lambda: stump(2), 'mushroom_a': lambda: mushrooms(1),
    'shop': lambda: house(1, 9, 6.6, 3.1, 1.0, True, True), 'house_a': lambda: house(2, 6.6, 5.4, 2.7, 1.1), 'house_b': lambda: house(3, 8.2, 5.4, 2.8, .95), 'well': well, 'fence': fence, 'lamp': lamp, 'cart': cart,
    'ruin_tower': tower, 'ruin_arch': arch_ruin, 'ruin_cabin': cabin_ruin, 'shipwreck': shipwreck, 'camp': camp}
only = sys.argv[sys.argv.index('--') + 2:]
for n, f in MODELS.items():
    if only and n not in only: continue
    clear(); f().build(n); export(n)
if not only or 'player' in only:
    clear(); character()
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/player.glb', export_format='GLB', export_animations=False, export_yup=True, export_skins=True); print('MODEL player')
