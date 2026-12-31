"""Production buildings and the things around them: sawmill, tannery, greenhouse, crops, racks and boards.
  blender -b --factory-startup -P tools/blender/works.py -- assets/models [names]
Where stations, crates and beds stand is repeated in data/production/works.json (Godot axes: x, height, -y).
"""
import os, sys, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
import buildings as B

def sawmill():
    """Open timber hall over a long log carriage."""
    W, D, H, F = 9.0, 5.4, 3.0, .1; g = Geo(); y = -D / 2; g.quad([(-W / 2, y, F), (W / 2, y, F), (W / 2, -y, F), (-W / 2, -y, F)], 'soil', .5, .3); ramp((0, y - .9, -.2), (0, y + .02, F), W); ramp((-W / 2 - .9, 0, -.2), (-W / 2 + .02, 0, F), D); ramp((W / 2 + .9, 0, -.2), (W / 2 - .02, 0, F), D)
    for x in (-W / 2 + .15, 0, W / 2 - .15):
        for yy in (y + .15, -y - .15): g.box((x, yy, .1), (.5, .5, .4), 'masonry', None, .5); beam(g, (x, yy, .2), (x, yy, F + H), .26, 'planks_dark'); [beam(g, (x, yy, F + H - .9), (x + k * .75, yy, F + H - .1), .13, 'planks_dark') for k in (-1, 1) if abs(x + k * .7) < W / 2]
        beam(g, (x, y + .1, F + H - .1), (x, -y - .1, F + H - .1), .22, 'planks_dark')
    for yy in (y + .15, -y - .15): beam(g, (-W / 2, yy, F + H - .1), (W / 2, yy, F + H - .1), .24, 'planks_dark')
    boards(g, (0, -y - .1, 1.05), (W - .4, .05, 1.9), 34, 'planks', 'x', .02, .03); [beam(g, (-W / 2 + .2, -y - .14, z), (W / 2 - .2, -y - .14, z), .1, 'planks_dark') for z in (.4, 1.7)]
    b = B.Building(g, W, D, F, .16, out='planks'); b.gables(F + H, 2.3, 'x', 'planks', 'planks'); B.gable_roof(g, W, D, F + H, 2.3, .6, 'shingle')
    for i in range(7): x0 = -W / 2 + .7; pole(g, (x0 - .1 + .02 * i, -.9 + (i % 4) * .42 + (.2 if i > 3 else 0), F + .2 + (.36 if i > 3 else 0)), (x0 + 1.6, -.9 + (i % 4) * .42 + (.2 if i > 3 else 0), F + .2 + (.36 if i > 3 else 0)), .2, 'bark_oak', .18, 9)
    socket('sawbench', (.6, .1, F), 0); socket('lumber', (3.5, 1.6, F), 0); socket('lumber', (-6.1, .5, 0), pi / 2); socket('lantern_hang', (.6, -.6, F + H - .3)); socket('barrel_a', (-3.9, 2.1, F)); socket('chopping', (6.0, -1.6, 0), .3); socket('woodpile', (1.8, 2.25, F), 0)
    return g
def sawbench():
    """Carriage with a log and the gate that guides the blade. The blade itself is a separate, moving model."""
    g = Geo()
    for yy in (-.34, .34): beam(g, (-2.1, yy, .5), (2.1, yy, .5), .14, 'planks_dark'); [beam(g, (x, yy, 0), (x, yy, .5), .14, 'planks_dark') for x in (-1.9, -.7, .7, 1.9)]
    [beam(g, (x, -.34, .3), (x, .34, .3), .09, 'planks') for x in (-1.9, 1.9)]; pole(g, (-1.95, 0, .74), (-.06, 0, .74), .19, 'bark_oak', .18, 12)
    [boards(g, (1.0, -.16 + i * .11, .72), (1.75, .035, .3), 1, 'wood_pale', 'x', 0, .01) for i in range(4)]
    for yy in (-.52, .52): beam(g, (0, yy, 0), (0, yy, 2.15), .15, 'planks_dark'); g.box((0, yy * .86, 1.2), (.05, .03, 1.7), 'steel')
    beam(g, (0, -.62, 2.15), (0, .62, 2.15), .16, 'planks_dark'); [g.box((rnd(-.7, .7), rnd(-.7, .7), .012), (.09, .05, .015), 'wood_pale', rz(rnd(0, 6))) for i in range(70)]; g.box((0, 0, .02), (.9, .7, .05), 'wood_pale', None, .8)
    return g
