"""Ruins, ancient structures, caves and landmarks -> assets/models/places/
  blender -b --factory-startup -P tools/blender/places.py -- assets/models [names]
"""
import os, sys, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
from buildings import Building, gable_roof, hip_cone, stair, chimney, hearth, fish
from props import one, bump

def fbm(p, o=4): return sum(noise.noise(p * 2 ** i) / 2 ** i for i in range(o))
def dressed(g, a, b, h, t=.5, mat='ancientstone', ch=.55, top=0.0, seed=0, bond=1.1):
    """Ashlar wall of large blocks; `top` breaks the upper edge with a slow noise so whole parts are missing."""
    a, b = V(a), V(b); d = b - a; L = d.length; d.normalize(); yaw = math.atan2(d.y, d.x); n = max(1, round(h / ch)); ch = h / n; m = max(1, round(L / bond)); w = L / m
    for r in range(n):
        for i in range(-1, m + 1):
            x0, x1 = max(0, (i + (.5 if r % 2 else 0)) * w), min(L, (i + 1 + (.5 if r % 2 else 0)) * w)
            if x1 - x0 < .08: continue
            lim = h - top * max(0, .5 + noise.noise(V(((x0 + x1) * .16, seed * 3.7, 0))) * 1.3) * h
            if (r + .5) * ch > lim: continue
            g.box(a + d * (x0 + x1) / 2 + Z * (r + .5) * ch + V((rnd(-1, 1), rnd(-1, 1), 0)) * .012, (x1 - x0 - .02, t * rnd(.96, 1.04), ch - .018), mat, rz(yaw + rnd(-.008, .008)), .4)
def rubble(g, c, r, n, mat='ancientstone', s=(.25, .7)):
    for _ in range(n): a = rnd(0, 2 * pi); d = r * math.sqrt(random.random()); q = rnd(*s); g.box(V(c) + V((math.cos(a) * d, math.sin(a) * d, q * .22)), (q * 1.4, q, q * .75), mat, Matrix.Rotation(rnd(0, 6), 3, 'Z') @ Matrix.Rotation(rnd(-.4, .4), 3, 'X') @ Matrix.Rotation(rnd(-.4, .4), 3, 'Y'), .4)
def arch(g, c, w, h, t, yaw=0, mat='ancientstone', n=11, keep=1.0, thick=.55):
    """Semicircular arch of voussoirs springing at height h; keep < 1 leaves only the first part standing."""
    R = rz(yaw); c = V(c); r = w / 2 + thick / 2
    for i in range(n):
        if (i + .5) / n > keep: continue
        a = pi * (i + .5) / n; g.box(c + R @ V((-math.cos(a) * r, 0, h + math.sin(a) * r)), (thick, t, pi * r / n * 1.06), mat, R @ Matrix.Rotation(a - 0, 3, 'Y'), .4)

@one
def column(g, h=4.6, broken=False, fallen=False):
    k = Geo(); k.box((0, 0, .15), (1.15, 1.15, .4), 'ancientstone', None, .5); lathe(k, (0, 0, .35), [(.52, 0), (.55, .08), (.46, .16), (.44, .22)], 'ancientstone', 16, 3, .5); H = h * (rnd(.35, .6) if broken else 1); n = max(1, int(H / 1.05)); fl = 14
    for i in range(n):
        z0 = .57 + i * 1.05; sh = V((rnd(-.02, .02), rnd(-.02, .02), 0)); vs = []; r0, r1 = .43 - .012 * i, .42 - .012 * i
        for z, r in ((z0, r0), (z0 + 1.03, r1)): vs += [sh + V((math.cos(a) * r * (1 if j % 2 else .93), math.sin(a) * r * (1 if j % 2 else .93), z + (noise.noise(V((j * .4, i, 0))) * .35 if broken and i == n - 1 and z > z0 else 0))) for j, a in enumerate([2 * pi * j / (fl * 2) for j in range(fl * 2)])]
        m = fl * 2; k.add(vs, [(j, (j + 1) % m, m + (j + 1) % m, m + j) for j in range(m)] + [tuple(range(m, 2 * m))], [[(j * .1, z0 * .4), (j * .1 + .1, z0 * .4), (j * .1 + .1, z0 * .4 + .4), (j * .1, z0 * .4 + .4)] for j in range(m)] + [[(v.x * .5, v.y * .5) for v in vs[m:]]], 'ancientstone', False)
    if not broken: z = .57 + n * 1.05; lathe(k, (0, 0, z), [(.36, 0), (.42, .08), (.4, .14), (.58, .34)], 'ancientstone', 16, 3, .5); k.box((0, 0, z + .45), (1.25, 1.25, .24), 'ancientstone', None, .5)
    if fallen:
        for i in range(4): kk = Geo(); kk.tube([V((0, 0, 0)), V((0, 0, 1.0))], [.42, .42], 'ancientstone', 16, .4, True, 3); put(g, kk, (i * 1.12 + rnd(-.05, .05) - 2, rnd(-.12, .12), .34), Matrix.Rotation(pi / 2, 3, 'Y') @ Matrix.Rotation(rnd(-.08, .08), 3, 'X'))
        g.box((2.9, .3, .3), (1.2, 1.2, .24), 'ancientstone', Matrix.Rotation(.9, 3, 'Y'), .5)
    else: put(g, k)
@one
def ruin_wall_arch(g):   # one bay: wall with a pointed window, 5 m
    dressed(g, (-2.6, 0, -.5), (-.75, 0, -.5), 5.6, .7, top=.5, seed=1); dressed(g, (.75, 0, -.5), (2.6, 0, -.5), 5.6, .7, top=.7, seed=2); dressed(g, (-.75, 0, -.5), (.75, 0, -.5), 2.1, .7); arch(g, (0, 0, 0), 1.5, 3.6, .75, keep=.7, n=9, thick=.4); [g.box((x, 0, 2.6), (.12, .5, 2.0), 'ancientstone', None, .5) for x in (-.72, .72)]; g.box((0, 0, 1.68), (1.9, .95, .18), 'ancientstone', None, .5); g.box((-1.9, -.6, 1.6), (.7, .7, 4.2), 'ancientstone', None, .4, None, .8); rubble(g, (1.6, .9, 0), 1.6, 9)
