"""Settlement buildings with real openings and furnished interiors.
  blender -b --factory-startup -P tools/blender/buildings.py -- assets/models [names]
Doors, furniture and lights are sockets (see kit.py), so they stay separate, movable objects in the game.
"""
import os, sys, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

SIDE = {'f': (V((1, 0, 0)), V((0, -1, 0))), 'r': (V((0, 1, 0)), V((1, 0, 0))), 'b': (V((-1, 0, 0)), V((0, 1, 0))), 'l': (V((0, -1, 0)), V((-1, 0, 0)))}

class Building:
    """Box of walls W x D (outside, centred on c), floor at F. Openings are (side, u, sill, width, height, kind); u runs along the wall."""
    def __init__(s, g, W, D, F=.3, t=.24, c=(0, 0), out='limewash', inn='limewash_in', uv=.4):
        s.g, s.W, s.D, s.F, s.t, s.c, s.out, s.inn, s.uv = g, W, D, F, t, V((c[0], c[1], 0)), out, inn, uv; s.open = []
    def at(s, side, u, z, out=0.0):
        d, n = SIDE[side]; return s.c + n * ((s.D if side in 'fb' else s.W) / 2 + out) + d * u + Z * z
    def length(s, side): return s.W if side in 'fb' else s.D
    def yaw(s, side): return {'f': 0, 'r': pi / 2, 'b': pi, 'l': -pi / 2}[side]
    def base(s, h=None, mat='masonry', grow=.12, floor='floorboards'):
        h = h or s.F; g = s.g
        for sd in 'frbl': L = s.length(sd) / 2 + grow; stones(g, s.at(sd, -L, -.5, grow - .2), s.at(sd, L, -.5, grow - .2), (h if sd != 'f' else s.F) + .5 - .02, .42, mat)
        W, D = s.W - s.t, s.D - s.t; n = max(4, int(D / .22)); g.box(s.c + Z * (s.F - .1), (W, D, .12), 'planks_dark')
        if floor == 'floorboards': boards(g, s.c + Z * (s.F - .02), (W, D, .04), n, floor, 'y', .008, .003)
        else: g.quad([s.c + V((-W / 2, -D / 2, s.F)), s.c + V((W / 2, -D / 2, s.F)), s.c + V((W / 2, D / 2, s.F)), s.c + V((-W / 2, D / 2, s.F))], floor, .5)
    def walls(s, z0, H, opens=(), out=None, inn=None, sides='frbl'):
        out, inn, g, t = out or s.out, inn or s.inn, s.g, s.t; s.open += [(o[0], o[1], z0 + o[2]) + tuple(o[3:]) for o in opens]
        for sd in sides:
            d, n = SIDE[sd]; L = s.length(sd); ho = [(o[1] - o[3] / 2, o[1] + o[3] / 2, o[2], o[2] + o[4]) for o in opens if o[0] == sd]
            us = sorted({-L / 2, L / 2} | {round(x, 4) for h in ho for x in h[:2]}); zs = sorted({0.0, H} | {round(min(max(x, 0), H), 4) for h in ho for x in h[2:]})
            for a, b in zip(us, us[1:]):
                for lo, hi in zip(zs, zs[1:]):
                    m, k = (a + b) / 2, (lo + hi) / 2
                    if any(h[0] < m < h[1] and h[2] < k < h[3] for h in ho): continue
                    for off, mt, fl in ((0, out, False), (-t, inn, True)):
                        a2, b2 = (max(a, -L / 2 + t), min(b, L / 2 - t)) if fl else (a, b); p = [s.at(sd, x, z0 + z, off) for x, z in ((a2, lo), (b2, lo), (b2, hi), (a2, hi))]; q = [(x * s.uv + .13 * ord(sd), (z0 + z) * s.uv) for x, z in ((a2, lo), (b2, lo), (b2, hi), (a2, hi))]
                        g.add(p, [(3, 2, 1, 0) if fl else (0, 1, 2, 3)], [q[::-1] if fl else q], mt, False)
            for h in ho:   # reveals
                for (u0, z_0), (u1, z_1) in (((h[0], h[3]), (h[0], h[2])), ((h[1], h[2]), (h[1], h[3])), ((h[0], h[2]), (h[1], h[2])), ((h[1], h[3]), (h[0], h[3]))):
                    p = [s.at(sd, u0, z0 + z_0), s.at(sd, u1, z0 + z_1), s.at(sd, u1, z0 + z_1, -t), s.at(sd, u0, z0 + z_0, -t)]; g.add(p, [(0, 1, 2, 3)], [[(0, 0), (.5, 0), (.5, .1), (0, .1)]], inn, False)
        # wall tops
    def gables(s, zt, rise, axis='x', out=None, inn=None, holes=()):
        """Triangles that close the roof ends; axis is the ridge direction."""
        for sd in ('l', 'r') if axis == 'x' else ('f', 'b'):
            L = s.length(sd); o, i = out or s.out, inn or 'planks'
            for off, mt, fl in ((0, o, False), (-s.t, i, True)):
                P = [(-L / 2, 0), (L / 2, 0), (0, rise)]; p = [s.at(sd, u, zt + z, off) for u, z in P]; q = [(u * s.uv, z * s.uv) for u, z in P]
                if mt.startswith(('planks', 'wood')): q = [(b, a) for a, b in q] if False else q
                s.g.add(p[::-1] if fl else p, [(0, 1, 2)], [q[::-1] if fl else q], mt, False)
    def frame(s, z0, H, step=1.25, mat='planks_dark', th=.16, brace=True, mid=True, sides='frbl', jut=.03):
        """Exposed timber: corner posts, studs, rails and braces that respect the openings."""
        g = s.g
        for sd in sides:
            L = s.length(sd); op = [o for o in s.open if o[0] == sd and o[2] < z0 + H and o[2] + o[4] > z0]; busy = lambda u, m=.12: any(abs(u - o[1]) < o[3] / 2 + m for o in op); rail = lambda z: [(a, b) for a, b in _gaps(-L / 2, L / 2, [(o[1] - o[3] / 2, o[1] + o[3] / 2) for o in op if o[2] - .05 < z < o[2] + o[4] + .05])]
            for z in [z0 + th / 2, z0 + H - th / 2] + ([z0 + H * .5] if mid else []):
                for a, b in rail(z):
                    if b - a > .25: g.box(s.at(sd, (a + b) / 2, z, jut), (b - a, .12, th * (.85 if z == z0 + H * .5 else 1)), mat, rz(s.yaw(sd)), .5)
            for u in (-L / 2 + th / 2, L / 2 - th / 2): g.box(s.at(sd, u, z0 + H / 2, jut), (th * 1.15, .13, H), mat, rz(s.yaw(sd)), .5)
            n = max(2, round(L / step)); us = [-L / 2 + L * i / n for i in range(1, n)]
            for u in us:
                if not busy(u): g.box(s.at(sd, u, z0 + H / 2, jut), (th * .8, .11, H), mat, rz(s.yaw(sd)), .5)
            if brace:
                for a, b, k in ((-L / 2 + th, -L / 2 + L / n, 1), (L / 2 - L / n, L / 2 - th, -1)):
                    if not any(o[1] - o[3] / 2 < b and o[1] + o[3] / 2 > a for o in op): lo, hi = (a, b) if k > 0 else (b, a); beam(g, s.at(sd, lo, z0 + H * .5, jut), s.at(sd, hi, z0 + H - th, jut), .1, mat)
    def fit(s, trim='planks_dark', shutters='wood_green', door='door_a'):
        """Frames, glass, shutters, sills, steps and door sockets for every opening made so far."""
        g = s.g
        for sd, u, z, w, h, kind in s.open:
            R = rz(s.yaw(sd)); d, n = SIDE[sd]
            for k in (-1, 1): g.box(s.at(sd, u + k * (w / 2 + .05), z + h / 2, -s.t / 2 + .06), (.13, s.t + .16, h + .1), trim, R, .5)
            g.box(s.at(sd, u, z + h + .07, -s.t / 2 + .06), (w + .34, s.t + .18, .15), trim, R, .5)
            if kind == 'open': continue
            if kind == 'window':
                g.box(s.at(sd, u, z - .05, .04), (w + .34, .34, .08), trim, R, .5); c = s.at(sd, u, z + h / 2, -s.t * .45); g.box(c, (w, .015, h), 'glass', R)
                nx, nz = max(2, round(w / .32)), max(2, round(h / .36))
                for i in range(1, nx): g.box(s.at(sd, u - w / 2 + w * i / nx, z + h / 2, -s.t * .45), (.035, .05, h), trim, R, .5)
                for i in range(1, nz): g.box(s.at(sd, u, z + h * i / nz, -s.t * .45), (w, .05, .035), trim, R, .5)
                if shutters:
                    for k in (-1, 1):
                        a = k * rnd(.1, .5); q = R @ rz(a); hinge = s.at(sd, u + k * (w / 2 + .1), z + h / 2, .1); c = hinge + q @ V((k * w * .26, 0, 0)); boards(g, c, (w * .5, .035, h + .06), 3, shutters, 'x', .006, .002, q)
                        for j in (-1, 1): g.box(c + V((0, 0, j * h * .32)) + q @ V((0, -.025, 0)), (w * .46, .025, .07), trim, q, .5)
            else:
                g.box(s.at(sd, u, z - .015, -s.t / 2 + .1), (w, s.t + .3, .05), trim, R, .5); st = s.at(sd, u, 0, 0); m = max(1, round(z / .17)); out = .34 * m + .25
                for i in range(m): hh = z - .02 - i * z / m; g.box(st + n * (.2 + .34 * (i + .5)) + Z * (hh / 2 - .15), (w + .7, .36, hh + .3), 'masonry', R, .5)
                ramp(st + n * (.56 + (z + .25) * 2.1) - Z * .24, st + n * .56 + Z * (z + .012), w + .5); ramp(st + n * .56 + Z * (z + .012), st - n * .1 + Z * (z + .012), w + .1); socket(kind if kind != 'door' else door, s.at(sd, u - w / 2, z + .02, -s.t * .4), s.yaw(sd), (1, 1, 1))
                if kind == 'door_barn': SOCKETS.append((kind, s.at(sd, u + w / 2, z + .02, -s.t * .4), s.yaw(sd), V((-1, 1, 1))))
    def ceiling(s, z, mat='planks', gap=.9, hole=None):
        """Boards on joists; hole = (x0, x1, y0, y1) leaves a stairwell."""
        g = s.g; W, D = s.W - s.t * 2, s.D - s.t * 2; n = max(2, round(W / gap))
        for i in range(n + 1):
            x = -W / 2 + W * i / n
            for a, b in _gaps(-D / 2, D / 2, [(hole[2], hole[3])] if hole and hole[0] - .1 < x < hole[1] + .1 else []): g.box(s.c + V((x, (a + b) / 2, z - .1)), (.14, b - a, .18), 'planks_dark', None, .5)
        rects = [(-W / 2, W / 2, -D / 2, D / 2)] if not hole else [(-W / 2, W / 2, -D / 2, hole[2]), (-W / 2, W / 2, hole[3], D / 2), (-W / 2, hole[0], hole[2], hole[3]), (hole[1], W / 2, hole[2], hole[3])]
        for a, b, c, d in rects:
            if b - a > .05 and d - c > .05: boards(g, s.c + V(((a + b) / 2, (c + d) / 2, z + .02)), (b - a, d - c, .045), max(1, int((d - c) / .24)), mat, 'y', .006, .002)
    def room(s, z0, H, inset=None):
        i = s.t if inset is None else inset; socket('room', s.c + Z * (z0 + H / 2), 0, (s.W - i * 2 + .1, s.D - i * 2 + .1, H))