def tannery():
    """Lean-to with soaking vats and hides on frames."""
    g = Geo(); W, D, F = 6.4, 3.4, .06; y = -D / 2; g.quad([(-W / 2, y, F), (W / 2, y, F), (W / 2, -y, F), (-W / 2, -y, F)], 'cobble', .5, .3); ramp((0, y - .8, -.2), (0, y + .02, F), W)
    for x in (-W / 2 + .1, 0, W / 2 - .1): beam(g, (x, y + .1, -.2), (x, y + .1, 2.85), .2, 'planks_dark'); beam(g, (x, -y - .1, -.2), (x, -y - .1, 2.25), .2, 'planks_dark'); beam(g, (x, y - .3, 2.95), (x, -y + .3, 2.2), .14, 'planks_dark')
    boards(g, (0, -y - .08, 1.05), (W - .1, .05, 2.0), 26, 'planks', 'x', .02, .03); boards(g, (W / 2 - .08, 0, 1.1), (.05, D - .2, 2.1), 14, 'planks', 'y', .02, .03)
    for r in range(9): v0, v1 = r / 9, (r + 1) / 9; P = lambda x, v, h: (x, y - .45 + (D + .9) * v, 3.02 - .85 * v + h); g.quad([P(-W / 2 - .35, v0, .06), P(W / 2 + .35, v0, .06), P(W / 2 + .35, v1, .0), P(-W / 2 - .35, v1, .0)], 'shingle', .4, .04)
    for x, m in ((-2.2, 'water_dark'), (-.75, 'broth'), (.7, 'water_dark')):
        lathe(g, (x, .75, F), [(.52, 0), (.6, .72), (.55, .72), (.48, .06), (0, .06)], 'planks', 18, 5); [ring(g, (x, .75, F + z), .535 + z * .1, .016, 'iron', 18) for z in (.12, .55)]; lathe(g, (x, .75, F + .6), [(0, 0), (.55, .0005)], m, 18)
    g.box((-.75, .72, F + .66), (.7, .5, .02), 'leather', rz(.4)); beam(g, (-2.6, .5, F + .74), (-1.7, 1.0, F + .74), .05, 'planks')
    for x, a in ((2.0, -.15), (4.3, .3)):   # drying frames
        R = rz(a); q = lambda u, z, o=0: V((x, .6 if x < 3 else -.2, F if x < 3 else 0)) + R @ V((u, o, z)); [beam(g, q(s * .62, 0), q(s * .62, 2.0), .08, 'planks_dark') for s in (-1, 1)]; [beam(g, q(-.68, z), q(.68, z), .07, 'planks_dark') for z in (.35, 1.9)]
        pts = [(-.44, .55), (-.2, .62), (0, .5), (.2, .62), (.44, .55), (.36, 1.1), (.47, 1.7), (.18, 1.62), (0, 1.74), (-.18, 1.62), (-.47, 1.7), (-.36, 1.1)]; f = [q(u, z, .01) for u, z in pts]; uv = [(u, z) for u, z in pts]; g.add(f, [tuple(range(12))], [uv], 'leather', False); g.add([p + R @ V((0, .006, 0)) for p in f], [tuple(range(12))[::-1]], [uv[::-1]], 'leather', False)
        for u, z in pts: e = (math.copysign(.6, u), z) if abs(u) > .3 else (u, 1.88 if z > 1 else .38); g.tube([q(u, z), q(*e)], [.007] * 2, 'rope', 4)
    socket('barrel_a', (2.75, 1.2, F)); socket('bucket_a', (.1, -.4, F)); socket('trough', (-4.2, .4, 0), pi / 2); socket('lantern_hang', (-1.4, -.6, 2.55)); socket('sack_a', (1.55, 1.25, F)); return g
