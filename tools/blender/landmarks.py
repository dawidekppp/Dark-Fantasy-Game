"""Castle, mine, lighthouse, laboratory, nest, crystals, aqueduct and the hollow tree -> assets/models/places/
  blender -b --factory-startup -P tools/blender/landmarks.py -- assets/models [names]
"""
import os, sys, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
from buildings import Building, gable_roof, hip_cone, stair
from props import one
from places import dressed, rubble, arch, cave, fbm

def battlement(g, a, b, z, t=.5, keep=.7):
    """Merlons along an edge; some have fallen."""
    a, b = V(a), V(b); d = b - a; L = d.length; d.normalize(); n = max(1, int(L / 1.5)); yaw = math.atan2(d.y, d.x)
    for i in range(n):
        if random.random() < keep: g.box(a + d * (i + .5) * L / n + Z * (z + .5), (.85, t, 1.0), 'ancientstone', rz(yaw), .5)

# ------------------------------------------------------------------ castle
@one
def castle_keep(g, W=13.0, H=13.5, t=1.3):
    """Square keep without a roof. A stone stair climbs three inner walls to a surviving wall walk."""
    h = W / 2; F = .2
    dressed(g, (-h, -h, -.8), (-1.5, -h, -.8), H * .8, t, ch=.62, top=.22, seed=11); dressed(g, (1.5, -h, -.8), (h, -h, -.8), H * .8, t, ch=.62, top=.5, seed=12)
    dressed(g, (-h, h, -.8), (h, h, -.8), H, t, ch=.62, top=.2, seed=13); dressed(g, (-h, -h, -.8), (-h, h, -.8), H, t, ch=.62, top=.12, seed=14); dressed(g, (h, -h, -.8), (h, h, -.8), H * .9, t, ch=.62, top=.5, seed=15)
    arch(g, (0, -h, 0), 2.6, 2.7, t + .1, n=13, thick=.6); dressed(g, (-1.5, -h, 4.7), (1.5, -h, 4.7), 2.4, t, ch=.6, top=.3, seed=16)
    for x, y in ((-h, -h), (h, -h), (-h, h), (h, h)): g.box((x, y, H * .36), (2.2, 2.2, H * .76 + 1), 'ancientstone', None, .4, None, .9)
    g.box((0, 0, F - .22), (W - t, W - t, .4), 'ancientstone', None, .5)
    i = h - t / 2 - .75; p = [V((i, -i + 1.2, F)), V((i, i, 3.0)), V((-i, i, 5.6)), V((-i, -i + .6, 7.6))]     # stair: three flights with landings
    for a, b in ((p[0], p[1] - V((0, 1.0, 0))), (p[1] - V((1.0, 0, 0)), p[2] + V((1.0, 0, 0))), (p[2] - V((0, 1.0, 0)), p[3])):
        d = b - a; flat = V((d.x, d.y, 0)); n = max(3, round(d.z / .2)); yaw = math.atan2(flat.y, flat.x)
        for k in range(n): zt = a.z + d.z * (k + 1) / n; c = a + flat * (k + .5) / n; g.box((c.x, c.y, zt - .3), (flat.length / n + .03, 1.45, .6), 'ancientstone', rz(yaw), .5)
        up = d.z / n + .02; e = a + flat * (n - 1) / n; f = flat.normalized()     # the ramp touches the nose of every step
        ramp(a - f * .95 - Z * .02, a + Z * up, 1.5); ramp(a + Z * up, V((e.x, e.y, b.z + .02)), 1.5); ramp(V((e.x, e.y, b.z + .02)), b + f * .3, 1.5)
    for q in (p[1], p[2]): g.box((q.x, q.y, q.z - .3), (2.0, 2.0, .6), 'ancientstone', None, .5)
    boards(g, (-i + 1.0, -i + .2, 7.56), (4.2, 1.9, .1), 9, 'planks', 'x', .02, .01); [beam(g, (-h + .3, y, 7.38), (-i + 3.2, y, 7.38), .22, 'planks_dark') for y in (-i - .5, -i + .9)]
    for y in (-2.2, 2.2): g.box((h - t * .5, y, 5.6), (t + .3, .7, 1.8), 'ancient_dark', None, .5)
    for k in range(4): beam(g, (-4.6 + k * 2.6, h - t, 8.4), (-4.4 + k * 2.6, h - t - rnd(1.5, 5), rnd(6.5, 8.2)), .28, 'planks_dark')
    rubble(g, (2.5, .5, F), 2.8, 22); rubble(g, (h + 2, 1, 0), 3.0, 26)
    socket('chest_a', (-i + 1.6, -i + .7, 7.62), .3); socket('bones_human', (-1.5, 1.8, F), .6); socket('table_a', (-2.4, -2.2, F), .1); socket('candelabra', (-3.6, -3.2, F)); socket('war_banner', (1.2, i, F)); socket('war_banner', (-1.8, i, F)); socket('barrel_a', (2.6, -4.0, F)); socket('chest_a', (0, 3.6, F), pi)
