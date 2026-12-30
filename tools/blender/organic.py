"""Shared toolkit for living things: bodies from blended volumes, rigs, fur, and baked animation. Used by beings.py and people.py.

A Body is a set of rounded volumes tied to bones. They melt into one skin (signed distance field, marching cubes, decimation),
then every vertex gets bone weights, painted colour and baked occlusion from the same volumes.
Characters face -Y in Blender, which becomes +Z in Godot. Bones ending in .L are mirrored to .R.

Vertex data read by shaders/being.gdshader: COLOR.rgb = sqrt(linear colour), COLOR.a = |rest normal x|,
UV = rest position x, y, UV2 = rest position z, |rest normal z|. Fur cards use UV as a normal texture coordinate instead.
Needs: pip install scikit-image scipy fast-simplification (see BPYLIB below for Blender's own Python).
"""
import bpy, sys, os, math
sys.path.insert(0, os.environ.get('BPYLIB', '/opt/bpylib'))
import numpy as np
from mathutils import Vector as V, Matrix, Quaternion, Euler
from skimage.measure import marching_cubes
from scipy.ndimage import map_coordinates
import fast_simplification
pi = math.pi
FPS = 30
_grid = np.random.default_rng(3).random((32, 32, 32))

def vnoise(p, f, seed=0):
    """Smooth noise 0..1 at points p (N,3)."""
    q = (np.asarray(p) * f + seed * 7.31).T
    return map_coordinates(_grid, q, order=1, mode='grid-wrap')
def fbm(p, f, seed=0, o=3): return sum(vnoise(p, f * 2 ** i, seed + i) * .5 ** i for i in range(o)) / sum(.5 ** i for i in range(o))
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t):
    t = np.asarray(t)
    return np.asarray(a) * (1 - t[..., None]) + np.asarray(b) * t[..., None]
def mir(n): return n[:-2] + '.R' if n and n.endswith('.L') else n
def mx(p): return (-p[0], p[1], p[2])

class Rig:
    def __init__(s): s.b = {}; s.order = []
    def bone(s, n, head, tail, parent=None):
        for m, f in ((n, lambda p: tuple(p)), (mir(n), mx)):
            if m in s.b: continue
            s.b[m] = (V(f(head)), V(f(tail)), mir(parent) if m != n else parent); s.order.append(m)
    def chain(s, names, pts, parent=None):
        for i, n in enumerate(names): s.bone(n, pts[i], pts[i + 1], parent); parent = n
    def near(s, n):
        return {n, s.b[n][2]} | {k for k, v in s.b.items() if v[2] == n}
    def make(s):
        bpy.ops.object.armature_add(); a = bpy.context.object; a.name = 'Rig'; bpy.ops.object.mode_set(mode='EDIT'); eb = a.data.edit_bones; eb.remove(eb[0])
        for n in s.order: b = eb.new(n); b.head, b.tail = s.b[n][0], s.b[n][1]; b.roll = 0
        for n in s.order:
            if s.b[n][2]: eb[n].parent = eb[s.b[n][2]]
        bpy.ops.object.mode_set(mode='OBJECT'); s.arm = a
        s.rest = {n: a.data.bones[n].matrix_local.to_quaternion() for n in s.order}
        return a

class Part:
    """Finished geometry of one material."""
    def __init__(s, mat): s.mat = mat; s.v, s.n, s.f, s.c, s.w, s.uv, s.uv2 = [], [], [], [], [], [], []
    def add(s, v, n, f, c, w, uv=None, uv2=None, an=None):
        o = len(s.v); v = np.asarray(v, float); n = np.asarray(n, float); n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        c = np.broadcast_to(np.asarray(c, float), (len(v), 3))
        a = np.abs(n if an is None else an)
        s.v += v.tolist(); s.n += n.tolist(); s.f += [[i + o for i in q] for q in f]; s.w += w if isinstance(w, list) else [w] * len(v)
        s.c += np.column_stack([np.sqrt(np.clip(c, 0, 1)), a[:, 0]]).tolist()
        s.uv += (v[:, :2] if uv is None else np.asarray(uv)).tolist(); s.uv2 += (np.column_stack([v[:, 2], a[:, 2]]) if uv2 is None else np.asarray(uv2)).tolist()