def hidebeam():
    """Sloping beam over which a hide is scraped."""
    g = Geo(); a, b = V((0, -.55, .95)), V((0, .75, .18)); d = b - a; q = Z.rotation_difference(d.normalized()).to_matrix(); g.tube([a, a.lerp(b, .5), b], [.19, .2, .19], 'planks', 14, 1, True); [beam(g, (s * .16, -.3, .72), (s * .34, -.42, 0), .07, 'planks_dark') for s in (-1, 1)]
    n = 7; P = lambda i, t: a.lerp(b, t) + q @ V((math.cos(i) * .207, math.sin(i) * .207, 0)); up = math.atan2((q.transposed() @ Z).y, (q.transposed() @ Z).x)
    for i in range(n): u0, u1 = up - 1.5 + 3.0 * i / n, up - 1.5 + 3.0 * (i + 1) / n; [g.add([P(u0, t0), P(u1, t0), P(u1, t1), P(u0, t1)][::k], [(0, 1, 2, 3)], [[(i * .1, t0), (i * .1 + .1, t0), (i * .1 + .1, t1), (i * .1, t1)][::k]], 'leather', True) for t0, t1 in ((.02, .5), (.5, .94)) for k in (1, -1)]
    return g
def greenhouse():
    """Stone footing, timber ribs and old bubbly panes."""
    W, D, F, h0, H = 5.4, 8.6, .12, .75, 2.3; g = Geo(); y = -D / 2; rise = 1.9; g.quad([(-W / 2, y, F), (W / 2, y, F), (W / 2, -y, F), (-W / 2, -y, F)], 'cobble', .5, .3); G = 'shop_glass'
    stones(g, (-W / 2, y, -.4), (-W / 2, -y, -.4), h0 + .4, .34); stones(g, (W / 2, y, -.4), (W / 2, -y, -.4), h0 + .4, .34); stones(g, (-W / 2, -y, -.4), (W / 2, -y, -.4), h0 + .4, .34); [stones(g, (s * W / 2, y, -.4), (s * .75, y, -.4), h0 + .4, .34) for s in (-1, 1)]; ramp((0, y - 1.0, -.25), (0, y + .02, F), 1.6)
    n = 7
    for s in (-1, 1):
        g.box((s * W / 2, 0, h0 + .05), (.42, D + .3, .1), 'planks_dark', None, .5); beam(g, (s * W / 2, y, H), (s * W / 2, -y, H), .14, 'planks_dark')
        for i in range(n + 1):
            yy = y + D * i / n; beam(g, (s * W / 2, yy, h0), (s * W / 2, yy, H), .1, 'planks_dark'); beam(g, (s * W / 2, yy, H), (0, yy, H + rise), .09, 'planks_dark')
            if i < n: y1 = y + D * (i + 1) / n; g.quad([(s * W / 2, yy, h0 + .1), (s * W / 2, y1, h0 + .1), (s * W / 2, y1, H), (s * W / 2, yy, H)], G, 1); g.quad([(s * W / 2, yy, H), (s * W / 2, y1, H), (0, y1, H + rise), (0, yy, H + rise)], G, 1); ym = (yy + y1) / 2; beam(g, (s * W / 2, ym, h0 + .1), (s * W / 2, ym, H), .035, 'planks_dark'); beam(g, (s * W / 2, ym, H), (0, ym, H + rise), .035, 'planks_dark')
        for t in (.35, .7): beam(g, (s * W / 2 * (1 - t), y, H + rise * t), (s * W / 2 * (1 - t), -y, H + rise * t), .045, 'planks_dark')
        beam(g, (s * W / 2, y, (h0 + H) / 2), (s * W / 2, -y, (h0 + H) / 2), .045, 'planks_dark')
    beam(g, (0, y - .15, H + rise), (0, -y + .15, H + rise), .15, 'planks_dark')
    for yy, door in ((y, True), (-y, False)):
        xs = [-W / 2, -W / 4 - .38, -.75, .75, W / 4 + .38, W / 2] if door else [-W / 2 + W * i / 5 for i in range(6)]
        for i in range(5):
            a, b = xs[i], xs[i + 1]; top = lambda x: H + rise * (1 - abs(x) / (W / 2)); beam(g, (b, yy, 0 if door and i in (1, 2) else h0), (b, yy, top(b)), .09, 'planks_dark') if i < 4 else None; z = 2.25 if door and i == 2 else h0
            g.add([(a, yy, z), (b, yy, z), (b, yy, top(b)), (a, yy, top(a))], [(0, 1, 2, 3)], [[(0, 0), (1, 0), (1, 1), (0, 1)]], G, False)
            if a < 0 < b: g.add([(a, yy, top(a)), (b, yy, top(b)), (0, yy, top(0))], [(0, 1, 2)], [[(0, 0), (1, 0), (.5, 1)]], G, False)
        beam(g, (-W / 2, yy, H), (W / 2, yy, H), .1, 'planks_dark')
    beam(g, (-.8, y, 2.25), (.8, y, 2.25), .12, 'planks_dark'); socket('bucket_a', (.95, -3.6, F)); socket('barrel_a', (0, 3.75, F)); socket('planter', (1.5, y - .6, 0)); socket('planter', (-1.5, y - .6, 0)); socket('lantern_hang', (0, 0, H + rise - .35)); socket('basket_a', (-.95, -3.7, F)); return g