@one
def castle_wall(g, L=9.0, broken=0.0):
    dressed(g, (-L / 2, .7, -.8), (L / 2, .7, -.8), 5.6, .6, ch=.6, top=broken, seed=21 + broken * 9); dressed(g, (-L / 2, -.7, -.8), (L / 2, -.7, -.8), 6.2, .6, ch=.6, top=broken, seed=23 + broken * 9)
    if not broken: g.box((0, 0, 4.6), (L, 1.1, .3), 'ancientstone', None, .5); battlement(g, (-L / 2, -.75, 0), (L / 2, -.75, 0), 5.4)
    else: g.box((0, 0, .8), (L, 1.0, 3.2), 'ancient_dark', None, .5); rubble(g, (0, -1.8, 0), 3.2, 24)
@one
def castle_tower(g, R=3.1, H=9.5):
    n = 22
    for r in range(int((H + .8) / .6)):
        z = -.8 + r * .6
        for i in range(n):
            a = 2 * pi * (i + (.5 if r % 2 else 0)) / n
            if z > H * (.72 + .4 * noise.noise(V((math.cos(a), math.sin(a), 2.2)))): continue
            rr = R * (1.12 if z < .4 else 1); g.box((math.cos(a) * (rr - .4), math.sin(a) * (rr - .4), z + .3), (.85, 2 * pi * rr / n - .02, .58), 'ancientstone', rz(a), .45)
            if r in (6, 7) and i % 6 == 1: g.box((math.cos(a) * (rr + .02), math.sin(a) * (rr + .02), z + .3), (.12, .22, .6), 'ancient_dark', rz(a), .5)
    lathe(g, (0, 0, -.5), [(R * .86, 0), (R * .86, H * .62), (0, H * .62 + .01)], 'ancient_dark', 18, 5); rubble(g, (R, -R, 0), 1.9, 14)
@one
def castle_gate(g):
    for s in (-1, 1):
        c = V((s * 4.2, 0, 0)); g.box(c + Z * 3.3, (3.6, 4.2, 8.4), 'ancientstone', None, .35, None, .94); [dressed(g, c + V((-1.9, y, -.8)), c + V((1.9, y, -.8)), 9.0, .35, ch=.6, top=.12, seed=31 + s + y) for y in (-2.2, 2.2)]; [dressed(g, c + V((x, -2.2, -.8)), c + V((x, 2.2, -.8)), 9.0, .35, ch=.6, top=.12, seed=35 + s + x) for x in (-1.9, 1.9)]
        g.box(c + V((0, -2.42, 4.6)), (.3, .1, 1.5), 'ancient_dark')
    arch(g, (0, -1.0, 0), 4.2, 2.9, 1.2, n=15, thick=.7); arch(g, (0, 1.4, 0), 4.2, 2.9, 1.0, n=15, keep=.7, thick=.7); dressed(g, (-2.4, -1.0, 5.6), (2.4, -1.0, 5.6), 2.0, 1.0, top=.3, seed=41)
    for i in range(9): x = -1.9 + i * .47; g.box((x, -.1, 3.6 + abs(i - 4) * -.12), (.09, .09, 2.2), 'iron')
    [g.box((0, -.1, z), (3.9, .07, .09), 'iron') for z in (3.0, 3.7, 4.4)]; socket('lantern_wall', (-2.35, -2.5, 2.7)); rubble(g, (2.6, 3.4, 0), 2.2, 18)

# ------------------------------------------------------------------ mine
def ore_cart():
    g = Geo(); [boards(g, (0, y * .42, .72), (1.35, .05, .55), 3, 'planks_dark', 'z', .01) for y in (-1, 1)]; [boards(g, (x * .66, 0, .72), (.05, .84, .55), 3, 'planks_dark', 'z', .01) for x in (-1, 1)]; g.box((0, 0, .44), (1.36, .86, .07), 'planks')
    [g.box((x * .66, y * .42, .72), (.09, .09, .62), 'iron') for x in (-1, 1) for y in (-1, 1)]; [ring(g, (x * .42, y * .4, .2), .16, .035, 'iron', 14, 1) for x in (-1, 1) for y in (-1, 1)]; [beam(g, (x * .42, -.44, .2), (x * .42, .44, .2), .05, 'iron') for x in (-1, 1)]
    for i in range(16): put(g, rock(700 + i, (.2, .17, .15), 8, 1, 'rock_red' if i % 3 else 'rock'), (rnd(-.5, .5), rnd(-.3, .3), .86 + rnd(0, .16)), rz(i))
    return g