class Hard:
    """Horns, claws, teeth, eyes and other clean shapes."""
    def __init__(s, mat): s.p = Part(mat)
    def tube(s, bone, pts, rad, col, tip=None, sides=7, mirror=True, sq=1.0, ridges=0.0, up=None):
        w = bone if isinstance(bone, dict) else {bone: 1}
        for m in ((0, 1) if mirror else (0,)):
            P = [V(mx(p) if m else p) for p in pts]; vs, ns, cs, fs = [], [], [], []; t = (P[1] - P[0]).normalized(); n = (V(mx(up) if m else up) if up else t.orthogonal()); n = (n - t * n.dot(t)).normalized()
            for i, p in enumerate(P):
                t2 = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized(); n = (t.rotation_difference(t2) @ n).normalized(); t = t2; b = t.cross(n); k = i / (len(P) - 1); r = rad[i] * (1 + ridges * (i % 2))
                for j in range(sides):
                    a = 2 * pi * j / sides; o = n * math.cos(a) + b * math.sin(a) * sq; vs.append(p + o * r); ns.append(o); cs.append(np.asarray(col) * (1 - k) + np.asarray(col if tip is None else tip) * k)
            for i in range(len(P) - 1):
                for j in range(sides): j2 = (j + 1) % sides; fs.append((i * sides + j, i * sides + j2, (i + 1) * sides + j2, (i + 1) * sides + j))
            e = (len(P) - 1) * sides; fs.append(tuple(range(sides))[::-1]); fs.append(tuple(e + j for j in range(sides)))
            s.p.add([list(q) for q in vs], [list(q) for q in ns], fs, np.array(cs), {(mir(k) if m else k): x for k, x in w.items()})
        return s
    def ball(s, bone, c, r, col, mirror=True, seg=10, rot=None, fn=None):
        r = (r, r, r) if np.isscalar(r) else r; R = np.array(Euler(rot).to_matrix()) if rot else np.eye(3); w = bone if isinstance(bone, dict) else {bone: 1}
        vs, ns, fs = [], [], []; h = seg // 2 + 1
        for i in range(h + 1):
            for j in range(seg): a, b = pi * i / h, 2 * pi * j / seg; d = np.array([math.sin(a) * math.cos(b), math.sin(a) * math.sin(b), math.cos(a)]); vs.append(R @ (d * r) + np.array(c)); ns.append(R @ (d / r))
        for i in range(h):
            for j in range(seg): j2 = (j + 1) % seg; fs.append((i * seg + j, (i + 1) * seg + j, (i + 1) * seg + j2, i * seg + j2))
        for m in ((0, 1) if mirror else (0,)):
            vv, nn = np.array(vs), np.array(ns); ff = fs
            if m: vv = vv * (-1, 1, 1); nn = nn * (-1, 1, 1); ff = [f[::-1] for f in fs]
            s.p.add(vv, nn, ff, col if fn is None else fn(vv, nn), {(mir(k) if m else k): x for k, x in w.items()})
        return s
    def box(s, bone, c, size, col, rot=None, mirror=False, taper=1.0):
        R = np.array(Euler(rot).to_matrix()) if rot else np.eye(3); h = np.array(size) / 2; w = bone if isinstance(bone, dict) else {bone: 1}
        for m in ((0, 1) if mirror else (0,)):
            for ax in range(3):
                for sg in (-1, 1):
                    n = np.zeros(3); n[ax] = sg; u, v = np.eye(3)[(ax + 1) % 3], np.eye(3)[(ax + 2) % 3]; q = [n - u - v, n + u - v, n + u + v, n - u + v]
                    q = [x * h * (np.array([taper, taper, 1]) if x[2] > 0 else 1) for x in q]; p = np.array([R @ x + np.array(c) for x in q]); nn = np.tile(R @ n, (4, 1)); f = (0, 1, 2, 3) if sg > 0 else (3, 2, 1, 0)
                    if m: p = p * (-1, 1, 1); nn = nn * (-1, 1, 1); f = f[::-1]
                    s.p.add(p, nn, [f], col, {(mir(k) if m else k): x for k, x in w.items()})
        return s
    def sheet(s, rows, col, w, thick=.0):
        """Grid of points rows[j][i]; used for cloaks and cloth strips. w(p)->weights."""
        J, I = len(rows), len(rows[0]); P = np.array(rows, float); du = np.gradient(P, axis=1); dv = np.gradient(P, axis=0); N = np.cross(du, dv).reshape(-1, 3); q = P.reshape(-1, 3); fs = []
        for j in range(J - 1):
            for i in range(I - 1): a = j * I + i; fs.append((a, a + 1, a + I + 1, a + I))
        c = np.asarray(col(q) if callable(col) else col); s.p.add(q, N, fs, c, [w(x) for x in q]); return s