@one
def ruin_wall_low(g): dressed(g, (-2.6, 0, -.5), (2.6, 0, -.5), 2.9, .7, top=.9, seed=5); rubble(g, (0, .8, 0), 2.2, 8)
@one
def ruin_corner(g): dressed(g, (0, 0, -.5), (4.2, 0, -.5), 5.0, .7, top=.8, seed=7); dressed(g, (0, 0, -.5), (0, 4.2, -.5), 5.0, .7, top=.7, seed=9); g.box((-.05, -.05, 2.0), (.95, .95, 5.0), 'ancientstone', None, .4, None, .86); rubble(g, (1.6, 1.6, 0), 1.7, 14)
@one
def ruin_gate(g):
    for s in (-1, 1): dressed(g, (s * 3.9 - (1.5 if s > 0 else -1.5) * 1, 0, -.6), (s * 3.9 + (1.5 if s > 0 else -1.5) * .6, 0, -.6), 6.8 if s < 0 else 5.2, 1.5, top=.25, seed=s, ch=.6); g.box((s * 2.35, 0, .3), (1.0, 1.8, 1.4), 'ancientstone', None, .4)
    arch(g, (0, 0, 0), 4.4, 4.0, 1.4, n=15, keep=.62, thick=.8); [g.box((x, y, .2), (1.1, .8, .8), 'ancientstone', Matrix.Rotation(r, 3, 'Z') @ Matrix.Rotation(.3, 3, 'X'), .4) for x, y, r in ((1.1, -1.4, .4), (2.0, -2.2, 1.2), (.6, 1.6, 2), (3.4, 1.5, .3))]; rubble(g, (1.6, 0, 0), 2.6, 16); lathe(g, (-3.9, -.95, 3.6), [(0, 0), (.3, .02), (.32, .06), (0, .07)], 'ancient_dark', 14) if False else ring(g, (-3.9, -.78, 3.8), .5, .08, 'ancientstone', 18, 1)
@one
def paving(g, R=3.0):   # broken floor slabs
    n = int(R / .5)
    for i in range(-n, n + 1):
        for j in range(-n, n + 1):
            x, y = i * 1.0 + (j % 2) * .5, j * 1.0
            if math.hypot(x, y) < R and random.random() < .86: g.box((x, y, -.09 + rnd(-.03, .02)), (.96, .96, .24), 'ancientstone', Matrix.Rotation(rnd(-.03, .03), 3, 'X') @ Matrix.Rotation(rnd(-.03, .03), 3, 'Y'), .5)
@one
def statue(g, broken=False):
    g.box((0, 0, .5), (1.4, 1.4, 1.2), 'ancientstone', None, .5); g.box((0, 0, 1.15), (1.6, 1.6, .16), 'ancientstone', None, .5); P = [(.52, 1.2), (.56, 1.5), (.5, 2.1), (.44, 2.8), (.5, 3.3), (.46, 3.65), (.2, 3.85)]; 
    lathe(g, (0, 0, 0), P[: 4 if broken else 7], 'ancientstone', 14, 3, .6)
    for i in range(9): a = -pi / 2 + (i - 4) * .38; g.tube([V((math.cos(a) * .56, math.sin(a) * .56, 1.25)), V((math.cos(a) * .47, math.sin(a) * .47, 2.4)), V((math.cos(a) * .42, math.sin(a) * .42, 2.8 if broken else 3.3))], [.07, .05, .03], 'ancientstone', 5)
    if broken: rubble(g, (.3, -1.6, 0), .8, 6); lathe(g, (1.2, -1.3, .15), [(0, -.24), (.2, -.16), (.25, 0), (.2, .18), (0, .26)], 'ancientstone', 10); return
    lathe(g, (0, -.05, 3.85), [(.34, -.12), (.3, .05), (.32, .25), (.24, .45), (0, .55)], 'ancientstone', 12); g.box((0, -.3, 4.02), (.22, .12, .3), 'ancient_dark'); [g.tube([V((s * .45, 0, 3.55)), V((s * .55, -.25, 3.0)), V((s * .08, -.6, 2.85))], [.17, .16, .09], 'ancientstone', 8) for s in (-1, 1)]; g.box((0, -.68, 2.4), (.12, .05, 2.1), 'ancientstone', None, .5); g.box((0, -.68, 3.35), (.5, .08, .1), 'ancientstone')
@one
def obelisk(g): g.box((0, 0, .1), (1.9, 1.9, .7), 'ancientstone', None, .5); g.box((0, 0, 3.0), (1.1, 1.1, 5.2), 'ancient_dark', None, .4, None, .62); g.box((0, 0, 5.9), (.68, .68, .62), 'ancient_dark', None, .5, None, .02); [g.box((x * (.555 - .035 * k), 0, 1.6 + k * .55), (.02, .22, .3), 'rune', Matrix.Rotation(-x * .04, 3, 'Y')) for x in (-1, 1) for k in range(6)]; [g.box((0, y * (.555 - .035 * k), 1.6 + k * .55), (.22 if k % 2 else .1, .02, .3), 'rune', Matrix.Rotation(y * .04, 3, 'X')) for y in (-1, 1) for k in range(6)]
@one
def sarcophagus(g): g.box((0, 0, .15), (1.5, 2.7, .3), 'ancientstone', None, .5); g.box((0, 0, .65), (1.15, 2.3, .8), 'ancientstone', None, .5); g.box((.18, .1, 1.12), (1.3, 2.45, .2), 'ancientstone', rz(.09), .5); [g.box((s * .59, y, .65), (.05, .4, .5), 'ancient_dark') for s in (-1, 1) for y in (-.75, 0, .75)]; g.tube([V((.18, -.9, 1.24)), V((.15, 0, 1.3)), V((.12, .9, 1.26))], [.2, .3, .18], 'ancientstone', 9)
@one
def brazier(g): lathe(g, (0, 0, 0), [(.3, 0), (.26, .08), (.08, .16), (.07, .8), (.12, .86), (.36, 1.02), (.42, 1.2), (.36, 1.2), (.3, 1.06), (0, 1.02)], 'iron', 12); [g.box((rnd(-.22, .22), rnd(-.22, .22), 1.12), (.12, .12, .1), 'embers' if i % 2 else 'coal', rz(i)) for i in range(16)]; socket('fire', (0, 0, 1.15))
@one
def dolmen(g): [put(g, rock(40 + i, (.55, .5, 1.5), 14, 2, 'rock'), (x, y, .9), rz(i)) for i, (x, y) in enumerate(((-1.3, -.7), (1.3, -.7), (-1.1, 1.1), (1.2, 1.1)))]; put(g, rock(50, (2.5, 2.1, .5), 16, 3, 'rock'), (0, .1, 2.5), Matrix.Rotation(.07, 3, 'X'))
@one
def standing_stone(g, seed=0):
    k = rock(60 + seed, (.75, .42, 2.0), 18, 3, 'rock'); put(g, k, (0, 0, 1.35))
    if seed == 1: [ring(g, (0, -.4 + .02 * i, 1.3 + i * .62), .2 - .03 * i, .022, 'rune', 14, 1) for i in range(2)]