def rails(g, pts):
    for a, b in zip(pts, pts[1:]):
        d = b - a; s = d.cross(Z).normalized(); n = max(1, int(d.length / .7)); yaw = math.atan2(d.y, d.x)
        [beam(g, a + s * k * .4 + Z * .1, b + s * k * .4 + Z * .1, .07, 'rust') for k in (-1, 1)]; [g.box(a + d * (i + .5) / n + Z * .03, (.17, 1.15, .1), 'planks_dark', rz(yaw), .5) for i in range(n)]
def mine():
    g, C, sc, w = cave('rock', 36, 1.7, 4.6, 3.7)
    for t in (.03, .12, .21, .30, .39, .48, .56): c = C(t); [beam(g, c + V((s * 1.65, 0, -.2)), c + V((s * 1.45, 0, 2.75)), .24, 'planks_dark') for s in (-1, 1)]; beam(g, c + V((-1.9, 0, 2.85)), c + V((1.9, 0, 2.85)), .26, 'planks_dark'); [beam(g, c + V((s * 1.5, 0, 2.2)), c + V((s * .8, 0, 2.75)), .13, 'planks_dark') for s in (-1, 1)]
    rails(g, [C(0) + V((0, -7, 0)), C(0)] + [C(t) for t in (.1, .2, .3, .4, .5, .6, .7)]); put(g, ore_cart(), C(.62) + Z * .1, rz(pi / 2 + .1)); boards(g, C(0) + V((0, -.4, 3.35)), (3.4, .1, .6), 2, 'planks', 'z')
    for i in range(26):   # veins: ore glints in the walls of the chamber
        a = rnd(0, 2 * pi); r = rnd(3.0, 4.4); m = ('gold', 'copper', 'steel')[i % 3]; q = rnd(.1, .24); put(g, rock(800 + i, (q, q, q * 1.3), 8, 1, m), sc(math.cos(a) * r, math.sin(a) * r * .9, rnd(.2, 2.6)), rz(a))
    for n_, p, a in (('chest_a', sc(-1.6, 3.2), .3), ('bones_human', sc(1.8, 1.0), 1.1), ('barrel_a', sc(2.7, -.4), 0), ('crate_a', sc(-2.7, -.6), .4), ('coal_pile', sc(2.3, 2.4), 0), ('bucket_a', sc(-1.0, 1.0), 0), ('lantern_wall', C(.21) + V((-1.35, -.14, 2.0)), 0), ('lantern_wall', C(.48) + V((1.35, -.14, 2.0)), 0), ('lantern_wall', C(.56) + V((-1.35, .14, 2.0)), pi), ('chest_a', sc(3.0, 1.2), -1.4)): socket(n_, p, a)
    return g
@one
def headframe(g):
    H = 7.0; [beam(g, (x * 2.0, y * 1.5, -.5), (x * .7, y * .7, H), .3, 'planks_dark') for x in (-1, 1) for y in (-1, 1)]; beam(g, (3.8, 0, -.5), (.6, 0, H - .3), .28, 'planks_dark')
    for z in (2.2, 4.6): k = 1 - z / H * .62; [beam(g, (-2.0 * k, y * 1.5 * k, z), (2.0 * k, y * 1.5 * k, z), .18, 'planks_dark') for y in (-1, 1)]; [beam(g, (x * 2.0 * k, -1.5 * k, z), (x * 2.0 * k, 1.5 * k, z), .18, 'planks_dark') for x in (-1, 1)]
    ring(g, (0, 0, H + .4), .95, .07, 'rust', 22, 1); [beam(g, (0, 0, H + .4), (math.cos(a) * .95, 0, H + .4 + math.sin(a) * .95), .06, 'rust') for a in [i * pi / 3 for i in range(6)]]; beam(g, (0, -.8, H + .4), (0, .8, H + .4), .12, 'iron'); rope(g, (-.95, 0, H + .4), (-.95, 0, .4), 0, .025); boards(g, (0, 0, .05), (2.6, 2.2, .1), 9, 'planks', 'x', .02); stones(g, (-1.6, -1.3, -.3), (1.6, -1.3, -.3), .7, .4); stones(g, (-1.6, 1.3, -.3), (1.6, 1.3, -.3), .7, .4)
