"""Small modelling kit for the shop, kitchen and item models.
Coordinates are Godot's (x right, y up, z towards the viewer) and are turned into Blender's on export.
Material names: textured ones from src/core/material_library.gd, or c_<hex>_<roughness %>[_m] for plain colours.
Every vertex carries a colour (shade), used for hand-placed variation and contact darkening.
"""
import bpy, math, random, os
from mathutils import Vector as V, Matrix, Quaternion, noise
pi = math.pi
def P(*a): return V(a)
def rotm(ax, a): return Matrix.Rotation(a, 3, ax)

class Kit:
    def __init__(s, seed=1): s.v, s.c, s.f, s.uv, s.m, s.mats, s.sm = [], [], [], [], [], [], []; s.stack = [(Matrix.Identity(3), V((0, 0, 0)))]; random.seed(seed)
    # ---- transform stack
    def push(s, pos=(0, 0, 0), rot=None, scale=1.0):
        m, t = s.stack[-1]; r = (rot or Matrix.Identity(3)) * 1.0; r = r @ Matrix.Diagonal((scale,) * 3) if not isinstance(scale, tuple) else r @ Matrix.Diagonal(scale); s.stack.append((m @ r, m @ V(pos) + t)); return s
    def pop(s): s.stack.pop()
    def add(s, vs, fs, us, mat, smooth=True, shade=None):
        o = len(s.v); m, t = s.stack[-1]; flip = m.determinant() < 0
        s.v += [m @ V(p) + t for p in vs]; s.c += shade if isinstance(shade, list) else [shade or 1.0] * len(vs)
        if mat not in s.mats: s.mats.append(mat)
        for f, u in zip(fs, us):
            f = [o + i for i in f]; s.f.append(f[::-1] if flip else f); s.uv.append(u[::-1] if flip else u); s.m.append(s.mats.index(mat)); s.sm.append(smooth)
    # ---- shapes
    def box(s, c, size, mat, rot=None, uvs=.6, bevel=0.0, shade=1.0, taper=(1, 1)):
        c, h = V(c), V(size) / 2; j = shade * random.uniform(.9, 1.06)
        if bevel:  # chamfered box: 24 corners
            b = min(bevel, *(x * .45 for x in h)); vs, idx = [], {}
            for sx in (-1, 1):
                for sy in (-1, 1):
                    for sz in (-1, 1):
                        kx = taper[0] if sy > 0 else 1; kz = taper[1] if sy > 0 else 1
                        for a in range(3):
                            d = [h.x - b, h.y - b, h.z - b]; d[a] = h[a]; idx[(sx, sy, sz, a)] = len(vs); vs.append(V((sx * d[0] * kx, sy * d[1], sz * d[2] * kz)))
            fs = []
            for a in range(3):
                u, w = [(1, 2), (2, 0), (0, 1)][a]
                for sg in (-1, 1):
                    q = []
                    for su, sw in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                        k = [0, 0, 0]; k[a] = sg; k[u] = su; k[w] = sw; q.append(idx[(*k, a)])
                    fs.append(q if sg > 0 else q[::-1])
                for su in (-1, 1):
                    for sw in (-1, 1):  # edge along a joins the faces of axes u and w
                        k = [0, 0, 0]; k[u] = su; k[w] = sw; lo, hi = k[:], k[:]; lo[a] = -1; hi[a] = 1
                        q = [idx[(*lo, u)], idx[(*hi, u)], idx[(*hi, w)], idx[(*lo, w)]]; fs.append(q if su * sw < 0 else q[::-1])
            for sx in (-1, 1):
                for sy in (-1, 1):
                    for sz in (-1, 1): q = [idx[(sx, sy, sz, a)] for a in range(3)]; fs.append(q if sx * sy * sz > 0 else q[::-1])
            s._boxuv(vs, fs, size, mat, rot, c, uvs, j); return
        vs = [V((x * h.x * (taper[0] if y > 0 else 1), y * h.y, z * h.z * (taper[1] if y > 0 else 1))) for y in (-1, 1) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        fs = [(0, 1, 2, 3), (7, 6, 5, 4), (4, 5, 1, 0), (5, 6, 2, 1), (6, 7, 3, 2), (7, 4, 0, 3)]; s._boxuv(vs, fs, size, mat, rot, c, uvs, j)
    def _boxuv(s, vs, fs, size, mat, rot, c, uvs, j):
        L = max(range(3), key=lambda a: size[a]); ou, ov = random.random(), random.random(); us = []
        for f in fs:
            n = V((0, 0, 0)); q = [vs[i] for i in f]
            for i in range(len(q)): n += q[i].cross(q[(i + 1) % len(q)])
            a = max(range(3), key=lambda k: abs(n[k])); u, w = [k for k in range(3) if k != a]
            if w != L and u == L: u, w = w, u   # grain (v) follows the longest side
            us.append([(ou + p[u] * uvs, ov + p[w] * uvs) for p in q])
        s.add([(rot @ p if rot else p) + c for p in vs], fs, us, mat, False, j)
    def beam(s, a, b, w=.1, mat='planks', d=None, uvs=.6, bevel=0.0, shade=1.0):
        a, b = V(a), V(b); q = V((0, 1, 0)).rotation_difference((b - a).normalized()); s.box((a + b) / 2, (w, (b - a).length, d or w), mat, q.to_matrix(), uvs, bevel, shade)
    def lathe(s, prof, mat, n=14, c=(0, 0, 0), squash=(1, 1), uvs=1.0, shade=1.0, jitter=0.0, close=True, uscale=1.0, seed=0, smooth=True):
        """prof: (radius, y) from bottom to top, optionally (radius, y, shade)."""
        c = V(c); vs, sh, fs, us = [], [], [], []; L = 0; ls = []
        for i, p in enumerate(prof):
            if i: L += math.hypot(p[0] - prof[i - 1][0], p[1] - prof[i - 1][1])
            ls.append(L)
            for k in range(n + 1):
                a = 2 * pi * (k % n) / n; r = p[0] * (1 + jitter * noise.noise(V((math.cos(a) * 1.7 + seed, p[1] * 9, math.sin(a) * 1.7))))
                vs.append(c + V((math.cos(a) * r * squash[0], p[1], math.sin(a) * r * squash[1]))); sh.append((p[2] if len(p) > 2 else 1.0) * shade)
        for i in range(len(prof) - 1):
            for k in range(n):
                a, b = i * (n + 1) + k, (i + 1) * (n + 1) + k; fs.append((a, b, b + 1, a + 1)); u0, u1 = k / n * uscale, (k + 1) / n * uscale; us.append([(u0, ls[i] * uvs), (u0, ls[i + 1] * uvs), (u1, ls[i + 1] * uvs), (u1, ls[i] * uvs)])
        if close:
            for i, up in ((0, False), (len(prof) - 1, True)):
                if prof[i][0] > .0005:
                    f = [i * (n + 1) + k for k in range(n)]; f = f[::-1] if up else f; fs.append(f); us.append([(vs[q].x * uvs * 2, vs[q].z * uvs * 2) for q in f])
        s.add(vs, fs, us, mat, smooth, sh)
    def tube(s, pts, rad, mat, n=7, uvs=1.0, shade=1.0, cap=True, flat=1.0, uscale=1.0):
        pts = [V(p) for p in pts]; rad = rad if isinstance(rad, (list, tuple)) else [rad] * len(pts); vs, fs, us = [], [], []; t = (pts[1] - pts[0]).normalized(); nn = t.orthogonal().normalized(); L = 0; ls = []
        for i, p in enumerate(pts):
            t2 = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized(); nn = (t.rotation_difference(t2) @ nn).normalized(); t = t2; b = t.cross(nn)
            if i: L += (p - pts[i - 1]).length
            ls.append(L)
            for k in range(n + 1): a = 2 * pi * (k % n) / n; vs.append(p + (nn * math.cos(a) + b * math.sin(a) * flat) * rad[i])
        for i in range(len(pts) - 1):
            for k in range(n):
                a, b = i * (n + 1) + k, (i + 1) * (n + 1) + k; fs.append((a, a + 1, b + 1, b)); u0, u1 = k / n * uscale, (k + 1) / n * uscale; us.append([(u0, ls[i] * uvs), (u1, ls[i] * uvs), (u1, ls[i + 1] * uvs), (u0, ls[i + 1] * uvs)])
        if cap:
            for i in (0, len(pts) - 1): f = [i * (n + 1) + k for k in range(n)]; f = f[::-1] if i == 0 else f; fs.append(f); us.append([(.5 + .4 * math.cos(2 * pi * k / n), .5 + .4 * math.sin(2 * pi * k / n)) for k in range(n)])
        s.add(vs, fs, us, mat, True, shade)
    def blob(s, c, r, mat, sub=2, amp=.12, freq=1.6, seed=0, shade=1.0, flat_bottom=None, grad=.25, cuts=0):
        import bmesh; bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0); r = V((r, r, r)) if isinstance(r, (int, float)) else V(r); vs, sh = [], []
        rng = random.Random(seed); planes = [(V((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized(), rng.uniform(.6, .88)) for _ in range(cuts)]
        for v in bm.verts:
            p = v.co.copy()
            for d, h in planes:
                e = p.dot(d) - h
                if e > 0: p -= d * e
            p *= 1 + amp * noise.noise(p * freq + V((seed * 3.1, seed * 1.7, 0))); q = V((p.x * r.x, p.y * r.y, p.z * r.z))
            if flat_bottom is not None: q.y = max(q.y, -r.y * flat_bottom)
            vs.append(q + V(c)); sh.append(shade * (1 - grad * .5 + grad * .5 * p.y + .12 * noise.noise(p * 4 + V((seed, 0, 0)))))
        fs = [[v.index for v in f.verts] for f in bm.faces]; us = [[(vs[i].x * 2 + vs[i].y, vs[i].z * 2 + vs[i].y) for i in f] for f in fs]; bm.free(); s.add(vs, fs, us, mat, cuts == 0, sh)
    def leaf(s, base, d, L, W, mat, up=(0, 1, 0), droop=.25, segs=3, shade=1.0, tip=.05, fold=.12):
        """Solid pointed leaf, two sided."""
        base, d, up = V(base), V(d).normalized(), V(up); side = d.cross(up); side = side.normalized() if side.length > .01 else d.orthogonal().normalized(); nrm = side.cross(d).normalized(); vs, fs, sh = [], [], []
        for i in range(segs + 1):
            t = i / segs; w = W * (math.sin(pi * min(t * .85 + .12, 1)) ** .8) * .5 if i < segs else W * tip; c = base + d * L * t - V((0, 1, 0)) * droop * L * t * t
            vs += [c - side * w + nrm * w * fold * 2, c, c + side * w + nrm * w * fold * 2]; q = shade * (.7 + .4 * t); sh += [q, q * .85, q]
            if i:
                o = 3 * i
                for k in (0, 1): fs.append((o - 3 + k, o - 2 + k, o + 1 + k, o + k))
        us = [[(0, 0), (1, 0), (1, 1), (0, 1)]] * len(fs); s.add(vs, fs, us, mat, True, sh); s.add(vs, [f[::-1] for f in fs], us, mat, True, sh)  # own vertices per side, or the normals cancel out
    def plane(s, pts, mat, uvs=.6, two=False, shade=1.0):
        pts = [V(p) for p in pts]; a = (pts[1] - pts[0]).normalized(); n = (pts[1] - pts[0]).cross(pts[-1] - pts[0]).normalized(); b = n.cross(a); u = [((p - pts[0]).dot(a) * uvs, (p - pts[0]).dot(b) * uvs) for p in pts]; i = tuple(range(len(pts)))
        s.add(pts, [i], [u], mat, False, shade)
        if two: s.add(pts, [i[::-1]], [u[::-1]], mat, False, shade)
    def build(s, name):
        me = bpy.data.meshes.new(name); me.from_pydata([(p.x, -p.z, p.y) for p in s.v], [], [f for f in s.f]); ul = me.uv_layers.new(name='UVMap'); k = 0
        # from_pydata drops nothing here, faces keep their order
        for p, u in zip(me.polygons, s.uv):
            for c in u: ul.data[k].uv = c; k += 1
        ca = me.color_attributes.new(name='Col', type='FLOAT_COLOR', domain='POINT')
        for i, c in enumerate(s.c): c = max(0.0, min(1.0, c)); ca.data[i].color = (c, c, c, 1)
        for m in s.mats: me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
        for p, mi, sm in zip(me.polygons, s.m, s.sm): p.material_index = mi; p.use_smooth = sm
        ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob); return ob

def export(path, parts):
    """parts: {node name: (Kit, origin)}; the origin becomes the node's pivot."""
    bpy.ops.wm.read_factory_settings(use_empty=True); tris = 0
    for n, (k, o) in parts.items():
        o = V(o); k.v = [p - o for p in k.v]; ob = k.build(n); ob.location = (o.x, -o.z, o.y); tris += sum(len(f) - 2 for f in k.f)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_animations=False, export_yup=True, export_apply=False)
    print('MODEL', os.path.basename(path), tris, 'tris')