# ------------------------------------------------------------------ towers and houses
@one
def tower_ruin(g):
    """Round keep, broken open on one side, with a stair along the inner wall to a surviving floor."""
    R, t, H = 4.4, .95, 11.5; n = 30; ch = .62; rows = int(H / ch); door = lambda a: abs((a + pi / 2 + pi) % (2 * pi) - pi) < .19
    for r in range(rows):
        for i in range(n):
            a = 2 * pi * (i + (.5 if r % 2 else 0)) / n; z = -.6 + (r + .5) * ch; lim = H * (.62 + .42 * noise.noise(V((math.cos(a) * .9, math.sin(a) * .9, 3.3))) + .28 * math.cos(a - 2.4))
            if z > lim or (door(a) and -.1 < z < 2.35): continue
            if z > 4.4 and abs(z - 5.9) < .7 and i % 8 == 2: continue
            g.box((math.cos(a) * (R - t / 2), math.sin(a) * (R - t / 2), z), (t * rnd(.97, 1.03), 2 * pi * R / n - .02, ch - .02), 'masonry', rz(a), .45)
    [g.box((x, -R + t / 2, 1.1), (.28, 1.15, 2.4), 'ancientstone', None, .5) for x in (-.85, .85)]; g.box((0, -R + t / 2, 2.5), (2.2, 1.2, .4), 'ancientstone', None, .5)
    m = 17; ri = R - t - .55; pts = []
    for i in range(m): a = -pi / 2 + .5 + i * .2; z = .2 * (i + 1); g.box((math.cos(a) * ri, math.sin(a) * ri, z - .15), (1.15, .78, .3), 'ancientstone', rz(a), .5); pts.append(V((math.cos(a) * ri, math.sin(a) * ri, z + .1)))
    for i in range(0, m - 1, 2): ramp(pts[i] - (Z * .2 if i == 0 else Z * 0), pts[min(i + 2, m - 1)], 1.1)
    ramp(pts[0] - Z * .26 - (pts[1] - pts[0]).normalized() * .7, pts[0], 1.1); zf = pts[-1].z; a0 = -pi / 2 + .5 + m * .2
    for i in range(22):   # half floor, some boards missing
        x = -3.3 + i * .3; h = math.sqrt(max(0, 3.42 ** 2 - x * x)); y0, y1 = -h, h
        if random.random() < .12: continue
        ca, sa = math.cos(a0 + 1.25), math.sin(a0 + 1.25)
        if x < -1.0: continue
        c = V((ca * x, sa * x, zf - .05)); g.box(c, (.27, y1 - y0, .07), 'planks', rz(a0 + 1.25), .6)
    [beam(g, V((math.cos(a0 + 1.25) * x - math.sin(a0 + 1.25) * -3.5, math.sin(a0 + 1.25) * x + math.cos(a0 + 1.25) * -3.5, zf - .2)), V((math.cos(a0 + 1.25) * x - math.sin(a0 + 1.25) * 3.5, math.sin(a0 + 1.25) * x + math.cos(a0 + 1.25) * 3.5, zf - .2)), .24, 'planks_dark') for x in (-1.0, .8, 2.4)]
    rubble(g, (3.6, 3.2, 0), 2.6, 26, 'masonry'); rubble(g, (-.8, .8, 0), 1.6, 10, 'masonry', (.2, .45)); socket('chest_a', (1.6, 1.6, 0), 2.2); socket('bones_human', (-1.4, 1.2, .02), .7); socket('barrel_a', (2.4, -.6, 0))
@one
def watchtower(g):
    """Timber lookout with a ladder stair, a walkable platform and a fire basket."""
    H = 6.4; W = 3.6; k = .62
    for x in (-1, 1):
        for y in (-1, 1): beam(g, (x * (W / 2 + k), y * (W / 2 + k), -.8), (x * W / 2, y * W / 2, H + 2.6), .3, 'bark_dead' if False else 'planks_dark'); g.box((x * (W / 2 + k), y * (W / 2 + k), 0), (.9, .9, .5), 'masonry')
    for z0, z1 in ((.4, 3.1), (3.3, 6.0)):
        for s in (-1, 1):
            e = lambda z: W / 2 + k * (1 - z / (H + 2.6)); [beam(g, (-e(z0) * q, s * e(z0), z0), (e(z1) * q, s * e(z1), z1), .14, 'planks_dark') for q in (-1, 1) if s > 0]; [beam(g, (s * e(z0), -e(z0) * q, z0), (s * e(z1), e(z1) * q, z1), .14, 'planks_dark') for q in (-1, 1)]
    boards(g, (0, 0, H), (W + 1.0, W + 1.0, .09), 16, 'planks', 'y', .015); [beam(g, (-W / 2 - .5, y, H - .17), (W / 2 + .5, y, H - .17), .24, 'planks_dark') for y in (-1.8, 0, 1.8)]
    for a, c, L in ((0, (0, W / 2 + .45), W + .9), (pi / 2, (W / 2 + .45, 0), W + .9), (pi / 2, (-W / 2 - .45, 0), W + .9), (0, (1.2, -W / 2 - .45), 2.1)): R = rz(a); boards(g, V((c[0], c[1], H + .55)), (L, .06, .85), int(L / .25), 'planks', 'x', .03, .01, R); g.box((c[0], c[1], H + 1.02), (L + .1, .16, .09), 'planks_dark', R)
    gable_roof(g, W, W, H + 2.6, 1.3, .55, 'shingle', end=.5); st = V((-1.35, -W / 2 - .45 - 6.6, 0)); stair(g, st, (-1.35, -W / 2 - .42, H + .05), 1.1, 32); [beam(g, (x, -W / 2 - .45 - 6.6 * q, 0), (x, -W / 2 - .45 - 6.6 * q, H * (1 - q) - .25), .16, 'planks_dark') for x in (-1.85, -.85) for q in (.25, .55)]
    socket('lantern_hang', (0, 0, H + 2.45)); socket('stool_a', (1.2, 1.1, H + .05)); socket('crate_a', (1.5, -1.4, H + .05), .2); socket('barrel_a', (-1.4, 1.4, H + .05)); socket('war_banner', (2.6, 2.6, 0)); socket('campfire', (3.8, -2.6, 0)); socket('woodpile', (0, 1.2, 0)); socket('weapon_rack', (1.1, 0, 0), pi / 2)