def _gaps(a, b, cuts):
    out, x = [], a
    for lo, hi in sorted(cuts):
        if lo > x: out.append((x, min(lo, b)))
        x = max(x, hi)
    if x < b: out.append((x, b))
    return out

# ------------------------------------------------------------------ roofs
def gable_roof(g, W, D, zt, rise, ov=.5, mat='shingle', axis='x', c=(0, 0), sag=.07, end=.4, thick=.12, uv=.4, course=.36, under='planks', holes=None, rafters=True):
    """Two pitched sides built from overlapping courses with a slightly sagging ridge. holes(u, v) -> True leaves a gap (ruins)."""
    R = rz(0) if axis == 'x' else rz(pi / 2); c = V((c[0], c[1], 0)); L, S = (W, D) if axis == 'x' else (D, W); X = L / 2 + end; run_ = S / 2; k = rise / run_; T = lambda x, y, z: c + R @ V((x, y, z)); thatch = mat in ('thatch', 'straw'); 
    if thatch: thick, course = .34, .55
    sg = lambda x, v: -sag * (1 - (x / X) ** 2) * (1 - v * .7); sl = math.hypot(run_ + ov, (run_ + ov) * k); n = max(3, round(sl / course)); m = max(4, round(2 * X / 1.1))
    for sy in (-1, 1):
        P = lambda x, v, h: T(x, sy * (run_ + ov) * v, zt + rise - (run_ + ov) * k * v + sg(x, v) + h)   # v: 0 ridge .. 1 eave
        for r in range(n):
            v0, v1 = r / n, (r + 1) / n; lip = .05 if not thatch else .10; j = [rnd(-.012, .012) for _ in range(m + 1)]
            for i in range(m):
                x0, x1 = -X + 2 * X * i / m, -X + 2 * X * (i + 1) / m
                if holes and holes((x0 + x1) / 2 / X, (v0 + v1) / 2 * sy): continue
                a, b, e, d = P(x0, v1 + j[i], thick + lip), P(x1, v1 + j[i + 1], thick + lip), P(x1, v0, thick), P(x0, v0, thick); u = [(x0 * uv, -v1 * sl * uv), (x1 * uv, -v1 * sl * uv), (x1 * uv, -v0 * sl * uv), (x0 * uv, -v0 * sl * uv)]; o = r * .37
                q = [a, b, e, d] if sy < 0 else [b, a, d, e]; w = [(p + o, t) for p, t in (u if sy < 0 else [u[1], u[0], u[3], u[2]])]; g.add(q, [(0, 1, 2, 3)], [w], mat, thatch)
                lo = [P(x0, v1 + j[i], thick - .02 if r < n - 1 else 0), P(x1, v1 + j[i + 1], thick - .02 if r < n - 1 else 0)]; q = [lo[0], lo[1], b, a] if sy < 0 else [lo[1], lo[0], a, b]; g.add(q, [(0, 1, 2, 3)], [[(x0 * uv, 0), (x1 * uv, 0), (x1 * uv, .06), (x0 * uv, .06)]], mat, False)
                und = [P(x0, v0, 0), P(x1, v0, 0), P(x1, v1, 0), P(x0, v1, 0)]; und = und if sy < 0 else [und[1], und[0], und[3], und[2]]; g.add(und, [(0, 1, 2, 3)], [[(0, 0), (0, .8), (.25, .8), (.25, 0)]], under, False)
        for x in (-X, X):   # edges of the roof slab and barge boards
            q = [P(x, 0, 0), P(x, 1, 0), P(x, 1, thick), P(x, 0, thick + .02)]; q = q if (sy < 0) == (x < 0) else q[::-1]; g.add(q, [(0, 1, 2, 3)], [[(0, 0), (1, 0), (1, .05), (0, .05)]], mat, False)
            if not holes: a, b = P(x * .995, 0, .02), P(x * .995, 1, .02); beam(g, a, b, .07, 'planks_dark', .2)
        if rafters:
            q = max(2, round(L / .95))
            for i in range(q + 1): x = -L / 2 + .12 + (L - .24) * i / q; beam(g, P(x, .02, -.08), P(x, (run_ + ov * .85) / (run_ + ov), -.08), .1, 'planks_dark')
    if not holes:
        if thatch:
            for i in range(m): x0, x1 = -X + 2 * X * i / m, -X + 2 * X * (i + 1) / m; pt = lambda x, y, h: T(x, y, zt + rise + sg(x, 0) + h); prof = [(-.62, -.62 * k + .39), (-.3, -.3 * k + .50), (0, .56), (.3, -.3 * k + .50), (.62, -.62 * k + .39)]; [g.add([pt(x0, a[0], a[1]), pt(x1, a[0], a[1]), pt(x1, b[0], b[1]), pt(x0, b[0], b[1])], [(0, 1, 2, 3)], [[(x0 * uv, 0), (x1 * uv, 0), (x1 * uv, .15), (x0 * uv, .15)]], 'straw', True) for a, b in zip(prof, prof[1:])]
            for i in range(int(L / .5)): x = -L / 2 + .25 + i * .5; [beam(g, T(x, s * .1, zt + rise + .57), T(x + .2, s * .6, zt + rise - .6 * k + .46), .035, 'planks') for s in (-1, 1)]
        else:
            for i in range(m): x0, x1 = -X + 2 * X * i / m, -X + 2 * X * (i + 1) / m; beam(g, T(x0, 0, zt + rise + thick + sg(x0, 0) + .03), T(x1, 0, zt + rise + thick + sg(x1, 0) + .03), .13, 'planks_dark', .22)
        beam(g, T(-X - .1, 0, zt + rise - .12), T(X + .1, 0, zt + rise - .12), .18, 'planks_dark')

def hip_cone(g, r, z, h, n=8, mat='slate', c=(0, 0), ov=.45):
    """Pointed roof for round and polygonal towers."""
    c = V((c[0], c[1], 0)); rows = 9; R = r + ov
    for j in range(rows):
        t0, t1 = j / rows, (j + 1) / rows; f = lambda t: R * (1 - t) ** 1.12; zz = lambda t: z - ov * .5 + (h + ov * .5) * t
        for i in range(n):
            a, b = 2 * pi * i / n, 2 * pi * (i + 1) / n; P = lambda an, t, o=0: c + V((math.cos(an) * (f(t) + o), math.sin(an) * (f(t) + o), zz(t))); w = 2 * pi * R / n
            g.add([P(a, t0, .05), P(b, t0, .05), P(b, t1), P(a, t1)], [(0, 1, 2, 3)], [[(i * .5, t0 * h * .4), (i * .5 + w * .4 * (1 - t0), t0 * h * .4), (i * .5 + w * .4 * (1 - t1), t1 * h * .4), (i * .5, t1 * h * .4)]], mat, False)
            g.add([P(a, t0, -.02), P(b, t0, -.02), P(b, t0, .05), P(a, t0, .05)], [(0, 1, 2, 3)], [[(0, 0), (.5, 0), (.5, .05), (0, .05)]], mat, False)
    g.add([c + V((math.cos(2 * pi * i / n) * R, math.sin(2 * pi * i / n) * R, z - ov * .5)) for i in range(n)], [tuple(range(n))[::-1]], [[(math.cos(i), math.sin(i)) for i in range(n)]], 'planks', False); beam(g, c + Z * (z + h - .3), c + Z * (z + h + .7), .09, 'iron')