# ------------------------------------------------------------------ beds and crops: 3.0 x 1.1 m, origin at ground level
def bed_soil():
    g = Geo(); [beam(g, (-1.5, s * .55, .08), (1.5, s * .55, .08), .1, 'planks_dark') for s in (-1, 1)]; [beam(g, (s * 1.5, -.55, .08), (s * 1.5, .55, .08), .1, 'planks_dark') for s in (-1, 1)]; nx, ny = 24, 11; z = lambda i, j: .1 + .035 * math.sin(j / (ny - 1) * pi * 6 - pi / 2) + rnd(-.008, .008); P = [(-1.45 + 2.9 * i / (nx - 1), -.5 + 1.0 * j / (ny - 1), z(i, j)) for i in range(nx) for j in range(ny)]
    F = [(i * ny + j, (i + 1) * ny + j, (i + 1) * ny + j + 1, i * ny + j + 1) for i in range(nx - 1) for j in range(ny - 1)]; g.add(P, F, [[(P[k][0], P[k][1]) for k in f] for f in F], 'soil', True); return g
def rows(n, m): return [(-1.35 + 2.7 * (i + .5) / n + rnd(-.03, .03), (j - (m - 1) / 2) * (.9 / m) + rnd(-.02, .02)) for i in range(n) for j in range(m)]
def blade(g, p, d, L, w, mat, droop=.3):
    p = V(p); d = V(d).normalized(); s = d.cross(Z); s = s.normalized() if s.length > .01 else V((1, 0, 0)); m = p + d * L * .55; e = p + d * L - Z * L * droop; q = [p - s * w * .3, p + s * w * .3, m + s * w, m - s * w, e]; f = [(0, 1, 2, 3), (3, 2, 4)]; g.add(q + q, f + [(8, 7, 6, 5), (9, 7, 8)], [[(0, 0)] * 4, [(0, 0)] * 3] * 2, mat, True)
def crop_grain():
    g = Geo()
    for x, y in rows(22, 6):
        h = rnd(.72, .95); l = V((rnd(-.09, .09), rnd(-.09, .09), 0)); t = V((x, y, h)) + l; g.tube([V((x, y, .08)), V((x, y, h * .6)) + l * .4, t], [.005, .004, .003], 'c_b0964e_90', 4); g.tube([t, t + V((l.x * .5, l.y * .5, .06)), t + V((l.x, l.y, .13))], [.011, .014, .003], 'c_c4a24e_90', 5); blade(g, (x, y, .3), (rnd(-1, 1), rnd(-1, 1), 1.2), .26, .009, 'c_a08c48_90', .5)
    return g
