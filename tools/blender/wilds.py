"""Places and plants of the expedition lands: burial mound, halls under the hill, stepped temple, severed bridge, cloister, moonwell,
fallen star, jungle trees -> assets/models/places/ and assets/models/nature/
  blender -b --factory-startup -P tools/blender/wilds.py -- assets/models [names]
Caves and mounds are carved: a distance field is turned into one closed shell, so rooms can branch. Needs scikit-image (looked for in /opt/bpylib).
"""
import os, sys, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.path.append('/opt/bpylib')
import numpy as np
from kit import *
from props import one
from places import dressed, rubble, arch
_argv = sys.argv; sys.argv = _argv[:_argv.index('--') + 2] + ['no_model_has_this_name']   # vegetation.py builds on import: tell it to build nothing.
from vegetation import crown_tree, roots, path, along
sys.argv = _argv

# ------------------------------------------------------------------ carving
def grid_noise(X, Y, Z_, f, seed):
    """Smooth noise from a few sines: cheap on whole grids."""
    r = np.random.RandomState(seed); n = 0
    for k in range(7):
        d = r.normal(size=3); d /= np.linalg.norm(d); w = f * (1 + k * .45); n = n + np.sin((X * d[0] + Y * d[1] + Z_ * d[2]) * w + r.uniform(0, 6.28)) / (1 + k * .5)
    return n / 2.6
def seg(X, Y, Z_, a, b, ra, rb, flat=1.0):
    """Distance to a tapered tunnel from a to b; flat > 1 makes it higher than wide."""
    a, b = np.array(a, float), np.array(b, float); d = b - a; l = max((d ** 2).sum(), 1e-6); t = np.clip(((X - a[0]) * d[0] + (Y - a[1]) * d[1] + (Z_ - a[2]) * d[2]) / l, 0, 1)
    return np.sqrt((X - a[0] - d[0] * t) ** 2 + (Y - a[1] - d[1] * t) ** 2 + ((Z_ - a[2] - d[2] * t) / flat) ** 2) - (ra + (rb - ra) * t)
def ball(X, Y, Z_, c, r): q = np.sqrt(((X - c[0]) / r[0]) ** 2 + ((Y - c[1]) / r[1]) ** 2 + ((Z_ - c[2]) / r[2]) ** 2); return (q - 1) * min(r)
def room_box(X, Y, Z_, c, s):
    qx, qy, qz = abs(X - c[0]) - s[0] / 2, abs(Y - c[1]) - s[1] / 2, abs(Z_ - c[2]) - s[2] / 2; return np.maximum(np.maximum(qx, qy), qz)