# ------------------------------------------------------------------ built-in parts
def chimney(g, p, top, w=.95, d=.75, mat='masonry', yaw=0):
    p = V(p); z = p.z - .5; R = rz(yaw)
    while z < top: h = rnd(.3, .4); k = 1 if z < top * .45 else .82; g.box((p.x, p.y, z + h / 2), (w * k * rnd(.97, 1.03), d * k * rnd(.97, 1.03), h - .01), mat, R, .5); z += h
    g.box((p.x, p.y, top + .05), (w * .98, d * .98, .12), mat, R, .5)
    for i in range(2): g.tube([V((p.x + (i - .5) * .34, p.y, top + .1)), V((p.x + (i - .5) * .34, p.y, top + .5))], [.13, .11], 'clay', 9, 1)
    socket('smoke', (p.x, p.y, top + .6))
def hearth(g, p, yaw, w=1.7, H=2.6, fire=True):
    """Open fireplace with its back at p, facing -Y before yaw."""
    p = V(p); R = rz(yaw); q = lambda x, y, z: p + R @ V((x, y, z)); b = lambda x, y, z, sx, sy, sz, m='masonry': g.box(q(x, y, z), (sx, sy, sz), m, R, .5)
    for s in (-1, 1):
        for i in range(4): b(s * (w / 2 - .14), -.32, .16 + i * .31, .3 * rnd(.95, 1.05), .62, .3)
    b(0, -.32, 1.34, w + .12, .72, .24); beam(g, q(-w / 2 - .1, -.62, 1.5), q(w / 2 + .1, -.62, 1.5), .16, 'planks_dark', .24); z = 1.62
    while z < H: k = 1 - .5 * (z - 1.6) / max(H - 1.6, .1); b(0, -.26, z + .15, w * k, .5 * k + .1, .29); z += .3
    b(0, -.04, .6, w - .5, .08, 1.2, 'soot'); b(0, -.42, .03, w + .1, .95, .06, 'soot')
    for i in range(4): a = rnd(-.4, .4); g.tube([q(-.32, -.3 + .08 * i, .12 + .07 * (i % 2)), q(.32, -.3 + .08 * i + a * .3, .13 + .07 * (i % 2))], [.055, .05], 'charcoal', 6, 1, True)
    b(0, -.28, .07, .6, .34, .05, 'embers')
    if fire: socket('fire', q(0, -.3, .15), yaw)
def stair(g, a, b, w, n=None, mat='planks', rail=True):
    a, b = V(a), V(b); n = n or max(3, round((b.z - a.z) / .19)); f = (b - a); f.z = 0; run_ = f.length / n; f.normalize(); yaw = math.atan2(f.y, f.x); s = f.cross(Z)
    for i in range(n): g.box(a + f * run_ * (i + .5) + Z * ((b.z - a.z) * (i + 1) / n - .03), (run_ + .05, w, .06), mat, rz(yaw), .6)
    for k in (-1, 1): beam(g, a + s * k * w / 2 - Z * .05, b + s * k * w / 2 - Z * .12, .08, 'planks_dark', .26)
    if rail:
        beam(g, a + s * w / 2 + Z * .95, b + s * w / 2 + Z * .95, .07, 'planks_dark')
        for i in range(0, n + 1, 3): p = a.lerp(b, i / n) + s * w / 2; beam(g, p, p + Z * .95, .06, 'planks_dark')
    ramp(a - f * run_ * 1.4, b - f * run_ + Z * .02, w); ramp(b - f * run_ + Z * .02, b + f * .06 + Z * .02, w)   # through the step noses
def awning(g, x0, x1, y, z, drop, depth, mat='shingle', posts=3):
    gsl = [(x0, y - depth, z - drop), (x1, y - depth, z - drop), (x1, y, z), (x0, y, z)]; g.quad(gsl, mat, .4, .1)
    for i in range(posts): x = x0 + .15 + (x1 - x0 - .3) * i / (posts - 1); beam(g, (x, y - depth + .15, 0), (x, y - depth + .15, z - drop - .02), .17, 'planks_dark'); beam(g, (x, y - depth + .15, z - drop - .7), (x, y - depth + .75, z - drop + .05), .09, 'planks_dark')
    beam(g, (x0, y - depth + .15, z - drop - .06), (x1, y - depth + .15, z - drop - .06), .15, 'planks_dark')
def sign(g, p, prop, yaw=0):
    p = V(p); beam(g, p, p + V((0, -1.1, 0)), .08, 'iron'); g.box(p + V((0, -.65, -.45)), (.06, .8, .6), 'planks_dark', None, .8)
    for s in (-1, 1): g.tube([p + V((0, -.65 + s * .3, 0)), p + V((0, -.65 + s * .3, -.16))], [.012] * 2, 'iron', 4)
    if prop == 'mug': [lathe(g, p + V((s * .05, -.65, -.62)), [(.13, 0), (.14, .28)], 'brass', 10) for s in (-1, 1)]
    if prop == 'anvil': g.box(p + V((0, -.65, -.36)), (.1, .5, .12), 'steel'); g.box(p + V((0, -.65, -.52)), (.1, .22, .24), 'steel')
    if prop == 'flask': [lathe(g, p + V((s * .05, -.65, -.65)), [(.02, 0), (.15, .05), (.13, .18), (.04, .28), (.04, .38)], 'bottle_green', 10) for s in (-1, 1)]
    if prop == 'saw': g.box(p + V((0, -.65, -.45)), (.09, .6, .13), 'steel', Matrix.Rotation(.4, 3, 'X'))

# ------------------------------------------------------------------ the houses
DW, DH = 1.16, 2.14
def cottage(roof='thatch', wall='limewash', shut='wood_green', W=6.8, D=5.4, seed=0):
    g = Geo(); b = Building(g, W, D, .3, .26, out=wall); b.base(); H = 2.5; y = -D / 2; rise = D * .5 * (1.05 if roof == 'thatch' else .92)
    b.walls(.3, H, [('f', -W * .16, 0, DW, DH, 'door'), ('f', W * .27, .85, 1.0, .95, 'window'), ('l', 0, .9, .85, .9, 'window'), ('b', W * .2, .9, .95, .9, 'window'), ('b', -W * .25, .9, .8, .9, 'window')]); b.frame(.3, H, 1.15); b.gables(.3 + H, rise, 'x', 'planks_dark' if seed % 2 else wall); b.fit(shutters=shut)
    gable_roof(g, W, D, .3 + H, rise, .6, roof); chimney(g, (W / 2 + .3, .5, 0), 2.8 + rise * .75 + .6, 1.15, .8, yaw=pi / 2); hearth(g, (W / 2 - .28, .5, .3), pi / 2, 1.6, 2.75); b.room(.3, 3.6)
    for x in (-W * .2, W * .2): beam(g, (x, -D / 2 + .2, .3 + H - .1), (x, D / 2 - .2, .3 + H - .1), .18, 'planks_dark')
    F = .3; socket('bed', (-W / 2 + .85, D / 2 - 1.35, F), 0); socket('chest_a', (-W / 2 + .85, -.15, F), 0); socket('table_a', (W * .12, -.2, F), .1 + pi / 2); socket('chair_a', (W * .12 - .8, -.1, F), pi / 2 + .2); socket('chair_a', (W * .12 + .8, -.35, F), -pi / 2 - .1); socket('cupboard', (W * .02, D / 2 - .52, F), 0); socket('rug_a', (W * .15, -.2, F + .012), .05)
    socket('candle_lit', (W * .12, -.2, F + .78)); socket('basket_a', (W / 2 - .7, D / 2 - .6, F)); socket('bucket_a', (W / 2 - .7, y + .7, F)); socket('stool_a', (W / 2 - 1.5, .9, F)); socket('herbs_hang', (W * .2, .8, F + H - .22)); socket('herbs_hang', (W * .2, 1.2, F + H - .22), .7); socket('shelf_wall', (-W * .05, y + .32, F + 1.6), pi) if False else None
    socket('woodpile', (-W / 2 - .55, .9, 0), pi / 2); socket('barrel_a', (W * .12, y - .5, 0)); socket('bench_a', (W * .28, y - .55, 0), 0)
    return g