class Body:
    def __init__(s, rig, mat='being_fur', voxel=.02, tris=6000, k=.05, col=(.3, .25, .2)):
        s.rig, s.mat, s.h, s.tris, s.k, s.col, s.pr = rig, mat, voxel, tris, k, col, []; s.paint = None; s.disp = None; s.wfn = None; s.cardsets = []; s.soft = .22; s.ao = .16
    def cone(s, bone, a, b, ra, rb=None, k=None, col=None, sq=(1, 1, 1), sub=False, mirror=True):
        rb = ra if rb is None else rb
        for n, f in ((bone, tuple), (mir(bone), mx)):
            if f is mx and (not mirror or (n == bone and abs(a[0]) + abs(b[0]) < 1e-6)): continue
            s.pr.append(dict(t=0, b=n, a=np.array(f(a), float), c=np.array(f(b), float), ra=ra, rb=rb, k=s.k if k is None else k, col=col, sq=np.array(sq, float), sub=sub))
        return s
    def path(s, bones, pts, rad, **kw):
        for i in range(len(pts) - 1): s.cone(bones[min(i, len(bones) - 1)] if isinstance(bones, (list, tuple)) else bones, pts[i], pts[i + 1], rad[i], rad[i + 1], **kw)
        return s
    def ball(s, bone, c, r, rot=(0, 0, 0), k=None, col=None, sub=False, mirror=True):
        r = (r, r, r) if np.isscalar(r) else r
        for n, f, m in ((bone, tuple, 1), (mir(bone), mx, -1)):
            if m < 0 and (not mirror or (n == bone and abs(c[0]) < 1e-6)): continue
            R = np.array(Euler((rot[0], rot[1] * m, rot[2] * m)).to_matrix())
            s.pr.append(dict(t=1, b=n, a=np.array(f(c), float), r=np.array(r, float), R=R, k=s.k if k is None else k, col=col, sub=sub))
        return s
    def _d(s, q, P):
        if q['t'] == 0:
            sq = q['sq']; p = (P - q['a']) / sq; ba = (q['c'] - q['a']) / sq; t = np.clip(p @ ba / max(ba @ ba, 1e-9), 0, 1)
            return (np.linalg.norm(p - t[..., None] * ba, axis=-1) - (q['ra'] + (q['rb'] - q['ra']) * t)) * sq.min()
        p = (P - q['a']) @ q['R']; r = q['r']; k0 = np.linalg.norm(p / r, axis=-1); k1 = np.linalg.norm(p / (r * r), axis=-1); return k0 * (k0 - 1) / np.maximum(k1, 1e-6)
    def _bb(s, q):
        if q['t'] == 0: r = max(q['ra'], q['rb']) * q['sq'].max(); return np.minimum(q['a'], q['c']) - r, np.maximum(q['a'], q['c']) + r
        r = q['r'].max(); return q['a'] - r, q['a'] + r
    @staticmethod
    def _join(d, e, k, sub):
        if sub: e = -e; h = np.clip(.5 - .5 * (d - e) / k, 0, 1); return d * (1 - h) + e * h + k * h * (1 - h)
        h = np.clip(.5 + .5 * (d - e) / k, 0, 1); return d * (1 - h) + e * h - k * h * (1 - h)
    def field(s, P):
        d = np.full(P.shape[:-1], 1e3)
        for q in s.pr: d = s._join(d, s._d(q, P), max(q['k'], 1e-4), q['sub'])
        return d - (s.disp(P) if s.disp else 0)
    def mesh(s):
        bb = [s._bb(q) for q in s.pr if not q['sub']]; m = s.h * 3 + s.k * .3; lo = np.min([b[0] for b in bb], 0) - m; hi = np.max([b[1] for b in bb], 0) + m
        n = np.ceil((hi - lo) / s.h).astype(int) + 1; ax = [lo[i] + np.arange(n[i]) * s.h for i in range(3)]; D = np.full(n, 1e3, np.float64)
        for q in s.pr:
            a, b = s._bb(q); g = q['k'] + s.h * 3; i0 = np.clip(((a - g - lo) / s.h).astype(int), 0, n - 1); i1 = np.clip(np.ceil((b + g - lo) / s.h).astype(int) + 1, 1, n); sl = tuple(slice(i0[i], i1[i]) for i in range(3))
            P = np.stack(np.meshgrid(*[ax[i][sl[i]] for i in range(3)], indexing='ij'), -1); D[sl] = s._join(D[sl], s._d(q, P), max(q['k'], 1e-4), q['sub'])
        if s.disp:
            near = np.abs(D) < .15; idx = np.argwhere(near); D[near] -= s.disp(lo + idx * s.h)
        D = np.minimum(D, 10); v, f, _, _ = marching_cubes(D, 0, spacing=(s.h,) * 3); v = v + lo
        if len(f) > s.tris: v, f = fast_simplification.simplify(v.astype(np.float32), f.astype(np.int32), target_count=s.tris, agg=4)
        v = np.asarray(v, float); e = s.h * .7; N = np.stack([s.field(v + np.eye(3)[i] * e) - s.field(v - np.eye(3)[i] * e) for i in range(3)], -1); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); flip = np.einsum('ij,ij->i', fn, N[f].mean(1)) < 0; f = f.copy(); f[flip] = f[flip][:, ::-1]
        return v, N, f
    def dists(s, v): return np.stack([s._d(q, v) for q in s.pr if not q['sub']], 1)
    def weights(s, v, d):
        if s.wfn: return [s.wfn(p) for p in v]
        pr = [q for q in s.pr if not q['sub']]; names = [n for n in dict.fromkeys(q['b'] for q in pr) if n]; B = np.stack([np.min(d[:, [i for i, q in enumerate(pr) if q['b'] == n]], 1) for n in names], 1); out = []
        near = {n: s.rig.near(n) for n in names}; scale = s.soft * np.array([np.mean([(q['ra'] + q['rb']) / 2 if q['t'] == 0 else q['r'].mean() for q in pr if q['b'] == n]) for n in names])
        for row in B:
            i = int(row.argmin()); ok = near[names[i]]; w = {n: math.exp(-(row[j] - row[i]) / max(scale[i], .004)) for j, n in enumerate(names) if n in ok}; top = sorted(w.items(), key=lambda x: -x[1])[:4]; t = sum(x for _, x in top); out.append({a: x / t for a, x in top if x / t > .02})
        return out
    def colour(s, v, N, d):
        pr = [q for q in s.pr if not q['sub']]; w = np.exp(-(d - d.min(1, keepdims=True)) / (s.k * .45 + 1e-4)); c = w @ np.array([q['col'] if q['col'] is not None else s.col for q in pr]) / w.sum(1, keepdims=True)
        o = np.ones(len(v))
        for h, g in ((.25, .5), (1.0, .5)): o -= g * np.clip(1 - s.field(v + N * s.ao * h) / (s.ao * h), 0, 1)
        if s.paint: c = s.paint(v, N, c)
        return c * (.32 + .68 * np.clip(o, 0, 1) ** 1.2)[:, None]
    def fur(s, count, length, width=.4, flow=None, where=None, lift=.45, mat='being_card', seed=1, tint=1.0, bend=.35):
        s.cardsets.append((count, length, width, flow or (lambda p, n: np.array([0, 1, -.45])), where, lift, mat, seed, tint, bend)); return s
    def build(s):
        v, N, f = s.mesh(); d = s.dists(v); w = s.weights(v, d); c = s.colour(v, N, d); out = [Part(s.mat)]; out[0].add(v, N, f.tolist(), c, w)
        for count, length, width, flow, where, lift, mat, seed, tint, bend in s.cardsets:
            r = np.random.default_rng(seed); T = v[f]; ar = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1); cen = T.mean(1)
            if where is not None: ar = ar * np.clip(where(cen, N[f].mean(1)), 0, None)
            p = Part(mat); pick = r.choice(len(f), count, p=ar / ar.sum())
            for t in pick:
                b = r.dirichlet((1, 1, 1)); q = b @ v[f[t]]; n = b @ N[f[t]]; n /= np.linalg.norm(n); i = f[t][b.argmax()]; fl = np.asarray(flow(q, n), float); fl = fl - n * (fl @ n); fl /= max(np.linalg.norm(fl), 1e-6)
                fl = fl + np.cross(n, fl) * r.normal(0, .22); dr = fl * (1 - lift) + n * lift; dr /= np.linalg.norm(dr); L = (length(q) if callable(length) else length) * r.uniform(.7, 1.25)
                if L < .004: continue
                side = np.cross(dr, n); side /= np.linalg.norm(side); W = L * width * r.uniform(.8, 1.2); u0 = r.integers(4) / 4; q = q - n * .004 - dr * L * .06; rows = [(0, q), (.5, q + dr * L * .52), (1, q + dr * L - n * L * bend * .6 + np.array([0, 0, -L * bend * .5]))]
                vs = np.array([x for k, pt in rows for x in (pt - side * W * .5, pt + side * W * .5)]); u = r.integers(2); uv = [(u0 + (.245 if (j ^ u) else .005), k) for k, _ in rows for j in (0, 1)]; g = r.uniform(.85, 1.15) * tint; cc = np.array([c[i] * g * (.7 + .5 * k) for k, _ in rows for j in (0, 1)]); nn = n * .8 + dr * .2
                p.add(vs, np.tile(nn, (6, 1)), [(0, 1, 3, 2), (2, 3, 5, 4)], cc, w[i], uv, np.zeros((6, 2)))
            out.append(p)
        return out