@one
def swamp_hut(g):
    """Leaning house on stilts with a crooked walkway."""
    F = 1.9; k = Geo(); b = Building(k, 5.0, 4.4, F, .14, out='planks', inn='planks', uv=.5); boards(k, (0, -.6, F - .03), (6.2, 6.8, .08), 24, 'planks', 'x', .03, .014); [beam(k, (-3.1, y, F - .16), (3.1, y, F - .16), .2, 'planks_dark') for y in (-3.8, -1.4, 1.0, 2.6)]; b.walls(F, 2.3, [('f', -1.0, 0, 1.12, 2.1, 'door'), ('f', 1.3, .9, .8, .8, 'window'), ('r', 0, .9, .8, .8, 'window'), ('l', .6, .9, .8, .8, 'window')]); b.frame(F, 2.3, 1.5); b.gables(F + 2.3, 1.9, 'x', 'planks', 'planks'); s0 = b.open; b.open = [o for o in s0 if o[5] == 'window']; b.fit(shutters='planks_dark'); b.open = s0; [k.box((-1.0 + s * .62, -2.2, F + 1.05), (.12, .3, 2.1), 'planks_dark') for s in (-1, 1)]; gable_roof(k, 5.0, 4.4, F + 2.3, 1.9, .7, 'thatch', sag=.2); socket('door_b', (-1.56, -2.14, F + .02)); put(g, k)
    [pole(g, (x + rnd(-.3, .3), y + rnd(-.3, .3), -3.5), (x, y, F + (rnd(.9, 1.2) if y < -3 else 0)), .15, 'bark_dead') for x in (-2.9, 0, 2.9) for y in (-3.7, -1.2, 2.4)]; beam(g, (-2.9, -3.75, F + .95), (.2, -3.75, F + .95), .08, 'planks_dark')
    stair(g, (2.0, -8.0, .0), (2.0, -4.0, F), 1.3, 10, rail=False); [pole(g, (x, -6.0, -2.5), (x, -6.0, 1.0), .1, 'bark_dead') for x in (1.45, 2.55)]
    for w, p, a in (('bed', (-1.8, .95, F), 0), ('cauldron_tripod', (1.3, .7, F), 0), ('shelf_jars', (.2, 1.92, F), 0), ('table_a', (1.6, -1.2, F), 0), ('stool_a', (.6, -.7, F), 0), ('candle_lit', (1.6, -1.2, F + .78), 0), ('herbs_hang', (0, 0, F + 2.4), 0), ('herbs_hang', (-.6, .4, F + 2.4), 1), ('net_rack', (-1.6, -3.0, F), 0), ('barrel_a', (2.7, -2.6, F), 0), ('basket_a', (-2.6, -3.3, F), 0), ('lantern_wall', (-.2, -2.25, F + 1.9), 0)): socket(w, p, a)
    socket('room', (0, 0, F + 1.6), 0, (4.7, 4.1, 3.2))
def house_burned():
    """Stone house whose roof has fallen in; hearth and chimney still stand."""
    g = Geo(); W, D = 9.0, 6.4; g.box((0, 0, -.12), (W, D, .3), 'soot', None, .4)
    dressed(g, (-W / 2, -D / 2, -.5), (-1.3, -D / 2, -.5), 3.5, .5, 'cobble', .4, .5, 1); dressed(g, (0, -D / 2, -.5), (W / 2, -D / 2, -.5), 3.5, .5, 'cobble', .4, .75, 2); dressed(g, (-W / 2, D / 2, -.5), (W / 2, D / 2, -.5), 3.8, .5, 'cobble', .4, .7, 3); dressed(g, (W / 2, -D / 2, -.5), (W / 2, D / 2, -.5), 3.6, .5, 'cobble', .4, .5, 4); dressed(g, (-W / 2, -D / 2, -.5), (-W / 2, D / 2, -.5), 5.0, .5, 'cobble', .4, .3, 5)
    chimney(g, (-W / 2 - .35, .2, 0), 7.2, 1.4, 1.0, yaw=pi / 2); hearth(g, (-W / 2 + .3, .2, .02), -pi / 2, 1.9, 3.6, False); beam(g, (-1.35, -D / 2, -.2), (-1.35, -D / 2, 2.4), .24, 'charcoal'); beam(g, (.05, -D / 2, -.2), (.05, -D / 2, 2.4), .24, 'charcoal'); beam(g, (-1.5, -D / 2, 2.45), (.2, -D / 2, 2.45), .26, 'charcoal')
    for i in range(9): x = -3.6 + i * .95; y = rnd(-1, 1); beam(g, (x, -D / 2 + rnd(.2, 1.4), rnd(.05, .4)), (x + rnd(-.9, .9), D / 2 - rnd(0, 1.2), rnd(.5, 3.0)), .18, 'charcoal')
    beam(g, (-W / 2, .1, 4.4), (1.9, -.4, .3), .26, 'charcoal'); rubble(g, (1.5, .6, 0), 2.6, 18, 'cobble', (.2, .5)); [boards(g, (rnd(-2, 3), rnd(-2, 2), .12 + .05 * i), (1.4, .9, .05), 5, 'charcoal', 'x', .03, .02, rz(rnd(0, 6)) @ Matrix.Rotation(rnd(-.15, .15), 3, 'X')) for i in range(5)]; socket('bones_human', (2.8, -1.4, .04), 2.0); socket('chest_a', (3.6, 2.2, .04), -.2); socket('bucket_a', (-2.6, -1.8, .04)); return g
def house_abandoned():
    """Timber house left to rot: holed roof, doorway without a door, enterable."""
    g = Geo(); F = .24; W, D = 7.0, 5.2; b = Building(g, W, D, F, .22, out='plaster_grey', uv=.4); b.base(); H = 2.5; b.walls(F, H, [('f', -1.0, 0, 1.16, 2.14, 'open'), ('f', 1.8, .85, 1.0, .95, 'open'), ('l', 0, .9, .9, .9, 'open'), ('b', 1.4, .9, 1.0, .9, 'open'), ('r', .6, .4, 1.5, 1.7, 'open')]); b.frame(F, H, 1.1); b.gables(F + H, 2.5, 'x', 'planks_dark', 'planks'); b.fit(shutters=None)
    gable_roof(g, W, D, F + H, 2.5, .5, 'thatch', sag=.35, holes=lambda u, v: noise.noise(V((u * 2.1, v * 1.7, 4.2))) > .16); [beam(g, (x, -D / 2 + .2, F + H - .1), (x, D / 2 - .2, F + H - .1 - (1.3 if x > 1 else 0)), .18, 'planks_dark') for x in (-1.6, 1.6)]; q = rz(.5); boards(g, V((1.5, -D / 2 - .1, 1.25)), (.5, .035, 1.0), 3, 'wood_green', 'x', .02, .004, Matrix.Rotation(.3, 3, 'Y')); chimney(g, (W / 2 + .3, .5, 0), 5.2, 1.15, .8, yaw=pi / 2); hearth(g, (W / 2 - .24, .5, F), pi / 2, 1.6, 2.7, False); boards(g, (-2.4, -3.6, .08), (1.1, 2.0, .05), 5, 'planks', 'x', .01, .01, Matrix.Rotation(.05, 3, 'X'))
    for w, p, a in (('bed', (-2.6, 1.3, F), .1), ('table_a', (.6, -.4, F), .6), ('stool_a', (.9, 1.4, F), 0), ('chest_a', (-2.7, -.6, F), .3), ('bottle_mess', (.6, 1.8, F), 0), ('bones_human', (1.8, -1.4, F + .03), 2), ('barrel_a', (3.0, -3.2, 0), 0), ('crate_a', (-3.8, -3.0, 0), .5)):
        if w != 'bottle_mess': socket(w, p, a)
    b.room(F, 3.6); return g