def stone_house(seed=0):
    W, D = 8.6, 5.8; g = Geo(); b = Building(g, W, D, .34, .4, out='cobble', inn='limewash_in', uv=.5); b.base(); H = 2.7; rise = 2.8; y = -D / 2; F = .34
    b.walls(F, H, [('f', 1.1, 0, DW, DH, 'door'), ('f', -1.0, .85, 1.0, 1.0, 'window'), ('f', 3.1, .85, .9, 1.0, 'window'), ('f', -3.1, .85, .9, 1.0, 'window'), ('r', .4, .9, .9, 1.0, 'window'), ('b', 0, .9, 1.0, 1.0, 'window'), ('b', 2.8, .9, .8, 1.0, 'window')]); b.gables(F + H, rise, 'x', 'cobble'); b.fit(shutters='wood_blue')
    gable_roof(g, W, D, F + H, rise, .45, 'slate'); chimney(g, (-W / 2 - .3, 0, 0), F + H + rise + .7, 1.3, .9, yaw=pi / 2); hearth(g, (-W / 2 + .42, 0, F), -pi / 2, 1.9, 3.0); b.room(F, 3.8)
    for x in (-2.6, 0, 2.6): beam(g, (x, y + .3, F + H - .1), (x, -y - .3, F + H - .1), .2, 'planks_dark')
    g.box((1.95, .95, F + 1.3), (.12, 3.0, 2.6), 'limewash_in', None, .4); beam(g, (1.95, -.6, F), (1.95, -.6, F + 2.6), .16, 'planks_dark')   # partition to the bedroom
    socket('bed', (3.4, 1.35, F), 0); socket('chest_a', (2.7, -.3, F), pi / 2); socket('wardrobe', (3.75, -1.95, F), -pi / 2) ; socket('table_a', (-1.4, -.4, F), 0)
    for a, (x, yy) in ((0, (-1.4, -1.2)), (pi, (-1.4, .45)), (pi / 2, (-2.6, -.4))): socket('chair_a', (x, yy, F), a + pi)
    socket('candle_lit', (-1.4, -.4, F + .78)); socket('shelf_a', (.6, 2.25, F), 0); socket('rug_a', (-2.0, 0, F + .012), 0); socket('cupboard', (-1.6, 2.3, F), 0); socket('sack_a', (1.3, 2.1, F)); socket('candle_lit', (2.7, -.3, F + .56)); socket('herbs_hang', (-2.6, 1.4, F + H - .24)); socket('pot_hang', (-2.6, -1.5, F + H - .24))
    for i in range(6): x = -W / 2 + .5 + i * .1; 
    socket('flowerbox', (-1.0, y - .22, F + .72)); socket('flowerbox', (3.1, y - .22, F + .72)); socket('barrel_a', (4.0, y - .5, 0)); socket('woodpile', (2.6, -y + .55, 0), pi)
    return g
def townhouse(wall='plaster_ochre', shut='wood_red', roof='shingle'):
    """Two floors, the upper one juts out over the street; both floors can be entered."""
    W, D = 6.4, 6.6; g = Geo(); F = .3; H1, H2 = 2.65, 2.45; b = Building(g, W, D, F, .3, out='cobble', uv=.5); b.base(); y = -D / 2; well = (1.55, 2.86, -1.35, 1.85)
    b.walls(F, H1, [('f', -1.3, 0, DW, DH, 'door'), ('f', 1.3, .85, 1.5, 1.05, 'window'), ('l', .5, .9, .9, 1.0, 'window'), ('b', -1.2, .9, .9, .95, 'window')]); b.fit(shutters=shut)
    J = .45; u = Building(g, W + J * 2, D + J * 2, F + H1 + .2, .24, out=wall); z2 = F + H1 + .22
    g.box((0, 0, z2 - .12), (W + J * 2, D + J * 2, .02), 'planks_dark') if False else None
    for sd in 'frbl':
        L = u.length(sd); n = max(3, round(L / .7))
        for i in range(n + 1): p = u.at(sd, -L / 2 + L * i / n, z2 - .14, .05); g.box(p - SIDE[sd][1] * .35, (.15, .8, .18) if sd in 'fb' else (.8, .15, .18), 'planks_dark', None, .5)
        g.box(u.at(sd, 0, z2 - .02, -.42), (L - .1, .84, .05) if sd in 'fb' else (.84, L - .1, .05), 'planks', None, .5)
    b.ceiling(z2 - .02, 'floorboards', .85, well)
    u.walls(z2, H2, [('f', -1.6, .8, 1.0, 1.05, 'window'), ('f', 1.6, .8, 1.0, 1.05, 'window'), ('f', 0, .8, .8, 1.05, 'window'), ('l', 0, .8, 1.0, 1.0, 'window'), ('r', -.9, .8, .9, 1.0, 'window'), ('b', 0, .8, 1.0, 1.0, 'window')]); u.frame(z2, H2, 1.0); rise = 3.5; u.gables(z2 + H2, rise, 'y', wall); u.fit(shutters=shut); gable_roof(g, W + J * 2, D + J * 2, z2 + H2, rise, .45, roof, 'y')
    for yy in (-2, 0, 2): beam(g, (-W / 2 - J + .2, yy, z2 + H2 - .08), (W / 2 + J - .2, yy, z2 + H2 - .08), .17, 'planks_dark')
    stair(g, (2.2, 1.9, F), (2.2, -1.45, z2 + .03), .95); 
    for q in ((1.5, -1.3, 1.5, 1.9), (1.5, 1.9, 2.9, 1.9)): beam(g, (q[0], q[1], z2 + .95), (q[2], q[3], z2 + .95), .07, 'planks_dark'); [beam(g, (q[0] + (q[2] - q[0]) * i / 5, q[1] + (q[3] - q[1]) * i / 5, z2), (q[0] + (q[2] - q[0]) * i / 5, q[1] + (q[3] - q[1]) * i / 5, z2 + .95), .05, 'planks_dark') for i in range(6)]
    chimney(g, (-W / 2 - .28, -1.2, 0), z2 + H2 + 2.6, 1.1, .75, yaw=pi / 2); hearth(g, (-W / 2 + .3, -1.2, F), -pi / 2, 1.6, H1); b.room(F, H1 + .1); u.room(z2, H2 + 1.2)
    socket('table_a', (-.6, 1.4, F), 0); socket('chair_a', (-.6, .65, F), pi); socket('chair_a', (-.6, 2.15, F), 0); socket('candle_lit', (-.6, 1.4, F + .78)); socket('shelf_a', (-2.5, 2.7, F), 0); socket('barrel_a', (2.6, -2.7, F)); socket('crate_a', (1.8, -2.75, F), .2); socket('sack_a', (1.1, -2.7, F)); socket('rug_a', (-1.4, -1.2, F + .012), pi / 2)
    socket('bed', (-2.3, 2.1, z2 + .04), 0); socket('bed', (-2.6, -1.9, z2 + .04), pi / 2); socket('wardrobe', (.4, 2.95, z2 + .04), 0); socket('chest_a', (.5, -2.7, z2 + .04), pi); socket('candle_lit', (.5, -2.7, z2 + .6)); socket('rug_a', (-.6, 0, z2 + .055), .1); socket('stool_a', (2.9, -2.6, z2 + .04)); socket('bench_a', (1.4, y - .4, 0), 0); socket('flowerbox', (1.6, y - J - .22, z2 + .68)); socket('flowerbox', (-1.6, y - J - .22, z2 + .68))
    return g
def ell_house(wall='plaster_grey', shut='wood_red'):
    """L-shaped house: main block plus a cross wing with its own gable to the front."""
    g = Geo(); F = .3; H = 2.55; b = Building(g, 8.4, 5.0, F, .26, (0, .8), wall); b.base(); w = Building(g, 4.0, 4.2, F, .26, (-2.2, -3.3), wall); w.base()
    b.walls(F, H, [('f', 1.6, 0, DW, DH, 'door'), ('f', 3.2, .9, .9, .95, 'window'), ('f', -2.2, 0, 2.6, 2.2, 'open'), ('r', 0, .9, 1.0, .95, 'window'), ('b', 2.0, .9, 1.0, .95, 'window'), ('b', -1.8, .9, 1.0, .95, 'window')]); w.walls(F, H, [('f', 0, .8, 1.5, 1.1, 'window'), ('l', 0, .9, 1.0, .95, 'window'), ('r', .3, .9, .8, .95, 'window')], sides='frl'); b.frame(F, H, 1.2, sides='frb'); b.frame(F, H, 1.2, sides='l'); w.frame(F, H, 1.1, sides='frl')
    r1, r2 = 2.5, 2.35; b.gables(F + H, r1, 'x', wall); w.gables(F + H, r2, 'y', 'planks_dark'); b.fit(shutters=shut); w.fit(shutters=shut); gable_roof(g, 8.4, 5.0, F + H, r1, .5, 'shingle', c=(0, .8)); gable_roof(g, 4.0, 6.8, F + H, r2, .5, 'shingle', 'y', c=(-2.2, -2.0), sag=.04, end=.4)
    chimney(g, (4.45, 1.2, 0), F + H + r1 + .5, 1.1, .8, yaw=pi / 2); hearth(g, (3.92, 1.2, F), pi / 2, 1.6, 2.9); b.room(F, 3.4); w.room(F, 3.2)
    awning(g, .7, 2.5, -1.75, F + 2.6, .4, 1.3, 'shingle', 2)
    socket('table_a', (1.0, 1.4, F), .1); [socket('chair_a', (1.0 + x, 1.4 + yy, F), a) for x, yy, a in ((0, .8, 0), (0, -.8, pi), (-1.2, 0, pi / 2))]; socket('candle_lit', (1.0, 1.4, F + .78)); socket('cupboard', (.2, 3.0, F), 0); socket('bed', (-3.2, 2.0, F), pi / 2); socket('chest_a', (-1.6, 2.7, F), 0); socket('loom', (-2.4, -4.0, F), 0); socket('stool_a', (-2.4, -3.0, F)); socket('basket_a', (-1.0, -4.8, F)); socket('basket_a', (-3.7, -2.2, F)); socket('shelf_a', (-3.85, -.2, F), pi / 2); socket('rug_a', (-2.2, -2.8, F + .012), 0); socket('barrel_a', (3.0, -2.2, 0)); socket('bucket_a', (2.7, -2.7, 0))
    return g
