"""Shared modelling kit for the scripts in this folder: a small mesh builder plus wood, stone, roof and prop helpers.

Conventions: metres, Z up, the front of a model faces -Y (Godot +Z after export). Materials are exported by NAME only;
src/core/material_library.gd maps names to Godot materials. Empties called "S-<what>-<n>" are sockets: src/world/sockets.gd
turns them into furniture, doors, lights and room volumes when the model is placed.
"""
import bpy, os, sys, math, random
from mathutils import Vector, Matrix, noise, Quaternion
V = Vector; pi = math.pi; Z = V((0, 0, 1))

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
        """Tapered tube along pts with parallel-transported frames. Twigs get fewer sides: a wood holds thousands of them."""
        if mat.startswith('bark'): sides = 3 if max(rad) < .075 else min(sides, 4) if max(rad) < .15 else min(sides, 6) if max(rad) < .26 else sides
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
def export(out, name):
    bpy.ops.export_scene.gltf(filepath=f'{out}/{name}.glb', export_format='GLB', export_animations=False, export_yup=True, export_apply=False)
    print('MODEL', name, sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == 'MESH' for p in o.data.polygons), 'tris')


SOCKETS = []
def socket(what, p, yaw=0.0, scale=(1, 1, 1)):
    """yaw in radians around Z. Instantiated by the game as assets/models/town/<what>.glb unless it is a special kind."""
    SOCKETS.append((what, V(p), yaw, V(scale)))
def flush_sockets():
    for i, (w, p, yaw, sc) in enumerate(SOCKETS):
        e = bpy.data.objects.new(f'S-{w}-{i:02d}', None); e.location = p; e.rotation_euler = (0, 0, yaw); e.scale = sc; bpy.context.collection.objects.link(e)
    SOCKETS.clear()
    for i, (vs, fs) in enumerate(HULLS):
        me = bpy.data.meshes.new(f'hull{i}'); me.from_pydata(vs, [], fs); bpy.context.collection.objects.link(bpy.data.objects.new(f'hull{i:02d}-colonly', me))
    HULLS.clear()
HULLS = []
def ramp(a, b, w, thick=.3):
    """Invisible walkable slope from a to b (centre line of its top), w wide. Hides stair steps from the character controller."""
    a, b = V(a), V(b); s = (b - a).cross(Z).normalized() * w / 2; d = V((0, 0, thick)); p = [a - s, a + s, b + s, b - s]
    HULLS.append(([tuple(x) for x in p] + [tuple(x - d) for x in p], [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]))

def run(models, folder, blend=None):
    """Builds every entry of `models` (or only those named after --). Set BLEND=<folder> to also keep an editable .blend per set."""
    out = os.path.join(sys.argv[sys.argv.index('--') + 1], folder) if folder else sys.argv[sys.argv.index('--') + 1]
    os.makedirs(out, exist_ok=True); only = sys.argv[sys.argv.index('--') + 2:]; keep = os.environ.get('BLEND')
    for n, f in models.items():
        if only and n not in only: continue
        clear(); SOCKETS.clear(); HULLS.clear(); random.seed(n); f().build(n); flush_sockets(); export(out, n)
    if keep and blend:   # one file per set, models side by side, for hand editing
        clear(); x = 0.0
        for n, f in models.items():
            SOCKETS.clear(); random.seed(n); ob = f().build(n); w = max(ob.dimensions.x, 1); ob.location.x = x + w / 2; x += w + 2
        SOCKETS.clear(); os.makedirs(keep, exist_ok=True); bpy.ops.wm.save_as_mainfile(filepath=os.path.join(keep, blend + '.blend'), compress=True)

def rz(a): return Matrix.Rotation(a, 3, 'Z')
def rnd(a, b): return random.uniform(a, b)

# ------------------------------------------------------------------ wood and stone
def beam(g, a, b, t=.2, mat='planks', w=None):
    """Squared timber from a to b, t thick (w wide)."""
    a, b = V(a), V(b); d = b - a; q = Z.rotation_difference(d.normalized()); g.box((a + b) / 2, (w or t, t, d.length + t * .5), mat, q.to_matrix(), .5)
def pole(g, a, b, r=.08, mat='bark_dead', r2=None, sides=7):
    a, b = V(a), V(b); m = a.lerp(b, .5) + V((rnd(-1, 1), rnd(-1, 1), 0)) * (b - a).length * .012; g.tube([a, m, b], [r, (r + (r2 or r)) / 2, r2 or r], mat, sides, .5, True)