def log_cabin(roofless=False):
    g = Geo(); W, D = 5.6, 4.6; F = .28; r = .145; n = 9; door_x = -.9
    [stones(g, a, b2, .45, .5, 'masonry', .22) for a, b2 in (((-W / 2, -D / 2, -.25), (W / 2, -D / 2, -.25)), ((-W / 2, D / 2, -.25), (W / 2, D / 2, -.25)), ((-W / 2, -D / 2, -.25), (-W / 2, D / 2, -.25)), ((W / 2, -D / 2, -.25), (W / 2, D / 2, -.25)))]; boards(g, (0, 0, F - .02), (W, D, .05), 16, 'floorboards', 'y')
    for i in range(n):
        z = F + r + i * r * 1.86; dead = roofless and i > n - 4
        for s in (-1, 1):
            if not (dead and s > 0): pole(g, (-W / 2 - .35, s * D / 2, z), (W / 2 + .35, s * D / 2, z), r, 'logs') if s > 0 or z > F + 2.15 else [pole(g, a, b2, r, 'logs') for a, b2 in (((-W / 2 - .35, -D / 2, z), (door_x - .6, -D / 2, z)), ((door_x + .6, -D / 2, z), (W / 2 + .35, -D / 2, z)))]
            if not (dead and s < 0 and i > n - 3): pole(g, (s * W / 2, -D / 2 - .35, z + r * .93), (s * W / 2, D / 2 + .35, z + r * .93), r, 'logs')
    [beam(g, (door_x + s * .62, -D / 2, F), (door_x + s * .62, -D / 2, F + 2.2), .2, 'planks_dark') for s in (-1, 1)]; zt = F + n * r * 1.86 + .1; b = Building(g, W, D, F, .12, out='planks', inn='planks', uv=.5)
    if not roofless: b.gables(zt, 1.9, 'x', 'planks', 'planks'); socket('door_b', (door_x - .56, -D / 2 + .02, F + .02))
    gable_roof(g, W, D, zt, 1.9, .55, 'shingle', sag=.12, holes=(lambda u, v: noise.noise(V((u * 1.9 + 3, v * 1.6, 1.2))) > -.05) if roofless else None); chimney(g, (W / 2 + .45, .4, 0), zt + 2.4, 1.1, .8, yaw=pi / 2); hearth(g, (W / 2 - .15, .4, F), pi / 2, 1.5, 2.5, not roofless); g.box((door_x, -D / 2 - .55, .1), (1.4, .8, .24), 'masonry'); ramp((door_x, -D / 2 - 1.7, -.06), (door_x, -D / 2 - .95, F + .02), 1.4); ramp((door_x, -D / 2 - 1.0, F + .02), (door_x, -D / 2 + .1, F + .02), 1.3)
    for w, p, a in (('bed', (-2.0, 1.15, F), 0), ('table_a', (.7, -.9, F), .2 if roofless else 0), ('stool_a', (.5, -.1, F), 0), ('chest_a', (-.6, 1.9, F), 0), ('woodpile', (0, D / 2 + .55, 0), pi), ('chopping', (2.6, -3.6, 0), .4)): socket(w, p, a)
    if not roofless: socket('candle_lit', (.7, -.9, F + .78)); socket('rug_a', (.2, .6, F + .012), 0)
    socket('room', (0, 0, F + 1.6), 0, (W, D, 3.4)); return g
# ------------------------------------------------------------------ caves: rock shells with a real interior
def cave(mat='rock', L=26.0, seed=1, W=4.8, H=3.9, ice=False):
    """A tunnel (front at -Y) that opens into a chamber, inside an irregular rock mass. One closed shell: outside faces out, tunnel faces in."""
    g = Geo(); nu, nv = 44, 52; ctr = lambda t: V((1.3 * math.sin(min(t, .74) / .74 * pi) * (1 if seed < 2 else -1), -L / 2 + L * t, 0)); off = 0
    C = lambda t: ctr(t) - V((off, 0, 0)); wid = lambda t: W * (.86 + .14 * math.cos(t * 9)) * (1 + .5 * math.exp(-(t / .07) ** 2)) * (1 + 1.25 * math.exp(-((t - .72) / .17) ** 2)); hei = lambda t: H * (1 + .85 * math.exp(-((t - .72) / .19) ** 2)) * (1 + .35 * math.exp(-(t / .08) ** 2))
    end = lambda t: math.sqrt(max(0, 1 - max(0, (t - .86) / .14) ** 2))
    def inner(t, a): c = C(t); w, h = wid(t) / 2 * end(t), hei(t) * end(t) ** .6; ca, sa = math.cos(a), math.sin(a); r = 1 + .22 * fbm(V((ca * 1.4 + seed, sa * 1.4, t * L * .32)), 3); return c + V((ca * w * r, 0, max(-.35, sa * h * r)))
    def outer(t, a): c = C(t); w, h = wid(t) / 2 + 2.6 + 1.6 * math.sin(t * pi), hei(t) + 1.9 + 2.2 * math.sin(t * pi); ca, sa = math.cos(a), math.sin(a); n1 = fbm(V((ca * 1.1 + seed * 3, sa * 1.1, t * L * .14)), 4); r = 1 + .34 * n1 + .07 * abs(noise.noise(V((ca * 5, sa * 5, t * 14)))); k = 1 if t < .9 else math.sqrt(max(.0, 1 - ((t - .9) / .1) ** 2)); return c + V((ca * w * r * (.35 + .65 * k), 2.4 * n1 - (1.4 if t == 0 else 0) * max(0, sa) + (t > .9) * 2.2 * (t - .9) / .1, -1.4 + max(0, sa) * (h * r + 1.4) * (.2 + .8 * k)))
    A = [pi * (-.06 + 1.12 * j / nv) for j in range(nv + 1)]; uv = lambda p: (p.x * .3 + p.y * .3, p.z * .3)
    for fn, flip in ((inner, True), (outer, False)):
        vs = [fn(i / nu, a) for i in range(nu + 1) for a in A]; m = nv + 1; fs = []
        for i in range(nu):
            for j in range(nv): f = (i * m + j, i * m + j + 1, (i + 1) * m + j + 1, (i + 1) * m + j); fs.append(f if flip else f[::-1])
        g.add(vs, fs, [[uv(vs[k]) for k in f] for f in fs], mat)
    a, b = [inner(0, x) for x in A], [outer(0, x) for x in A]; m = nv + 1; fs = [(m + j, m + j + 1, j + 1, j) for j in range(nv)]; g.add(a + b, fs, [[uv((a + b)[k]) for k in f] for f in fs], mat); back = [outer(1, x) for x in A][::-1]; g.add(back, [tuple(range(m))], [[uv(p) for p in back]], mat)
    for i in range(17 if not ice else 34):   # stalactites and stalagmites
        t = rnd(.1, .92); an = rnd(.6, 2.5); p = inner(t, an); l = rnd(.4, 1.5) * (1.4 if ice else 1); r = rnd(.08, .2); mm = 'ice_block' if ice else mat; g.tube([p + Z * .25, p - Z * l * .5, p - Z * l], [r * 1.5, r * .7, .01], mm, 6)
        if i % 3 == 0 and abs(p.x - C(t).x) > .9: g.tube([V((p.x, p.y, -.3)), V((p.x, p.y, l * .35)), V((p.x, p.y, l * .7))], [r * 2, r, .01], mm, 6)
    for i in range(20): t = rnd(-.02, 1.0); s = random.choice((-1, 1)); q = rnd(.5, 1.6); c = C(max(0, min(1, t))); put(g, rock(seed * 100 + i, (q, q * .9, q * .75), 12, 2, mat), c + V((s * (wid(t) / 2 + 3.0 + rnd(0, 2.6)), rnd(-1.5, 1.5), q * .2)), rz(rnd(0, 6)))
    for i in range(12): t = rnd(.25, .95); s = random.choice((-1, 1)); q = rnd(.2, .5); put(g, rock(seed * 200 + i, (q, q, q * .7), 9, 1, 'ice_block' if ice else mat), C(t) + V((s * wid(t) * .42 * end(t), 0, q * .2)), rz(rnd(0, 6)))
    ch = C(.72); sc = lambda x, y, z=0: ch + V((x, y, z)); socket('room', C(.72) + Z * 2.4, 0, (wid(.72) * 1.3 + 1.6, L * .57, hei(.72) * 1.3 + 2.6)); socket('room', C(.25) + Z * 1.7, 0, (W * 1.4 + 2.2, L * .44, H * 1.3 + 2.6)); return g, C, sc, wid