def tavern():
    """The Drowned Lantern: bar, hearth, tables, gallery and two rooms upstairs."""
    W, D = 13.0, 9.0; g = Geo(); F = .34; H1, H2 = 3.0, 2.4; b = Building(g, W, D, F, .36, out='cobble', uv=.5); b.base(); y = -D / 2; z2 = F + H1 + .2; well = (3.7, 5.9, -.65, 3.0)
    b.walls(F, H1, [('f', 0, 0, 1.3, 2.25, 'door_tavern'), ('f', -3.4, .85, 1.7, 1.15, 'window'), ('f', 3.4, .85, 1.7, 1.15, 'window'), ('l', 1.6, .9, 1.2, 1.1, 'window'), ('l', -2.4, .9, 1.2, 1.1, 'window'), ('r', -2.6, .9, 1.1, 1.1, 'window'), ('b', -3.6, .9, 1.2, 1.0, 'window')]); b.fit(shutters='wood_red')
    J = .5; u = Building(g, W + J * 2, D + J * 2, z2, .24, out='limewash')
    for sd in 'frbl':
        L = u.length(sd); n = round(L / .8)
        for i in range(n + 1): p = u.at(sd, -L / 2 + L * i / n, z2 - .16, .05); g.box(p - SIDE[sd][1] * .4, (.17, .9, .2) if sd in 'fb' else (.9, .17, .2), 'planks_dark', None, .5)
        g.box(u.at(sd, 0, z2 - .03, -.46), (L - .1, .92, .05) if sd in 'fb' else (.92, L - .1, .05), 'planks', None, .5)
    b.ceiling(z2 - .02, 'floorboards', 1.0, well); u.walls(z2, H2, [('f', x, .8, 1.05, 1.05, 'window') for x in (-4.6, -1.6, 1.6, 4.6)] + [('l', x, .8, 1.0, 1.0, 'window') for x in (-2.4, 2.4)] + [('r', x, .8, 1.0, 1.0, 'window') for x in (-2.4, 2.4)] + [('b', x, .8, 1.0, 1.0, 'window') for x in (-4, 0, 4)]); u.frame(z2, H2, 1.1); rise = 4.0; u.gables(z2 + H2, rise, 'x', 'planks_dark'); u.fit(shutters='wood_red'); gable_roof(g, W + J * 2, D + J * 2, z2 + H2, rise, .5, 'shingle')
    for x in (-4.5, -1.5, 1.5, 4.5): beam(g, (x, y - J + .2, z2 + H2 - .1), (x, -y + J - .2, z2 + H2 - .1), .2, 'planks_dark')
    for x, yy in ((-2.2, -1.2), (2.2, -1.2), (-2.2, 1.6)): beam(g, (x, yy, F), (x, yy, z2 - .1), .26, 'planks_dark'); [beam(g, (x, yy, z2 - .9), (x + k * .7, yy, z2 - .18), .12, 'planks_dark') for k in (-1, 1)]
    beam(g, (-W / 2 + .4, -1.2, z2 - .28), (W / 2 - .4, -1.2, z2 - .28), .24, 'planks_dark')
    stair(g, (4.9, 3.0, F), (4.9, -.72, z2 + .03), 1.05); beam(g, (3.65, -.6, z2 + .95), (3.65, 3.05, z2 + .95), .07, 'planks_dark'); beam(g, (3.65, 3.05, z2 + .95), (5.9, 3.05, z2 + .95), .07, 'planks_dark'); [beam(g, (3.65, -.6 + .52 * i, z2), (3.65, -.6 + .52 * i, z2 + .95), .055, 'planks_dark') for i in range(8)]
    for x in (-2.0,): g.box((x, 1.3, z2 + 1.2), (.1, 7.2, 2.4), 'limewash_in', None, .4)   # upstairs rooms
    g.box((-4.6, -1.0, z2 + 1.2), (5.0, .1, 2.4), 'limewash_in', None, .4) if False else None
    chimney(g, (-W / 2 - .35, -.4, 0), z2 + H2 + rise + .5, 1.7, 1.0, yaw=pi / 2); hearth(g, (-W / 2 + .38, -.4, F), -pi / 2, 2.4, H1); b.room(F, H1 + .1); u.room(z2, H2 + 1.6)
    socket('bar_counter', (.6, 2.1, F), 0); socket('keg_rack', (.2, 3.85, F), 0); socket('shelf_a', (-1.6, 3.95, F), 0); socket('shelf_a', (2.3, 3.95, F), 0)
    for i, (x, yy, a) in enumerate(((-4.0, -2.9, 0), (-3.9, 2.4, .15), (3.9, -2.8, -.1), (.2, -1.6, .3))):
        socket('table_round' if i % 2 else 'table_a', (x, yy, F), a); [socket('stool_a' if i % 2 else 'chair_a', (x + math.cos(q) * 1.05, yy + math.sin(q) * (.85 if i % 2 == 0 else 1.05), F), q - pi / 2 + rnd(-.3, .3)) for q in ((pi / 2, -pi / 2, 0, pi) if i % 2 else (pi / 2, -pi / 2))]; socket('candle_lit', (x, yy, F + .78)); socket('mugs', (x + .3, yy - .15, F + .77), rnd(0, 6))
    for x in (-3.4, 0, 3.0): socket('chandelier', (x, .2 if x else -1.0, z2 - .3))
    socket('rug_a', (-4.4, -.4, F + .012), pi / 2); [socket('bed', (-5.6, yy, z2 + .04), pi / 2) for yy in (3.2, .6, -2.4)]; socket('bed', (1.0, 3.4, z2 + .04), 0); socket('wardrobe', (-1.2, 4.3, z2 + .04), 0); socket('chest_a', (-2.9, 4.2, z2 + .04), 0); socket('chest_a', (2.4, 4.2, z2 + .04), 0); socket('table_a', (0, -2.6, z2 + .04), pi / 2); socket('chair_a', (.9, -2.6, z2 + .04), -pi / 2); socket('candle_lit', (0, -2.6, z2 + .82)); socket('candle_lit', (-2.9, 4.2, z2 + .6)); socket('rug_a', (.2, .6, z2 + .055), .1)
    socket('pot_hang', (-4.9, -2.3, z2 - .3), .2); socket('cauldron_a', (-5.2, 1.1, F)); socket('cupboard', (-4.6, 3.85, F), 0); socket('herbs_hang', (-5.0, 1.8, z2 - .3))   # kitchen corner by the hearth
    sign(g, (1.6, y - .1, F + 2.95), 'mug'); [socket('barrel_a', (5.2 - i * .75, y - .55, 0)) for i in range(2)]; socket('bench_a', (-3.4, y - .5, 0)); socket('lantern_wall', (-.95, y - .02, F + 2.0)); socket('lantern_wall', (.95, y - .02, F + 2.0)); socket('flowerbox', (-1.6, y - J - .22, z2 + .68)); socket('flowerbox', (4.6, y - J - .22, z2 + .68))
    return g
def smithy():
    """Open forge hall with a closed store room behind it."""
    W, D = 9.0, 7.6; g = Geo(); F = .12; H = 3.1; y = -D / 2; b = Building(g, W, 3.2, F, .36, (0, 2.2), 'cobble', 'cobble', .5); b.base(.3, floor='cobble'); b.walls(F, H, [('f', -2.6, 0, 1.3, 2.2, 'door'), ('b', 2, 1.1, 1.0, .9, 'window'), ('r', 0, 1.1, .9, .9, 'window')]); b.fit(shutters=None, door='door_b')
    g.quad([(-W / 2, y, F - .02), (W / 2, y, F - .02), (W / 2, .6, F - .02), (-W / 2, .6, F - .02)], 'cobble', .5, .3); ramp((0, y - .7, -.16), (0, y + .02, F - .02), W)
    for x in (-W / 2 + .2, 0, W / 2 - .2): beam(g, (x, y + .25, 0), (x, y + .25, F + H), .28, 'planks_dark'); [beam(g, (x, y + .25, F + H - .9), (x + k * .8, y + .25, F + H - .1), .14, 'planks_dark') for k in (-1, 1) if abs(x + k * .8) < W / 2]
    for x in (-W / 2 + .2, W / 2 - .2): beam(g, (x, y + .25, F + H - .1), (x, .7, F + H - .1), .24, 'planks_dark')
    beam(g, (-W / 2, y + .25, F + H - .1), (W / 2, y + .25, F + H - .1), .26, 'planks_dark'); stones(g, (W / 2 - .2, .6, 0), (W / 2 - .2, y + .4, 0), 1.2, .36); rise = 3.1; b2 = Building(g, W, D, F, .2, out='planks'); b2.gables(F + H, rise, 'x', 'planks_dark', 'planks'); gable_roof(g, W, D, F + H, rise, .6, 'slate')
    for x in (-3, 0, 3): beam(g, (x, y + .2, F + H - .08), (x, -y - .2, F + H - .08), .2, 'planks_dark')
    socket('forge', (2.4, -.1, F), 0); chimney(g, (2.4, .35, F + 2.1), F + H + rise + .9, 1.3, .9); socket('anvil', (.9, -1.5, F), .5); socket('quench', (2.9, -2.0, F)); socket('bellows', (3.9, -.2, F), pi / 2); socket('grindstone', (-1.6, -2.7, F), .3); socket('weapon_rack', (-3.6, .35, F), 0); socket('workbench', (-1.0, .15, F), 0); socket('coal_pile', (4.0, .1, F) if False else (3.9, -2.9, F)); socket('ingots', (-.9, .15, F + .92)); socket('crate_a', (-3.7, 2.6, F), .1); socket('crate_a', (-3.7, 2.55, F + .72), .4); socket('shelf_a', (0, 3.35, F), 0); socket('barrel_a', (3.6, 3.1, F)); socket('barrel_a', (2.9, 3.2, F)); socket('candle_lit', (-3.7, 2.55, F + 1.45)); socket('chest_a', (1.6, 3.2, F), 0); socket('lantern_wall', (-1.6, .58, F + 2.0)); b.room(F, H)
    sign(g, (-W / 2 + .3, y + .15, F + H - .3), 'anvil'); socket('ladder_a', (-W / 2 - .15, 1.6, 0), pi / 2); socket('woodpile', (W / 2 + .55, 2.2, 0), -pi / 2)
    return g