def crop_flax():
    g = Geo()
    for x, y in rows(20, 6):
        h = rnd(.5, .72); t = V((x + rnd(-.05, .05), y + rnd(-.05, .05), h)); g.tube([V((x, y, .08)), t], [.004, .003], 'c_6f8048_85', 4); [blade(g, V((x, y, .08)).lerp(t, k), (rnd(-1, 1), rnd(-1, 1), .8), .09, .006, 'c_6f8048_85') for k in (.35, .55, .75, .9)]
        if random.random() < .7: [blade(g, t, (math.cos(a), math.sin(a), .5), .028, .013, 'c_5c7fc0_80', .0) for a in (0, 1.26, 2.5, 3.8, 5)]
    return g
def leafy(n, m, k, L, w, mat, root=None):
    def f():
        g = Geo()
        for x, y in rows(n, m):
            [blade(g, (x, y, .1), (math.cos(i * 2.4 + x * 9), math.sin(i * 2.4 + x * 9), rnd(.9, 2.2)), L * rnd(.75, 1.15), w, mat if i % 3 else mat.replace('_', '_', 1), .22) for i in range(k)]
            if root: lathe(g, (x, y, .07), [(.03, 0), (.045, .035), (.012, .075)], root, 8)
        return g
    return f
def goods_rack():
    """Low two-step rack where finished goods wait for a carrier."""
    g = Geo(); boards(g, (0, -.17, .42), (1.5, .42, .05), 3, 'planks', 'y', .006); boards(g, (0, .2, .8), (1.5, .36, .05), 2, 'planks', 'y', .006); [beam(g, (x, -.33, 0), (x, -.33, .42), .08, 'planks_dark') for x in (-.68, .68)]; [beam(g, (x, .34, 0), (x, .34, 1.0), .08, 'planks_dark') for x in (-.68, .68)]; [beam(g, (x, -.33, .36), (x, .34, .36), .06, 'planks_dark') for x in (-.68, .68)]; [beam(g, (x, .05, .74), (x, .36, .74), .06, 'planks_dark') for x in (-.68, .68)]; beam(g, (-.72, .34, 1.0), (.72, .34, 1.0), .06, 'planks_dark'); return g
def works_board():
    """Board on a post: who works here and what is to be made."""
    g = Geo(); beam(g, (-.5, 0, -.3), (-.5, 0, 1.75), .11, 'planks_dark'); beam(g, (.5, 0, -.3), (.5, 0, 1.75), .11, 'planks_dark'); boards(g, (0, 0, 1.25), (1.0, .05, .72), 5, 'planks', 'z', .005); g.quad([(-.7, -.26, 1.76), (.7, -.26, 1.76), (.7, .02, 1.95), (-.7, .02, 1.95)], 'shingle', .5, .03); g.quad([(.7, .26, 1.76), (-.7, .26, 1.76), (-.7, -.02, 1.95), (.7, -.02, 1.95)], 'shingle', .5, .03)
    for x, z, w, h, a in ((-.26, 1.32, .26, .34, .05), (.1, 1.36, .22, .28, -.06), (.33, 1.18, .16, .22, .08), (-.02, 1.05, .2, .16, .03)): g.box((x, -.032, z), (w, .004, h), 'paper', Matrix.Rotation(a, 3, 'Y')); [g.box((x, -.036, z + h * (.3 - .17 * i)), (w * .7, .002, .008), 'coal', Matrix.Rotation(a, 3, 'Y')) for i in range(4)]; g.box((x, -.04, z + h * .45), (.014, .012, .014), 'brass')
    return g
MODELS = {'sawmill': sawmill, 'sawbench': sawbench, 'tannery': tannery, 'hidebeam': hidebeam, 'greenhouse': greenhouse, 'bed_soil': bed_soil, 'crop_grain': crop_grain, 'crop_flax': crop_flax, 'crop_carrot': leafy(13, 4, 9, .3, .012, 'c_4b6f2c_80'), 'crop_turnip': leafy(9, 3, 9, .3, .035, 'c_5a7a38_70', 'turnip'), 'goods_rack': goods_rack, 'works_board': works_board}
if __name__ == '__main__': run(MODELS, 'town', 'works')
