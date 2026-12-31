"""The player's shop: building, furniture, kitchen equipment and props. Godot coordinates, metres.
  blender -b --factory-startup --python-exit-code 1 -P tools/blender/shop_models.py -- assets/models/shop [only names...]
The floor plan constants are repeated in src/shop/shop_layout.gd.
"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shop_kit import *
A = sys.argv[sys.argv.index('--') + 1:]; OUT, ONLY = A[0], A[1:]
M = {}
def c(h, r=80, m=False): return f'c_{h}_{r}' + ('_m' if m else '')
TWINE = c('8a7550', 95); IRON = 'iron'; CLAY = c('6e4a35', 75); PALE = c('b48a58', 85); BRASS = 'brass'; BK = c('17130f', 95)
def model(f): M[f.__name__] = f; return f
F, H = .35, 3.0           # floor height, wall height inside
X0, X1, Z0, Z1 = -5.25, 5.25, -5.65, 3.85   # wall centre lines
T = .22

def wall(g, a, b, y0, y1, holes, mat_out, thick=T, axis='x'):
    """Straight wall with rectangular openings. holes: (from, to, bottom, top) along the wall."""
    p0, p1 = a, b; xs = sorted({p0[0 if axis == 'x' else 1], p1[0 if axis == 'x' else 1], *[h[0] for h in holes], *[h[1] for h in holes]}); fixed = a[1] if axis == 'x' else a[0]
    for l, r in zip(xs, xs[1:]):
        h = next((h for h in holes if h[0] <= l + .001 and h[1] >= r - .001), None)
        for lo, hi in ([(y0, y1)] if not h else [(y0, h[2]), (h[3], y1)]):
            if hi - lo > .01: g.box(((l + r) / 2, (lo + hi) / 2, fixed) if axis == 'x' else (fixed, (lo + hi) / 2, (l + r) / 2), (r - l, hi - lo, thick) if axis == 'x' else (thick, hi - lo, r - l), mat_out, None, .35)
def window(g, cx, cy, fixed, w, h, axis='x', panes=4, out=1):
    q = lambda u, y, d: (u, y, fixed + d) if axis == 'x' else (fixed + d, y, u)
    for u in (cx - w / 2, cx + w / 2): g.beam(q(u, cy - h / 2 - .06, 0), q(u, cy + h / 2 + .06, 0), .11, 'planks_dark', T + .1, bevel=.012)
    for y in (cy - h / 2, cy + h / 2): g.beam(q(cx - w / 2 - .12, y, 0), q(cx + w / 2 + .12, y, 0), .1, 'planks_dark', T + .12, bevel=.012)
    g.beam(q(cx - w / 2 - .16, cy - h / 2 - .06, out * .02), q(cx + w / 2 + .16, cy - h / 2 - .06, out * .02), .05, 'planks', T + .3, bevel=.01)
    for i in range(1, panes): u = cx - w / 2 + w * i / panes; g.beam(q(u, cy - h / 2, 0), q(u, cy + h / 2, 0), .035, 'planks_dark')
    for i in range(1, 3): y = cy - h / 2 + h * i / 3; g.beam(q(cx - w / 2, y, 0), q(cx + w / 2, y, 0), .03, 'planks_dark')
    p = [q(cx - w / 2, cy - h / 2, 0), q(cx + w / 2, cy - h / 2, 0), q(cx + w / 2, cy + h / 2, 0), q(cx - w / 2, cy + h / 2, 0)]; g.plane(p, 'shop_glass')
FRONT = [(-.62, .62, F, F + 2.2), (-4.1, -1.7, F + .85, F + 2.25), (1.7, 4.1, F + .85, F + 2.25)]
def P2(a, b): return V(a), V(b)

UP = 2.75                 # height of the upper storey
WEST = (.65, 1.85); NORTH = (.25, 1.45)     # doorways into the rooms that can be added, closed at first
def panels():
    """What closes a doorway until its room is built, and the frame that takes its place."""
    out = {}; e = T / 2 + .03
    for name, axis, fixed, (a, b), sg in (('west', 'z', X0, WEST, -1), ('north', 'x', Z0, NORTH, -1)):
        q = lambda u, y, d=0: (u, y, fixed + d) if axis == 'x' else (fixed + d, y, u)
        g = Kit(5); wall(g, q(a, 0)[::2], q(b, 0)[::2], F, F + 2.2, [], 'plaster', axis=axis)
        for y in (F + .02, F + 1.35): g.beam(q(a - .06, y, sg * e), q(b + .06, y, sg * e), .19, 'planks_dark', .12)
        g.beam(q((a + b) / 2, F, sg * e), q((a + b) / 2, F + 2.2, sg * e), .15, 'planks_dark', .1); out[name + '_shut'] = (g, (0, 0, 0))
        g = Kit(5)
        for u in (a, b): g.beam(q(u, F), q(u, F + 2.2), .13, 'planks_dark', .32, bevel=.012)
        g.beam(q(a - .12, F + 2.24), q(b + .12, F + 2.24), .14, 'planks_dark', .34, bevel=.012); g.box(q((a + b) / 2, F - .02), (b - a, .06, .5) if axis == 'x' else (.5, .06, b - a), 'planks', None, .6, shade=.7); out[name + '_open'] = (g, (0, 0, 0))
    return out
def shop_house(upper):
    g = Kit(11); W, D = X1 - X0, Z1 - Z0; cz = (Z0 + Z1) / 2; t1 = top = F + H
    # foundation, floor, ceiling
    g.box((0, F / 2 - .75, cz), (W + .5, F + 1.42, D + .5), 'masonry', None, .4)
    for i in range(int(W / .3)):  # boards along z, each its own shade
        x = X0 + .15 + i * .3; cut = random.uniform(Z0 + 2, Z1 - 2)
        for a, b in ((Z0, cut), (cut, Z1)): g.box((x, F - .02 + random.uniform(-.003, .003), (a + b) / 2), (.292, .06, b - a - .008), 'planks', None, .6, shade=random.uniform(.62, .85))
    g.box((0, top + .06, cz), (W, .1, D), 'planks', None, .5, shade=.55)
    for i in range(6): z = Z0 + .9 + i * 1.55; g.box((0, top - .1, z), (W, .22, .2), 'planks_dark', None, .6, .02)
    g.box((0, top - .26, -1.4), (W, .2, .24), 'planks_dark', None, .6, .02)
    # walls: outside and inside share one thickness
    wall(g, (X0, Z1), (X1, Z1), F - .1, top + .1, FRONT, 'plaster')
    wall(g, (X0, Z0), (X1, Z0), F - .1, top + .1, [(-1.9, -.7, F + 1.1, F + 2.1), (*NORTH, F, F + 2.2)], 'plaster')
    wall(g, (X0, Z0), (X0, Z1), F - .1, top + .1, [(*WEST, F, F + 2.2)], 'plaster', axis='z')
    wall(g, (X1, Z0), (X1, Z1), F - .1, top + .1, [(-3.9, -3.1, F + 1.5, F + 2.2), (.3, 1.2, F + 1.1, F + 2.1)], 'plaster', axis='z')
    wall(g, (X0 + .1, -1.4), (X1 - .1, -1.4), F, top, [(.2, 1.5, F, F + 2.2)], 'plaster', .14); wall(g, (1.9, Z0), (1.9, -1.4), F, top, [(-3.1, -1.9, F, F + 2.15)], 'plaster', .14, 'z')
    for x in (.2, 1.5): g.beam((x, F, -1.4), (x, F + 2.25, -1.4), .13, 'planks_dark', .2, bevel=.015)
    g.beam((.08, F + 2.26, -1.4), (1.62, F + 2.26, -1.4), .13, 'planks_dark', .22, bevel=.015)
    for z in (-3.1, -1.9): g.beam((1.9, F, z), (1.9, F + 2.2, z), .12, 'planks_dark', .2, bevel=.015)
    g.beam((1.9, F + 2.2, -3.2), (1.9, F + 2.2, -1.8), .12, 'planks_dark', .2, bevel=.015)
    window(g, -2.9, F + 1.55, Z1, 2.4, 1.4, 'x', 6); window(g, 2.9, F + 1.55, Z1, 2.4, 1.4, 'x', 6); window(g, -1.3, F + 1.6, Z0, 1.2, 1.0, 'x', 3, -1); window(g, -3.5, F + 1.85, X1, .8, .7, 'z', 2); window(g, .75, F + 1.6, X1, .9, 1.0, 'z', 3)
    # timber frame outside
    e = T / 2 + .03
    for x in (X0, X1):
        for z in (Z0, Z1): g.beam((x, F - .1, z), (x, top + .1, z), .32, 'planks_dark', bevel=.02)
    sx = 1
    for z, sg in ((Z1, 1), (Z0, -1)):
        zz = z + sg * e
        for y in (F + .02, top + .02):
            for l, h in ((X0, NORTH[0] - .06), (NORTH[1] + .06, X1)) if sg < 0 and y < 1 else ((X0, X1),): g.beam((l, y, zz), (h, y, zz), .2, 'planks_dark', .12, bevel=.015)
        for x in ((-4.55, -1.15, 1.15, 4.55) if sg > 0 else (-3.4, -2.35, -.2, 1.9, 3.6)): g.beam((x, F, zz), (x, top, zz), .17, 'planks_dark', .1, bevel=.012)
        for s in (-1, 1): g.beam((s * 5.15, F + 1.3, zz), (s * 4.55, top - .1, zz), .13, 'planks_dark', .09); g.beam((s * (X1 - .1), F + .8, zz), (s * 4.6, F + .8, zz), .13, 'planks_dark', .09)
        if sg < 0: g.beam((-5.2, F + 1.45, zz), (-3.4, F + 1.45, zz), .13, 'planks_dark', .09); g.beam((1.9, F + 1.45, zz), (5.2, F + 1.45, zz), .13, 'planks_dark', .09); g.beam((1.9, F + .1, zz), (3.6, F + 1.4, zz), .13, 'planks_dark', .09)
    for x, sg in ((X0, -1), (X1, 1)):
        xx = x + sg * e
        for y in (F + .02, F + 1.35, top + .02): 
            if y > 1.6 and y < 2 and sg > 0: g.beam((xx, y, Z0), (xx, y, -4.1), .15, 'planks_dark', .1); g.beam((xx, y, -2.9), (xx, y, .1), .15, 'planks_dark', .1); g.beam((xx, y, 1.4), (xx, y, Z1), .15, 'planks_dark', .1)
            else:
                for l, h in ((Z0, WEST[0] - .06), (WEST[1] + .06, Z1)) if sg < 0 and y < 2 else ((Z0, Z1),): g.beam((xx, y, l), (xx, y, h), .19, 'planks_dark', .12, bevel=.015)
        for z in (-4.15, -2.8, -.9, 1.5 if sg > 0 else 2.0): g.beam((xx, F, z), (xx, top, z), .16, 'planks_dark', .1, bevel=.012)
        g.beam((xx, F + 1.4, 2.0 if sg < 0 else 1.6), (xx, F + .1, 3.7), .13, 'planks_dark', .09); g.beam((xx, F + .1, -.8), (xx, F + 1.3, .1 if sg > 0 else .5), .13, 'planks_dark', .09)
    if upper: top = upper_storey(g, t1, W, cz)
    # upper storey gables (left and right) and the roof, ridge along x
    ov = .5; rise = 3.9; rz = cz; half = D / 2; ridge = top + .1 + rise
    for x, sg in ((X0, -1), (X1, 1)):
        p = [(x + sg * T / 2, top + .1, Z0), (x + sg * T / 2, top + .1, Z1), (x + sg * T / 2, ridge, rz)]; g.plane(p[::-1] if sg > 0 else p, 'planks', .5, shade=.75)
        xx = x + sg * (T / 2 + .06); g.beam((xx, top + .1, rz), (xx, ridge, rz), .2, 'planks_dark'); g.beam((xx, top + 1.6, rz - 2.7), (xx, top + 1.6, rz + 2.7), .18, 'planks_dark')
        for s in (-1, 1): g.beam((xx, top + .1, rz + s * 2.4), (xx, top + 1.6, rz + s * 1.0), .15, 'planks_dark'); g.beam((x + sg * (ov - .02), top - .28, rz + s * (half + ov)), (x + sg * (ov - .02), ridge + .12, rz), .2, 'planks_dark', .1)
        g.box((xx, top + .95, rz), (.12, .8, .8), 'planks_dark', None, .9); g.box((xx + sg * .02, top + .95, rz), (.12, .66, .66), 'window')
        for d in (-.17, .17): g.beam((xx + sg * .07, top + .6, rz + d), (xx + sg * .07, top + 1.3, rz + d), .035, 'planks_dark')
    n = 15
    for s in (-1, 1):  # rows of shakes with uneven edges
        a, b = V((0, top - .3, rz + s * (half + ov))), V((0, ridge + .08, rz)); d = (b - a) / n; nrm = V((0, d.z * -s, d.y * s)).normalized(); nrm = V((0, abs(nrm.y), abs(nrm.z) * s))
        for i in range(n):
            x = X0 - ov
            while x < X1 + ov - .01:
                w = min(random.uniform(.55, 1.15), X1 + ov - x); l = random.uniform(1.18, 1.34); lo = a + d * i + nrm * .09; hi = a + d * (i + l) + nrm * .02; q = [(x, lo.y, lo.z), (x + w, lo.y, lo.z), (x + w, hi.y, hi.z), (x, hi.y, hi.z)]; sh = random.uniform(.6, 1.0)
                g.plane(q if s > 0 else q[::-1], 'shingle', .45, shade=sh); k = nrm * -.07; g.plane([(x, lo.y + k.y, lo.z + k.z), (x + w, lo.y + k.y, lo.z + k.z), q[1], q[0]][::1 if s > 0 else -1], 'shingle', .45, shade=sh * .5); x += w
        g.plane([(X0 - ov, a.y - .02, a.z), (X1 + ov, a.y - .02, a.z), (X1 + ov, b.y - .05, b.z), (X0 - ov, b.y - .05, b.z)][::-1 if s > 0 else 1], 'planks', .5, shade=.45)
    g.beam((X0 - ov - .05, ridge + .14, rz), (X1 + ov + .05, ridge + .14, rz), .26, 'planks_dark', .2)
    # chimney over the hearth, against the left wall
    u = top - t1; g.box((X0 - .45, 3.1 + u / 2, -3.5), (.95, 7.6 + u, 1.6), 'masonry', None, .45, .03); g.box((X0 - .45, 7.75 + u, -3.5), (.72, 1.9, 1.0), 'masonry', None, .45, .03, taper=(.92, .92)); g.box((X0 - .45, 8.72 + u, -3.5), (.9, .16, 1.15), 'masonry', None, .45, .03)
    # front gable over the door
    gy = top + .15; gw = 1.75; gz = Z1 + .55; gr = 1.9
    g.plane([(-gw, gy, gz), (gw, gy, gz), (0, gy + gr, gz)], 'plaster', .4)
    for s in (-1, 1):
        for i in range(6):
            t0, t1 = i / 6, (i + 1.25) / 6; q0 = V((s * (gw + .4) * (1 - t0), gy - .38 + (gr + .5) * t0 + .08, 0)); q1 = V((s * (gw + .4) * (1 - t1), gy - .38 + (gr + .5) * t1 + .03, 0)); zb = lambda y: max(.4, min(3.2, .55 + (y - top + .3) / ((rise + .38) / (half + ov)) + .3))
            a = [(q0.x, q0.y, gz + .3), (q0.x, q0.y, Z1 - zb(q0.y) + .3), (q1.x, q1.y, Z1 - zb(q1.y) + .3), (q1.x, q1.y, gz + .3)]; g.plane(a if s > 0 else a[::-1], 'shingle', .45, shade=random.uniform(.65, 1), two=True)
        g.beam((s * (gw + .4), gy - .38, gz + .26), (0, gy + gr + .14, gz + .26), .2, 'planks_dark', .09); g.beam((s * gw, gy, gz + .03), (s * .85, gy + .95, gz + .03), .13, 'planks_dark', .09)
        g.beam((s * gw, top - .65, Z1 + .12), (s * gw, gy, gz - .02), .14, 'planks_dark')
    g.beam((-gw - .1, gy, gz + .03), (gw + .1, gy, gz + .03), .2, 'planks_dark', .16); g.beam((0, gy, gz + .04), (0, gy + gr, gz + .04), .14, 'planks_dark', .09); g.box((0, gy - .03, Z1 + .3), (gw * 2, .06, .6), 'planks', shade=.6)
    # porch
    pz = Z1 + 1.95; g.box((0, F - .06, Z1 + 1.05), (W + .1, .1, 1.95), 'planks', None, .5, shade=.8); g.box((0, F / 2 - .4, Z1 + 1.05), (W - .2, F + .5, 1.75), 'masonry', None, .4)
    for x in (-5.1, -2.0, 2.0, 5.1):
        g.beam((x, F - .3, pz - .1), (x, F + 2.42, pz - .1), .17, 'planks_dark', bevel=.02); g.box((x, F + .04, pz - .1), (.26, .16, .26), 'masonry', bevel=.02)
        for s in (-1, 1):
            if -5.2 < x + s * .5 < 5.2: g.beam((x, F + 1.9, pz - .1), (x + s * .5, F + 2.4, pz - .1), .09, 'planks_dark')
    g.beam((-5.35, F + 2.45, pz - .1), (5.35, F + 2.45, pz - .1), .19, 'planks_dark', bevel=.02)
    for l, r in ((X0 - .35, -gw - .1), (gw + .1, X1 + .35), (-gw - .1, gw + .1)):
        for i in range(4):
            t0, t1 = i / 4, min((i + 1.25) / 4, 1); y0, z0, y1, z1 = F + 2.4, pz + .32, t1 + .02, Z1 + .1; x = l
            while x < r - .01: w = min(random.uniform(.5, 1.0), r - x); yy = lambda t: y0 + (y1 - y0) * t; q = lambda t: z0 + (z1 - z0) * t; g.plane([(x, yy(t0) + .12, q(t0)), (x + w, yy(t0) + .12, q(t0)), (x + w, yy(t1) + .07, q(t1)), (x, yy(t1) + .07, q(t1))], 'shingle', .45, shade=random.uniform(.6, 1)); x += w
        g.plane([(l, F + 2.44, pz + .3), (r, F + 2.44, pz + .3), (r, t1 + .02, Z1 + .1), (l, t1 + .02, Z1 + .1)][::-1], 'planks', .5, shade=.5)
    for a, b in ((-5.1, -2.0), (2.0, 5.1)):
        for y in (.42, .85): g.beam((a, F + y, pz - .1), (b, F + y, pz - .1), .08, 'planks')
        for i in range(1, 6): x = a + (b - a) * i / 6; g.beam((x, F, pz - .1), (x, F + .84, pz - .1), .05, 'planks')
    for i in range(2): g.box((0, F - .13 - .16 * i, pz + .2 + .32 * i), (2.9 + .2 * i, .16, .36), 'masonry', None, .5, .02)
    # hanging sign on an iron arm
    g.beam((2.0, F + 2.2, pz - .1), (2.0, F + 2.2, pz + .75), .05, IRON); g.tube([(2.0, F + 1.95, pz - .05), (2.0, F + 2.12, pz + .25), (2.0, F + 2.19, pz + .45)], .014, IRON, 6)
    for z in (.22, .62): g.beam((2.0, F + 2.2, pz + z), (2.0, F + 2.05, pz + z), .015, IRON)
    g.box((2.0, F + 1.75, pz + .42), (.05, .6, .62), 'planks_dark', None, .9, .015); g.lathe([(.17, -.03), (.19, -.02), (.19, .02), (.17, .03)], BRASS, 18, (0, 0, 0)) if False else None
    for s in (-1, 1): g.push((2.0 + s * .03, F + 1.76, pz + .42), rotm('Z', -s * pi / 2)); g.lathe([(.18, 0), (.19, .008), (.17, .014), (.155, .01)], BRASS, 20, close=False); g.lathe([(.05, .0), (.055, .012), (.0, .016)], BRASS, 10); g.pop(); [g.beam((2.0 + s * .035, F + 1.76 + math.sin(a) * .05, pz + .42 + math.cos(a) * .05), (2.0 + s * .035, F + 1.76 + math.sin(a) * .15, pz + .42 + math.cos(a) * .15), .014, BRASS) for a in [i * pi / 4 for i in range(8)]]
    return g

def upper_storey(g, t1, W, cz):
    """Second floor over the whole house, reached by a stair along the right wall. Returns the new wall top."""
    y = t1 + .11; top = y + UP; e = T / 2 + .03; DR = (-4.55, -3.45)
    wall(g, (X0, Z1), (X1, Z1), t1, top + .1, [(-3.6, -2.2, y + .85, y + 2.0), (-.6, .6, y + .85, y + 2.0), (2.2, 3.6, y + .85, y + 2.0)], 'plaster')
    wall(g, (X0, Z0), (X1, Z0), t1, top + .1, [(-2.9, -1.7, y + .95, y + 1.95), (1.7, 2.9, y + .95, y + 1.95)], 'plaster')
    wall(g, (X0, Z0), (X0, Z1), t1, top + .1, [(.4, 1.6, y + .95, y + 1.95)], 'plaster', axis='z'); wall(g, (X1, Z0), (X1, Z1), t1, top + .1, [(DR[0], DR[1], y, y + 2.1), (.4, 1.6, y + .95, y + 1.95)], 'plaster', axis='z')
    for x in (-2.9, 0, 2.9): window(g, x, y + 1.425, Z1, 1.4 if x else 1.2, 1.15, 'x', 4)
    for x in (-2.3, 2.3): window(g, x, y + 1.45, Z0, 1.2, 1.0, 'x', 3, -1)
    window(g, 1.0, y + 1.45, X0, 1.2, 1.0, 'z', 3, -1); window(g, 1.0, y + 1.45, X1, 1.2, 1.0, 'z', 3)
    for i in range(int(W / .3)):
        x = X0 + .15 + i * .3; g.box((x, y - .025, cz), (.292, .05, Z1 - Z0 - .2), 'planks', None, .6, shade=random.uniform(.62, .85))
    g.box((0, top + .06, cz), (W, .1, Z1 - Z0), 'planks', None, .5, shade=.55)
    for i in range(6): g.box((0, top - .1, Z0 + .9 + i * 1.55), (W, .22, .2), 'planks_dark', None, .6, .02)
    for x in (X0, X1):
        for z in (Z0, Z1): g.beam((x, t1, z), (x, top + .1, z), .32, 'planks_dark', bevel=.02)
    for z, sg in ((Z1, 1), (Z0, -1)):
        zz = z + sg * e
        for yy in (y, top + .02): g.beam((X0, yy, zz), (X1, yy, zz), .2, 'planks_dark', .12, bevel=.015)
        for x in ((-4.4, -3.75, -2.05, -.75, .75, 2.05, 3.75, 4.4) if sg > 0 else (-4.2, -3.05, -1.55, 0, 1.55, 3.05, 4.2)): g.beam((x, y, zz), (x, top, zz), .15, 'planks_dark', .1, bevel=.012)
        for s in (-1, 1): g.beam((s * 5.15, top - .1, zz), (s * 4.4, y + .1, zz), .13, 'planks_dark', .09)
    for x, sg in ((X0, -1), (X1, 1)):
        xx = x + sg * e
        for yy in (y, top + .02): g.beam((xx, yy, Z0 if sg < 0 or yy > y else DR[1]), (xx, yy, Z1), .19, 'planks_dark', .12, bevel=.015)
        for z in ((-4.7, -3.3, -1.2, .25, 1.75) if sg > 0 else (-4.2, -2.4, -.6, .25, 1.75)): g.beam((xx, y, z), (xx, top, z), .15, 'planks_dark', .1, bevel=.012)
        g.beam((xx, y + .1, 3.7), (xx, top - .1, 1.8), .13, 'planks_dark', .09); g.beam((xx, top - .1, -3.2), (xx, y + .1, -1.3), .13, 'planks_dark', .09)
    # stair along the right wall: landing at the door, steps down towards the street
    sx = X1 + .85; wd = 1.2; n = 16; z0 = -3.2; run = 5.2
    g.box((sx, y - .05, -4.0), (wd + .1, .08, 1.6), 'planks', None, .6)
    for i in range(n):
        t = (i + 1) / (n + 1); g.box((sx, y - .03 - y * t, z0 + run * (i + .5) / n), (wd, .06, run / n + .06), 'planks', None, .7, .006, random.uniform(.75, 1))
    for s in (-1, 1):
        x = sx + s * wd / 2; g.beam((x, y - .1, z0), (x, -.15, z0 + run), .22, 'planks_dark', .07)
        if s > 0:
            g.beam((x, y + .9, z0), (x, .85, z0 + run), .08, 'planks_dark'); g.beam((x, y + .9, -4.8), (x, y + .9, z0), .08, 'planks_dark')
            for i in range(9): t = i / 8; g.beam((x, y * (1 - t) - .05, z0 + run * t), (x, y * (1 - t) + .88, z0 + run * t), .06, 'planks_dark')
        for z in (-4.75, -3.25): g.beam((x, -.4, z), (x, y + (.9 if s > 0 else -.05), z), .14, 'planks_dark', bevel=.012)
    g.beam((sx - .6, y + .9, -4.8), (sx + .6, y + .9, -4.8), .08, 'planks_dark')
    return top

@model
def building(): return {'building': (shop_house(False), (0, 0, 0)), **panels()}
@model
def building_tall(): return {'building_tall': (shop_house(True), (0, 0, 0)), **panels()}

def shakes(g, x0, x1, eave, ridge, half, n=11):
    """Two slopes of uneven boards, ridge along x at z=0."""
    for s in (-1, 1):
        a, b = V((0, eave, s * half)), V((0, ridge, 0)); d = (b - a) / n; nrm = V((0, abs(d.z), abs(d.y) * s)).normalized()
        for i in range(n):
            x = x0
            while x < x1 - .01:
                w = min(random.uniform(.4, .85), x1 - x); l = random.uniform(1.15, 1.35); lo = a + d * i + nrm * .08; hi = a + d * (i + l) + nrm * .02; q = [(x, lo.y, lo.z), (x + w, lo.y, lo.z), (x + w, hi.y, hi.z), (x, hi.y, hi.z)]; sh = random.uniform(.55, .95); k = nrm * -.06
                g.plane(q if s > 0 else q[::-1], 'shingle', .45, shade=sh); g.plane([(x, lo.y + k.y, lo.z + k.z), (x + w, lo.y + k.y, lo.z + k.z), q[1], q[0]][::1 if s > 0 else -1], 'shingle', .45, shade=sh * .5); x += w
        g.plane([(x0, a.y - .02, a.z), (x1, a.y - .02, a.z), (x1, b.y - .05, b.z), (x0, b.y - .05, b.z)][::-1 if s > 0 else 1], 'planks', .5, shade=.45)
    g.beam((x0 - .04, ridge + .06, 0), (x1 + .04, ridge + .06, 0), .18, 'planks_dark', .14)

@model
def hut():  # the first shop: one room, 5 x 5.85, gable to the street
    g = Kit(61); x0, x1, z0, z1 = -2.5, 2.5, -2.0, Z1; cz = (z0 + z1) / 2; h = 2.45; top = F + h; t = .14; rise = 1.9
    for x in (-2.35, 0, 2.35):
        for z in (z0 + .15, cz, z1 - .15): g.box((x, F / 2 - .45, z), (.5, F + .82, .5), 'masonry', None, .6, .04)
    for z in (z0 + .1, z1 - .1): g.box((0, F - .13, z), (5.1, .2, .2), 'planks_dark', None, .6, .02)
    for x in (-2.4, 2.4): g.box((x, F - .13, cz), (.2, .2, z1 - z0), 'planks_dark', None, .6, .02)
    g.box((0, F - .3, cz), (4.9, .5, z1 - z0 - .1), 'planks_dark', None, .5, shade=.35)
    for i in range(20): g.box((-2.375 + i * .25, F - .02 + random.uniform(-.003, .003), cz), (.243, .05, z1 - z0), 'planks', None, .6, shade=random.uniform(.5, .8))
    def boards(axis, fixed, a, b, y0, y1, n):   # upright boards, each its own length and shade
        for i in range(n):
            u = a + (b - a) * (i + .5) / n; w = abs(b - a) / n - .008; lo = y0 - random.uniform(0, .05); c0 = ((u, (lo + y1) / 2, fixed), (w, y1 - lo, t * random.uniform(.32, .5))) if axis == 'x' else ((fixed, (lo + y1) / 2, u), (t * random.uniform(.32, .5), y1 - lo, w)); g.box(*c0, 'planks', None, .6, .006, random.uniform(.5, .88))
    boards('z', x0, z0, z1, F - .05, top, 24); boards('z', x1, z0, z1, F - .05, top, 24); boards('x', z0, x0, .25, F - .05, top, 11); boards('x', z0, 1.45, x1, F - .05, top, 4); boards('x', z0, .25, 1.45, F + 2.2, top, 5)
    boards('x', z1, x0, -2.0, F - .05, top, 2); boards('x', z1, -.62, -.9, F - .05, top, 1); boards('x', z1, -2.0, -.9, F - .05, F + .95, 5); boards('x', z1, -2.0, -.9, F + 1.95, top, 5); boards('x', z1, .62, x1, F - .05, top, 8); boards('x', z1, -.62, .62, F + 2.2, top, 5)
    q = [(-2.0, F + .95, z1), (-.9, F + .95, z1), (-.9, F + 1.95, z1), (-2.0, F + 1.95, z1)]; g.plane(q, 'shop_glass')
    for x in (-2.0, -1.45, -.9): g.beam((x, F + .9, z1), (x, F + 2.0, z1), .08 if x != -1.45 else .04, 'planks_dark', .2)
    for y in (F + .95, F + 1.95): g.beam((-2.1, y, z1), (-.8, y, z1), .08, 'planks_dark', .22)
    g.beam((-2.0, F + 1.45, z1), (-.9, F + 1.45, z1), .035, 'planks_dark')
    for s, x in ((-1, -2.0), (1, -.9)):   # shutters stand open
        g.push((x, F + .95, z1 + .09), rotm('Y', -s * .35)); [g.box((s * (.07 + i * .13), .5, 0), (.12, .98, .03), 'planks', None, .8, .004, random.uniform(.6, .85)) for i in range(4)]; [g.box((s * .26, yy, .025), (.46, .07, .02), 'planks_dark') for yy in (.2, .8)]; g.pop()
    for x in (x0, x1):
        for z in (z0, z1): g.beam((x, F - .1, z), (x, top + .05, z), .2, 'planks_dark', bevel=.018)
        for y in (F + .05, F + 1.25, top - .04): g.beam((x + (.07 if x > 0 else -.07), y, z0), (x + (.07 if x > 0 else -.07), y, z1), .11, 'planks_dark', .07)
        g.beam((x + (.08 if x > 0 else -.08), F + .1, z0 + .2), (x + (.08 if x > 0 else -.08), top - .1, z0 + 2.2), .1, 'planks_dark', .06)
    for x in (-.68, .68): g.beam((x, F, z1), (x, F + 2.25, z1), .13, 'planks_dark', .2, bevel=.012)
    g.beam((-.78, F + 2.26, z1), (.78, F + 2.26, z1), .13, 'planks_dark', .22, bevel=.012)
    for z in (z0, z1): g.beam((x0 - .12, top + .04, z), (x1 + .12, top + .04, z), .17, 'planks_dark', .19, bevel=.015)
    for z, sg in ((z1, 1), (z0, -1)):   # gables
        for i in range(20):
            x = -2.375 + i * .25; yy = top + rise * (1 - abs(x) / 2.5) + .02; g.box((x, (top + yy) / 2, z), (.242, yy - top, .06), 'planks', None, .6, .004, random.uniform(.5, .85))
        g.beam((0, top, z + sg * .05), (0, top + rise, z + sg * .05), .14, 'planks_dark', .08)
    for z in (z0 + 1.0, cz, z1 - 1.2): g.beam((x0, top + .04, z), (x1, top + .04, z), .15, 'planks_dark', .15); [g.beam((s * 2.5, top, z), (0, top + rise, z), .11, 'planks_dark') for s in (-1, 1)]
    g.push((0, 0, cz), rotm('Y', pi / 2)); L = (z1 - z0) / 2; shakes(g, -L - .75, L + .4, top - .3, top + rise + .06, 2.5 + .42); g.pop()
    for z in (z1 + .73, z0 - .38):
        for s in (-1, 1): g.beam((s * 2.94, top - .32, z), (0, top + rise + .1, z), .16, 'planks_dark', .06)
    for s in (-1, 1): g.beam((s * 2.3, F + 1.75, z1 + .05), (s * 2.3, top + .12, z1 + .62), .1, 'planks_dark')
    # stoop with two steps and the sign
    g.box((0, F - .06, z1 + .5), (2.3, .08, .9), 'planks', None, .6, .008, .75); g.box((0, F / 2 - .3, z1 + .45), (2.0, F + .4, .7), 'masonry', None, .5)
    g.box((0, F - .2, z1 + 1.1), (1.9, .14, .36), 'masonry', None, .5, .03)
    g.beam((1.75, F + 2.15, z1 + .05), (1.75, F + 2.15, z1 + .7), .045, IRON); [g.beam((1.75, F + 2.15, z1 + z), (1.75, F + 2.0, z1 + z), .014, IRON) for z in (.25, .6)]; g.box((1.75, F + 1.78, z1 + .42), (.045, .44, .5), 'planks_dark', None, .9, .012)
    for s in (-1, 1): g.push((1.75 + s * .026, F + 1.78, z1 + .42), rotm('Z', -s * pi / 2)); g.lathe([(.12, 0), (.13, .007), (.115, .012), (.1, .008)], BRASS, 16, close=False); g.lathe([(.04, 0), (.044, .01), (0, .013)], BRASS, 9); g.pop()
    s = Kit(9); m = g; g = s; boards('x', z0, .25, 1.45, F - .05, F + 2.2, 5); g.beam((.25, F + 1.2, z0 - .06), (1.45, F + 1.2, z0 - .06), .1, 'planks_dark', .06)
    o = Kit(9); [o.beam((x, F, z0), (x, F + 2.2, z0), .11, 'planks_dark', .2, bevel=.012) for x in (.25, 1.45)]; o.beam((.14, F + 2.24, z0), (1.56, F + 2.24, z0), .12, 'planks_dark', .22, bevel=.012); o.box((.85, F - .02, z0), (1.2, .06, .4), 'planks', None, .6, shade=.7)
    return {'hut': (m, (0, 0, 0)), 'north_shut': (s, (0, 0, 0)), 'north_open': (o, (0, 0, 0))}

@model
def annex():  # a room against a wall of the shop: 5 wide along x, 4.4 deep towards +z, open on the side of the wall (z=0), lean-to roof
    g = Kit(77); W, D = 5.0, 4.4; hw, he = 2.62, 2.08; hx = W / 2; hi = lambda z: F + hw + (he - hw) * z / D
    g.box((0, F / 2 - .75, D / 2 + .06), (W + .3, F + 1.40, D + .1), 'masonry', None, .4)
    for i in range(int(W / .25)): g.box((-hx + .125 + i * .25, F - .02 + random.uniform(-.003, .003), D / 2), (.243, .06, D), 'planks', None, .6, shade=random.uniform(.6, .82))
    for x, wz in ((-hx, (1.6, 2.8)), (hx, (1.6, 2.8))):   # side walls follow the slope of the roof in short pieces
        n = 11
        for i in range(n):
            a, b = D * i / n + (.12 if i == 0 else 0), D * (i + 1) / n; m = (a + b) / 2; t = hi(m) + .02; win = wz[0] - .01 < a and b < wz[1] + .01
            for lo, up in (((F - .1, F + .95), (F + 1.75, t)) if win else ((F - .1, t),)): g.box((x, (lo + up) / 2, m), (.18, up - lo, b - a), 'plaster', None, .35)
        window(g, 2.2, F + 1.35, x, 1.2, .8, 'z', 3, 1 if x > 0 else -1); sg = 1 if x > 0 else -1
        for z in (.2, 1.5, 2.9, D): g.beam((x + sg * .08, F - .05, z), (x + sg * .08, hi(z), z), .17, 'planks_dark', .1, bevel=.012)
        g.beam((x + sg * .08, F + .03, .1), (x + sg * .08, F + .03, D), .18, 'planks_dark', .12); g.beam((x + sg * .08, hi(.1), .1), (x + sg * .08, hi(D), D), .17, 'planks_dark', .12)
    wall(g, (-hx, D), (hx, D), F - .1, F + he, [(-.7, .7, F + .95, F + 1.75)], 'plaster', .18); window(g, 0, F + 1.35, D, 1.4, .8, 'x', 4)
    for y in (F + .03, F + he): g.beam((-hx, y, D + .08), (hx, y, D + .08), .18, 'planks_dark', .12, bevel=.012)
    for x in (-hx, -.85, .85, hx): g.beam((x, F - .05, D + .08), (x, F + he, D + .08), .17, 'planks_dark', .1, bevel=.012)
    for x in (-hx + .1, -1.25, 0, 1.25, hx - .1): g.beam((x, F + hw - .02, .1), (x, hi(D + .3) - .0, D + .35), .13, 'planks_dark', .1)
    x0, x1 = -hx - .3, hx + .3; a, b = V((0, hi(D + .5) + .09, D + .5)), V((0, F + hw + .12, .08)); n = 7; d = (b - a) / n
    for i in range(n):
        x = x0
        while x < x1 - .01:
            w = min(random.uniform(.45, .95), x1 - x); l = random.uniform(1.15, 1.32) if i < n - 1 else 1.0; lo, up = a + d * i + V((0, .08, 0)), a + d * (i + l) + V((0, .02, 0)); sh = random.uniform(.58, .98)
            g.plane([(x, lo.y, lo.z), (x + w, lo.y, lo.z), (x + w, up.y, up.z), (x, up.y, up.z)], 'shingle', .45, shade=sh); g.plane([(x, lo.y - .06, lo.z), (x + w, lo.y - .06, lo.z), (x + w, lo.y, lo.z), (x, lo.y, lo.z)], 'shingle', .45, shade=sh * .5); x += w
    g.plane([(x0, a.y - .02, a.z), (x1, a.y - .02, a.z), (x1, b.y - .05, b.z), (x0, b.y - .05, b.z)][::-1], 'planks', .5, shade=.55)
    return {'annex': (g, (0, 0, 0))}

@model
def counter_small():  # 1.6 wide, .6 deep, top at 1.0
    g = Kit(62)
    for i in range(3): g.box((0, .975, -.2 + i * .2), (1.66, .045, .195), 'planks', None, .7, .006, random.uniform(.7, .9))
    for x in (-.72, .72):
        for z in (-.22, .22): g.beam((x, 0, z), (x, .95, z), .08, 'planks_dark', bevel=.008)
    for i in range(7): g.box((-.66 + i * .22, .52, .235), (.21, .78, .025), 'planks', None, .7, .004, random.uniform(.5, .85))
    for y in (.2, .86): g.box((0, y, .26), (1.55, .08, .025), 'planks_dark', None, .8, .005)
    g.box((0, .45, -.05), (1.46, .03, .4), 'planks', None, .7, .004, .7); g.box((-.4, .57, -.05), (.36, .2, .28), 'planks', None, .8, .01)
    return {'counter_small': (g, (0, 0, 0))}

@model
def cookhouse():  # open kitchen shelter: roof on posts, floor of flat stones, solid wall behind the hearth (left)
    g = Kit(63); w, d = 2.75, 2.35; top = 2.5; rise = 1.75
    for i in range(9):
        for j in range(8): g.box((-2.6 + i * .65 + (j % 2) * .15 - .08, -.02, -2.28 + j * .65), (.6 + random.uniform(-.03, .03), .14 + random.uniform(-.006, .006), .6 + random.uniform(-.03, .03)), 'masonry', None, .5, .015, random.uniform(.6, .95))
    g.box((0, -.2, 0), (5.7, .42, 5.0), 'masonry', None, .5, shade=.5)
    a = .62   # sloped edge, so that nobody trips
    q = [(-2.85, .03, -2.5), (2.85, .03, -2.5), (2.85, .03, 2.5), (-2.85, .03, 2.5)]; o = [(-2.85 - a, -.22, -2.5 - a), (2.85 + a, -.22, -2.5 - a), (2.85 + a, -.22, 2.5 + a), (-2.85 - a, -.22, 2.5 + a)]
    for i in range(4): j = (i + 1) % 4; g.plane([q[i], q[j], o[j], o[i]], 'masonry', .5, shade=.6)
    wall(g, (-w, -d), (-w, d), -.3, top, [], 'masonry', .3, 'z')
    for x, z in ((-w, -d), (-w, d), (0, -d), (0, d), (w, -d), (w, d)):
        g.beam((x, -.3, z), (x, top + .05, z), .2, 'planks_dark', bevel=.02); g.box((x, .1, z), (.32, .24, .32), 'masonry', None, .6, .02)
        for s in (-1, 1):
            if abs(x + s * .6) < w: g.beam((x, top - .65, z), (x + s * .6, top, z), .1, 'planks_dark')
    for z in (-d, d): g.beam((-w - .2, top + .08, z), (w + .2, top + .08, z), .2, 'planks_dark', bevel=.015)
    for x in (-w, -.95, .95, w):
        g.beam((x, top + .08, -d), (x, top + .08, d), .17, 'planks_dark', bevel=.012); g.beam((x, top, 0), (x, top + rise, 0), .13, 'planks_dark')
        for s in (-1, 1): g.beam((x, top + .08, s * d), (x, top + rise + .05, 0), .12, 'planks_dark')
    for i in range(15): g.box((w - .02, .55, -d + .15 + i * .17), (.03, .75, .15), 'planks', None, .7, .004, random.uniform(.55, .85)) if i < 9 else None
    shakes(g, -w - .45, w + .45, top - .22, top + rise + .1, d + .55)
    g.box((-w - .5, 2.5, 0), (.85, 5.6, 1.5), 'masonry', None, .45, .03); g.box((-w - .5, 5.75, 0), (.65, 1.1, .95), 'masonry', None, .45, .03, taper=(.92, .92)); g.box((-w - .5, 6.33, 0), (.8, .14, 1.05), 'masonry', None, .45, .03)
    return {'cookhouse': (g, (0, 0, 0))}

@model
def camp_table():  # a board on two stumps for the first kitchen, top at .9
    g = Kit(64)
    for x in (-.62, .62): g.lathe([(.23, 0), (.2, .1), (.19, .7), (.2, .86)], 'planks_dark', 12, (x, 0, 0), jitter=.08, seed=x)
    for i in range(3): g.box((0, .88, -.24 + i * .24), (1.7, .045, .232), 'planks', None, .7, .008, random.uniform(.7, .95))
    return {'camp_table': (g, (0, 0, 0))}

@model
def door():
    g = Kit(2); w = 1.2; h = 2.17; o = (-.6, F, Z1)
    for i in range(5): g.box((-.6 + w * (i + .5) / 5, F + h / 2 + .01, Z1), (w / 5 - .008, h, .055), 'planks_dark', None, .9, .006, random.uniform(.85, 1.1))
    for y in (.3, 1.1, 1.9): g.box((0, F + y, Z1 - .045), (w - .1, .13, .035), 'planks', None, .8, .006)
    for y in (.3, 1.9): g.box((-.25, F + y, Z1 + .035), (.68, .05, .012), IRON); g.blob((.1, F + y, Z1 + .036), (.05, .05, .01), IRON, 1)
    for s in (-1, 1): g.tube([(.47, F + .95, Z1 + s * .03), (.47, F + .97, Z1 + s * .09), (.47, F + 1.13, Z1 + s * .09), (.47, F + 1.15, Z1 + s * .03)], .012, IRON, 7)
    return {'door': (g, o)}

def item_board(g, y, w, d, z=0): g.box((0, y, z), (w, .035, d), 'planks', None, .7, .006)
@model
def shelf():  # 2.0 wide, .46 deep, back at z=-.23, three boards at .55 1.05 1.55
    g = Kit(3)
    for x in (-1.0, 1.0): g.box((x, 1.02, 0), (.05, 2.04, .46), 'planks_dark', None, .8, .008)
    for y in (.1, .55, 1.05, 1.55): item_board(g, y, 1.95, .44)
    g.box((0, 2.05, 0), (2.14, .05, .52), 'planks_dark', None, .8, .012); g.box((0, 1.98, .2), (1.95, .1, .03), 'planks_dark', None, .8, .006)
    for i in range(9): g.box((-.88 + i * .22, 1.04, -.215), (.212, 1.95, .02), 'planks', None, .7, 0, random.uniform(.55, .75))
    for y in (.55, 1.05, 1.55): g.box((0, y + .03, .225), (1.95, .05, .015), 'planks_dark', None, .8, .004)
    for x in (-.33, .33): g.box((x, .8, -.02), (.02, .5, .4), 'planks') if False else None
    for y in (.6, 1.1, 1.6):   # price tags
        for x in (-.65, 0, .65): g.box((x, y - .02, .237), (.11, .055, .006), c('c4b48c', 95), None, 1, 0)
    for i in range(3): g.lathe([(.09, .12), (.13, .13), (.15, .25), (.14, .32), (.15, .34), (.13, .33)], c(('8a6a3c', '7a5a34', '94703e')[i], 95), 14, (-.65 + i * .62, 0, .02), jitter=.05, close=False); g.lathe([(.135, .3), (0, .31)], c('3a3022', 95), 14, (-.65 + i * .62, 0, .02), close=False)
    return {'shelf': (g, (0, 0, 0))}
@model
def table_display():  # 1.7 x .95, top at .78, small riser
    g = Kit(4)
    for i in range(5): g.box((0, .76, -.38 + i * .19), (1.7, .04, .184), 'planks', None, .7, .006, random.uniform(.85, 1.05))
    for x in (-.75, .75):
        for z in (-.38, .38): g.beam((x, 0, z), (x, .74, z), .085, 'planks_dark', bevel=.01)
        g.beam((x, .2, -.38), (x, .2, .38), .06, 'planks_dark')
    g.beam((-.75, .2, 0), (.75, .2, 0), .06, 'planks_dark'); g.box((0, .69, .4), (1.55, .1, .03), 'planks_dark', None, .8); g.box((0, .69, -.4), (1.55, .1, .03), 'planks_dark', None, .8)
    g.box((0, .785, 0), (.62, .006, 1.02), 'cloth_red', None, 1.5); 
    for s in (-1, 1): g.box((0, .68, s * .51), (.62, .21, .006), 'cloth_red', None, 1.5)
    return {'table_display': (g, (0, 0, 0))}
@model
def counter():  # 2.6 wide along x, .7 deep, top at 1.0; front towards +z
    g = Kit(5); g.box((0, .97, 0), (2.7, .06, .76), 'planks_dark', None, .8, .014); g.box((0, .06, .02), (2.5, .12, .58), 'planks_dark')
    for i in range(12): g.box((-1.19 + i * .2165, .53, .27), (.208, .82, .03), 'planks', None, .7, .006, random.uniform(.7, .95))
    for x in (-1.27, 1.27): g.box((x, .5, 0), (.07, .92, .62), 'planks_dark', None, .8, .01); 
    for y in (.17, .88): g.box((0, y, .295), (2.5, .09, .03), 'planks_dark', None, .8, .008)
    g.box((0, .5, -.1), (2.5, .035, .4), 'planks', None, .7)
    for i in range(3): g.box((-.75 + i * .6, .28, -.1), (.36, .3, .3), 'planks', None, .8, .01)
    # scale
    g.push((.95, 1.0, -.04)); g.lathe([(.09, 0), (.085, .02), (.03, .035), (.012, .06), (.012, .3), (.02, .31), (0, .33)], BRASS, 14); g.beam((-.2, .29, 0), (.2, .27, 0), .012, BRASS)
    for x, y in ((-.2, .1), (.2, .08)):
        g.lathe([(0, y), (.05, y + .005), (.075, y + .022), (.07, y + .024)], BRASS, 16, (x, 0, 0), close=False); [g.tube([(x + math.cos(a) * .072, y + .022, math.sin(a) * .072), (x, y + .19, 0)], .0018, BRASS, 4) for a in (0, 2.1, 4.2)]
    g.pop()
    return {'counter': (g, (0, 0, 0))}
@model
def ledger():
    g = Kit(6); g.box((0, .012, 0), (.42, .02, .3), c('4a2a1c', 60), None, 1, .004)
    for s in (-1, 1): g.push((s * .1, .028, 0), rotm('Z', -s * .05)); g.box((0, 0, 0), (.19, .02, .27), c('cfc09a', 95), None, 1, .004); [g.beam((-.07, .0108, -.1 + i * .022), (random.uniform(.0, .075), .0108, -.1 + i * .022), .0022, c('3a2c20')) for i in range(9)]; g.pop()
    g.lathe([(.03, 0), (.034, .01), (.032, .035), (.012, .05), (.014, .06)], c('1c2024', 20), 14, (.29, 0, -.08)); g.leaf((.29, .05, -.08), (.3, 1, -.25), .26, .045, c('d8d4c8', 90), up=(0, 0, 1), droop=.1, fold=.1, segs=6)
    return {'ledger': (g, (0, 0, 0))}
@model
def coinbox():
    g = Kit(7); g.box((0, .06, 0), (.24, .12, .17), 'planks_dark', None, 1.2, .008); g.box((0, .125, 0), (.25, .015, .18), 'planks_dark', None, 1.2, .004); g.box((0, .134, 0), (.07, .003, .012), BK)
    for x in (-.09, .09): g.box((x, .066, 0), (.02, .137, .184), IRON)
    g.box((0, .08, .09), (.045, .05, .012), BRASS, None, 1, .003); return {'coinbox': (g, (0, 0, 0))}
@model
def storage_rack():  # 2.2 wide
    g = Kit(8)
    for x in (-1.08, 0, 1.08):
        for z in (-.27, .27): g.beam((x, 0, z), (x, 2.1, z), .075, 'planks_dark', bevel=.008)
    for y in (.2, .85, 1.5, 2.05):
        for i in range(3): g.box((0, y, -.2 + i * .2), (2.24, .035, .19), 'planks', None, .7, .005, random.uniform(.7, .95))
    def crate(x, y, z, w, h, d, r=0):
        g.push((x, y, z), rotm('Y', r)); 
        for k in range(3):
            yy = h * (k + .5) / 3
            for s in (-1, 1): g.box((0, yy, s * d / 2), (w, h / 3 - .012, .018), 'planks', None, .9, 0, random.uniform(.75, 1.05)); g.box((s * w / 2, yy, 0), (.018, h / 3 - .012, d), 'planks', None, .9, 0, random.uniform(.75, 1.05))
        for s in (-1, 1):
            for q in (-1, 1): g.box((s * (w / 2 - .02), h / 2, q * (d / 2 - .02)), (.035, h, .035), 'planks_dark')
        g.box((0, .02, 0), (w, .02, d), 'planks', shade=.6); g.box((0, h * .72, 0), (w - .03, .02, d - .03), c('4a3c2a', 95)); g.pop()
    crate(-.75, .22, 0, .5, .34, .42, .05); crate(.62, .22, 0, .62, .4, .44, -.06); crate(-.55, 1.52, 0, .55, .3, .4, .04)
    for x, y, h in ((.35, .87, .3), (.62, .87, .36), (.9, .87, .27)): g.lathe([(h * .3, 0, .7), (h * .38, h * .2), (h * .4, h * .55), (h * .26, h * .85), (h * .25, h * .95), (h * .3, h)], CLAY, 14, (x, y, 0), jitter=.04); g.lathe([(h * .28, h * .95), (h * .3, h * 1.04), (0, h * 1.07)], c('b8a67c', 95), 12, (x, y, 0), jitter=.1)
    for x in (-.8, -.45): g.blob((x, 1.0, 0), (.17, .15, .16), c('a08c62', 95), 3, .2, 2, 3, flat_bottom=.85); g.lathe([(.035, 1.12), (.06, 1.2), (.05, 1.21)], c('a08c62', 95), 9, (x, 0, 0), jitter=.3)
    g.push((.6, 1.62, 0), rotm('X', pi / 2)); g.tube([(math.cos(i / 20 * 2 * pi) * (.13 + .02 * ((i // 20) % 2)), math.sin(i / 20 * 2 * pi) * (.13 + .02 * ((i // 20) % 2)), i * .0012) for i in range(110)], .013, c('9a8458', 95), 6); g.pop()
    return {'storage_rack': (g, (0, 0, 0))}
def chest(w, h, d, wood, band, frost=False):
    g, l = Kit(9), Kit(10); bh = h * .62
    for i in range(3):
        y = bh * (i + .5) / 3
        for s in (-1, 1): g.box((0, y, s * d / 2), (w, bh / 3 - .006, .035), wood, None, .9, .004, random.uniform(.8, 1.05)); g.box((s * w / 2, y, 0), (.035, bh / 3 - .006, d), wood, None, .9, .004, random.uniform(.8, 1.05))
    g.box((0, .02, 0), (w, .04, d), wood); g.box((0, bh * .55, 0), (w - .05, .02, d - .05), c('5a6a70', 60) if frost else BK)
    for x in (-w * .36, w * .36): g.box((x, bh / 2, 0), (.045, bh + .01, d + .05), band)
    if frost: [g.blob((random.uniform(-.4, .4) * w, bh * .62, random.uniform(-.35, .35) * d), random.uniform(.04, .08), c('b8ccd4', 15), 1, .2, 2, i, cuts=7) for i in range(12)]
    n = 7; r = d / 2 + .018; lh = h - bh; prof = [(math.cos(pi * i / n) * r, math.sin(pi * i / n) * lh) for i in range(n + 1)]
    for i in range(n):
        (z0, y0), (z1, y1) = prof[i], prof[i + 1]; l.plane([(-w / 2 - .018, bh + y0, z0), (w / 2 + .018, bh + y0, z0), (w / 2 + .018, bh + y1, z1), (-w / 2 - .018, bh + y1, z1)], wood, .9, True, random.uniform(.8, 1.05))
        for x in (-w * .36, w * .36): l.plane([(x - .025, bh + y0 * 1.04 + .004, z0 * 1.03), (x + .025, bh + y0 * 1.04 + .004, z0 * 1.03), (x + .025, bh + y1 * 1.04 + .004, z1 * 1.03), (x - .025, bh + y1 * 1.04 + .004, z1 * 1.03)], band)
    for s in (-1, 1): l.plane([(s * (w / 2 + .017), bh + y, z) for z, y in (prof if s < 0 else prof[::-1])], wood, .9, True)
    l.box((0, bh, d / 2 + .03), (.09, .13, .02), BRASS, None, 1, .004); return {'body': (g, (0, 0, 0)), 'lid': (l, (0, bh, -d / 2))}
@model
def chest_wood(): return chest(1.0, .72, .6, 'planks', IRON)
@model
def chest_cold(): return chest(1.15, .82, .66, 'masonry', IRON, True)
@model
def crate_delivery():
    g = Kit(12); w, h, d = 1.1, .62, .8
    for k in range(4):
        for s in (-1, 1): g.box((0, h * (k + .5) / 4, s * d / 2), (w, h / 4 - .015, .025), 'planks', None, .8, .004, random.uniform(.7, 1.05)); g.box((s * w / 2, h * (k + .5) / 4, 0), (.025, h / 4 - .015, d), 'planks', None, .8, .004, random.uniform(.7, 1.05))
    for s in (-1, 1):
        for q in (-1, 1): g.box((s * (w / 2 + .01), h / 2, q * (d / 2 + .01)), (.06, h + .04, .06), 'planks_dark', None, .8, .006)
    g.box((0, .03, 0), (w, .04, d), 'planks'); g.box((0, h * .5, 0), (w - .04, .03, d - .04), c('8a7448', 95)); [g.leaf((random.uniform(-.45, .45), h * .52, random.uniform(-.3, .3)), (random.uniform(-1, 1), .5, random.uniform(-1, 1)), .16, .012, c('b09a58', 95), droop=.6) for _ in range(60)]
    g.box((0, .32, d / 2 + .02), (.34, .22, .01), c('c4b48c', 95)); return {'crate': (g, (0, 0, 0))}

# ---------------------------------------------------------------- kitchen
def stones(g, x0, x1, y0, y1, z, d, rng=.12):
    y = y0
    while y < y1 - .02:
        h = min(random.uniform(.16, .26), y1 - y); x = x0
        while x < x1 - .02: w = min(random.uniform(.22, .46), x1 - x); g.box((x + w / 2, y + h / 2, z + random.uniform(-.012, .018)), (w - .014, h - .014, d), 'masonry', None, .6, .022, random.uniform(.6, 1.0)); x += w
        y += h
@model
def hearth():  # back on z=-.55, opening towards +z, 2.4 wide, 1.1 deep; fire bed at y .3, bread oven on the right
    g = Kit(13); 
    stones(g, -1.2, 1.2, 0, .28, .02, 1.12)
    g.box((0, .14, -.02), (2.36, .26, 1.08), 'masonry', None, .5, shade=.35)
    stones(g, -1.2, -.92, .28, 1.5, 0, 1.0); stones(g, .22, 1.2, .28, .62, 0, 1.0); stones(g, .22, .38, .62, 1.18, 0, 1.0); stones(g, 1.02, 1.2, .62, 1.18, 0, 1.0); stones(g, .22, 1.2, 1.18, 1.5, 0, 1.0)
    g.box((-.36, .9, -.48), (1.2, 1.3, .1), 'masonry', None, .6, shade=.22); g.box((.7, .9, -.05), (.66, .58, .7), BK)   # sooty back, oven mouth
    for i in range(7): a = pi * (i + .5) / 7; g.push((.7 + math.cos(a) * .33, .88 + math.sin(a) * .3, .49), rotm('Z', a - pi / 2)); g.box((0, .03, 0), (.16, .13, .1), 'masonry', None, .6, .015, random.uniform(.7, 1)); g.pop()
    g.box((-.36, 1.58, .3), (1.5, .2, .34), 'planks_dark', None, .6, .02); g.box((0, 1.72, .08), (2.56, .1, 1.22), 'planks_dark', None, .6, .015)
    for i in range(6): t = i / 6; stones(g, -1.1 + t * .45, 1.1 - t * .45, 1.77 + i * .22, 1.99 + i * .22, -.1 - t * .17, .86 - t * .36)
    # fire irons, ash and logs
    g.blob((-.35, .3, -.02), (.42, .05, .32), c('4a4642', 100), 3, .3, 3, flat_bottom=0)
    for x in (-.62, -.08): g.beam((x, .3, .28), (x, .52, .28), .025, IRON); g.beam((x, .4, -.3), (x, .4, .3), .022, IRON); g.blob((x, .54, .28), .026, IRON, 1)
    for i, (x, y, z, a) in enumerate(((-.35, .43, .1, .06), (-.35, .43, -.1, -.08), (-.33, .53, 0, .12))): g.push((x, y, z), rotm('Y', a)); g.tube([(-.36, 0, 0), (0, .01, 0), (.36, 0, 0)], [.05, .056, .046], 'bark_oak', 8, uvs=2, shade=.35); g.pop()
    for i in range(16): g.blob((-.35 + random.uniform(-.28, .28), .34 + random.uniform(0, .05), random.uniform(-.18, .2)), random.uniform(.02, .04), 'glow_ember' if i % 2 else BK, 1, .3, 3, i, cuts=5)
    # crane for the pot
    g.beam((-.86, .32, -.3), (-.86, 1.42, -.3), .04, IRON); g.beam((-.86, 1.34, -.3), (-.34, 1.34, .02), .03, IRON); g.beam((-.86, 1.0, -.3), (-.5, 1.33, -.08), .02, IRON)
    # trivet over embers on the right shelf of the hearth for the pan
    for i, (x, y, z) in enumerate(((-1.06, 1.77, .35), (-.82, 1.77, .42), (.95, 1.77, .4))): r = (.06, .045, .07)[i]; g.lathe([(r * .8, 0, .7), (r, .02), (r * .9, r * 2.2), (r * .6, r * 2.6), (r * .7, r * 2.8)], (CLAY, c('4a5258', 45), c('7a6a4a', 60))[i], 12, (x, y, z))
    return {'hearth': (g, (0, 0, 0))}
@model
def oven_door():
    g = Kit(14); g.lathe([(0, 0)], IRON) if False else None; vs = [(-.29, 0), (.29, 0)] + [(math.cos(pi * i / 8) * .29, .28 + math.sin(pi * i / 8) * .27) for i in range(9)]
    g.plane([(x, y, .015) for x, y in vs], IRON, 1, True); g.plane([(x, y, -.015) for x, y in vs], IRON, 1, True); g.tube([(-.08, .3, .015), (-.08, .3, .06), (.08, .3, .06), (.08, .3, .015)], .01, IRON, 6); [g.box((0, y, .02), (.5, .03, .012), IRON) for y in (.1, .4)]
    return {'oven_door': (g, (-.29, 0, 0))}
@model
def cauldron():  # origin at the bottom centre, rim at .34
    g = Kit(15); g.lathe([(.06, .0, .6), (.17, .03), (.235, .11), (.245, .2), (.215, .29), (.21, .32), (.235, .34), (.235, .355), (.205, .35), (.19, .3, .6), (.215, .2, .5), (.17, .08, .4), (0, .05, .35)], IRON, 24)
    for a in (.5, 2.6, 4.7): g.beam((math.cos(a) * .16, .03, math.sin(a) * .16), (math.cos(a) * .2, -.06, math.sin(a) * .2), .025, IRON)
    g.tube([(math.cos(pi * i / 12) * .235, .33 + math.sin(pi * i / 12) * .3, 0) for i in range(13)], .009, IRON, 6); g.tube([(0, .62, 0), (0, .8, 0), (.02, .84, 0), (.04, .82, 0)], .009, IRON, 6); return {'cauldron': (g, (0, 0, 0))}
@model
def pan():
    g = Kit(16); g.lathe([(.13, 0, .7), (.165, .012), (.185, .05), (.18, .05), (.16, .018, .7), (0, .012, .7)], IRON, 24); g.tube([(.18, .042, 0), (.26, .062, 0), (.46, .075, 0)], [.011, .01, .013], IRON, 7); 
    for a in (0.6, 2.7, 4.8): g.beam((math.cos(a) * .14, .0, math.sin(a) * .14), (math.cos(a) * .17, -.14, math.sin(a) * .17), .016, IRON)
    g.tube([(math.cos(i / 16 * 2 * pi) * .15, -.005, math.sin(i / 16 * 2 * pi) * .15) for i in range(17)], .008, IRON, 5); return {'pan': (g, (0, 0, 0))}
@model
def prep_table():  # 2.3 x .95, top at .9
    g = Kit(17)
    for i in range(5): g.box((0, .875, -.39 + i * .195), (2.3, .055, .19), 'planks', None, .7, .008, random.uniform(.9, 1.1))
    for x in (-1.02, 1.02):
        for z in (-.36, .36): g.beam((x, 0, z), (x, .85, z), .1, 'planks_dark', bevel=.012)
    for z in (-.36, .36): g.box((0, .79, z), (2.05, .11, .035), 'planks_dark', None, .8)
    for i in range(4): g.box((0, .24, -.27 + i * .18), (2.1, .03, .16), 'planks', None, .7, .004, random.uniform(.65, .9))
    g.lathe([(.13, 0, .7), (.16, .05), (.165, .14), (.12, .22), (.13, .24)], CLAY, 16, (-.75, .255, 0)); g.lathe([(.11, 0, .7), (.14, .06), (.14, .15), (.1, .2), (.11, .22)], c('4a5258', 45), 16, (-.42, .255, .05)); g.box((.1, .34, 0), (.42, .17, .3), 'planks', None, .9, .008)
    g.lathe([(.12, .0), (.2, .03), (.23, .12), (.22, .12)], c('7a5a34', 95), 18, (.7, .255, 0), jitter=.04); [g.blob((.7 + math.cos(i * 2.4) * .024 * i ** .5 * 2, .36, math.sin(i * 2.4) * .024 * i ** .5 * 2), .045, c(('a8622e', 'd8c4c8', '8ea56a')[i % 3], 60), 2, .1) for i in range(9)]
    return {'prep_table': (g, (0, 0, 0))}
@model
def cutting_board():
    g = Kit(18); g.box((0, .018, 0), (.52, .034, .34), PALE, None, 1, .008); 
    for i in range(14): x = random.uniform(-.2, .16); z = random.uniform(-.1, .1); g.beam((x, .0356, z - .05), (x + random.uniform(-.02, .02), .0356, z + .05), .0016, c('6a4a2a', 95), .0008)
    g.lathe([(.018, .034), (.019, .0362), (0, .0362)], BK, 10, (.225, 0, -.0)); return {'cutting_board': (g, (0, 0, 0))}
@model
def cleaver():  # blade edge down along x, handle to +x, origin at the edge centre
    g = Kit(19); m = c('8a8c8e', 25, True); g.add([(-.11, 0, 0), (.09, 0, 0), (.09, .085, .003), (-.1, .085, .003), (.09, .085, -.003), (-.1, .085, -.003)], [(0, 1, 2, 3), (1, 0, 5, 4), (3, 2, 4, 5), (1, 4, 2), (0, 3, 5)], [[(0, 0)] * 4] * 3 + [[(0, 0)] * 3] * 2, m, False)
    g.box((.16, .07, 0), (.15, .03, .024), 'planks_dark', None, 1, .007); return {'cleaver': (g, (0, 0, 0))}
@model
def mixing_bowl():
    g = Kit(20); g.lathe([(.07, 0, .6), (.08, .008), (.15, .06), (.185, .13), (.192, .14), (.182, .14), (.145, .065, .75), (.07, .02, .6), (0, .016, .6)], c('9a8a6c', 45), 26, jitter=.02); g.lathe([(.176, .108), (.181, .11), (.186, .128)], c('4a6474', 40), 26, close=False); return {'mixing_bowl': (g, (0, 0, 0))}
@model
def ladle():
    g = Kit(21); g.lathe([(0, 0, .7), (.03, .008), (.042, .03), (.038, .032), (.02, .012, .6)], 'planks', 12, close=False); g.tube([(.036, .026, 0), (.06, .1, 0), (.075, .42, 0)], [.008, .008, .01], 'planks', 7, uvs=2); return {'ladle': (g, (0, 0, 0))}
@model
def water_barrel():
    g = Kit(22); g.lathe([(.27, 0, .7), (.33, .25), (.345, .45), (.33, .65), (.29, .88), (.275, .88), (.31, .65, .6)], 'planks', 16, uvs=1.2, uscale=3, close=False); g.lathe([(.29, .8), (0, .801)], 'water_dark', 16, close=False)
    for y, r in ((.12, .305), (.3, .338), (.6, .338), (.78, .312)): g.lathe([(r, y - .02), (r + .006, y - .018), (r + .006, y + .018), (r, y + .02)], IRON, 16, close=False)
    g.tube([(.18, .8, .1), (.1, .95, .14), (.02, 1.15, .2)], .011, 'planks', 6); return {'water_barrel': (g, (0, 0, 0))}
@model
def pantry():  # 1.5 wide cupboard with open shelves above
    g = Kit(23)
    for x in (-.75, .75): g.box((x, 1.0, 0), (.05, 2.0, .48), 'planks_dark', None, .8, .008)
    g.box((0, .98, -.23), (1.5, 1.96, .02), 'planks', None, .7, 0, .5); g.box((0, .88, .02), (1.54, .05, .52), 'planks', None, .7, .01); g.box((0, 2.02, 0), (1.64, .05, .54), 'planks_dark', None, .8, .012); g.box((0, .06, 0), (1.5, .12, .44), 'planks_dark')
    for y in (1.25, 1.62): g.box((0, y, -.04), (1.46, .03, .36), 'planks', None, .7, .005)
    for s in (-1, 1): g.box((s * .37, .5, .235), (.71, .7, .03), 'planks', None, .7, .008, .85); g.box((s * .37, .5, .255), (.5, .48, .015), 'planks_dark', None, .9, .006); g.lathe([(.012, 0), (.018, .01), (0, .02)], BRASS, 8, (s * .06, .55, .25))
    cols = ('7a1c1c', '8a6a1c', '4b6f2c', 'b8a67c', '5a3a24', '3a4a54')
    for i in range(9): x = -.62 + i * .155; h = random.uniform(.13, .22); r = random.uniform(.042, .058); g.lathe([(r * .9, 0, .6), (r, .01), (r, h * .75), (r * .75, h * .85), (r * .8, h)], c(cols[i % 6], 25), 12, (x, 1.265, -.03)); g.lathe([(r * .85, h * .97), (r * .9, h * 1.08), (0, h * 1.1)], c('b8a67c', 95), 10, (x, 1.265, -.03))
    for i in range(6): x = -.58 + i * .23; r = .075; g.lathe([(r * .7, 0, .6), (r, .03), (r * 1.05, .1), (r * .7, .15), (r * .75, .17)], (CLAY, c('4a5258', 45), c('9a8a6c', 50))[i % 3], 14, (x, 1.635, -.03))
    for x in (-.5, .05): [g.lathe([(.05, 0, .6), (.09, .02), (.11, .05), (.105, .05)], CLAY, 16, (x, .905 + k * .022, .0)) for k in range(4)]
    g.blob((.5, .98, 0), (.14, .11, .13), c('a08c62', 95), 3, .2, 2, 3, flat_bottom=.8); return {'pantry': (g, (0, 0, 0))}
@model
def cabinet():  # 1.1 wide apothecary cabinet: drawers below, jars above, drying hooks on the side; back at z=-.22
    g = Kit(61)
    for x in (-.53, .53): g.box((x, .94, 0), (.045, 1.88, .44), 'planks_dark', None, .8, .008)
    g.box((0, .94, -.21), (1.06, 1.84, .02), 'planks', None, .7, 0, .5); g.box((0, 1.89, 0), (1.18, .05, .5), 'planks_dark', None, .8, .012); g.box((0, .05, 0), (1.06, .1, .42), 'planks_dark'); g.box((0, .95, .01), (1.1, .045, .48), 'planks', None, .7, .01)
    for r in range(4):
        for k in range(4):
            x, y = -.375 + k * .25, .2 + r * .19; g.box((x, y, .215), (.235, .175, .03), 'planks', None, .9, .006, random.uniform(.72, 1.0)); g.lathe([(.011, 0), (.017, .01), (0, .02)], BRASS, 8, (x, y - .02, .232)); g.box((x, y + .045, .232), (.11, .04, .004), c('c4b48c', 95), None, 1, 0)
    for y in (1.27, 1.58): g.box((0, y, -.03), (1.02, .028, .34), 'planks', None, .7, .005)
    cols = ('4b6f2c', '8a6a1c', '6a7448', 'b8a67c', '5a3a24', '7a1c1c', '3a4a54')
    for q, y in enumerate((.975, 1.285, 1.595)):
        for i in range(6): x = -.42 + i * .168; h = random.uniform(.12, .19); r = random.uniform(.045, .062); g.lathe([(r * .9, 0, .6), (r, .01), (r, h * .75), (r * .75, h * .85), (r * .8, h)], c(cols[(i + q * 2) % 7], 25), 12, (x, y, -.03)); g.lathe([(r * .85, h * .97), (r * .92, h * 1.1), (0, h * 1.12)], c('b8a67c', 95), 10, (x, y, -.03))
    for i, z in enumerate((-.1, .08)):
        for k in range(12): a = k * 2.4; g.leaf((.56, 1.62, z), (math.cos(a) * .3 + .1, -1, math.sin(a) * .3), random.uniform(.2, .32), .028, c(('6a7448', '7a6a48')[i], 95), up=(math.cos(a), 0, math.sin(a)), droop=0, shade=random.uniform(.7, 1))
    return {'cabinet': (g, (0, 0, 0))}
@model
def showcase():  # 1.3 wide, .62 deep, 1.32 high; two glass floors at .60 and .96
    g, gl = Kit(62), Kit(63)
    g.box((0, .27, 0), (1.26, .46, .56), 'planks_dark', None, .8, .01); g.box((0, .03, 0), (1.32, .06, .62), 'planks_dark', None, .8, .01); g.box((0, .52, 0), (1.32, .05, .62), 'planks_dark', None, .8, .012)
    for s in (-1, 1): g.box((s * .31, .28, .285), (.54, .33, .02), 'planks', None, .7, .008, .8); g.lathe([(.014, 0), (.02, .012), (0, .024)], BRASS, 10, (s * .07, .3, .3))
    for x in (-.625, .625):
        for z in (-.285, .285): g.beam((x, .54, z), (x, 1.29, z), .032, BRASS, bevel=.004)
    for z in (-.285, .285): g.beam((-.63, 1.29, z), (.63, 1.29, z), .034, BRASS); g.beam((-.63, .91, z), (.63, .91, z), .018, BRASS)
    for x in (-.625, .625): g.beam((x, 1.29, -.285), (x, 1.29, .285), .034, BRASS)
    g.box((0, .555, 0), (1.22, .02, .54), 'cloth_red', None, 1.5); g.box((0, .945, 0), (1.2, .012, .5), 'cloth_red', None, 1.5)
    g.box((0, .92, -.27), (1.22, .74, .012), 'planks_dark', None, .8, 0, .6)
    gl.box((0, .92, .287), (1.22, .72, .005), 'glass'); gl.box((0, 1.297, 0), (1.22, .005, .55), 'glass'); [gl.box((x, .92, 0), (.005, .72, .55), 'glass') for x in (-.627, .627)]
    return {'showcase': (g, (0, 0, 0)), 'glass': (gl, (0, 0, 0))}
@model
def stove():  # iron stove 1.1 x .7, plate at .84; two holes at x=-.27 and x=.27; pipe to the ceiling
    g = Kit(65); PL = c('2e3034', 45, True)
    for x in (-.46, .46):
        for z in (-.26, .26): g.lathe([(.035, 0, .8), (.022, .04), (.03, .16)], IRON, 8, (x, 0, z))
    g.box((0, .48, 0), (1.04, .64, .62), PL, None, 1, .015); g.box((0, .815, 0), (1.14, .05, .72), IRON, None, 1, .012); g.box((0, .17, 0), (1.1, .04, .68), IRON, None, 1, .008)
    g.box((-.22, .52, .315), (.42, .36, .02), IRON, None, 1, .01); g.box((-.22, .52, .33), (.34, .28, .015), PL, None, 1, .008); [g.box((-.33 + i * .055, .44, .34), (.022, .06, .006), 'glow_ember') for i in range(5)]; g.lathe([(.012, 0), (.018, .02), (0, .03)], BRASS, 8, (-.04, .52, .33))
    g.box((.28, .5, .315), (.36, .3, .02), IRON, None, 1, .01); g.box((.28, .27, .32), (.36, .08, .02), IRON, None, 1, .006); g.tube([(.14, .68, .36), (.42, .68, .36)], .009, BRASS, 6)
    for x in (-.27, .27): g.lathe([(.15, .841), (.155, .846), (.13, .848), (.128, .842)], IRON, 24, (x, 0, .04), close=False); g.lathe([(.12, .842), (0, .842)], c('1a1412', 90), 20, (x, 0, .04), close=False)
    g.lathe([(.07, .84), (.07, 2.75)], PL, 14, (0, 0, -.25), close=False); [g.lathe([(.071, y - .015), (.078, y), (.071, y + .015)], IRON, 14, (0, 0, -.25), close=False) for y in (.9, 1.5, 2.1)]
    g.tube([(-.55, .74, .36), (.55, .74, .36)], .008, BRASS, 6); g.box((.2, .73, .375), (.16, .22, .008), 'cloth_red', None, 1.5)
    return {'stove': (g, (0, 0, 0))}
@model
def grill_grate():  # grate on four short legs, top at .2, stands over embers
    g = Kit(66)
    for x in (-.21, .21):
        for z in (-.16, .16): g.beam((x, 0, z), (x * .95, .2, z * .95), .014, IRON)
        g.beam((x * .95, .2, -.16), (x * .95, .2, .16), .014, IRON)
    for i in range(11): z = -.15 + i * .03; g.beam((-.2, .205, z), (.2, .205, z), .008, IRON)
    g.tube([(.2, .2, 0), (.34, .23, 0), (.42, .24, 0)], .009, IRON, 6)
    for i in range(10): a = i * 2.4; g.blob((math.cos(a) * .13 * (i % 3 + 1) / 3, .02, math.sin(a) * .1 * (i % 3 + 1) / 3), (.035, .02, .03), 'glow_ember' if i % 2 else c('1c1814', 95), 1, .3, 3, i)
    return {'grill_grate': (g, (0, 0, 0))}
@model
def workbench():  # 1.6 x .72, top at .86, tool board on the back
    g = Kit(64); g.box((0, .83, 0), (1.6, .07, .7), 'planks', None, .7, .012); g.box((0, .74, .31), (1.5, .12, .04), 'planks_dark', None, .8, .006)
    for x in (-.7, .7):
        for z in (-.27, .27): g.beam((x, 0, z), (x, .8, z), .095, 'planks_dark', bevel=.01)
        g.beam((x, .2, -.27), (x, .2, .27), .06, 'planks_dark')
    g.box((0, .24, 0), (1.42, .03, .56), 'planks', None, .7, .005, .8)
    g.box((-.78, .72, .2), (.1, .2, .3), 'planks_dark', None, .8, .01); g.lathe([(.022, -.09), (.022, .09)], IRON, 10, (-.88, .72, .2)); g.beam((-.9, .72, .08), (-.9, .72, .32), .018, 'planks')   # vice
    g.box((.5, .32, .05), (.42, .14, .34), 'planks', None, .8, .008, .75); g.blob((-.35, .36, .02), (.17, .12, .15), c('a08c62', 95), 3, .2, 2, 3, flat_bottom=.85)
    # tools along the back edge
    g.push((.56, .87, -.2), rotm('Y', .3)); g.beam((-.13, .02, 0), (.13, .02, 0), .022, 'planks'); g.box((.13, .025, 0), (.035, .035, .1), IRON, None, 1, .004); g.pop()
    g.push((.25, .87, -.22), rotm('Y', -.2)); g.box((0, .012, 0), (.03, .02, .13), 'planks'); g.box((0, .012, .12), (.022, .006, .13), IRON); g.pop()
    g.lathe([(.05, 0, .7), (.058, .01), (.055, .1), (.05, .1), (.05, .02)], CLAY, 14, (-.1, .865, -.24), close=False)
    for i in range(6): a = i * 1.1; g.tube([(-.1 + .02 * math.cos(a), .88, -.24 + .02 * math.sin(a)), (-.1 + .045 * math.cos(a), 1.08 + .01 * i, -.24 + .045 * math.sin(a))], .006, 'planks' if i % 2 else IRON, 6)
    [g.lathe([(.05, 0), (.052, .012), (.03, .014), (0, .013)], TWINE, 12, (-.42, .865 + k * .014, -.2)) for k in range(4)]
    for i in range(16): g.leaf((random.uniform(-.6, .6), .87, random.uniform(-.1, .25)), (random.uniform(-1, 1), .05, random.uniform(-1, 1)), .04, .01, c('b89a68', 95), droop=.5)
    return {'workbench': (g, (0, 0, 0))}
@model
def hanging_rack():  # hangs from the ceiling, origin at the bar height
    g = Kit(24); g.beam((-.9, 0, 0), (.9, 0, 0), .05, 'planks_dark'); [g.beam((x, 0, 0), (x, .8, 0), .012, IRON) for x in (-.8, .8)]
    def hook(x): g.tube([(x, .03, 0), (x, -.04, 0), (x + .015, -.06, 0), (x + .03, -.05, 0)], .004, IRON, 5)
    for i, x in enumerate((-.75, -.5, -.2, .1, .4, .7)):
        hook(x)
        if i == 0: g.push((x + .015, -.06, 0), rotm('X', pi / 2)); g.lathe([(.1, 0, .7), (.13, .03), (.125, .03), (.09, .008)], c('8a5a34', 35, True), 16, (0, 0, .28)); g.beam((0, .015, 0), (0, .015, .17), .014, IRON); g.pop()
        if i == 1: g.beam((x + .015, -.06, 0), (x + .015, -.36, 0), .012, IRON); g.lathe([(0, -.42), (.035, -.4), (.045, -.37), (.04, -.37)], IRON, 10, (x + .015, 0, .02), close=False)
        if i in (2, 5):  # herbs drying
            for k in range(16): a = k * 2.4; g.leaf((x + .015, -.1, 0), (math.cos(a) * .35, -1, math.sin(a) * .35), random.uniform(.22, .34), .03, c('6a7448' if i == 2 else '7a6a48', 95), up=(math.cos(a), 0, math.sin(a)), droop=0, shade=random.uniform(.7, 1))
            g.lathe([(.012, -.12), (.018, -.1), (.012, -.07)], TWINE, 8, (x + .015, 0, 0))
        if i == 3:   # garlic braid
            for k in range(11): a = k * 2.4; g.blob((x + .015 + math.cos(a) * .035, -.1 - k * .034, math.sin(a) * .035), (.03, .027, .03), c('d8cfbc', 60), 2, .1)
        if i == 4: g.push((x + .015, -.06, 0), rotm('X', pi / 2)); g.lathe([(.07, 0, .7), (.1, .05), (.095, .05)], IRON, 14, (0, 0, .24)); g.beam((0, .02, 0), (0, .02, .15), .012, IRON); g.pop()
    return {'hanging_rack': (g, (0, 0, 0))}
# ---------------------------------------------------------------- decor
@model
def lantern():  # hangs, origin at the hook
    g = Kit(25); [g.tube([(0, 0, 0), (0, -.35, 0)], .006, IRON, 5)]; g.lathe([(.02, -.35), (.035, -.4), (.1, -.46), (.105, -.475)], IRON, 8, close=False, smooth=False); g.lathe([(.095, -.74), (.1, -.73), (.1, -.715), (.0, -.715)], IRON, 8, smooth=False)
    for i in range(4): a = pi / 4 + i * pi / 2; g.beam((math.cos(a) * .09, -.73, math.sin(a) * .09), (math.cos(a) * .09, -.465, math.sin(a) * .09), .011, IRON)
    g.lathe([(.03, -.715), (.03, -.6), (0, -.6)], c('d8cba6', 45), 10); g.lathe([(.004, -.6), (.013, -.575), (.007, -.545), (0, -.52)], 'glow_flame', 8); return {'lantern': (g, (0, 0, 0))}
@model
def candle_stand():
    g = Kit(26); g.lathe([(.06, 0), (.065, .008), (.02, .015), (.012, .03), (.012, .06), (.028, .07), (.03, .08)], BRASS, 14); g.lathe([(.013, .075), (.013, .17), (0, .17)], c('d8cba6', 45), 10); g.lathe([(.002, .17), (.008, .19), (.004, .21), (0, .225)], 'glow_flame', 7); return {'candle_stand': (g, (0, 0, 0))}
@model
def bed():
    g = Kit(27); w, l = .95, 2.0
    for x in (-w / 2, w / 2): g.box((x, .3, 0), (.06, .2, l), 'planks_dark', None, .8, .01)
    for z, h in ((-l / 2, .95), (l / 2, .55)): [g.beam((x, 0, z), (x, h, z), .08, 'planks_dark', bevel=.01) for x in (-w / 2, w / 2)]; g.box((0, h * .72, z), (w, h * .35, .04), 'planks', None, .7, .01)
    g.box((0, .4, 0), (w - .06, .2, l - .08), c('b0a488', 95), None, 1, .06); g.box((0, .47, .28), (w + .02, .16, l * .66), 'cloth_red', None, 1.5, .06); g.box((0, .52, -.42), (w + .03, .07, .22), c('b0a488', 95), None, 1, .03); g.blob((0, .56, -.75), (.33, .1, .19), c('c4b89c', 95), 3, .15, 2); return {'bed': (g, (0, 0, 0))}
@model
def stool():
    g = Kit(28); g.lathe([(.16, .42), (.17, .425), (.17, .46), (.16, .465)], 'planks', 14, uvs=1.5, smooth=False); [g.beam((math.cos(a) * .17, 0, math.sin(a) * .17), (math.cos(a) * .1, .43, math.sin(a) * .1), .035, 'planks_dark') for a in (.5, 2.6, 4.7)]; return {'stool': (g, (0, 0, 0))}
@model
def bench():
    g = Kit(29); g.box((0, .44, 0), (1.5, .05, .32), 'planks', None, .7, .01); [(g.box((x, .21, 0), (.05, .42, .28), 'planks_dark', None, .8, .008)) for x in (-.6, .6)]; g.beam((-.6, .18, 0), (.6, .18, 0), .05, 'planks_dark'); return {'bench': (g, (0, 0, 0))}
@model
def rug():
    g = Kit(30); n = 9
    for i in range(n): z = -1.1 + 2.2 * (i + .5) / n; g.box((0, .008, z), (1.5, .012, 2.2 / n), 'cloth_red' if i % 2 == 0 else 'cloth_tunic', None, 1.5)
    for s in (-1, 1): g.box((s * .7, .011, 0), (.06, .012, 2.2), 'cloth', None, 1.5); [g.beam((-.74 + i * .075, .006, s * 1.1), (-.74 + i * .075 + random.uniform(-.01, .01), .004, s * 1.17), .012, 'cloth', .004) for i in range(21)]
    return {'rug': (g, (0, 0, 0))}
@model
def barrel():
    g = Kit(31); g.lathe([(.27, 0, .7), (.33, .25), (.345, .45), (.33, .65), (.28, .9), (.25, .9), (.25, .87, .7), (0, .87, .7)], 'planks', 16, uvs=1.2, uscale=3); [g.lathe([(r, y - .02), (r + .006, y - .018), (r + .006, y + .018), (r, y + .02)], IRON, 16, close=False) for y, r in ((.12, .305), (.3, .338), (.6, .338), (.78, .308))]; return {'barrel': (g, (0, 0, 0))}
@model
def sacks():
    g = Kit(32)
    for x, y, z, a, s in ((0, 0, 0, 0, 1), (.42, 0, .1, .5, .9), (.18, .3, .05, 1.2, .85)): g.push((x, y, z), rotm('Y', a) @ rotm('Z', .15 if y == 0 else 1.2), s); g.lathe([(.12, 0, .6), (.19, .03, .75), (.21, .16), (.19, .32), (.12, .42), (.05, .46), (.07, .52), (.06, .53), (0, .49, .5)], c('9a865c', 95), 16, jitter=.22, seed=x); g.lathe([(.052, .45), (.06, .465), (.052, .48)], TWINE, 12, close=False); g.pop()
    return {'sacks': (g, (0, 0, 0))}
@model
def order_board():
    g = Kit(33); g.box((0, 0, 0), (.95, .75, .03), 'planks', None, .8, .006); [g.beam(a, b, .06, 'planks_dark') for a, b in (((-.48, -.4, .01), (-.48, .4, .01)), ((.48, -.4, .01), (.48, .4, .01)), ((-.5, .39, .01), (.5, .39, .01)), ((-.5, -.39, .01), (.5, -.39, .01)))]
    for x, y, w, h, a in ((-.28, .14, .2, .26, .05), (0, .1, .22, .3, -.04), (.29, .16, .18, .22, .08), (-.22, -.2, .24, .18, -.07), (.16, -.2, .2, .24, .03)): g.push((x, y, .02), rotm('Z', a)); g.box((0, 0, 0), (w, h, .004), c('c8b88e', 95)); [g.beam((-w * .36, h * .3 - k * .035, .003), (w * random.uniform(.05, .36), h * .3 - k * .035, .003), .0035, c('3a2c20'), .001) for k in range(int(h / .045))]; g.blob((0, h * .43, .006), .009, IRON, 1); g.pop()
    return {'order_board': (g, (0, 0, 0))}
@model
def open_sign():
    a, b = Kit(34), Kit(34)
    for g, t in ((a, 0), (b, 1)):
        g.tube([(-.13, .0, 0), (0, .13, 0), (.13, 0, 0)], .004, TWINE, 5); g.box((0, -.08, 0), (.4, .18, .02), 'planks', None, 1.2, .006)
        S = {'O': [(0, 0, 0, 1), (0, 1, 1, 1), (1, 1, 1, 0), (1, 0, 0, 0)], 'P': [(0, 0, 0, 1), (0, 1, 1, 1), (1, 1, 1, .5), (1, .5, 0, .5)], 'E': [(0, 0, 0, 1), (0, 1, 1, 1), (0, .5, .8, .5), (0, 0, 1, 0)], 'N': [(0, 0, 0, 1), (0, 1, 1, 0), (1, 0, 1, 1)], 'S': [(1, 1, 0, 1), (0, 1, 0, .5), (0, .5, 1, .5), (1, .5, 1, 0), (1, 0, 0, 0)], 'H': [(0, 0, 0, 1), (1, 0, 1, 1), (0, .5, 1, .5)], 'U': [(0, 1, 0, 0), (0, 0, 1, 0), (1, 0, 1, 1)], 'T': [(.5, 0, .5, 1), (0, 1, 1, 1)]}
        w = 'OPEN' if t == 0 else 'SHUT'
        for i, ch in enumerate(w):
            for x0, y0, x1, y1 in S[ch]: ox = -.165 + i * .09; g.beam((ox + x0 * .055, -.125 + y0 * .085, .0115), (ox + x1 * .055, -.125 + y1 * .085, .0115), .013, c('d8c48c' if t == 0 else '9a3a24', 90), .004)
    return {'open': (a, (0, 0, 0)), 'shut': (b, (0, 0, 0))}
@model
def broom():
    g = Kit(35); g.tube([(0, .3, 0), (0, 1.45, 0)], .013, 'planks', 7, uvs=2); [g.tube([(math.cos(i * 2.4) * .012, .36, math.sin(i * 2.4) * .012), (math.cos(i * 2.4) * .012 * i ** .5, .02, math.sin(i * 2.4) * .009 * i ** .5)], [.004, .002], c('9a7c40', 95), 4) for i in range(46)]; g.lathe([(.022, .3), (.028, .32), (.022, .34)], TWINE, 9); return {'broom': (g, (0, 0, 0))}
@model
def loot_crate():
    r = crate_delivery(); g, l = r['crate'][0], Kit(36)
    for i in range(4): l.box((0, .66, -.3 + i * .2), (1.16, .03, .19), 'planks', None, .8, .005, random.uniform(.6, .95))
    for x in (-.4, .4): l.box((x, .685, 0), (.09, .025, .82), 'planks_dark', None, .8)
    return {'body': (g, (0, 0, 0)), 'lid': (l, (0, .64, -.41))}
@model
def handcart():  # tray 1.1 x 1.6, handles towards +z
    g = Kit(37)
    for i in range(5): g.box((-.44 + i * .22, .56, 0), (.212, .035, 1.6), 'planks', None, .7, .005, random.uniform(.75, 1))
    for s in (-1, 1):
        for k in range(2): g.box((s * .55, .66 + k * .16, 0), (.03, .145, 1.6), 'planks', None, .7, .005, random.uniform(.75, 1))
        for z in (-.72, 0, .72): g.beam((s * .57, .5, z), (s * .57, .88, z), .05, 'planks_dark')
        g.beam((s * .42, .5, -.85), (s * .42, .5, .8), .07, 'planks_dark'); g.tube([(s * .42, .5, .75), (s * .42, .6, 1.25), (s * .4, .85, 1.7)], [.032, .028, .022], 'planks', 7)
        g.push((s * .7, .42, -.15), rotm('Z', pi / 2)); g.lathe([(.36, -.03), (.42, -.03), (.42, .03), (.36, .03), (.36, -.03)], 'planks_dark', 24, close=False); g.lathe([(.42, -.026), (.43, -.026), (.43, .026), (.42, .026)], IRON, 24, close=False); g.lathe([(.07, -.06), (.08, 0), (.07, .06)], 'planks', 10); [g.beam((math.cos(a) * .06, 0, math.sin(a) * .06), (math.cos(a) * .37, 0, math.sin(a) * .37), .035, 'planks') for a in [i * pi / 4 for i in range(8)]]; g.pop()
    g.beam((-.7, .42, -.15), (.7, .42, -.15), .05, IRON); g.box((0, .7, -.8), (1.1, .28, .03), 'planks', None, .7)
    return {'handcart': (g, (0, 0, 0))}
@model
def backpack():  # worn on the back, origin between the shoulders, back plane at z=0 pointing to -z
    g = Kit(38); g.box((0, -.14, -.14), (.36, .46, .2), 'leather', None, 1.5, .06); g.box((0, .11, -.14), (.39, .1, .24), 'leather', None, 1.5, .04, .85); g.box((0, -.2, -.26), (.24, .2, .07), 'leather', None, 1.5, .03, .9)
    for x in (-.1, .1): g.box((x, -.06, -.265), (.03, .34, .012), c('3a2818', 60)); g.box((x, .0, -.275), (.04, .035, .01), BRASS)
    g.push((0, .22, -.14), rotm('Z', pi / 2)); g.lathe([(.0, -.27), (.075, -.265), (.085, 0), (.075, .265), (0, .27)], 'cloth', 14, jitter=.06, uvs=2); [g.lathe([(.084, y - .015), (.09, y), (.084, y + .015)], c('3a2818', 60), 14, close=False) for y in (-.13, .13)]; g.pop()
    for s in (-1, 1): g.tube([(s * .13, .08, -.03), (s * .14, .13, .08), (s * .15, .0, .2), (s * .16, -.2, .1), (s * .14, -.28, -.05)], .016, c('3a2818', 60), 6, flat=.4)
    return {'backpack': (g, (0, 0, 0))}

for n, f in M.items():
    if ONLY and n not in ONLY: continue
    export(f'{OUT}/{n}.glb', f())