def warehouse():
    W, D = 10.5, 13.0; g = Geo(); F = .2; H = 3.6; b = Building(g, W, D, F, .16, out='planks', inn='planks', uv=.5); b.base(.55, floor='floorboards'); y = -D / 2; rise = 3.4
    b.walls(F, H, [('f', 0, 0, 3.0, 3.0, 'door_barn'), ('b', 2.5, 0, DW, DH, 'door'), ('l', -3.5, 2.1, 1.1, .7, 'window'), ('l', 3.5, 2.1, 1.1, .7, 'window'), ('r', -3.5, 2.1, 1.1, .7, 'window'), ('r', 3.5, 2.1, 1.1, .7, 'window')]); b.frame(F, H, 2.1, th=.22, jut=.05); b.gables(F + H, rise, 'y', 'planks', 'planks'); b.fit(shutters=None, door='door_b'); gable_roof(g, W, D, F + H, rise, .6, 'shingle', 'y')
    for yy in (-4.2, -1.4, 1.4, 4.2):
        for s in (-1, 1): beam(g, (s * 2.7, yy, F), (s * 2.7, yy, F + H + 1.4), .26, 'planks_dark'); beam(g, (s * 2.7, yy, F + H - 1), (s * 1.6, yy, F + H), .14, 'planks_dark')
        beam(g, (-W / 2 + .2, yy, F + H - .1), (W / 2 - .2, yy, F + H - .1), .24, 'planks_dark')
    beam(g, (0, y - 1.5, F + H + 1.5), (0, y + .4, F + H + 1.5), .22, 'planks_dark'); g.tube([V((0, y - 1.3, F + H + 1.4)), V((0, y - 1.3, F + H - .2))], [.02] * 2, 'rope', 5); ring(g, (0, y - 1.3, F + H - .3), .1, .02, 'iron', 10, 1)
    for i in range(9): x = (-1 if i % 2 else 1) * rnd(3.6, 4.4); yy = -5.2 + i * 1.25; socket(('crate_a', 'crate_b', 'barrel_a', 'sack_a')[i % 4], (x, yy, F), rnd(-.3, .3)); 
    for x, yy in ((4.2, 4.9), (3.4, 5.4), (-4.2, 4.6)): socket('crate_a', (x, yy, F), rnd(-.2, .2)); 
    socket('crate_a', (4.15, 4.95, F + .72), .3); socket('hay_bale', (-3.6, 5.6, F), .1); socket('rack_store', (4.75, .4, F), -pi / 2); socket('rack_store', (4.75, -2.2, F), -pi / 2); socket('rack_store', (-4.75, 1.8, F), pi / 2); socket('handcart', (-1.0, 3.2, F), .6); socket('ladder_a', (2.55, 2.6, F), pi / 2); socket('lantern_hang', (0, -1.4, F + H - .3)); socket('lantern_hang', (0, 4.2, F + H - .3)); socket('table_a', (-3.8, -5.4, F), 0); socket('candle_lit', (-3.8, -5.4, F + .78)); b.room(F, H + 2.2)
    socket('crate_b', (-3.4, y - .8, 0), .2); socket('barrel_a', (3.2, y - .7, 0)); socket('barrel_a', (3.9, y - .9, 0)); socket('lantern_wall', (-1.85, y - .02, F + 2.3))
    return g
def workshop():
    """Carpenter: a deep covered yard in front of a plank house."""
    W, D = 8.4, 5.2; g = Geo(); F = .24; H = 2.8; b = Building(g, W, D, F, .18, (0, 1.4), 'planks', 'planks', .5); b.base(); y = 1.4 - D / 2; rise = 2.3; b.walls(F, H, [('f', -1.8, 0, DW, DH, 'door'), ('f', 1.4, .9, 2.0, 1.1, 'window'), ('l', 0, .9, 1.0, 1.0, 'window'), ('b', 0, .9, 1.4, 1.0, 'window'), ('r', .6, .9, 1.0, 1.0, 'window')]); b.frame(F, H, 1.6, th=.18, jut=.04); b.gables(F + H, rise, 'x', 'planks_dark', 'planks'); b.fit(shutters='wood_blue', door='door_b'); gable_roof(g, W, D, F + H, rise, .4, 'shingle', c=(0, 1.4)); awning(g, -W / 2, W / 2, y - .05, F + 2.75, .75, 3.0, 'shingle', 4); b.room(F, 3.6)
    socket('sawhorse', (.7, y - 1.6, 0), .1); socket('lumber', (2.9, y - 1.3, 0), pi / 2); socket('lumber', (-W / 2 - 1.0, 2.0, 0), 0); socket('workbench', (1.2, 3.35, F), 0); socket('workbench', (-3.5, 1.6, F), pi / 2); socket('shelf_a', (3.6, 2.6, F), -pi / 2); socket('chair_a', (.4, 1.2, F), .5); socket('wheel_a', (3.75, .2, F), pi / 2); socket('table_a', (1.6, .8, F), .2); socket('candle_lit', (1.2, 3.35, F + .93)); socket('barrel_a', (-3.6, -.6, F)); socket('chopping', (-3.0, y - 2.4, 0), .4); socket('ladder_a', (W / 2 + .2, 1.8, 0), -pi / 2); socket('lantern_wall', (-.9, y - .02, F + 1.9)); sign(g, (-3.2, y - 2.95, F + 1.9), 'saw')
    return g