def assemble(rig, name, parts):
    """Merges parts into one skinned object."""
    flat = []
    for p in parts: flat += p.build() if isinstance(p, Body) else [p.p if isinstance(p, Hard) else p]
    by = {}
    for p in flat:
        if p.mat not in by: by[p.mat] = Part(p.mat)
        q = by[p.mat]; o = len(q.v); q.v += p.v; q.n += p.n; q.f += [[i + o for i in f] for f in p.f]; q.c += p.c; q.w += p.w; q.uv += p.uv; q.uv2 += p.uv2
    v, n, f, c, w, uv, uv2, mi = [], [], [], [], [], [], [], []; me = bpy.data.meshes.new(name)
    for k, p in enumerate(by.values()): o = len(v); v += p.v; n += p.n; f += [[i + o for i in q] for q in p.f]; c += p.c; w += p.w; uv += p.uv; uv2 += p.uv2; mi += [k] * len(p.f); me.materials.append(bpy.data.materials.get(p.mat) or bpy.data.materials.new(p.mat))
    # Faces that Blender calls invalid would be dropped during export and shift every normal after them.
    seen = set(); keep = []
    for i, q in enumerate(f):
        k = frozenset(q)
        if len(k) == len(q) and k not in seen: seen.add(k); keep.append(i)
    f = [f[i] for i in keep]; mi = [mi[i] for i in keep]
    me.from_pydata(v, [], f); assert not me.validate(), name
    li = np.zeros(len(me.loops), int); me.loops.foreach_get('vertex_index', li)
    for nm, u in (('UVMap', uv), ('Rest', uv2)): me.uv_layers.new(name=nm).data.foreach_set('uv', np.array(u)[li].ravel())
    ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', np.array(c).ravel()); me.color_attributes.render_color_index = 0; me.color_attributes.active_color = ca
    me.polygons.foreach_set('material_index', mi); me.polygons.foreach_set('use_smooth', [True] * len(mi)); me.use_auto_smooth = True; me.normals_split_custom_set_from_vertices(n)
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob); g = {}
    for i, q in enumerate(w):
        top = sorted(q.items(), key=lambda e: -e[1])[:4]; tot = sum(e for _, e in top)
        for b, x in ((b, x / tot) for b, x in top): g.setdefault(b, {}).setdefault(round(x, 3), []).append(i)
    for b, m in g.items():
        vg = ob.vertex_groups.new(name=b)
        for x, ids in m.items(): vg.add(ids, x, 'REPLACE')
    ob.parent = rig.arm; ob.modifiers.new('Armature', 'ARMATURE').object = rig.arm
    print('MODEL', name, sum(len(q) - 2 for q in f), 'tris', [p for p in by]); return ob