def smin(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b + (a - b) * h - k * h * (1 - h)
def carve(g, lo, hi, step, solid, hollow, out_mat, in_mat):
    """Shell of solid minus hollow, both functions of (X, Y, Z) returning distances."""
    from skimage import measure
    ax = [np.arange(lo[i], hi[i] + step, step) for i in range(3)]; X, Y, Z_ = np.meshgrid(*ax, indexing='ij'); S, H = solid(X, Y, Z_), hollow(X, Y, Z_)
    vs, fs, _, _ = measure.marching_cubes(np.maximum(S, -H), 0.0, spacing=(step,) * 3); vs = vs + np.array(lo)
    c = vs[fs].mean(axis=1); idx = np.clip(((c - np.array(lo)) / step).round().astype(int), 0, np.array(S.shape) - 1); inside = -H[idx[:, 0], idx[:, 1], idx[:, 2]] > S[idx[:, 0], idx[:, 1], idx[:, 2]]
    keep = c[:, 2] > lo[2] + step * .6
    for sel, m in ((inside & keep, in_mat), (~inside & keep, out_mat)):
        f = fs[sel]; used, inv = np.unique(f, return_inverse=True); f = inv.reshape(-1, 3); p = vs[used]
        g.add([tuple(x) for x in p], [tuple(int(i) for i in t) for t in f], [[(p[i][0] * .3 + p[i][1] * .3, p[i][2] * .3) for i in t] for t in f], m)

# ------------------------------------------------------------------ underground
def cavern():
    """Halls under a hill: a mouth, a great hall with a hole in its roof, three side halls and a pool."""
    g = Geo()
    def solid(X, Y, Z_): n = grid_noise(X, Y, Z_, .32, 5); return np.maximum(ball(X, Y, Z_, (0, 1, -1.5), (17.5, 18, 12.0)) + n * 1.9 + abs(grid_noise(X, Y, Z_, 1.3, 6)) * .5, -(Z_ + 1.2))
    def hollow(X, Y, Z_):
        d = seg(X, Y, Z_, (0, -20, 1.3), (.6, -9, 1.4), 2.5, 2.0); d = smin(d, ball(X, Y, Z_, (0, -2.5, 2.0), (6.4, 6.6, 5.4)), 1.2); d = smin(d, seg(X, Y, Z_, (-4, 0, 1.3), (-9.5, 4.5, 1.5), 1.6, 1.7), .8)
        d = smin(d, ball(X, Y, Z_, (-9.6, 5.4, 1.6), (4.4, 4.8, 3.6)), .8); d = smin(d, seg(X, Y, Z_, (4, 0, 1.3), (9.4, 4.4, 1.4), 1.6, 1.6), .8); d = smin(d, ball(X, Y, Z_, (9.4, 5.6, 1.4), (4.6, 5.0, 3.4)), .8)
        d = smin(d, seg(X, Y, Z_, (0, 3, 1.4), (.4, 9, 1.6), 1.7, 1.8), .8); d = smin(d, ball(X, Y, Z_, (.4, 11.5, 1.8), (4.8, 3.9, 3.8)), .8); d = smin(d, seg(X, Y, Z_, (-1.5, -3, 5), (-2.4, -3, 13), 1.0, 1.9), .6)
        d = d + grid_noise(X, Y, Z_, .9, 8) * .34 + grid_noise(X, Y, Z_, 2.4, 9) * .1; floor = np.clip((Y + 14.5) / 5, 0, 1) * .17 - .06 + .05 * grid_noise(X, Y, Z_ * 0, .8, 10) - .75 * np.exp(-((X - 9.8) ** 2 + (Y - 6.4) ** 2) / 5.5); return np.maximum(d, floor - Z_)
    carve(g, (-20, -20, -1.6), (20, 21, 13), .42, solid, hollow, 'rock', 'rock_cave')
    lathe(g, (9.8, 6.4, -.22), [(0, 0), (3.1, .001)], 'water_dark', 20)
    for i in range(46):
        c, r = random.choice((((0, -2.5), 5.2), ((-9.6, 5.4), 3.3), ((9.4, 5.6), 3.4), ((.4, 11.5), 3.3))); a, d = rnd(0, 6.28), r * math.sqrt(rnd(.12, 1)); x, y = c[0] + math.cos(a) * d, c[1] + math.sin(a) * d
        if abs(x + 2) < 1.8 and abs(y + 3) < 1.8: continue
        top = (6.6 if r > 5 else 4.6) * (1 - .45 * (d / r) ** 2); l = rnd(.5, 1.7); q = rnd(.08, .2); g.tube([V((x, y, top + .9)), V((x, y, top - l * .4)), V((x, y, top - l))], [q * 1.8, q * .8, .01], 'rock_cave', 6)
        if i % 4 == 0 and d > r * .55: g.tube([V((x, y, -.3)), V((x, y, l * .4)), V((x, y, l * .8))], [q * 2.2, q, .01], 'rock_cave', 6)
    for i in range(22): a = rnd(0, 6.28); q = rnd(.8, 2.0); r = 17.2; x, y = math.cos(a) * r, 1 + math.sin(a) * r; (abs(x) > 5 or y > 0) and put(g, rock(700 + i, (q, q * .9, q * .75), 12, 2, 'rock'), (x, y, q * .2), rz(a))
    for i in range(16): a = rnd(0, 6.28); d = rnd(3.6, 5.4); q = rnd(.2, .5); put(g, rock(740 + i, (q, q, q * .7), 9, 1, 'rock_cave'), (math.cos(a) * d, -2.5 + math.sin(a) * d, q * .2), rz(a))
    for i in range(11): a = i * .57; g.card(V((-2.4 + math.cos(a) * 1.7, -3 + math.sin(a) * 1.7, 8.8)), -Z, V((math.cos(a), math.sin(a), 0)), rnd(1.6, 3.2), 1.2, 'leaf_vine', 0, 2)
    for w, p, a in (('light_ice', (-2.2, -3, 6.2), 0), ('light_moss', (-9.6, 5.4, 2.4), 0), ('light_moss', (1.2, 11.6, 2.6), 0), ('light_rune', (9.8, 6.4, 1.5), 0), ('bones_human', (-2.6, .8, .05), .6), ('campfire', (1.8, -3.6, .05), 0), ('barrel_a', (3.9, -4.6, .05), 0), ('crate_a', (4.3, -3.4, .05), .3), ('bucket_a', (1.0, -5.2, .05), 0), ('bones_human', (8.0, 3.4, .05), 2), ('lantern_wall', (-1.35, -11.2, 1.9), pi / 2)): socket(w, p, a)
    [socket('room', p, 0, s) for p, s in (((0, -2.5, 3.0), (13, 13, 7.4)), ((-9.4, 5.2, 1.9), (7, 7.6, 4.2)), ((9.4, 5.4, 1.9), (7, 7.6, 4.2)), ((.4, 10, 1.9), (8, 9.5, 4.4)), ((0, -12.4, 1.5), (5.4, 8, 4.6)))]; return g
def barrow():
    """Burial mound: a stone door, a low passage, two side cells and the chamber of a king."""
    g = Geo()
    def solid(X, Y, Z_): return np.maximum(ball(X, Y, Z_, (0, 1.5, -2.2), (13.2, 15.0, 7.9)) + grid_noise(X, Y, Z_, .35, 15) * .42, -(Z_ + 1.0))
    def hollow(X, Y, Z_): d = np.minimum(room_box(X, Y, Z_, (0, -7, 1.1), (2.5, 16, 2.6)), room_box(X, Y, Z_, (0, 4.2, 1.5), (7.0, 7.0, 3.6))); d = np.minimum(d, room_box(X, Y, Z_, (0, -3.6, 1.0), (11, 3.0, 2.5))); return np.maximum(d, .02 - Z_)
    carve(g, (-15, -16, -1.4), (15, 18, 6.6), .36, solid, hollow, 'rock_turf', 'rock_turf')
    def w(a, b, h, s): dressed(g, a, b, h, .34, 'ancient_dark', .5, 0, s, .9)
    w((-1.1, -12.4, 0), (-1.1, -4.9, 0), 2.2, 1); w((1.1, -12.4, 0), (1.1, -4.9, 0), 2.2, 2); w((-1.1, -2.3, 0), (-1.1, .9, 0), 2.2, 3); w((1.1, -2.3, 0), (1.1, .9, 0), 2.2, 4)
    for y0, y1, x0, x1 in ((-5, -2.2, -5.2, -1.1), (-5, -2.2, 1.1, 5.2)): w((x0, y0, 0), (x1, y0, 0), 2.1, 5); w((x0, y1, 0), (x1, y1, 0), 2.1, 6); e = x0 if x0 < -2 else x1; w((e, y0, 0), (e, y1, 0), 2.1, 7); g.box(((x0 + x1) / 2, -3.6, 2.2), (4.4, 3.2, .3), 'ancient_dark', None, .4)
    for a, b in (((-3.3, .9, 0), (-1.0, .9, 0)), ((1.0, .9, 0), (3.3, .9, 0)), ((-3.3, .9, 0), (-3.3, 7.5, 0)), ((3.3, .9, 0), (3.3, 7.5, 0)), ((-3.3, 7.5, 0), (3.3, 7.5, 0))): w(a, b, 2.8, 8)
    for k in range(4): s = 6.8 - k * 1.5; z = 2.85 + k * .28; [g.box((0, 4.2 + sy * s / 2, z), (s + .5, .9, .3), 'ancient_dark', None, .4) for sy in (-1, 1)]; [g.box((sx * s / 2, 4.2, z), (.9, s + .5, .3), 'ancient_dark', None, .4) for sx in (-1, 1)]
    g.box((0, 4.2, 3.95), (2.6, 2.6, .3), 'ancient_dark', None, .4); g.box((0, .9, 2.5), (2.3, .5, .6), 'ancientstone', None, .4)
    for i in range(13): g.box((rnd(-.04, .04), -12.0 + i * 1.02, 2.32 + rnd(-.02, .02)), (2.7, .98, .34), 'ancientstone', rz(rnd(-.03, .03)), .4)
    for s in (-1, 1): put(g, rock(60 + s, (.62, .5, 2.1), 14, 2, 'rock'), (s * 1.75, -12.9, 1.0), rz(s)); put(g, rock(64 + s, (.5, .45, 1.3), 12, 2, 'rock'), (s * 3.1, -12.6, .5), rz(s * 2))
    put(g, rock(70, (2.5, .75, .45), 16, 2, 'rock'), (0, -12.9, 2.95), rz(.05)); put(g, rock(71, (.95, .28, 1.1), 14, 2, 'rock'), (2.9, -14.6, .7), Matrix.Rotation(.9, 3, 'X') @ rz(.7))
    for i in range(420):
        a, d = rnd(0, 6.28), math.sqrt(rnd(0, 1)); x, y = math.cos(a) * d * 12.2, 1.5 + math.sin(a) * d * 13.8; z = -2.2 + 7.9 * math.sqrt(max(0, 1 - (x / 13.2) ** 2 - ((y - 1.5) / 15) ** 2)) - .25
        if z < -.1 or (abs(x) < 3 and y < -10.5): continue
        s = rnd(.45, .8); m = random.choice(('leaf_grass', 'leaf_grass', 'leaf_tallgrass', 'leaf_daisy')); [g.card(V((x, y, z)), Z, V((math.cos(b), math.sin(b), 0)), s, s, m, 0, 1) for b in (rnd(0, 3), rnd(0, 3))]
    for j in range(8): a = j * pi / 4 + .2; g.box((math.cos(a) * 2.2, 4.4 + math.sin(a) * 2.4, .035), (.5, .12, .02), 'rune', rz(a))
    for w_, p, a in (('sarcophagus', (0, 5.3, .02), pi / 2), ('light_rune', (0, 3.4, 2.1), 0), ('candelabra', (-2.7, 7.0, .02), 0), ('candelabra', (2.7, 7.0, .02), 0), ('war_banner', (-2.8, 1.6, .02), .3), ('arms_ground', (2.0, 2.0, .02), 1), ('bones_human', (-4.2, -3.6, .02), 0), ('bones_human', (3.6, -3.2, .02), 2), ('tomb', (4.4, -4.1, -.3), 0), ('candle_lit', (-.8, -10.5, .02), 0), ('bones_human', (.2, -7.4, .02), .9)): socket(w_, p, a)
    socket('room', (0, 4.2, 1.7), 0, (7.4, 7.4, 4.2)); socket('room', (0, -5.6, 1.3), 0, (11, 13, 3)); return g

# ------------------------------------------------------------------ jungle
@one
def ziggurat(g, W=30.0, T=2.6, IN=2.4, N=4):
    """Stepped temple of black stone. A stair climbs to the shrine on top; a door in the left side leads to the hall inside."""
    m = 'ancient_dark'
    for t in range(N):
        h = W / 2 - t * IN; z = t * T
        for (a, b), side in ((((-h, -h), (h, -h)), 0), (((-h, h), (h, h)), 1), (((h, -h), (h, h)), 2), (((-h, -h), (-h, h)), 3)):
            if side == 3 and t < 2: dressed(g, (-h, -h, z - .4 * (t == 0)), (-h, -1.2, z - .4 * (t == 0)), T, .9, m, .65, .1, 3 + t, 1.5); dressed(g, (-h, 1.2, z - .4 * (t == 0)), (-h, h, z - .4 * (t == 0)), T, .9, m, .65, .1, 5 + t, 1.5); t and g.box((-h, 0, z + T / 2), (.9, 2.6, T), m, None, .4); continue
            dressed(g, (*a, z - .4 * (t == 0)), (*b, z - .4 * (t == 0)), T, .9, m, .65, .1 if side else .05, 7 + t * 4 + side, 1.5)
        zt = z + T
        if t == 0: k = 4.4; [g.box((sx * (h + k) / 2, 0, zt - .15), (h - k, 2 * h, .3), m, None, .35) for sx in (-1, 1)]; [g.box((0, sy * (h + k) / 2, zt - .15), (2 * k, h - k, .3), m, None, .35) for sy in (-1, 1)]
        else: g.box((0, 0, zt - .15), (2 * h, 2 * h, .3), m, None, .35)
        for i in range(int(2 * h / .8)):
            for q in ((-h + i * .8, -h), (-h + i * .8, h), (h, -h + i * .8), (-h, -h + i * .8)):
                if rnd(0, 1) < .55 and not (abs(q[0]) < 3 and q[1] < 0): g.box((q[0], q[1], zt + .02), (.78, .78, .3), 'ancientstone', rz(rnd(-.05, .05)), .4)
    H = N * T; ytop = -(W / 2 - (N - 1) * IN) - .35; n = 38; run_ = 12.0
    for i in range(n): z = H * (i + 1) / n; y = ytop - run_ * (1 - (i + .5) / n); g.box((0, y, z / 2 - .2), (4.8, run_ / n + .02, z + .4), 'ancientstone', None, .35)
    r = run_ / n; ramp((0, ytop - run_ - r - .06, -.03), (0, ytop - r, H + .02), 4.8); ramp((0, ytop - r, H + .02), (0, ytop + 1.2, H + .02), 4.8)   # along the noses of the steps
    for s in (-1, 1):
        for i in range(9): z = H * (i + 1) / 9; y = ytop - run_ * (1 - (i + .5) / 9); g.box((s * 2.9, y, z / 2), (1.0, run_ / 9, z + .5), m, None, .35)
        put(g, rock(90 + s, (.9, 1.3, .95), 16, 3, m), (s * 2.9, ytop - run_ - .9, .7)); [g.tube([V((s * 2.9 + e * .3, ytop - run_ - 1.8, .9)), V((s * 2.9 + e * .32, ytop - run_ - 2.2, .55))], [.09, .02], 'bone', 6) for e in (-1, 1)]
    for x in (-3.4, 3.4):
        for y in (-3.0, 3.0): g.box((x, y, H + 1.6), (.9, .9, 3.2), 'ancientstone', None, .4, None, .9)
    g.box((0, 0, H + 3.45), (9.0, 8.4, .55), m, None, .35); g.box((0, 0, H + 4.0), (6.6, 6.0, .6), m, None, .35); g.box((0, 0, H + 4.6), (4.0, 3.6, .7), m, None, .35); lathe(g, (0, 0, H + 4.9), [(.9, 0), (.7, .9), (0, 1.6)], 'gold', 10)
    k = 4.0; C = 4.55       # the hall inside
    for a, b in (((-k, -k), (k, -k)), ((-k, k), (k, k)), ((k, -k), (k, k)), ((-k, -k), (-k, -1.2)), ((-k, 1.2), (-k, k))): dressed(g, (*a, 0), (*b, 0), C, .4, 'ancientstone', .65, 0, 40 + a[1], 1.3)
    g.box((-k, 0, 3.4), (.4, 2.4, 2.3), 'ancientstone', None, .4); g.box((0, 0, .0), (8, 8, .08), 'ancientstone', None, .3); g.box((0, 0, C + .15), (8.4, 8.4, .3), m, None, .3)
    for s in (-1, 1): dressed(g, (-W / 2, s * 1.25, 0), (-k, s * 1.25, 0), 2.35, .3, 'ancientstone', .6, 0, 50 + s, 1.2)
    g.box(((-W / 2 - k) / 2 + .4, 0, 2.42), (W / 2 - k + .8, 2.9, .3), m, None, .35); g.box(((-W / 2 - k) / 2, 0, .0), (W / 2 - k, 2.3, .08), 'ancientstone', None, .3)
    for x in (-2.6, 2.6): [g.box((x, y, 2.2), (.7, .7, 4.4), m, None, .4) for y in (-2.6, 2.6)]
    for j in range(16): a = j * pi / 8; g.box((math.cos(a) * 1.7, math.sin(a) * 1.7, .06), (.42, .1, .02), 'rune', rz(a))
    for i in range(80):
        t = random.randrange(N); h = W / 2 - t * IN; u = rnd(-h, h); s = random.choice(((u, -h - .5, 0, -1), (u, h + .5, 0, 1), (h + .5, u, 1, 0), (-h - .5, u, -1, 0)))
        if s[3] == -1 and abs(u) < 3.6 or s[2] == -1 and abs(u) < 1.8: continue
        g.card(V((s[0], s[1], (t + 1) * T + .1)), -Z, V((s[2], s[3], .1)), rnd(1.4, 3.2), rnd(1.2, 2.0), 'leaf_vine', 0, 2)
    for i in range(26): t = random.randrange(1, N); h = W / 2 - t * IN + rnd(.6, 1.6); a = random.choice((0, 1)); s = random.choice((-1, 1)); u = rnd(-h, h); p = V((u, s * h, t * T)) if a else V((s * h, u, t * T)); (a and s < 0 and abs(u) < 3.6) or [g.card(p, V((math.cos(b), math.sin(b), .8)), V((-math.cos(b), -math.sin(b), 1)), rnd(.8, 1.5), .5, 'leaf_fern', .5, 2) for b in [j * 1.05 for j in range(6)]]
    for w, p, a in (('altar', (0, 1.6, H + .05), 0), ('brazier', (-2.4, -2.2, H + .05), 0), ('brazier', (2.4, -2.2, H + .05), 0), ('light_rune', (0, 0, 2.4), 0), ('sarcophagus', (2.2, 0, .05), 0), ('candelabra', (-3.0, 3.2, .05), 0), ('bones_human', (-1.6, -1.4, .05), .7), ('bones_human', (-9.4, .4, .05), 2.2), ('candle_lit', (-7, -.8, .05), 0)): socket(w, p, a)
    socket('room', (0, 0, 2.3), 0, (8.4, 8.4, 4.8)); socket('room', (-9.8, 0, 1.3), 0, (11.2, 2.8, 2.8))
@one
def vine_idol(g):
    """Stone face as high as a house, half taken back by the forest."""
    b = rock(77, (2.3, 1.7, 3.0), 26, 3, 'ancientstone'); put(g, b, (0, .4, 2.1)); D = 'ancient_dark'
    g.box((0, -1.15, 3.75), (3.0, .75, .5), 'ancientstone', None, .4, None, .9); g.box((0, -1.55, 2.75), (.75, .8, 1.5), 'ancientstone', None, .4, None, .6)
    for s in (-1, 1): g.box((s * .95, -1.22, 3.15), (.8, .35, .5), D, rz(s * -.12), .4); g.box((s * .95, -1.38, 3.12), (.34, .1, .24), 'rune', rz(s * -.12), .4); g.box((s * 2.2, .1, 2.7), (.5, .8, 2.0), 'ancientstone', None, .4, None, .8)
    g.box((0, -1.35, 1.35), (1.9, .5, .85), 'soot', None, .4); [g.box((x, -1.5, z), (.24, .3, .32), 'bone', None, .4) for x in (-.7, -.35, 0, .35, .7) for z in (1.08, 1.62)]
    for i in range(3): g.box((0, .2, 4.75 + i * .5), (3.0 - i * .7, 2.2 - i * .5, .5), 'ancientstone', rz(.02 * i), .4)
    for i in range(6): a = i * 1.05 + .3; d = V((math.cos(a), math.sin(a) * .8 + .1, 0)); g.tube([d * .4 + Z * 6.3, d * 1.6 + Z * 5.4, d * 2.4 + Z * 3.4, d * 2.7 + Z * 1.4, d * 3.6 + Z * .2, d * 4.8 - Z * .4], [.2, .3, .3, .28, .22, .08], 'bark_moss', 7, .3)
    for i in range(24): a = rnd(0, 6.28); p = V((math.cos(a) * 2.3, .4 + math.sin(a) * 1.9, rnd(2.8, 5.6))); (p.y < -.9 and abs(p.x) < 1.6 and p.z < 4.2) or g.card(p, -Z, V((math.cos(a), math.sin(a), .1)), rnd(1.2, 2.8), 1.2, 'leaf_vine', 0, 2)
    socket('light_rune', (0, -2.4, 2.4))
def kapok():
    """Giant of the jungle: a pale column on plank roots, a flat crown far above, creepers hanging from the boughs."""
    g = crown_tree(33, 1.15, 'bark_oak', 'leaf_broad_dark', .62, 14, .38, 4.6, 6, .28, (.03, .02), 1.1, 0, .02, .62, 'bark_oak', 12, 2); R = 1.15
    for i in range(7):
        a = 2 * pi * i / 7 + rnd(-.2, .2); d = V((math.cos(a), math.sin(a), 0)); s = d.cross(Z) * .13; L = rnd(3.2, 4.8); H = rnd(4.2, 6.5); top, foot = d * R * .8 + Z * H, d * (R + L) - Z * .5; mid = d * (R + L * .34) + Z * H * .34; base = d * R * .5 - Z * .5
        for q in (1, -1): p = [base + s * q * 1.6, foot + s * q * .5, mid + s * q, top + s * q]; g.add(p, [(0, 1, 2, 3) if q > 0 else (3, 2, 1, 0)], [[(0, 0), (L * .3, 0), (L * .15, H * .2), (0, H * .3)][::q]], 'bark_oak')
        for u, v in ((foot, mid), (mid, top)): g.add([u + s, u - s, v - s, v + s], [(0, 1, 2, 3)], [[(0, 0), (.1, 0), (.1, 1), (0, 1)]], 'bark_moss')
    for i in range(16): a = rnd(0, 6.28); r = rnd(2.5, 8.5); z = rnd(20, 26); L = rnd(5, 14); p = V((math.cos(a) * r, math.sin(a) * r, z)); g.tube([p, p + V((rnd(-.4, .4), rnd(-.4, .4), -L * .5)), p + V((rnd(-.6, .6), rnd(-.6, .6), -L))], [.05, .045, .02], 'bark_moss', 3, .3); g.card(p, -Z, V((math.cos(a), math.sin(a), 0)), L * .5, 1.5, 'leaf_vine', 0, 2)
    for i in range(9): a = rnd(0, 6.28); g.card(V((math.cos(a) * 1.05, math.sin(a) * 1.05, rnd(5, 15))), -Z, V((math.cos(a), math.sin(a), .1)), rnd(2, 5), 1.7, 'leaf_vine', 0, 2)
    return g
def jungle_tree():
    g = crown_tree(17, .42, 'bark_moss', 'leaf_broad', .38, 13, .40, 3.1, 6, .5, (.08, -.04), 1.2, 6, .06, .7, 'bark_oak', 9, 2)
    for i in range(12): a = rnd(0, 6.28); r = rnd(1.5, 5.0); p = V((math.cos(a) * r, math.sin(a) * r, rnd(8, 13))); g.card(p, -Z, V((math.cos(a), math.sin(a), 0)), rnd(2.5, 5.5), 1.4, 'leaf_vine', 0, 2)
    return g
def frond(g, p, a, up, L, W, leaf, droop, n=5): g.card(p, V((math.cos(a), math.sin(a), up)), V((-math.cos(a) * up, -math.sin(a) * up, 1)), L, W, leaf, droop, n)
def palm():
    g = Geo(); H = 11.5; pts = [V((.0, 0, -.4)), V((.25, .1, 1.5)), V((1.0, .2, 4.2)), V((1.7, .2, 7.2)), V((2.0, .1, 9.6)), V((2.05, 0, H))]; g.tube(pts, [.42, .27, .22, .2, .19, .17], 'bark_dead', 9, .5, uscale=2)
    for i in range(24): frond(g, pts[-1] - Z * .12 * (i // 8), i * 2.4 + rnd(-.2, .2), (.95, .45, -.05)[i // 8] + rnd(-.1, .1), rnd(3.6, 4.6), 1.7, 'leaf_fern', .75, 5)
    for i in range(7): a = i * .9; d = V((math.cos(a), math.sin(a), 0)); lathe(g, pts[-1] + d * .3 - Z * .5, [(0, 0), (.12, .06), (.15, .16), (.1, .27), (0, .31)], 'bark_dead', 7)
    return g
def treefern():
    g = Geo(); pts = [V((0, 0, -.3)), V((.05, .05, .9)), V((.2, .05, 2.0)), V((.3, 0, 2.7))]; g.tube(pts, [.2, .15, .14, .13], 'bark_moss', 8, .5)
    for i in range(19): frond(g, pts[-1], i * 2.4 + rnd(-.2, .2), (1.3, .7, .25)[i % 3], rnd(1.9, 2.6), .95, 'leaf_fern', .62, 4)
    for i in range(6): frond(g, pts[-1] - Z * .15, i * 1.05, -.6, rnd(1.0, 1.5), .5, 'leaf_drygrass', .7, 3)
    return g
def bigleaf():
    """Leaves the size of doors on fleshy stalks."""
    g = Geo()
    for i in range(11):
        a = i * 2.4 + rnd(-.2, .2); up = rnd(.8, 1.9); L = rnd(.7, 1.5); d = V((math.cos(a), math.sin(a), up)).normalized(); b = d * L; g.tube([V((0, 0, -.1)), b * .5 + Z * .06, b], [.035, .028, .02], 'c_35421f_60', 5, 1); q = V((math.cos(a), math.sin(a), rnd(-.35, .1))); g.card(b - q * .22, q, V((-q.x * .2, -q.y * .2, 1)), rnd(1.1, 1.6), rnd(.95, 1.25), 'leaf_cabbage', .3, 4)
    return g

# ------------------------------------------------------------------ ruins
@one
def bridge_ruin(g, L=13.0, H=4.6, W=4.4):
    """One bank of a stone bridge: a ramp, one whole arch, and a deck that ends in the air. The other bank is the same piece turned round."""
    f = -L; s = 'ancientstone'
    for x in (-W / 2, W / 2):
        for i in range(9): y = f + i * 1.0; h = H * (i + 1) / 9; dressed(g, (x, y, -.8), (x, y + 1.0, -.8), h + .8, .5, s, .6, 0, i, 1.0)
        dressed(g, (x, -4.0, -.8), (x, -3.1, -.8), H + .8, .5, s, .6, 0, 20, .9); dressed(g, (x, 1.4, -.8), (x, 2.9, -.8), H + .6, .5, s, .6, .1, 21, .9)
        for i in range(12): a = pi * (i + .5) / 12; g.box((x, -.85 - math.cos(a) * 2.5, 1.7 + math.sin(a) * 2.3), (.5, .72, .5), s, Matrix.Rotation(-(a - pi / 2), 3, 'X'), .4)
        for i in range(12): y = -3.0 + i * .5; hz = 1.7 + math.sqrt(max(0, 6.4 - (y + .85) ** 2)) * .95; H - hz > .15 and g.box((x, y, (H + hz) / 2), (.46, .5, H - hz), s, None, .4)
        for i in range(13):
            if rnd(0, 1) < .72: y = f + .8 + i * 1.18; z = min(H, H * (y - f) / 9); g.box((x, y, z + .42), (.42, 1.1, .85), s, Matrix.Rotation(math.atan2(H, 9) if y < -4 else 0, 3, 'X'), .4)
    a = math.atan2(H, 9.0); ln = math.hypot(9, H); g.box((0, f + 4.5, H / 2 - .12), (W - .3, ln, .3), 'cobble', Matrix.Rotation(a, 3, 'X'), .4); ramp((0, f - .4, -.12), (0, f + 9.0, H + .04), W - .4); g.box((0, -1.2, H - .12), (W - .3, 5.7, .3), 'cobble', None, .4); ramp((0, f + 8.8, H + .04), (0, 1.6, H + .04), W - .4)
    for i in range(16): x = rnd(-W / 2, W / 2); d = rnd(0, 1.6); g.box((x, 1.7 + d * .5, H - .15 - rnd(0, .1)), (rnd(.4, .8), rnd(.5, 1.1), .32), s, rz(rnd(-.2, .2)) @ Matrix.Rotation(-.1 * d, 3, 'X'), .4)
    g.box((0, 2.1, H * .42), (W, 1.5, H * .84 + .8), 'ancient_dark', None, .35); rubble(g, (0, 5.4, 0), 2.8, 30); [g.card(V((random.choice((-1, 1)) * (W / 2 + .3), rnd(-9, 2), rnd(2.2, H + .3))), -Z, V((1, 0, 0)), rnd(1, 2.4), 1.2, 'leaf_vine', 0, 2) for i in range(14)]
    socket; socket('bones_human', (-.9, .2, H + .05), .8)
@one
def arcade(g, L=9.0):
    """Covered walk of a cloister, 9 m: three pointed bays, a back wall, a slate roof with holes. The court is at -Y."""
    for i in range(4): x = -L / 2 + i * L / 3; g.box((x, -1.7, .3), (.8, .8, .9), 'ancientstone', None, .4); lathe(g, (x, -1.7, .7), [(.26, 0), (.2, .1), (.19, 1.7), (.34, 2.0)], 'ancientstone', 10, 2)
    dressed(g, (-L / 2, 1.9, -.6), (L / 2, 1.9, -.6), 4.6, .55, top=.18, seed=int(rnd(0, 99)))
    for i in range(3):
        c = -L / 2 + (i + .5) * L / 3; r = L / 3 - .5
        for s in (-1, 1):
            for k in range(6): a = (k + .5) / 6 * 1.06; g.box((c + s * (r / 2 + .12 - r * (1 - math.cos(a))), -1.7, 2.7 + math.sin(a) * r * .92), (.28, .42, r * .24), 'ancientstone', Matrix.Rotation(-s * a, 3, 'Y'), .4)
    g.box((0, -1.7, 4.72), (L, .5, .36), 'ancientstone', None, .4); g.box((0, .1, .02), (L, 3.9, .2), 'ancientstone', None, .35)
    for i in range(13):
        for j in range(6):
            if noise.noise(V((i * .37, j * .5, rnd(0, .1)))) < .22: x = -L / 2 + (i + .5) * L / 13; y = -2.1 + j * .82; g.box((x, y, 4.95 + (y + 2.1) * .16), (L / 13 - .02, .92, .07), 'slate', Matrix.Rotation(.16, 3, 'X'), .5)
    for i in range(4): x = -L / 2 + (i + .1) * L / 3; beam(g, (x, -1.8, 4.86), (x, 2.0, 5.42), .18, 'planks_dark')
@one
def abbey_front(g):
    """What is left of the church: the west front with its round window, and the first pair of piers."""
    for s in (-1, 1):
        dressed(g, (s * 1.7, 0, -.8), (s * 7.0, 0, -.8), 12.0 if s < 0 else 8.8, 1.1, ch=.65, top=.3, seed=61 + s); g.box((s * 7.2, 0, 4.4), (1.6, 2.0, 10.6), 'ancientstone', None, .35, None, .82); g.box((s * 7.2, 0, 10.8), (1.1, 1.4, 2.6), 'ancient_dark', None, .35, None, .1)
        for j in range(2): lathe(g, (s * 4.4, 5.0 + j * 5.0, -.3), [(.95, 0), (.95, .5), (.62, .7), (.6, rnd(3.5, 7.5)), (.4, 7.8 if j else 5)], 'ancientstone', 12, 4)
    arch(g, (0, 0, 0), 3.4, 3.2, 1.2, n=15, thick=.7); arch(g, (0, -.35, 0), 4.3, 3.2, .7, n=17, thick=.45); dressed(g, (-1.9, 0, 5.4), (1.9, 0, 5.4), 1.0, 1.1, ch=.5, seed=66); ring(g, (0, 0, 8.4), 1.75, .32, 'ancientstone', 20, 1); [beam(g, V((0, 0, 8.4)), V((math.cos(a) * 1.7, 0, 8.4 + math.sin(a) * 1.7)), .16, 'ancientstone') for a in [i * pi / 4 for i in range(8) if i not in (1, 6)]]
    rubble(g, (4.4, 2.5, 0), 2.6, 26); rubble(g, (-3.8, 8.0, 0), 2.2, 16); [g.card(V((rnd(-7, 7), -.7, rnd(4, 9))), -Z, V((0, -1, 0)), rnd(1.4, 3.5), 1.6, 'leaf_vine', 0, 2) for i in range(12)]; socket('altar', (0, 12.5, 0)); socket('candelabra', (-1.8, 12.2, 0)); socket('candelabra', (1.8, 12.2, 0)); socket; socket('pew', (-2.0, 6.8, 0), .1); socket('pew', (2.1, 8.6, 0), -.3)

# ------------------------------------------------------------------ wonders
@one
def moonwell(g):
    for i in range(9): a = i * 2 * pi / 9; h = rnd(1.8, 3.1); put(g, rock(500 + i, (.45, .32, h * .55), 12, 2, 'rock'), (math.cos(a) * 5.4, math.sin(a) * 5.4, h * .4), rz(a)); g.box((math.cos(a) * 5.0, math.sin(a) * 5.0, h * .55), (.03, .1, .6), 'rune', rz(a))
    lathe(g, (0, 0, -.4), [(3.7, 0), (3.6, .75), (3.0, .85), (2.9, .5)], 'ancientstone', 26, 8, .5); lathe(g, (0, 0, .3), [(0, 0), (2.95, .001)], 'glow_moon', 26); [g.box((math.cos(a) * 4.4, math.sin(a) * 4.4, .0), (.9, .8, .1), 'ancientstone', rz(a), .4) for a in [i * pi / 9 for i in range(18)]]; socket('light_ice', (0, 0, 1.6)); socket('light_ice', (0, 0, .9))
@one
def star_stone(g):
    """What fell: a black lump that still shines through its cracks."""
    put(g, rock(520, (1.7, 1.4, 1.25), 24, 3, 'charcoal'), (0, 0, .55), Matrix.Rotation(.3, 3, 'Y'))
    for i in range(26): d = V((rnd(-1, 1), rnd(-1, 1), rnd(-.1, 1))).normalized(); p = V((d.x * 1.62, d.y * 1.34, .55 + d.z * 1.18)); t = d.cross(V((rnd(-1, 1), rnd(-1, 1), rnd(-1, 1)))).normalized(); g.tube([p - t * rnd(.2, .5), p + d * .05, p + t * rnd(.2, .5)], [.01, .06, .01], 'glow_frost', 4)
    for i in range(12): a = rnd(0, 6.28); r = rnd(2.2, 5.0); q = rnd(.15, .45); put(g, rock(540 + i, (q, q, q * .8), 9, 1, 'charcoal'), (math.cos(a) * r, math.sin(a) * r, q * .3), rz(a))
    socket('light_ice', (0, 0, 2.4)); socket('light_ice', (0, 0, 1.2))
@one
def crater_rim(g, R=9.5):
    for i in range(30): a = i * 2 * pi / 30; q = rnd(1.0, 1.9); (3.9 < a < 5.4 and i % 2) or put(g, rock(560 + i, (q, q * .8, q * .8), 12, 2, 'rock' if i % 3 else 'charcoal'), (math.cos(a) * (R + rnd(-.6, .6)), math.sin(a) * (R + rnd(-.6, .6)), rnd(-.2, .25)), rz(a) @ Matrix.Rotation(-.45, 3, 'Y'))
    for i in range(26): a, r = rnd(0, 6.28), rnd(3, R - 1); put(g, rock(600 + i, (.3, .25, .15), 8, 1, 'charcoal'), (math.cos(a) * r, math.sin(a) * r, .02), rz(a))
@one
def vent(g):
    for r, z, n in ((1.5, 0, 12), (1.15, .35, 10), (.85, .7, 9)): [put(g, rock(620 + i + n * 20, (.42, .36, .34), 9, 2, 'rock_red'), (math.cos(i * 2 * pi / n) * r, math.sin(i * 2 * pi / n) * r, z), rz(i)) for i in range(n)]
    lathe(g, (0, 0, -.2), [(1.4, 0), (1.0, .7), (.62, 1.05), (.5, .95), (.42, .3), (0, .25)], 'c_b7a878_80', 14); lathe(g, (0, 0, .1), [(0, 0), (.44, .001)], 'glow_ember', 12); [put(g, rock(690 + i, (.12, .1, .1), 6, 1, 'c_c9b23a_70'), (math.cos(i * 1.7) * rnd(1.2, 2.1), math.sin(i * 1.7) * rnd(1.2, 2.1), .05), rz(i)) for i in range(14)]
@one
def dug_earth(g):
    """Fresh earth with a cairn on it: somebody hid something and meant to come back."""
    put(g, rock(710, (1.15, .85, .3), 14, 3, 'soil'), (0, 0, .02)); [put(g, rock(712 + i, (.2, .17, .12), 8, 1, 'rock'), (rnd(-.16, .16) * (3 - i // 3), rnd(-.12, .12) * (3 - i // 3), .3 + .13 * (i // 3)), rz(i)) for i in range(9)]
    beam(g, (.75, .3, .1), (1.05, .5, 1.25), .045, 'planks'); g.box((.72, .28, .12), (.22, .05, .3), 'rust', rz(.5), .5)

MODELS = {'cavern': cavern, 'barrow': barrow, 'ziggurat': ziggurat, 'vine_idol': vine_idol, 'bridge_ruin': bridge_ruin, 'arcade': arcade, 'abbey_front': abbey_front, 'moonwell': moonwell, 'star_stone': star_stone, 'crater_rim': crater_rim, 'vent': vent, 'dug_earth': dug_earth}
PLANTS = {'kapok_a': kapok, 'jungle_a': jungle_tree, 'palm_a': palm, 'treefern_a': treefern, 'bigleaf_a': bigleaf}
if __name__ == '__main__': run(MODELS, 'places'); run(PLANTS, 'nature')