def apothecary():
    """Eight-sided tower with a low wing: the alchemist's house."""
    g = Geo(); F = .34; b = Building(g, 6.2, 5.0, F, .3, (2.6, .4), 'plaster_red'); b.base(); H = 2.5; rise = 2.3
    b.walls(F, H, [('f', 1.0, 0, DW, DH, 'door'), ('f', 2.4, .9, .7, .95, 'window'), ('r', 0, .9, 1.0, .95, 'window'), ('b', .9, .9, 1.2, .95, 'window'), ('l', 0, 0, 1.5, 2.2, 'open')]); b.frame(F, H, 1.1, sides='frb'); b.gables(F + H, rise, 'x', 'planks_dark'); b.fit(shutters='wood_blue'); gable_roof(g, 6.2, 5.0, F + H, rise, .45, 'slate', c=(2.6, .4)); b.room(F, 3.2)
    c = V((-2.1, .4, 0)); R = 2.9; n = 8; T = 7.2; t = .35; q = lambda i, r: c + V((math.cos(2 * pi * (i + .5) / n) * r, math.sin(2 * pi * (i + .5) / n) * r, 0))
    for i in range(n):
        a, d = q(i, R), q(i + 1, R); ai, di = q(i, R - t), q(i + 1, R - t); m = (a + d) / 2; out = (m - c).normalized(); L = (d - a).length; mk = 'cobble'; door = i == 7; ud = (d - a).normalized()
        zs = [(-.5, F + 2.2, 'gap' if door else None), (F + 2.2, 4.0, None), (4.0, 5.3, 'win' if i % 2 == 0 else None), (5.3, T, None)] if door or i % 2 == 0 else [(-.5, T, None)]
        for z0, z1, kind in zs:
            spans = [(0, 1)] if not kind else ([(0, .5 - .8 / L), (.5 + .8 / L, 1)] if kind == 'gap' else [(0, .5 - .42 / L), (.5 + .42 / L, 1)])
            for s0, s1 in spans:
                P = [a.lerp(d, s0) + Z * z0, a.lerp(d, s1) + Z * z0, a.lerp(d, s1) + Z * z1, a.lerp(d, s0) + Z * z1]; u = [(L * s0 * .5, z0 * .5), (L * s1 * .5, z0 * .5), (L * s1 * .5, z1 * .5), (L * s0 * .5, z1 * .5)]; g.add(P, [(0, 1, 2, 3)], [u], mk, False)
                P = [ai.lerp(di, s0) + Z * z0, ai.lerp(di, s1) + Z * z0, ai.lerp(di, s1) + Z * z1, ai.lerp(di, s0) + Z * z1]; g.add(P[::-1], [(0, 1, 2, 3)], [u[::-1]], 'limewash_in', False)
            if kind:
                hw = .8 if kind == 'gap' else .42; y1, y0 = z1, z0 if kind == 'win' else F
                for s in (-1, 1): e = m + ud * s * hw; g.box(e - out * t / 2 + Z * (y0 + y1) / 2, (.14, t + .16, y1 - y0 + .1), 'planks_dark', rz(math.atan2(ud.y, ud.x)), .5)
                g.box(m - out * t / 2 + Z * y1, (hw * 2 + .3, t + .16, .14), 'planks_dark', rz(math.atan2(ud.y, ud.x)), .5)
                if kind == 'win': g.box(m - out * t / 2 + Z * (z0 + z1) / 2, (hw * 2, .02, z1 - z0), 'glass', rz(math.atan2(ud.y, ud.x))); g.box(m - out * t / 2 + Z * z0, (hw * 2 + .3, t + .3, .1), 'planks_dark', rz(math.atan2(ud.y, ud.x)), .5); [g.box(m - out * t / 2 + ud * k * .14 + Z * (z0 + z1) / 2, (.035, .05, z1 - z0), 'planks_dark', rz(math.atan2(ud.y, ud.x))) for k in (-1, 1)]
    g.add([q(i, R - .1) + Z * F for i in range(n)], [tuple(range(n))], [[(q(i, R).x * .5, q(i, R).y * .5) for i in range(n)]], 'cobble', False); hip_cone(g, R, T, 4.6, n, 'slate', (c.x, c.y)); ring(g, c + Z * 3.6, R + .06, .1, 'planks_dark', 8) if False else None
    for i in range(n): a, d = q(i, R + .04), q(i + 1, R + .04); [beam(g, a + Z * z, d + Z * z, .16, 'planks_dark') for z in (3.55, T - .1)]
    for i in range(4): a = i * pi / 4; d = V((math.cos(a), math.sin(a), 0)) * (R - .3); beam(g, c - d + Z * 3.6, c + d + Z * 3.6, .15, 'planks_dark')
    socket('room', c + Z * 3.6, 0, (4.7, 4.7, 7)); socket('alchemy_table', c + V((-1.6, 0, F)), pi / 2); socket('still', c + V((-.2, 1.7, F)), 0); socket('shelf_jars', c + V((-1.0, -1.95, F)), pi - .4) ; socket('chandelier', c + Z * 3.5); socket('cauldron_a', c + V((.2, -.5, F))); [socket('herbs_hang', c + V((math.cos(i) * 1.3, math.sin(i) * 1.3, 3.5)), i) for i in range(6)]
    chimney(g, (5.95, 1.0, 0), F + H + rise + .8, 1.0, .7, yaw=pi / 2); hearth(g, (5.42, 1.0, F), pi / 2, 1.5, 2.8); socket('bed', (3.4, 2.0, F), pi / 2); socket('table_a', (1.6, 1.8, F), pi / 2 - .1); socket('bookshelf', (2.0, -1.65, F), pi) ; socket('chair_a', (2.4, 1.2, F), -2); socket('candle_lit', (1.6, 1.8, F + .78)); socket('books', (1.55, 2.2, F + .77), .4); socket('rug_a', (3.0, .2, F + .012), 0); sign(g, (2.3, -2.15, F + 2.7), 'flask'); socket('barrel_a', (5.4, -2.5, 0)); socket('planter', (4.6, -2.6, 0)); socket('planter', (-.1, -2.9, 0), .3)
    return g
def barn():
    W, D = 8.0, 11.0; g = Geo(); F = .06; H = 3.2; b = Building(g, W, D, F, .16, out='wood_red', inn='planks', uv=.5); b.base(.5, floor='soil'); y = -D / 2; rise = 3.7; b.walls(F, H, [('f', 0, 0, 3.0, 2.9, 'door_barn'), ('l', 2.5, 1.7, .9, .7, 'open'), ('r', 2.5, 1.7, .9, .7, 'open'), ('l', -2.5, 1.7, .9, .7, 'open'), ('r', -2.5, 1.7, .9, .7, 'open')]); b.frame(F, H, 2, th=.2, jut=.05); b.gables(F + H, rise, 'y', 'wood_red', 'planks'); b.fit(shutters=None); gable_roof(g, W, D, F + H, rise, .5, 'thatch', 'y')
    for yy in (-2.8, 0, 2.8): beam(g, (-W / 2 + .2, yy, F + H - .1), (W / 2 - .2, yy, F + H - .1), .22, 'planks_dark'); [beam(g, (s * 2.1, yy, F), (s * 2.1, yy, F + H), .2, 'planks_dark') for s in (-1, 1)]
    b.ceiling(F + H + .05, 'planks', 1.1, (-W / 2, W / 2, -D / 2, .6)); [beam(g, (s * 2.1, a, F + 1.1), (s * 2.1, a + 2.8, F + 1.1), .1, 'planks') for s in (-1, 1) for a in (-2.8, 0)]
    socket('ladder_a', (1.2, .7, F), 0); [socket('hay_bale', (rnd(-3, 3), rnd(1.6, 4.6), F + H + .1), rnd(0, 3)) for i in range(5)]; [socket('hay_bale', (s * 3.0, 4.6, F), rnd(-.2, .2)) for s in (-1, 1)]; socket('trough', (-3.2, -1.2, F), pi / 2); socket('trough', (3.2, -1.2, F), pi / 2); socket('sack_a', (3, 2.6, F)); socket('sack_a', (2.5, 3.0, F), 1); socket('pitchfork', (-1.95, 3.0, F), .2); socket('bucket_a', (-3, .9, F)); socket('handcart', (0, 3.3, F), 2.8); socket('lantern_hang', (0, 0, F + H - .3)); b.room(F, H)
    return g
def granary():
    """Raised on mushroom stones to keep the rats out."""
    g = Geo(); F = 1.05; W = D = 4.2; b = Building(g, W, D, F, .16, out='planks', inn='planks', uv=.5)
    for x in (-1.6, 0, 1.6):
        for y in (-1.6, 0, 1.6): lathe(g, (x, y, -.4), [(.26, 0), (.2, 1.0), (.42, 1.04), (.36, 1.2), (0, 1.24)], 'masonry', 9, 2, .5)
    for y in (-1.6, 0, 1.6): beam(g, (-W / 2, y, F - .1), (W / 2, y, F - .1), .2, 'planks_dark')
    boards(g, (0, 0, F + .0), (W, D, .05), 16, 'floorboards', 'y'); H = 2.8; b.walls(F, H, [('f', 0, 0, DW, DH, 'door')]); b.frame(F, H, 1.4); b.gables(F + H, 2.2, 'x', 'planks_dark', 'planks'); s0 = list(b.open); b.open = []; b.fit(); b.open = s0
    for k in (-1, 1): g.box((k * (DW / 2 + .05), -D / 2 + .02, F + DH / 2), (.13, .3, DH), 'planks_dark')
    socket('door_b', (-DW / 2, -D / 2 + .06, F + .02)); stair(g, (0, -D / 2 - 1.9, 0), (0, -D / 2 - .05, F + .02), 1.2, 6, rail=False); gable_roof(g, W, D, F + H, 2.2, .45, 'thatch'); [socket('sack_a', (rnd(-1.6, 1.6), rnd(.2, 1.7), F + .03), rnd(0, 6)) for i in range(7)]; socket('barrel_a', (-1.6, -1.2, F + .03)); b.room(F, 2.8); return g
def shed(open_front=True):
    g = Geo(); W, D = 3.8, 3.0; F = .08
    for x in (-W / 2, W / 2):
        for y, h in ((-D / 2, 2.5), (D / 2, 2.0)): beam(g, (x, y, -.3), (x, y, h), .16, 'planks_dark')
    boards(g, (0, D / 2, 1.0), (W, .05, 2.0), 14, 'planks', 'x', .015, .02); [boards(g, (s * W / 2, 0, 1.1), (.05, D, 2.2), 11, 'planks', 'y', .015, .02) for s in (-1, 1)]; g.quad([(-W / 2 - .4, -D / 2 - .5, 2.68), (W / 2 + .4, -D / 2 - .5, 2.68), (W / 2 + .4, D / 2 + .4, 1.98), (-W / 2 - .4, D / 2 + .4, 1.98)][::1], 'shingle', .4, .1)
    socket('barrel_a', (-1.3, .8, F)); socket('crate_a', (.2, .8, F), .2); socket('sack_a', (1.2, .7, F)); socket('pitchfork', (1.75, -.2, F), pi / 2); return g