def cave_rock():
    g, C, sc, w = cave('rock', 27, 1.3)
    for t in (.14, .3, .46): c = C(t); [beam(g, c + V((s * 1.6, 0, -.2)), c + V((s * 1.45, 0, 2.75)), .2, 'planks_dark') for s in (-1, 1)]; beam(g, c + V((-1.85, 0, 2.8)), c + V((1.85, 0, 2.8)), .22, 'planks_dark')
    for w_, p, a in (('campfire', sc(.2, .5), 0), ('bones_human', sc(-1.8, 1.6), 1), ('crate_a', sc(2.4, -.8), .3), ('barrel_a', sc(2.7, .4), 0), ('chest_a', sc(1.2, 3.0), -.3), ('lantern_wall', C(.3) + V((-1.2, -.12, 1.9)), 0), ('coal_pile', sc(-2.6, -1.0), 0), ('bucket_a', sc(1.7, -1.6), 0)): socket(w_, p, a)
    return g
def cave_ice():
    g, C, sc, w = cave('rock_snow', 28, 2.2, 5.0, 4.2, True); [g.tube([sc(x, y, -.4), sc(x + rnd(-.3, .3), y, h * .6), sc(x + rnd(-.5, .5), y + rnd(-.3, .3), h)], [r, r * .75, .02], 'ice_block', 6) for x, y, h, r in ((2.6, 1.0, 2.6, .5), (3.1, -.3, 1.7, .4), (-2.9, 2.0, 2.9, .55), (-2.4, -1.4, 1.5, .35), (.6, 3.2, 2.2, .5), (-3.3, .5, 1.3, .3))]; socket('light_ice', sc(0, .8, 2.6)); socket('light_ice', C(.3) + Z * 2.2); socket('bones_human', sc(1.0, -1.4), .5); socket('chest_a', sc(-1.0, 2.8), .2); return g
def cave_sea():
    g, C, sc, w = cave('rock', 25, 3.1, 5.6, 4.4)
    for w_, p, a in (('boat_broken', sc(-1.4, .4, .05), .5), ('barrel_a', sc(2.5, .6), 0), ('barrel_a', sc(3.0, -.2), 0), ('crate_a', sc(2.4, 1.8), .3), ('crate_a', sc(2.5, 1.7, .72), .6), ('net_rack', sc(.4, 3.0), .1), ('chest_a', sc(3.1, 2.4), -1.2), ('lantern_wall', C(.42) + V((-1.7, 0, 1.9)), 0), ('sack_a', sc(1.8, 2.7), 0)): socket(w_, p, a)
    return g
# ------------------------------------------------------------------ remains
@one
def giant_skull(g):
    def P(u, v): d = V((math.cos(u) * math.cos(v), math.sin(u) * math.cos(v), math.sin(v))); sn = max(0, -d.y) ** 2; r = 1.7 + .1 * noise.noise(d * 2); p = V((d.x * r * (1 - .45 * sn), d.y * r * (1 + 1.1 * sn), d.z * r * (.8 - .3 * sn) - .5 * sn)); return p + V((0, 0, 1.15))
    n, m = 26, 14; vs = [P(2 * pi * i / n, -pi / 2 + pi * j / m) for j in range(m + 1) for i in range(n)]; fs = []
    for j in range(m):
        for i in range(n):
            a, b, c, d = j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i; q = (vs[a] + vs[c]) / 2
            if any((q - V((s * 1.02, -1.05, 1.55))).length < .5 for s in (-1, 1)) or (q - V((0, -3.0, 1.25))).length < .42: continue
            fs.append((a, b, c, d))
    g.add(vs, fs, [[(vs[k].x * .3 + vs[k].y * .3, vs[k].z * .3) for k in f] for f in fs], 'bone'); g.add([v * .93 + V((0, 0, .08)) for v in vs], [f[::-1] for f in fs], [[(0, 0)] * 4 for f in fs], 'soot'); [ring(g, (s * 1.02, -1.1, 1.55), .52, .13, 'bone', 14, 0 if False else 1) for s in (-1, 1)]
    for s in (-1, 1): [g.tube([V((s * (.35 + .05 * i), -3.35 + i * .33, .72)), V((s * (.37 + .05 * i), -3.4 + i * .33, .2 + .06 * i))], [.13, .02], 'bone', 6) for i in range(7)]; g.tube([V((s * 1.15, .2, 1.9)), V((s * 1.9, .7, 2.7)), V((s * 2.3, .2, 3.4)), V((s * 2.2, -.7, 3.8))], [.38, .3, .18, .02], 'bone', 9); g.tube([V((s * 1.25, .4, .5)), V((s * 1.0, -1.4, .12)), V((s * .45, -3.1, .2))], [.2, .2, .1], 'bone', 7)