# ------------------------------------------------------------------ animation
class Pose:
    """Rotations are model-space Euler angles relative to the parent bone. G() gives the total motion of a bone."""
    def __init__(s, rig): s.r = rig; s.q = {}; s.t = {}
    def rot(s, b, x=0, y=0, z=0): s.q[b] = Euler((x, y, z)).to_quaternion(); return s
    def add(s, b, x=0, y=0, z=0): s.q[b] = Euler((x, y, z)).to_quaternion() @ s.q.get(b, Quaternion()); return s
    def move(s, b, x=0, y=0, z=0): s.t[b] = V((x, y, z)); return s
    def G(s, b):
        if b is None: return Matrix.Identity(4)
        h, _, p = s.r.b[b]; return s.G(p) @ Matrix.Translation(h + s.t.get(b, V())) @ s.q.get(b, Quaternion()).to_matrix().to_4x4() @ Matrix.Translation(-h)
    def at(s, b): return s.G(b) @ s.r.b[b][0]
    def ik(s, a, b, end, target, pole, turn=None):
        """Bends a and b so that `end` lands on target. pole is the direction the joint points to. turn: total rotation of `end`."""
        R = s.r.b; Gp = s.G(R[a][2]); A = Gp @ R[a][0]; ra, rb, re = R[a][0], R[b][0], R[end][0]; l1, l2 = (rb - ra).length, (re - rb).length; T = V(target) - A; L = max(abs(l1 - l2) * 1.02 + 1e-4, min(T.length, (l1 + l2) * .9995)); d = T.normalized()
        pole = V(pole); pp = (pole - d * pole.dot(d)).normalized(); ca = max(-1, min(1, (l1 * l1 + L * L - l2 * l2) / (2 * l1 * L))); K = A + d * l1 * ca + pp * l1 * math.sqrt(max(0, 1 - ca * ca)); E = A + d * L
        def fr(d, p): d = d.normalized(); h = d.cross(p).normalized(); return Matrix((d, h, d.cross(h))).transposed()
        rp = rb - (ra + re) / 2; rp = rp if rp.length > .02 * (l1 + l2) else pole
        rp = (rp.normalized() * .5 + pole.normalized()).normalized() if rp.dot(pole) > 0 else pole
        Ga = (fr(K - A, pp) @ fr(rb - ra, rp).inverted()).to_quaternion(); Gb = (fr(E - K, pp) @ fr(re - rb, rp).inverted()).to_quaternion(); gp = Gp.to_quaternion(); s.q[a] = gp.inverted() @ Ga; s.q[b] = Ga.inverted() @ Gb
        if turn is not None: s.q[end] = Gb.inverted() @ (turn if isinstance(turn, Quaternion) else Euler(turn).to_quaternion())
        return s