def stall(cloth='canvas_red', goods='veg'):
    g = Geo(); W, D = 2.9, 1.9
    for x in (-W / 2, W / 2):
        for y, h in ((-D / 2, 2.15), (D / 2, 2.75)): beam(g, (x, y, -.2), (x, y, h), .1, 'planks_dark')
    n = 9
    for i in range(n):   # striped canvas with a scalloped edge
        x0, x1 = -W / 2 - .3 + (W + .6) * i / n, -W / 2 - .3 + (W + .6) * (i + 1) / n; m = cloth if i % 2 else 'canvas_white'; P = [(-D / 2 - .7, 2.02), (-D / 2 * .3, 2.36), (D / 2 + .15, 2.82)]; [g.quad([(x0, a[0], a[1]), (x1, a[0], a[1]), (x1, b[0], b[1]), (x0, b[0], b[1])], m, .8) for a, b in zip(P, P[1:])]; g.add([(x0, -D / 2 - .7, 2.02), (x1, -D / 2 - .7, 2.02), ((x0 + x1) / 2, -D / 2 - .72, 1.72)], [(0, 1, 2)], [[(0, 0), (.3, 0), (.15, .3)]], m, False)
    boards(g, (0, -.35, .92), (W - .1, 1.0, .05), 5, 'planks', 'y'); g.box((0, -.82, .48), (W - .15, .05, .85), 'planks_dark', None, .6); [beam(g, (x, .1, 0), (x, .1, .9), .08, 'planks_dark') for x in (-1.2, 1.2)]; boards(g, (0, .75, 1.5), (W - .1, .35, .04), 2, 'planks', 'y')
    if goods == 'veg':
        for i, (m, r, k) in enumerate((('apple', .055, 26), ('turnip', .07, 18), ('pumpkin', .16, 4))): cx = -.95 + i * .95; g.box((cx, -.35, 1.0), (.82, .8, .1), 'planks', None, 1); [lathe(g, (cx + rnd(-.32, .32), -.35 + rnd(-.3, .3), 1.04 + rnd(0, .1)), [(0, -r), (r * .8, -r * .6), (r, 0), (r * .8, r * .6), (0, r * .8)], m, 7) for _ in range(k)]
    if goods == 'cloth': [g.tube([V((-1.1 + i * .36, -.75, 1.03 + .0)), V((-1.1 + i * .36, .1, 1.03))], [.09, .09], ('canvas_red', 'canvas_blue', 'canvas_green', 'canvas', 'cloth_cloak', 'canvas_white', 'canvas_red')[i], 9, 2, True) for i in range(7)]; [g.quad([(-1.2 + i * .85, .85, .95), (-.5 + i * .85, .85, .95), (-.5 + i * .85, .9, 1.48), (-1.2 + i * .85, .9, 1.48)], ('canvas_blue', 'rug', 'canvas_green')[i], 1) for i in range(3)]
    if goods == 'pots': [lathe(g, (rnd(-1.2, 1.2), rnd(-.75, .05), .95), [(.05 * s, 0), (.12 * s, .06 * s), (.13 * s, .16 * s), (.07 * s, .24 * s), (.08 * s, .27 * s)], ('clay', 'clay_dark')[i % 2], 10) for i in range(15) for s in (rnd(.8, 1.4),)]; [lathe(g, (-1.1 + i * .45, .75, 1.52), [(.05, 0), (.13, .1), (.05, .26)], 'clay', 9) for i in range(6)]
    if goods == 'fish': [put(g, fish(rnd(.3, .5)), (rnd(-1.2, 1.2), rnd(-.7, 0), .98), rz(rnd(-.5, .5) + (pi if i % 2 else 0))) for i in range(18)]; [g.tube([V((-1.2 + i * .3, .1 - .0, 2.3)), V((-1.2 + i * .3, .1, 2.1))], [.008] * 2, 'rope', 4) for i in range(8)]; [put(g, fish(.42), (-1.2 + i * .3, .1, 1.9), Matrix.Rotation(pi / 2, 3, 'Y')) for i in range(8)]
    socket('crate_a', (W / 2 + .1, .9, 0), .2); socket('basket_a', (-W / 2 - .45, -.3, 0)); socket('lantern_hang', (0, -.6, 2.25)); return g
def fish(L):
    g = Geo(); g.tube([V((-L * .5, 0, 0)), V((-L * .3, 0, 0)), V((0, 0, 0)), V((L * .28, 0, 0)), V((L * .42, 0, 0))], [.005, L * .1, L * .13, L * .06, L * .02], 'fish', 7); g.add([(L * .4, 0, 0), (L * .55, 0, L * .12), (L * .55, 0, -L * .12)], [(0, 1, 2), (2, 1, 0)], [[(0, 0), (1, 0), (1, 1)]] * 2, 'fish', False); return g
def chapel():
    """Small weathered shrine-chapel with a bell cote."""
    W, D = 5.4, 8.4; g = Geo(); F = .4; H = 3.6; b = Building(g, W, D, F, .42, out='ancientstone', inn='ancientstone', uv=.35); b.base(floor='cobble'); y = -D / 2; rise = 3.6; b.walls(F, H, [('f', 0, 0, 1.4, 2.5, 'door_tavern')] + [(s, u, 1.1, .6, 1.9, 'window') for s in 'lr' for u in (-2.4, 0, 2.4)] + [('b', 0, 1.3, 1.1, 1.9, 'window')]); b.gables(F + H, rise, 'y', 'ancientstone', 'ancientstone'); b.fit(trim='masonry', shutters=None); gable_roof(g, W, D, F + H, rise, .35, 'slate', 'y')
    for s in (-1, 1):
        for u in (-3.9, -1.2, 1.2, 3.9): g.box((s * (W / 2 + .3), u, 1.6), (.6, .6, 3.6), 'masonry', None, .5, None, .75)
    for x in (-.5, .5): beam(g, (x, y + .3, F + H + rise - .3), (x, y + .3, F + H + rise + 1.7), .2, 'planks_dark')
    lathe(g, (0, y + .3, F + H + rise + .7), [(.32, 0), (.24, .15), (.18, .4), (0, .5)], 'brass', 12); gable_roof(g, 1.3, 1.1, F + H + rise + 1.7, .7, .15, 'slate', c=(0, y + .3), end=.1, sag=0, rafters=False); [beam(g, (-W / 2 + .4, u, F + H - .1), (W / 2 - .4, u, F + H - .1), .22, 'planks_dark') for u in (-2.6, 0, 2.6)]
    socket('altar', (0, 3.2, F), 0); [socket('pew', (s * 1.25, u, F), 0) for s in (-1, 1) for u in (-2.4, -1.1, .2, 1.4)]; [socket('candle_lit', (s * .8, 3.0, F + 1.0)) for s in (-1, 1)]; socket('candelabra', (-1.8, 3.1, F)); socket('candelabra', (1.8, 3.1, F)); socket('rug_a', (0, .4, F + .012), pi / 2); b.room(F, 5.0); return g
def gatehouse():
    g = Geo()
    for s in (-1, 1):
        for x in (2.3, 3.7): [beam(g, (s * x, y, -.6), (s * x, y, 5.0 if x < 3 else 4.4), .3, 'bark_dead' if False else 'planks_dark') for y in (-.8, .8)]
        boards(g, (s * 3.0, -.85, 1.7), (1.5, .1, 3.4), 6, 'planks'); boards(g, (s * 3.0, .85, 1.7), (1.5, .1, 3.4), 6, 'planks'); beam(g, (s * 2.3, 0, 3.0), (s * 1.2, 0, 4.2), .16, 'planks_dark'); socket('lantern_wall', (s * 2.3, -.98, 2.5))
    boards(g, (0, 0, 4.25), (7.8, 2.0, .1), 8, 'planks', 'y'); [beam(g, (-3.9, y, 4.1), (3.9, y, 4.1), .24, 'planks_dark') for y in (-.9, .9)]; [boards(g, (0, y, 4.85), (7.8, .06, .75), 22, 'planks', 'x', .06) for y in (-1, 1)]; [beam(g, (s * 2.3, y, 5.0), (s * 2.3, y, 6.3), .18, 'planks_dark') for s in (-1, 1) for y in (-.8, .8)]; gable_roof(g, 5.2, 2.2, 6.3, 1.1, .4, 'shingle', end=.5); g.box((0, -1.08, 5.55), (2.2, .08, .7), 'planks_dark', None, .8); g.box((0, -1.13, 5.55), (.4, .05, .4), 'brass', Matrix.Rotation(pi / 4, 3, 'Y')); return g

MODELS = {'cottage_a': cottage, 'cottage_b': lambda: cottage('shingle', 'plaster_ochre', 'wood_blue', 7.4, 5.2, 1), 'cottage_c': lambda: cottage('thatch', 'plaster_grey', 'wood_red', 6.2, 5.8, 3), 'stone_house': stone_house, 'townhouse_a': townhouse, 'townhouse_b': lambda: townhouse('limewash', 'wood_green', 'slate'), 'ell_house': ell_house, 'tavern': tavern, 'smithy': smithy, 'warehouse': warehouse, 'workshop': workshop, 'apothecary': apothecary, 'barn': barn, 'granary': granary, 'shed': shed, 'chapel': chapel, 'gatehouse': gatehouse,
    'stall_veg': stall, 'stall_cloth': lambda: stall('canvas_blue', 'cloth'), 'stall_pots': lambda: stall('canvas_green', 'pots'), 'stall_fish': lambda: stall('canvas_red', 'fish')}
if __name__ == '__main__': run(MODELS, 'town', 'buildings')