@one
def spoil_heap(g): [put(g, rock(840 + i, (rnd(1.4, 2.6), rnd(1.2, 2.0), rnd(.6, 1.1)), 12, 2, 'rock_red' if i % 2 else 'rock'), (rnd(-2, 2), rnd(-1.4, 1.4), .1), rz(i)) for i in range(5)]; [put(g, rock(850 + i, (.35, .3, .25), 8, 1, 'rock_red'), (rnd(-3.6, 3.6), rnd(-2.8, 2.8), .1), rz(i)) for i in range(14)]

# ------------------------------------------------------------------ lighthouse
@one
def lighthouse(g, R=3.2, H=13.0):
    """Stone tower with an outer stair that winds once around it to the gallery."""
    n = 26; rows = int((H + .8) / .5)
    for r in range(rows):
        z = -.8 + r * .5; rr = R * (1 - .016 * r)
        for i in range(n): a = 2 * pi * (i + (.5 if r % 2 else 0)) / n; g.box((math.cos(a) * (rr - .25), math.sin(a) * (rr - .25), z + .25), (.5, 2 * pi * rr / n - .012, .485), 'limewash' if 8 < r < 13 or 18 < r < 23 else 'cobble', rz(a), .5)
    m = 62; a0 = -pi / 2; turn = 2 * pi * 1.22; pt = lambda k, e=0: V((math.cos(a0 + turn * k / m) * (R + .62 + e), math.sin(a0 + turn * k / m) * (R + .62 + e), H * k / m))
    for k in range(m):
        c = pt(k + .5); a = a0 + turn * (k + .5) / m; g.box((c.x, c.y, H * (k + 1) / m - .12), (1.7, (R + 1.4) * turn / m + .03, .24), 'ancientstone', rz(a), .5)
        if k % 3 == 0: q = pt(k + .5, .72); g.box((q.x, q.y, q.z + .55), (.08, .08, 1.1), 'iron')
        if k % 6 == 0 and k > 3: q = pt(k + .5, .3); beam(g, (math.cos(a) * (R - .3), math.sin(a) * (R - .3), q.z - 1.2), (q.x, q.y, q.z - .15), .22, 'planks_dark')
    g.tube([pt(k, .72) + Z * 1.1 for k in range(0, m + 1, 2)], [.035] * (m // 2 + 1), 'iron', 6)
    up = H / m; nose = lambda k: pt(k) + Z * (up + (.02 if k < m - 1 else 0))
    for k in range(m - 1): ramp(nose(k), nose(k + 1), 1.5)
    ramp(nose(m - 1), pt(m), 1.5)
    s = pt(0); tn = V((-math.sin(a0), math.cos(a0), 0)); ramp(s - tn * 1.7 - Z * .3, s + Z * (up + .02), 1.8)
    G = R + 1.6
    aa = a0 + turn; free = lambda a: (aa - a) % (2 * pi) > 1.72     # the floor is open where the stair comes up
    for i in range(48):
        a = 2 * pi * (i + .5) / 48; r0, r1 = .9, (G if free(a) else R - .25); mid = (r0 + r1) / 2
        g.box((math.cos(a) * mid, math.sin(a) * mid, H - .11), (r1 - r0, 2 * pi * r1 / 48 + .02, .22), 'planks' if i % 2 else 'planks_dark', rz(a), .5)
    lathe(g, (0, 0, H - .23), [(0, 0), (1.5, .001), (1.5, .23), (0, .2301)], 'ancientstone', 24, 8)
    P = [i * 2 * pi / 28 for i in range(29)]; [g.box((math.cos(a) * (G - .12), math.sin(a) * (G - .12), H + .55), (.07, .07, 1.1), 'iron') for a in P if free(a)]
    for a, b in zip(P, P[1:]): free(a) and free(b) and [g.tube([V((math.cos(x) * (G - .12), math.sin(x) * (G - .12), H + z)) for x in (a, b)], [.03] * 2, 'iron', 5) for z in (.55, 1.08)]
    for i in range(8): a = i * pi / 4 + .2; beam(g, (math.cos(a) * 1.5, math.sin(a) * 1.5, H), (math.cos(a) * 1.5, math.sin(a) * 1.5, H + 2.3), .14, 'iron'); g.box((math.cos(a + pi / 8) * 1.38, math.sin(a + pi / 8) * 1.38, H + 1.5), (.02, 1.02, 1.5), 'shop_glass', rz(a + pi / 8)); g.box((math.cos(a + pi / 8) * 1.4, math.sin(a + pi / 8) * 1.4, H + .4), (.12, 1.1, .75), 'ancientstone', rz(a + pi / 8), .5)
    hip_cone(g, 1.7, H + 2.3, 1.9, 8, 'slate'); lathe(g, (0, 0, H + .05), [(.5, 0), (.4, .6), (.6, .9), (.62, 1.05), (0, 1.0)], 'iron', 12); [g.box((rnd(-.3, .3), rnd(-.3, .3), H + 1.1), (.18, .18, .14), 'embers', rz(i)) for i in range(10)]; socket('light_beacon', (0, 0, H + 1.7))
    socket('crate_a', (-2.6, 1.6, H + .02), .4); socket('chest_a', (1.6, 2.9, H + .02), -.5); [g.box((x, -R + .1, 1.05), (.2, .5, 2.3), 'planks_dark') for x in (-.62, .62)]; g.box((0, -R + .05, 1.0), (1.15, .3, 2.1), 'wood_blue', None, .5)

# ------------------------------------------------------------------ laboratory
@one
def lab_ruin(g, W=11.0, D=9.0):
    """Hall of an alchemist who did not leave. Half the glass dome still hangs over the great still."""
    h, d = W / 2, D / 2; F = .3; g.box((0, 0, .05), (W, D, .5), 'ancientstone', None, .5)
    dressed(g, (-h, -d, -.6), (-1.0, -d, -.6), 4.6, .6, top=.18, seed=51); dressed(g, (1.0, -d, -.6), (h, -d, -.6), 4.6, .6, top=.3, seed=52); dressed(g, (-h, d, -.6), (h, d, -.6), 4.8, .6, top=.12, seed=53); dressed(g, (-h, -d, -.6), (-h, d, -.6), 4.6, .6, top=.15, seed=54); dressed(g, (h, -d, -.6), (h, d, -.6), 4.4, .6, top=.6, seed=55)
    arch(g, (0, -d, 0), 1.9, 2.4, .7, n=11, thick=.42); ramp((0, -d - 1.6, -.1), (0, -d - .25, F), 1.8); ramp((0, -d - .3, F), (0, -d + .8, F), 1.6); g.box((0, -d - .6, .05), (2.2, 1.0, .3), 'ancientstone', None, .5)
    for i in range(12):   # dome ribs
        a = 2 * pi * i / 12; keep = 1.0 if i % 12 in (2, 3, 4, 5, 6, 7) else rnd(.25, .6); q = [V((math.cos(a) * 3.4 * math.cos(u), math.sin(a) * 3.4 * math.cos(u), 4.1 + 2.9 * math.sin(u))) for u in [pi / 2 * k / 8 * keep for k in range(9)]]; g.tube(q, [.06] * 9, 'copper', 6)
        if i in (2, 3, 4, 5, 6):
            b = 2 * pi * (i + 1) / 12
            for k in range(5):
                if random.random() < .72: u0, u1 = pi / 2 * k / 6, pi / 2 * (k + 1) / 6; g.quad([(math.cos(x) * 3.4 * math.cos(u), math.sin(x) * 3.4 * math.cos(u), 4.1 + 2.9 * math.sin(u)) for x, u in ((a, u0), (b, u0), (b, u1), (a, u1))], 'shop_glass', .5)
    ring(g, (0, 0, 4.1), 3.45, .12, 'copper', 28); [beam(g, (math.cos(a) * 3.45, math.sin(a) * 3.45, F), (math.cos(a) * 3.45, math.sin(a) * 3.45, 4.1), .2, 'ancientstone') for a in (pi / 4, 3 * pi / 4, 5 * pi / 4, 7 * pi / 4)]
    lathe(g, (0, .4, F), [(1.0, 0), (1.05, .5), (.8, .55), (.8, .6)], 'copper', 18, 3); _v = [(.0, .6), (.75, .75), (.95, 1.2), (.75, 1.7), (.3, 2.0), (.2, 2.5), (.24, 2.6)]; _k = Geo(); _k.tube([V((0, .4, F + z + i * 1e-4)) for i, (r, z) in enumerate(_v)], [max(r, .01) for r, z in _v], 'shop_glass', 18); put(g, _k); _k = Geo(); _k.tube([V((0, .4, F + z)) for r, z in ((.1, .68), (.68, .8), (.86, 1.15), (.8, 1.4))], [.1, .68, .86, .8], 'glow_moss', 16, 1, True); put(g, _k)
    g.tube([V((0, .4, F + 2.6)), V((.5, .4, F + 3.0)), V((1.6, .9, F + 2.6)), V((2.4, 1.6, F + 1.3))], [.07] * 4, 'copper', 8); g.tube([V((-.2, .4, F + 2.5)), V((-1.4, .2, F + 2.9)), V((-2.6, -.6, F + 1.4))], [.06] * 3, 'copper', 8)
    for x, y, m in ((2.5, 1.7, 'glow_blue'), (-2.7, -.7, 'glow_moss'), (2.9, .6, 'bottle_red')): lathe(g, (x, y, F), [(.3, 0), (.34, .1), (.3, .15)], 'iron', 12); _k = Geo(); _k.tube([V((x, y, F + z)) for z in (.15, .4, .8, 1.05, 1.3)], [.2, .36, .36, .14, .12], 'shop_glass', 12); _k.tube([V((x, y, F + z)) for z in (.18, .4, .65)], [.17, .32, .32], m, 12, 1, True); put(g, _k)
    [g.box((rnd(-4, 4), rnd(-3.6, 3.4), F + .02), (rnd(.1, .3), rnd(.06, .2), .015), 'shop_glass', rz(i)) for i in range(26)]; rubble(g, (h + 1.2, .5, 0), 2.2, 20)
    for n_, p, a in (('alchemy_table', (-3.6, 3.2, F), 0), ('still', (3.6, 3.2, F), 0), ('shelf_jars', (-4.9, 1.0, F), pi / 2), ('shelf_jars', (-4.9, -1.4, F), pi / 2), ('bookshelf', (-1.4, 4.0, F), 0), ('bookshelf', (.9, 4.0, F), 0), ('chest_a', (4.3, -3.2, F), -.6), ('bones_human', (1.4, -1.7, F), .8), ('table_a', (-3.0, -2.9, F), .3), ('books', (-3.0, -2.9, F + .78), .4), ('light_moss', (0, .4, F + 1.6), 0), ('light_moss', (-2.7, -.7, F + 1.2), 0)): socket(n_, p, a)
    socket('room', (0, 0, 2.2), 0, (W - 1, D - 1, 4.0))

# ------------------------------------------------------------------ nest, crystals, aqueduct, great tree
@one
def nest_giant(g, R=4.6):
    for i in range(330):
        a = rnd(0, 2 * pi); lay = random.random(); r = R * (.72 + .3 * random.random()); z = lay * 1.5; ln = rnd(1.4, 3.4); q = a + pi / 2 + rnd(-.5, .5); c = V((math.cos(a) * r, math.sin(a) * r, z * (1 - .25 * abs(r / R - .85)))); d = V((math.cos(q), math.sin(q), rnd(-.18, .28))) * ln / 2; g.tube([c - d, c + V((math.cos(a), math.sin(a), 0)) * .12, c + d], [rnd(.05, .13), rnd(.05, .11), .025], 'bark_dead', 6)
    for i in range(70): a = rnd(0, 2 * pi); r = rnd(0, R * .72); q = rnd(0, 6); c = V((math.cos(a) * r, math.sin(a) * r, .12 + rnd(0, .2) + .3 * (r / R) ** 2)); d = V((math.cos(q), math.sin(q), 0)) * rnd(.6, 1.4); g.tube([c - d, c + d], [.05, .03], 'bark_dead', 5)
    lathe(g, (0, 0, 0), [(R * .74, .02), (R * .6, .12), (0, .1)], 'straw', 20, 6)
    for x, y, t in ((-.6, .5, .2), (.7, .7, -.25), (.15, -.6, .1)): k = Geo(); lathe(k, (0, 0, 0), [(.001, 0), (.3, .06), (.47, .3), (.5, .55), (.4, .92), (.2, 1.17), (.001, 1.24)], 'c_8d8a78_45', 16); put(g, k, (x, y, .16), Matrix.Rotation(t, 3, 'X'))
    k = Geo(); lathe(k, (0, 0, 0), [(.3, .06), (.47, .3), (.5, .5), (.44, .62)], 'c_8d8a78_45', 14); put(g, k, (-1.5, -1.1, .1), Matrix.Rotation(.9, 3, 'Y'))
    [g.tube([V((x, y, .2)), V((x + rnd(-.3, .3), y + rnd(-.3, .3), 1.0)), V((x * 1.12, y * 1.12, rnd(1.6, 2.6)))], [.13, .1, .02], 'bone', 7) for x, y in [(math.cos(a) * R * .95, math.sin(a) * R * .95) for a in (.4, 1.3, 2.2, 3.0, 5.6)]]
    socket('bones_human', (1.9, -1.0, .35), .4); socket('bones_human', (-2.2, 1.4, .35), 2.0)
@one
def crystal(g, seed=0, n=11, S=1.0):
    random.seed(900 + seed); put(g, rock(910 + seed, (1.7 * S, 1.5 * S, .55 * S), 12, 2, 'rock'), (0, 0, .05))
    for i in range(n):
        a = rnd(0, 2 * pi); lean = rnd(.05, .75) if i else .06; L = S * rnd(1.2, 2.6) * (1.55 if i == 0 else 1.15 - lean * .5); r = L * rnd(.1, .15); d = V((math.cos(a) * math.sin(lean), math.sin(a) * math.sin(lean), math.cos(lean))); b = V((math.cos(a), math.sin(a), 0)) * lean * 1.1 * S; g.tube([b - d * .3, b + d * L * .82, b + d * L], [r, r * .92, .01], 'glow_frost' if (i + seed) % 3 else 'glow_blue', 6); g.smooth[-12:] = [False] * 12
    socket('light_ice', (0, -.6, 1.7 * S))
@one
def aqueduct(g, broken=False):
    H, w = 7.6, 10.0
    for s in ((-1, 1) if not broken else (-1,)): dressed(g, (s * w / 2 - 1.1, -.0, -1.2), (s * w / 2 + 1.1, 0, -1.2), H - 1.9 + 1.2, 2.4, ch=.7, bond=1.2); g.box((s * w / 2, 0, H - 1.95), (2.7, 2.8, .35), 'ancientstone', None, .5)
    arch(g, (0, 0, 0), w - 2.3, H - 1.8, 2.3, n=21, keep=.34 if broken else 1.0, thick=.85)
    if not broken:
        dressed(g, (-w / 2, 0, H + 2.9), (w / 2, 0, H + 2.9), 1.5, 2.3, ch=.5); [dressed(g, (-w / 2, y, H + 4.4), (w / 2, y, H + 4.4), .8, .4, ch=.4, top=.25, seed=61 + y) for y in (-1, 1)]
        for s in (-1, 1): [g.box((s * (w / 2 - k * .55), 0, H - 1.4 + 1.02 * k + .5), (.75 + .2 * (4 - k), 2.2, 1.05), 'ancientstone', None, .5) for k in range(5)]
    else: rubble(g, (1.5, 0, 0), 4.5, 46, 'ancientstone', (.4, 1.2))
@one
def great_tree(g, R=4.4, H=19.0):
    """A dead giant, hollow at the foot, with a forgotten shrine inside."""
    nu, nv = 72, 26; door = -pi / 2
    def P(u, t, inner):
        a = 2 * pi * u / nu; fl = 1 + 1.25 * (1 - t) ** 7 * (.55 + .45 * abs(math.sin(a * 3.5 + .6))); n1 = noise.noise(V((math.cos(a) * 1.8, math.sin(a) * 1.8, t * 3))); r = R * fl * (1 - .42 * t) * (1 + .13 * n1 + .035 * math.sin(a * 17 + n1 * 5)); r = r if not inner else min(r - .55, R * (.86 - .4 * t)); return V((math.cos(a) * r + 1.1 * t * t, math.sin(a) * r + .5 * t, -.6 + (H + .6) * t * (1 + .1 * noise.noise(V((math.cos(a) * 2.5, math.sin(a) * 2.5, 7))) * t ** 3)))
    gap = lambda u, t: abs((2 * pi * u / nu - door + pi) % (2 * pi) - pi) < .3 * math.sqrt(max(0, 1 - (t / .19) ** 2)) if t < .19 else False
    for inner in (False, True):
        vs = [P(u, (v / nv) ** 1.35, inner) for v in range(nv + 1) for u in range(nu)]; fs, us = [], []
        for v in range(nv):
            for u in range(nu):
                if gap(u + .5, ((v + .5) / nv) ** 1.35): continue
                f = (v * nu + u, v * nu + (u + 1) % nu, (v + 1) * nu + (u + 1) % nu, (v + 1) * nu + u); q = [(u / nu * 9, vs[f[0]].z * .3), ((u + 1) / nu * 9, vs[f[1]].z * .3), ((u + 1) / nu * 9, vs[f[2]].z * .3), (u / nu * 9, vs[f[3]].z * .3)]; fs.append(f if not inner else f[::-1]); us.append(q if not inner else q[::-1])
        g.add(vs, fs, us, 'bark_moss' if not inner else 'bark_dead')
    A, B = [P(u, 1, False) for u in range(nu)], [P(u, 1, True) for u in range(nu)]; g.add(A + B, [(u, (u + 1) % nu, nu + (u + 1) % nu, nu + u) for u in range(nu)], [[(0, 0), (1, 0), (1, 1), (0, 1)]] * nu, 'bark_dead')
    for a, z, L in ((.4, 12, 9), (2.1, 14, 10), (3.6, 10.5, 8), (4.9, 15.5, 7), (5.7, 13, 8)):   # bare limbs
        d = V((math.cos(a), math.sin(a), .35)); p0 = V((math.cos(a) * R * .55 + .6, math.sin(a) * R * .55 + .3, z)); q = [p0, p0 + d * L * .35 + Z * .4, p0 + d * L * .7 + V((rnd(-1, 1), rnd(-1, 1), 1.6)), p0 + d * L + Z * 3.2]; g.tube(q, [1.0, .62, .34, .06], 'bark_moss', 10)
        for k in range(5): b = q[1].lerp(q[3], rnd(.1, .9)); e = V((rnd(-1, 1), rnd(-1, 1), rnd(-.1, .8))).normalized() * rnd(1.4, 3.2); g.tube([b, b + e * .5 + Z * .15, b + e], [.16, .09, .02], 'bark_dead', 6); k % 2 or g.card(b + e * .5, V((0, 0, -1)), V((1, 0, 0)), rnd(1.6, 3.0), .8, 'leaf_vine')
    for i in range(13):   # roots
        a = i * 2 * pi / 13 + .15; L = rnd(5, 9)
        if abs((a - door + pi) % (2 * pi) - pi) < .42: continue
        g.tube([V((math.cos(a) * R * 1.2, math.sin(a) * R * 1.2, 1.3)), V((math.cos(a + .1) * (R + L * .35), math.sin(a + .1) * (R + L * .35), .55)), V((math.cos(a + .25) * (R + L * .7), math.sin(a + .25) * (R + L * .7), .18)), V((math.cos(a + .3) * (R + L), math.sin(a + .3) * (R + L), -.4))], [.75, .45, .26, .08], 'bark_moss', 9)
    lathe(g, (0, 0, -.02), [(R * .95, 0), (0, .001)], 'soil', 20, 4); g.box((0, 2.3, .4), (2.0, .9, .9), 'ancientstone', None, .5); g.box((0, 2.3, .9), (2.3, 1.1, .14), 'ancientstone', None, .5); lathe(g, (0, 2.5, .97), [(.24, 0), (.2, .5), (.15, .9), (.17, 1.05), (.1, 1.25), (0, 1.3)], 'ancient_dark', 10); [g.box((x, 1.83, .45), (.16, .03, .34), 'rune') for x in (-.6, -.2, .2, .6)]
    [socket('candle_lit', p) for p in ((-.8, 2.1, .97), (.8, 2.1, .97), (-.5, 1.9, .97))]; socket('light_rune', (0, 1.5, 1.6)); socket('chest_a', (-2.2, .9, 0), 1.2); socket('bones_human', (1.8, .2, .02), .5); socket('room', (0, 0, 3.0), 0, (R * 1.7, R * 1.7, 6.0))
@one
def oar(g): g.tube([V((0, -1.25, 0)), V((0, .7, 0))], [.028, .034], 'planks', 7, 1, True); g.box((0, .98, 0), (.17, .62, .03), 'planks', None, .7, None)

MODELS = {'castle_keep': castle_keep, 'castle_wall': castle_wall, 'castle_wall_broken': lambda: castle_wall(broken=.55), 'castle_tower': castle_tower, 'castle_gate': castle_gate, 'mine': mine, 'ore_cart': ore_cart, 'headframe': headframe, 'spoil_heap': spoil_heap, 'lighthouse': lighthouse, 'lab_ruin': lab_ruin, 'nest_giant': nest_giant,
    'crystal_a': crystal, 'crystal_b': lambda: crystal(1, 7, .7), 'crystal_c': lambda: crystal(2, 15, 1.7), 'aqueduct': aqueduct, 'aqueduct_broken': lambda: aqueduct(True), 'great_tree': great_tree, 'oar': oar}
if __name__ == '__main__': run(MODELS, 'places', 'landmarks')