def curve(keys, t):
    """keys: [(time, {name: value})]; smooth interpolation, missing names hold their last value."""
    names = {n for _, d in keys for n in d}; out = {}
    for n in names:
        ks = [(k, d[n]) for k, d in keys if n in d]
        if t <= ks[0][0]: out[n] = ks[0][1]; continue
        out[n] = ks[-1][1]
        for (a, x), (b, y) in zip(ks, ks[1:]):
            if a <= t <= b:
                u = (t - a) / max(b - a, 1e-6); u = u * u * (3 - 2 * u)
                out[n] = tuple(p + (q - p) * u for p, q in zip(x, y)) if isinstance(x, tuple) else x + (y - x) * u; break
    return out

def bake(rig, name, length, fn, skip=()):
    """fn(pose, u) fills the pose at u = 0..1. Creates one action."""
    n = max(2, round(length * FPS)); act = bpy.data.actions.new(name); act.use_fake_user = True; data = {b: ([], []) for b in rig.order if b not in skip}; last = {}
    for i in range(n + 1):
        P = Pose(rig); fn(P, i / n)
        for b in data:
            q = P.q.get(b, Quaternion()); r = rig.rest[b]; k = r.inverted() @ q @ r
            if b in last and k.dot(last[b]) < 0: k.negate()
            last[b] = k.copy(); data[b][0].append(k); data[b][1].append(r.inverted() @ P.t.get(b, V()))
    fr = np.arange(n + 1, dtype=float) + 1
    for b, (Q, T) in data.items():
        for path, arr, m in (('rotation_quaternion', np.array([list(q) for q in Q]), 4), ('location', np.array([list(t) for t in T]), 3)):
            if path == 'location' and b not in ('root', 'hips') and np.abs(arr).max() < 1e-5: continue
            for a in range(m):
                fc = act.fcurves.new(f'pose.bones["{b}"].{path}', index=a); fc.keyframe_points.add(n + 1); fc.keyframe_points.foreach_set('co', np.column_stack([fr, arr[:, a]]).ravel()); fc.keyframe_points.foreach_set('interpolation', [1] * (n + 1)); fc.update()
    rig.arm.animation_data_create(); tr = rig.arm.animation_data.nla_tracks.new(); tr.name = name; tr.strips.new(name, 1, act)
    return act

def clear(): bpy.ops.wm.read_factory_settings(use_empty=True); bpy.context.scene.render.fps = FPS
def export(path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    for pb in [p for o in bpy.data.objects if o.type == 'ARMATURE' for p in o.pose.bones]: pb.rotation_mode = 'QUATERNION'
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_yup=True, export_skins=True, export_animations=True, export_animation_mode='NLA_TRACKS', export_force_sampling=False, export_optimize_animation_size=True, export_colors=True, export_attributes=False, export_normals=True, export_tangents=False)
    print('SAVED', path, os.path.getsize(path) // 1024, 'KB')