@one
def giant_ribs(g):
    for i in range(9):
        y = i * 1.5; h = 4.4 * math.sin(.55 + i * .25) + .6; w = h * .72
        for s in (-1, 1):
            if (i, s) in ((3, 1), (6, -1)): g.tube([V((s * w * .9, y, .1)), V((s * (w + 1.6), y + .9, .25)), V((s * (w + 2.6), y + 1.9, .05))], [.16, .14, .03], 'bone', 7); continue
            g.tube([V((s * .25, y, h)), V((s * w * .8, y + .1, h * .96)), V((s * w * 1.1, y + .2, h * .5)), V((s * w * .75, y + .1, -.3))], [.2, .19, .16, .1], 'bone', 8)
        g.box((0, y, h + .05), (.55, .75, .5), 'bone', Matrix.Rotation(.1, 3, 'X'), .4, None, .7); g.tube([V((0, y, h + .2)), V((0, y + .15, h + 1.0))], [.16, .04], 'bone', 6)
@one
def shipwreck(g):
    """Broken hull lying on its side: ribs, planking with gaps, deck stumps and a fallen mast."""
    L = 21.0; n = 15; R = Matrix.Rotation(.3, 3, 'Y'); wd = lambda t: 3.1 * (1 - abs(2 * t - 1) ** 2.6) ** .7 + .12; k = Geo()
    prof = lambda t, a, s: V((s * wd(t) * math.sin(a) ** .8, -L / 2 + L * t, 3.2 * (1 - math.cos(a)) * (1 + .25 * abs(2 * t - 1) ** 2) + .7 * abs(2 * t - 1) ** 3))
    for i in range(1, n):
        t = i / n
        for s in (-1, 1): top = rnd(.75, 1.05) * pi * .5 * (1 if s < 0 else rnd(.5, 1)); k.tube([prof(t, top * j / 6 + .001, s) for j in range(7)], [.17 - .012 * j for j in range(7)], 'planks_dark', 6)
    for s in (-1, 1):
        for j in range(9):
            for i in range(n):
                t0, t1 = i / n, (i + 1) / n; a0, a1 = (j + .06) / 9 * pi / 2, (j + .94) / 9 * pi / 2
                if noise.noise(V((i * .37, j * .42, s * 5))) > (.02 if s > 0 else .2) - j * .015 or .44 < t0 < .52: continue
                q = [prof(t0, a0, s), prof(t1, a0, s), prof(t1, a1, s), prof(t0, a1, s)]; q = [p + (p - V((0, p.y, 2.4))).normalized() * .16 for p in q]; q = q if s > 0 else [q[1], q[0], q[3], q[2]]; b = len(k.v); k.quad(q, 'driftwood' if (i + j) % 4 else 'planks_dark', .45, .07)
    k.tube([V((0, -L / 2 + L * i / 14, .05 + .7 * abs(i / 7 - 1) ** 3)) for i in range(15)], [.24] * 15, 'planks_dark', 7); [k.tube([V((0, y * L / 2, .6)), V((0, y * (L / 2 + .7), 2.6)), V((0, y * (L / 2 + .8), 4.4 if y < 0 else 3.2))], [.26, .22, .16], 'planks_dark', 7) for y in (-1, 1)]
    for i in range(16): y = -L / 2 + 1.6 + i * .42; w = wd((y + L / 2) / L) * .96; (random.random() < .8) and k.box((rnd(-.2, .2), y, 2.95), (w * 2 * rnd(.6, 1), .36, .07), 'driftwood', Matrix.Rotation(rnd(-.04, .04), 3, 'Y'), .5)
    put(g, k, (0, 0, -.7), R); pole(g, (1.5, 2.0, .8), (9.0, 7.5, .3), .28, 'driftwood', .16, 9); pole(g, (4.6, 6.4, .7), (6.8, 3.2, .4), .1, 'driftwood'); g.quad([(5.0, 5.8, .75), (6.6, 3.5, .5), (8.4, 5.2, .12), (7.0, 7.4, .2)], 'canvas', .5); [rope(g, (4.6, 6.2, .8), (rnd(3, 9), rnd(1, 9), .05), .1, .02) for i in range(4)]; [boards(g, (rnd(-6, 7), rnd(-9, 9), .1), (rnd(1, 2.4), .3, .05), 1, 'driftwood', 'y', 0, 0, rz(rnd(0, 6))) for i in range(12)]
    socket('barrel_a', (3.4, -3, .1)); socket('crate_a', (4.0, 1.0, .05), .4); socket('chest_a', (1.0, -1.0, .3), .6); socket('barrel_a', (-4.6, 5, .0)); socket('bones_human', (4.6, -5.0, .02), 1.2)
@one
def shrine(g):
    stones(g, (-.7, .25, -.3), (.7, .25, -.3), 1.0, .5, 'masonry', .22); stones(g, (-.7, -.25, -.3), (.7, -.25, -.3), 1.0, .5, 'masonry', .22); g.box((0, 0, .75), (1.7, 1.2, .12), 'ancientstone', None, .5); [g.box((x, .1, 1.35), (.22, .8, 1.1), 'ancientstone', None, .5) for x in (-.6, .6)]; g.box((0, .5, 1.35), (1.2, .14, 1.1), 'ancientstone', None, .5); gable_roof(g, 1.7, 1.2, 1.9, .55, .2, 'slate', end=.12, sag=0, rafters=False); lathe(g, (0, .15, .81), [(.17, 0), (.15, .3), (.12, .5), (.08, .55), (.1, .65), (.07, .78), (0, .82)], 'ancientstone', 10); [g.box((rnd(-.4, .4), rnd(-.45, -.2), .83), (.08, .05, .04), 'gold' if i < 3 else 'clay', rz(i)) for i in range(6)]; [socket('candle_lit', (x, -.35, .81)) for x in (-.5, .15, .55)]; g.box((0, -1.0, .02), (1.6, .8, .16), 'masonry', None, .5); socket('flowerbox', (0, -.75, .35)) if False else None
@one
def temple_base(g, W=17.0, D=26.0):
    for i in range(3): e = (2 - i) * .55; [stones(g, a, b, .8 + i * .28, .62, 'ancientstone', .5, .015) for a, b in (((-W / 2 - e, -D / 2 - e, -.75), (W / 2 + e, -D / 2 - e, -.75)), ((-W / 2 - e, D / 2 + e, -.75), (W / 2 + e, D / 2 + e, -.75)), ((-W / 2 - e, -D / 2 - e, -.75), (-W / 2 - e, D / 2 + e, -.75)), ((W / 2 + e, -D / 2 - e, -.75), (W / 2 + e, D / 2 + e, -.75)))]
    for i in range(int(W / 1.4)):
        for j in range(int(D / 1.4)):
            if noise.noise(V((i * .33, j * .33, 9))) < .28: g.box((-W / 2 + .7 + i * 1.4 + .3, -D / 2 + .7 + j * 1.4 + .3, .46 + rnd(-.02, .015)), (1.37, 1.37, .3), 'ancientstone', Matrix.Rotation(rnd(-.012, .012), 3, 'X'), .4)
    g.box((0, 0, .27), (W, D, .2), 'soil', None, .4); [ramp((x0, y0, .0), (x1, y1, .6), w) for x0, y0, x1, y1, w in ((0, -D / 2 - 1.9, 0, -D / 2 + .2, W), (0, D / 2 + 1.9, 0, D / 2 - .2, W), (-W / 2 - 1.9, 0, -W / 2 + .2, 0, D), (W / 2 + 1.9, 0, W / 2 - .2, 0, D))]