def rope(g, a, b, sag=.2, r=.015, mat='rope', n=6):
    a, b = V(a), V(b); g.tube([a.lerp(b, i / n) - Z * sag * 4 * (i / n) * (1 - i / n) for i in range(n + 1)], [r] * (n + 1), mat, 5, 3)
def boards(g, c, size, n, mat='planks', axis='x', gap=.012, jitter=.01, rot=None, uvs=.7):
    """A panel made of n separate boards laid side by side along `axis`."""
    c = V(c); i = 'xyz'.index(axis); w = size[i] / n
    for k in range(n):
        s = list(size); s[i] = w - gap; o = V((0, 0, 0)); o[i] = -size[i] / 2 + w * (k + .5); j = min(range(3), key=lambda q: size[q]); o[j] += rnd(-jitter, jitter)
        g.box(c + (rot @ o if rot else o), s, mat, rot, uvs)
def stones(g, a, b, h, t=.4, mat='masonry', course=.32, jitter=.03, top=0.0, uvs=.5):
    """A dry stone wall from a to b built stone by stone; `top` > 0 crumbles the upper edge."""
    a, b = V(a), V(b); d = b - a; L = d.length; d.normalize(); yaw = math.atan2(d.y, d.x); z = 0; row = 0
    while z < h:
        x = -rnd(0, .3); ch = course * rnd(.85, 1.15); ch = h - z if not top and h - z - ch < .12 else ch   # the last course ends exactly at h
        while x < L:
            w = rnd(.35, .75); lim = h - (top * abs(noise.noise(V((x * .5, row * .1, a.x + a.y)))) * 2.2 if top else 0)
            if z + ch * .5 < lim: g.box(a + d * min(x + w / 2, L) + Z * (z + ch / 2) + V((rnd(-1, 1), rnd(-1, 1), 0)) * jitter, (w - .015, t * rnd(.88, 1.1), ch - .012), mat, rz(yaw + rnd(-.02, .02)), uvs)
            x += w
        z += ch; row += 1
def barrel(g, c, h=1.0, mat='planks', lid=True):
    c = V(c); z = Z; g.tube([c, c + z * h * .25, c + z * h * .5, c + z * h * .75, c + z * h], [h * .29, h * .35, h * .37, h * .35, h * .29], mat, 14, .8, lid, 4)
    for t in (.1, .34, .66, .9): r = h * (.29 + .32 * t * (1 - t) + .008); g.tube([c + z * h * (t - .022), c + z * h * (t + .022)], [r] * 2, 'iron', 14)
def ring(g, c, r, t, mat, n=16, axis=2, sq=1.0):
    P = []
    for i in range(n + 1):
        a = 2 * pi * i / n; p = [math.cos(a) * r, math.sin(a) * r]; p.insert(axis, 0); P.append(V(c) + V(p))
    g.tube(P, [t] * (n + 1), mat, 6)
def lathe(g, c, prof, mat, sides=12, uscale=2, vscale=1.5):
    """Surface of revolution around Z; prof is [(radius, height)]."""
    c = V(c); g.tube([c + V((0, 0, h + i * 1e-5)) for i, (r, h) in enumerate(prof)], [max(r, .001) for r, h in prof], mat, sides, vscale, False, uscale) if all(b[1] >= a[1] for a, b in zip(prof, prof[1:])) else _lathe(g, c, prof, mat, sides, uscale, vscale)
def _lathe(g, c, prof, mat, n, us, vsc):
    vs, fs, uv = [], [], []; L = 0
    for j, (r, h) in enumerate(prof):
        if j: L += math.hypot(r - prof[j - 1][0], h - prof[j - 1][1])
        for k in range(n + 1): a = 2 * pi * k / n; vs.append(c + V((math.cos(a) * r, math.sin(a) * r, h))); uv.append((k / n * us, L * vsc))
    m = n + 1
    for j in range(len(prof) - 1):
        for k in range(n): fs.append((j * m + k, j * m + k + 1, (j + 1) * m + k + 1, (j + 1) * m + k))
    g.add(vs, fs, [[uv[i] for i in f] for f in fs], mat)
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
def put(g, o, p=(0, 0, 0), rot=None, s=1.0, mat=None):
    """Copies the geometry of `o` into g."""
    b = len(g.v); p = V(p); g.v += [(rot @ v if rot else v) * s + p for v in o.v]; g.w += o.w
    for f, u, m, sm in zip(o.f, o.uv, o.m, o.smooth): g.f.append([b + i for i in f]); g.uv.append(u); g.m.append(g.mat(mat or o.mats[m])); g.smooth.append(sm)