@one
def temple_eye(g): lathe(g, (0, 0, 0), [(2.2, 0), (2.2, .35), (1.9, .35), (1.9, .12), (0, .12)], 'ancientstone', 24, 6, .5); lathe(g, (0, 0, .27), [(0, 0), (1.9, .0005)], 'water_dark', 24); [g.box((math.cos(a) * 2.05, math.sin(a) * 2.05, .36), (.12, .2, .02), 'rune', rz(a)) for a in [i * pi / 6 for i in range(12)]]; socket('light_rune', (0, 0, 1.0))
@one
def ice_spires(g): [g.tube([V((x, y, -.6)), V((x + rnd(-.3, .3), y, h * .6)), V((x + rnd(-.6, .6), y + rnd(-.4, .4), h))], [r, r * .7, .02], 'ice_block', 6) for x, y, h, r in [(rnd(-2, 2), rnd(-1.6, 1.6), rnd(1, 4.6), rnd(.3, .7)) for i in range(9)]]
@one
def sea_stack(g, s=0): [put(g, rock(300 + s * 10 + i, (4.4 - i * .75, 3.8 - i * .6, 3.4), 20, 3, 'rock'), (rnd(-.8, .8), rnd(-.8, .8), i * 3.7), rz(i + s)) for i in range(4 + s)]
@one
def windmill(g):
    """Abandoned mill with torn sails."""
    n = 14; R = 3.4; H = 8.2; door = lambda a: abs((a + pi / 2 + pi) % (2 * pi) - pi) < .2
    for r in range(18):
        z = -.4 + r * .48; rr = R * (1 - .035 * r * .62)
        for i in range(n * 2):
            a = 2 * pi * (i + (.5 if r % 2 else 0)) / (n * 2)
            if door(a) and -.1 < z < 2.1: continue
            g.box((math.cos(a) * rr, math.sin(a) * rr, z + .24), (.5, 2 * pi * rr / (n * 2) - .015, .465), 'cobble', rz(a), .5)
    hip_cone(g, R * .66, H, 2.6, 10, 'shingle'); hub = V((0, -3.3, H - .1)); beam(g, (0, 0, H - .1), hub + V((0, -.3, 0)), .34, 'planks_dark')
    for k in range(4):
        a = .5 + k * pi / 2; d = V((math.cos(a), 0, math.sin(a))); s = V((-math.sin(a), 0, math.cos(a))); e = 5.6 if k != 2 else 3.2; beam(g, hub, hub + d * e, .16, 'planks_dark')
        for i in range(int(e / .5) - 1): p = hub + d * (1.0 + i * .5); beam(g, p, p + s * 1.2, .05, 'planks')
        if k != 2: p0, p1 = hub + d * 1.2, hub + d * (e * rnd(.5, .85)); g.quad([p0, p1, p1 + s * 1.1, p0 + s * 1.15], 'canvas', .5)
    for x in (-.78, .78): g.box((x, -R + .1, 1.0), (.2, .8, 2.2), 'planks_dark')
    g.box((0, -R + .1, 2.2), (1.8, .8, .22), 'planks_dark'); g.box((0, 0, -.05), (5.4, 5.4, .16), 'cobble', None, .5); lathe(g, (.6, .8, 0), [(1.1, 0), (1.1, .5), (0, .5)], 'masonry', 16, 4); lathe(g, (.6, .8, .55), [(.95, 0), (.95, .35), (0, .35)], 'masonry', 16, 4); beam(g, (.6, .8, .8), (.6, .8, 6), .25, 'planks_dark'); socket('sack_a', (-1.5, 1.2, .03)); socket('sack_a', (-1.9, .6, .03), 1); socket('barrel_a', (-1.6, -1.2, .03)); socket('room', (0, 0, 2.6), 0, (5.4, 5.4, 5.4))
@one
def gallows(g): beam(g, (0, 0, -.6), (0, 0, 4.2), .3, 'planks_dark'); beam(g, (0, 0, 4.1), (2.0, 0, 4.1), .22, 'planks_dark'); beam(g, (0, 0, 3.2), (.9, 0, 4.05), .15, 'planks_dark'); g.tube([V((1.7, 0, 4.0)), V((1.7, 0, 3.1))], [.02] * 2, 'rope', 5); [ring(g, (1.7, 0, z), .33 + .1 * math.sin((z - 1.3) * 1.8), .018, 'iron', 14) for z in (1.35, 1.8, 2.3, 2.8)]; [g.tube([V((1.7 + math.cos(a) * r0, math.sin(a) * r0, z0)) for r0, z0 in ((.33, 1.35), (.42, 2.1), (.33, 2.8), (.03, 3.15))], [.014] * 4, 'iron', 4) for a in [i * pi / 4 for i in range(8)]]; socket('bones_human', (1.6, -.3, 1.36), 1.5)

MODELS = {'column_a': column, 'column_broken': lambda: column(broken=True), 'column_fallen': lambda: column(fallen=True), 'ruin_wall_arch': ruin_wall_arch, 'ruin_wall_low': ruin_wall_low, 'ruin_corner': ruin_corner, 'ruin_gate': ruin_gate, 'paving': paving, 'statue_a': statue, 'statue_broken': lambda: statue(True), 'obelisk': obelisk, 'sarcophagus': sarcophagus, 'brazier': brazier, 'dolmen': dolmen, 'standing_a': standing_stone, 'standing_b': lambda: standing_stone(1), 'standing_c': lambda: standing_stone(2), 'standing_d': lambda: standing_stone(3),
    'tower_ruin': tower_ruin, 'watchtower': watchtower, 'swamp_hut': swamp_hut, 'house_burned': house_burned, 'house_abandoned': house_abandoned, 'cabin': log_cabin, 'cabin_ruin': lambda: log_cabin(True), 'cave_rock': cave_rock, 'cave_ice': cave_ice, 'cave_sea': cave_sea, 'giant_skull': giant_skull, 'giant_ribs': giant_ribs, 'shipwreck': shipwreck, 'shrine': shrine, 'temple_base': temple_base, 'temple_eye': temple_eye, 'ice_spires': ice_spires, 'sea_stack_a': sea_stack, 'sea_stack_b': lambda: sea_stack(1), 'windmill': windmill, 'gallows': gallows}
if __name__ == '__main__': run(MODELS, 'places', 'places')
