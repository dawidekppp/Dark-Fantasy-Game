"""Doors, furniture, tools, market goods, fences, bridges, boats and other reusable props -> assets/models/town/
  blender -b --factory-startup -P tools/blender/props.py -- assets/models [names]
Origin: floor contact point (doors: hinge edge on the threshold; hanging things: the hook).
"""
import os, sys, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
from buildings import fish, gable_roof

def one(f):   # builds a prop from a function that fills g
    def h(*a, **k): g = Geo(); f(g, *a, **k); return g
    return h
def cup(g, p, r, h, mat, lip=1.1, sides=10): lathe(g, p, [(r * .7, 0), (r, h * .3), (r * lip, h), (r * lip * .86, h), (r * .8, h * .35), (0, h * .3)], mat, sides)
def candle(g, p, h=.16, r=.025, lit=True):
    p = V(p); lathe(g, p, [(r * 2.2, 0), (r * 2.4, .015), (r, .02), (r * .95, h), (r * .5, h + .004), (0, h)], 'wax', 8)
    if lit: g.tube([p + Z * (h + .005), p + Z * (h + .03), p + Z * (h + .075)], [.007, .013, .001], 'candle_flame', 6)
def book(g, p, yaw=0, s=1.0, mat=None): g.box(V(p) + Z * .022 * s, (.17 * s, .24 * s, .044 * s), mat or random.choice(['leather', 'cloth_red', 'canvas_blue', 'canvas_green', 'cloth_dark']), rz(yaw)); g.box(V(p) + rz(yaw) @ V((.008, 0, .022 * s)), (.166 * s, .225 * s, .034 * s), 'paper', rz(yaw))
def bottle(g, p, h=.24, mat=None):
    r = h * rnd(.18, .3); mat = mat or random.choice(['bottle_green', 'bottle_red', 'bottle_blue', 'bottle_amber', 'clay', 'clay_dark']); lathe(g, p, [(r * .9, 0), (r, h * .08), (r, h * .5), (r * .3, h * .68), (r * .3, h * .93), (r * .38, h * .94), (r * .38, h), (0, h)], mat, 9)
def legs(g, w, d, h, t=.07, mat='planks_dark', splay=0): [beam(g, (x * (w / 2 + splay), y * (d / 2 + splay), .0), (x * w / 2, y * d / 2, h - .03), t, mat) for x in (-1, 1) for y in (-1, 1)]

# ------------------------------------------------------------------ doors (hinge at the origin, leaf along +X)
def door(w=1.14, h=2.12, mat='planks', hinge='iron', window=False, studs=False):
    g = Geo(); boards(g, (w / 2, 0, h / 2), (w - .01, .055, h - .02), 5, mat, 'x', .006, .004)
    for z in (.32, h - .32): g.box((w / 2, .045, z), (w * .9, .035, .14), mat, None, .7); g.box((w * .36, -.034, z), (w * .72, .012, .055), hinge); ring(g, (.0, 0, z), .025, .014, hinge, 8)
    beam(g, (w * .12, .045, .42), (w * .88, .045, h - .42), .035, mat, .12); ring(g, (w - .13, -.06, h * .48), .055, .011, hinge, 12, 1); g.box((w - .13, -.035, h * .48), (.07, .014, .18), hinge); ring(g, (w - .13, .07, h * .48), .05, .01, hinge, 12, 1)
    if studs: [g.box((x, -.036, z), (.03, .02, .03), hinge, Matrix.Rotation(pi / 4, 3, 'Y')) for x in (.15, w * .5, w - .28) for z in (.65, .95, 1.3, 1.6)]
    if window: g.box((w / 2, 0, h * .74), (.3, .075, .3), 'glass'); [g.box((w / 2 + a, 0, h * .74 + b), s, hinge) for a, b, s in ((0, 0, (.02, .09, .32)), (0, 0, (.32, .09, .02)), (-.16, 0, (.03, .09, .35)), (.16, 0, (.03, .09, .35)), (0, .16, (.35, .09, .03)), (0, -.16, (.35, .09, .03)))]
    return g
def door_barn():
    g = Geo(); w, h = 1.49, 2.88; boards(g, (w / 2, 0, h / 2), (w - .02, .05, h - .04), 7, 'planks', 'x', .012, .005); [g.box((w / 2, -.045, z), (w * .96, .04, .17), 'planks_dark', None, .6) for z in (.25, h / 2, h - .25)]; beam(g, (.14, -.045, .34), (w - .14, -.045, h / 2 - .1), .04, 'planks_dark', .15); beam(g, (.14, -.045, h / 2 + .1), (w - .14, -.045, h - .34), .04, 'planks_dark', .15); [g.box((.3, -.075, z), (.55, .02, .06), 'iron') for z in (.25, h - .25)]; ring(g, (w - .14, -.09, 1.25), .06, .012, 'iron', 12, 1); return g

# ------------------------------------------------------------------ furniture
@one
def table(g, L=1.7, W=.85):
    boards(g, (0, 0, .75), (L, W, .05), 5, 'planks', 'y', .004, .002); legs(g, L - .22, W - .18, .74, .085); [beam(g, (-L / 2 + .11, y * (W / 2 - .09), .66), (L / 2 - .11, y * (W / 2 - .09), .66), .05, 'planks_dark', .1) for y in (-1, 1)]; beam(g, (-L / 2 + .11, 0, .16), (L / 2 - .11, 0, .16), .07, 'planks_dark'); [beam(g, (x * (L / 2 - .11), -W / 2 + .09, .16), (x * (L / 2 - .11), W / 2 - .09, .16), .06, 'planks_dark') for x in (-1, 1)]
@one
def table_round(g):
    lathe(g, (0, 0, .73), [(.0, 0), (.6, 0), (.62, .02), (.6, .045), (0, .045)], 'planks', 22, 3, 1); lathe(g, (0, 0, 0), [(.12, 0), (.08, .15), (.07, .4), (.12, .72)], 'planks_dark', 9); [beam(g, (0, 0, .2), (math.cos(a) * .42, math.sin(a) * .42, .03), .08, 'planks_dark') for a in (.4, .4 + pi / 2, .4 + pi, .4 - pi / 2)]
@one
def chair(g):   # faces +Y, back at -Y
    boards(g, (0, 0, .45), (.44, .42, .035), 3, 'planks', 'x', .004); legs(g, .36, .34, .45, .045); [beam(g, (x * .19, -.18, .44), (x * .2, -.25, 1.0), .045, 'planks_dark') for x in (-1, 1)]; [g.box((0, -.2 - .045 * i, .66 + i * .13), (.38, .025, .08), 'planks', Matrix.Rotation(.12, 3, 'X')) for i in range(3)]; [beam(g, (-.18, y * .17, .2), (.18, y * .17, .2), .03, 'planks_dark') for y in (-1, 1)]; g.box((0, .02, .478), (.36, .34, .025), 'canvas_red', None, 1.5, None, .92)
@one
def stool(g):
    lathe(g, (0, 0, .44), [(0, 0), (.18, 0), (.19, .02), (.18, .05), (0, .055)], 'planks', 14, 1); [beam(g, (math.cos(a) * .2, math.sin(a) * .2, 0), (math.cos(a) * .1, math.sin(a) * .1, .45), .042, 'planks_dark') for a in (0, 2.09, 4.19)]
@one
def bench(g, L=1.6): boards(g, (0, 0, .45), (L, .32, .06), 2, 'planks', 'y', .006); [g.box((x * (L / 2 - .2), 0, .21), (.07, .28, .42), 'planks_dark') for x in (-1, 1)]; beam(g, (-L / 2 + .2, 0, .2), (L / 2 - .2, 0, .2), .05, 'planks_dark')
@one
def bed(g):   # head at +Y
    W, L = 1.05, 2.0; [beam(g, (x * W / 2, y * L / 2, 0), (x * W / 2, y * L / 2, 1.05 if y > 0 else .72), .09, 'planks_dark') for x in (-1, 1) for y in (-1, 1)]; [beam(g, (x * W / 2, -L / 2, .34), (x * W / 2, L / 2, .34), .05, 'planks', .2) for x in (-1, 1)]; boards(g, (0, L / 2, .68), (W, .04, .6), 5, 'planks', 'x', .005); boards(g, (0, -L / 2, .48), (W, .04, .34), 5, 'planks', 'x', .005)
    bump(g, (0, 0, .47), (W - .08, L - .1, .2), 'sack', .02, 5); bump(g, (0, -.22, .56), (W + .02, L * .74, .16), random.choice(['canvas_green', 'canvas_red', 'canvas_blue']), .035, 4); bump(g, (0, .5, .62), (W + .0, .22, .11), 'canvas_white', .02, 5); bump(g, (0, .77, .63), (.66, .34, .16), 'canvas_white', .02, 6)
def bump(g, c, size, mat, wob=.02, seed=0, n=7):
    """Soft rounded slab: mattresses, blankets, cushions, sacks."""
    c = V(c); vs = []; N = n * 2; hs = [V(s) / 2 for s in [size]][0]; fs = []; us = []
    for i in range(n + 1):
        t = i / n * pi; r = math.sin(t) ** .45 if 0 < i < n else .55; z = math.cos(t)
        for k in range(N): a = 2 * pi * k / N; cx, cy = math.cos(a), math.sin(a); q = max(abs(cx), abs(cy)) ** .72; p = V((cx / q * r * hs.x, cy / q * r * hs.y, z * hs.z)); p += V((1, 1, 1)) * noise.noise(p * 3 + V((seed * 7.1, 0, 0))) * wob; vs.append(c + p)
    for i in range(n):
        for k in range(N): k2 = (k + 1) % N; f = (i * N + k, (i + 1) * N + k, (i + 1) * N + k2, i * N + k2); fs.append(f); us.append([(vs[j].x * .9 + vs[j].z * .5, vs[j].y * .9 + vs[j].z * .5) for j in f])
    for e, r in ((0, 1), (n, -1)): f = [e * N + k for k in range(N)][::r]; fs.append(f); us.append([(vs[j].x * .9, vs[j].y * .9) for j in f])
    g.add(vs, fs, us, mat)
@one
def shelf(g, fill=True):   # back at +Y .2
    W, H, D = 1.2, 1.9, .36; [g.box((x * W / 2, 0, H / 2), (.05, D, H), 'planks', None, .7) for x in (-1, 1)]; boards(g, (0, D / 2 - .01, H / 2), (W, .02, H), 6, 'planks_dark', 'x', .004)
    for i, z in enumerate((.12, .55, .98, 1.41, 1.86)):
        g.box((0, 0, z), (W, D, .035), 'planks', None, .7); x = -W / 2 + .12
        while fill and i < 4 and x < W / 2 - .12:
            k = random.random(); p = (x, rnd(-.06, .06), z + .018)
            if k < .3: bottle(g, p, rnd(.18, .3)); x += .13
            elif k < .5: cup(g, p, rnd(.05, .08), rnd(.08, .14), random.choice(['clay', 'planks_dark', 'clay_dark'])); x += .17
            elif k < .65: bump(g, V(p) + Z * .1, (.2, .2, .22), 'sack', .02, x, 5); x += .23
            elif k < .8: g.box(V(p) + Z * .08, (.2, .22, .16), 'planks_dark', rz(rnd(-.2, .2))); x += .25
            else: x += rnd(.08, .2)
@one
def bookshelf(g):
    put(g, shelf(False))
    for z in (.14, .57, 1.0, 1.43):
        x = -.54
        while x < .5: w = rnd(.03, .06); h = rnd(.24, .34); g.box((x + w / 2, .02, z + h / 2), (w, .22, h), random.choice(['leather', 'cloth_red', 'canvas_blue', 'canvas_green', 'cloth_dark', 'paper']), Matrix.Rotation(rnd(-.03, .05), 3, 'Y')); x += w + (.004 if random.random() < .9 else .12)
@one
def shelf_jars(g):
    put(g, shelf(False)); [bottle(g, (-.5 + i * .125 + rnd(-.01, .01), rnd(-.06, .08), z + .0), rnd(.2, .33)) for z in (.138, .568, .998, 1.428) for i in range(9)]
@one
def cupboard(g):
    W = 1.1; g.box((0, .02, .5), (W, .46, .92), 'planks', None, .7); g.box((0, 0, .98), (W + .08, .54, .05), 'planks_dark', None, .7); g.box((0, .02, .03), (W + .04, .5, .08), 'planks_dark'); [g.box((x, -.22, .5), (.46, .03, .74), 'planks_dark', None, .8) for x in (-.26, .26)]; [ring(g, (x, -.26, .55), .025, .007, 'brass', 8, 1) for x in (-.07, .07)]; [g.box((x * W / 2, .12, 1.42), (.04, .22, .84), 'planks') for x in (-1, 1)]; [g.box((0, .12, z), (W, .22, .03), 'planks') for z in (1.4, 1.84)]; g.box((0, .24, 1.42), (W, .02, .86), 'planks_dark', None, .7)
    [lathe(g, (-.42 + i * .17, .19, 1.52), [(.0, 0), (.08, .01), (.1, .02)], 'clay', 12) for i in range(0)]; [g.tube([V((-.42 + i * .21, .2, 1.53)), V((-.42 + i * .21, .17, 1.535))], [.1, .11], 'clay' if i % 2 else 'canvas_white', 12, 1, True) for i in range(5)]; [cup(g, (-.4 + i * .16, .1, 1.858), .045, .1, 'clay_dark') for i in range(6)]; bottle(g, (.35, .05, 1.0), .3); cup(g, (-.25, 0, 1.005), .13, .1, 'clay', 1.3, 14); [lathe(g, (.02 + rnd(-.08, .08), rnd(-.06, .06), 1.02), [(0, 0), (.06, .02), (.07, .05), (0, .09)], 'bread', 8) for i in range(2)]
@one
def wardrobe(g):
    g.box((0, 0, 1.0), (1.15, .56, 1.9), 'planks', None, .6); g.box((0, 0, 1.99), (1.27, .66, .08), 'planks_dark'); g.box((0, 0, .05), (1.22, .62, .1), 'planks_dark'); [g.box((x * .275, -.29, 1.0), (.5, .03, 1.66), 'planks_dark', None, .8) for x in (-1, 1)]; [g.box((x * .275, -.312, z), (.34, .02, .6), 'planks', None, .8) for x in (-1, 1) for z in (.6, 1.4)]; [ring(g, (x * .06, -.33, 1.0), .03, .008, 'brass', 8, 1) for x in (-1, 1)]
@one
def chest(g):
    g.box((0, 0, .2), (.9, .5, .36), 'planks', None, .8); N = 7
    for i in range(N): a, b = pi * i / N, pi * (i + 1) / N; P = lambda t, x: (x, -math.cos(t) * .26, .38 + math.sin(t) * .17); g.quad([P(a, -.46), P(a, .46), P(b, .46), P(b, -.46)], 'planks', .8)
    for x in (-.46, .46): p = [(x, -math.cos(pi * i / N) * .26, .38 + math.sin(pi * i / N) * .17) for i in range(N + 1)]; p = p if x > 0 else p[::-1]; g.add(p, [tuple(range(N + 1))], [[(q[1], q[2]) for q in p]], 'planks_dark', False)
    for x in (-.32, .32): [g.box((x, y, .2), (.06, .02, .38), 'iron') for y in (-.26, .26)]; g.tube([V((x, -math.cos(pi * i / 8) * .27, .385 + math.sin(pi * i / 8) * .18)) for i in range(9)], [.016] * 9, 'iron', 4)
    g.box((0, -.27, .36), (.12, .03, .15), 'iron'); [ring(g, (x, 0, .26), .05, .012, 'iron', 10, 0) for x in (-.48, .48)]
@one
def bar_counter(g):
    boards(g, (0, 0, 1.06), (4.2, .72, .06), 4, 'planks', 'y', .004); boards(g, (0, -.26, .52), (4.0, .05, 1.0), 16, 'planks_dark', 'x', .008); [beam(g, (x, -.3, 0), (x, -.3, 1.02), .1, 'planks') for x in (-2, -1, 0, 1, 2)]; [g.box((x, .02, .5), (.06, .56, 1.0), 'planks') for x in (-2, 2)]; g.box((0, .08, .5), (3.9, .4, .04), 'planks'); beam(g, (-2, -.42, .16), (2, -.42, .16), .05, 'brass')
    [cup(g, (-1.6 + i * .19, rnd(-.1, .2), 1.09), .05, .13, 'planks_dark') for i in range(4)]; [bottle(g, (.7 + i * .16, rnd(0, .2), 1.09), rnd(.24, .32)) for i in range(5)]; candle(g, (0, -.1, 1.09)); [cup(g, (-.8, .1, 1.09), .16, .1, 'clay', 1.3, 14)]; [lathe(g, (-.8 + rnd(-.07, .07), .1 + rnd(-.07, .07), 1.13 + i * .02), [(0, 0), (.05, .02), (.055, .06), (0, .09)], 'apple', 8) for i in range(5)]; [cup(g, (-1.7 + i * .3, .1, .52), .06, .15, 'clay_dark') for i in range(9)]
@one
def keg_rack(g):
    for x in (-1.1, 0, 1.1):
        k = Geo(); barrel(k, (0, 0, 0), .9, 'planks'); put(g, k, (x, .38, .72), Matrix.Rotation(pi / 2, 3, 'X')); g.tube([V((x, -.53, .55)), V((x, -.66, .55))], [.025, .02], 'brass', 7, 1, True); g.box((x, -.62, .6), (.03, .03, .1), 'brass')
    [beam(g, (-1.6, y, .3), (1.6, y, .3), .12, 'planks_dark') for y in (-.3, .2)]; [beam(g, (x, y, 0), (x, y, .3), .12, 'planks_dark') for x in (-1.5, 0, 1.5) for y in (-.3, .2)]
@one
def altar(g):
    g.box((0, 0, .45), (1.7, .7, .9), 'ancientstone', None, .5); g.box((0, 0, .95), (2.0, .9, .12), 'masonry', None, .5); g.box((0, 0, .06), (2.2, 1.1, .14), 'masonry', None, .5); g.quad([(-.35, -.46, .4), (.35, -.46, .4), (.35, -.46, 1.02), (-.35, -.46, 1.02)], 'canvas_red', 1); g.quad([(-.35, -.46, 1.02), (.35, -.46, 1.02), (.35, .46, 1.02), (-.35, .46, 1.02)], 'canvas_red', 1); cup(g, (0, 0, 1.02), .1, .2, 'brass', 1.25); book(g, (.45, -.05, 1.02), .3, 1.4); beam(g, (0, .35, 1.0), (0, .35, 2.1), .08, 'brass'); ring(g, (0, .35, 1.75), .28, .03, 'brass', 20, 1); beam(g, (-.35, .35, 1.75), (.35, .35, 1.75), .06, 'brass')
@one
def pew(g): boards(g, (0, 0, .44), (1.7, .36, .05), 2, 'planks', 'y'); [g.box((x * .8, -.02, .42), (.06, .46, .84), 'planks_dark') for x in (-1, 1)]; g.box((0, -.2, .7), (1.7, .04, .26), 'planks', Matrix.Rotation(.12, 3, 'X'))
@one
def loom(g):
    [beam(g, (x * .7, y, 0), (x * .7, y, 1.7), .1, 'planks_dark') for x in (-1, 1) for y in (-.45, .45)]; [beam(g, (-.75, y, z), (.75, y, z), .09, 'planks') for y, z in ((-.45, .8), (.45, .8), (-.45, 1.7), (.45, 1.7))]; [beam(g, (x * .7, -.45, 1.7), (x * .7, .45, 1.7), .08, 'planks_dark') for x in (-1, 1)]; g.quad([(-.55, -.42, .86), (.55, -.42, .86), (.55, .05, .88), (-.55, .05, .88)], 'rug', 1); [g.tube([V((-.55 + i * .058, .05, .88)), V((-.55 + i * .058, .45, .86))], [.004] * 2, 'canvas_white', 3) for i in range(20)]; g.box((0, .1, 1.05), (1.25, .05, .3), 'planks_dark')

# ------------------------------------------------------------------ storage and small goods
@one
def crate(g, s=.72, open_top=False):
    boards(g, (0, 0, .03), (s, s, .03), 4, 'planks'); 
    for a in range(4): R = rz(a * pi / 2); boards(g, R @ V((0, -s / 2 + .015, s / 2)), (s - .03, .028, s - .02), 5, 'planks', 'z', .012, .003, R, .8); [g.box(R @ V((x * (s / 2 - .05), -s / 2 - .012, s / 2)), (.08, .03, s), 'planks_dark', R) for x in (-1, 1)]
    if not open_top: boards(g, (0, 0, s - .01), (s, s, .03), 5, 'planks', 'x', .01); [g.box((0, y * (s / 2 - .08), s + .012), (s, .09, .025), 'planks_dark') for y in (-1, 1)]
    else: bump(g, (0, 0, s * .8), (s * .9, s * .9, .2), 'straw', .06)
@one
def barrel_a(g): barrel(g, (0, 0, 0), .95)
@one
def sack(g): bump(g, (0, 0, .24), (.46, .4, .5), 'sack', .05, random.random() * 9, 8); g.tube([V((0, 0, .44)), V((.02, 0, .53)), V((.05, .02, .62))], [.09, .045, .1], 'sack', 8); ring(g, (.02, 0, .53), .05, .012, 'rope', 9)
@one
def basket(g):
    for i in range(6): r = .17 + i * .02; ring(g, (0, 0, .03 + i * .045), r, .028, 'straw', 16)
    lathe(g, (0, 0, .02), [(0, 0), (.17, 0)], 'straw', 12) if False else g.tube([V((0, 0, .01)), V((0, 0, .03))], [.17, .17], 'straw', 12, 1, True); g.tube([V((math.cos(a) * .27, 0, .26 + math.sin(a) * .22)) for a in [pi * i / 8 for i in range(9)]], [.014] * 9, 'planks', 5); [lathe(g, (rnd(-.13, .13), rnd(-.13, .13), .17 + rnd(0, .05)), [(0, 0), (.05, .02), (.055, .06), (0, .095)], random.choice(['apple', 'turnip', 'bread']), 8) for i in range(9)]
@one
def bucket(g): lathe(g, (0, 0, 0), [(.13, 0), (.17, .3), (.155, .3), (.125, .03), (0, .03)], 'planks', 12, 3); [ring(g, (0, 0, z), .134 + z * .13, .008, 'iron', 14) for z in (.05, .24)]; g.tube([V((math.cos(a) * .17, 0, .29 + math.sin(a) * .15)) for a in [pi * i / 8 for i in range(9)]], [.007] * 9, 'iron', 4); lathe(g, (0, 0, .2), [(0, 0), (.15, .0005)], 'water_dark', 12)
@one
def mugs(g): [cup(g, (math.cos(a) * .1, math.sin(a) * .1, 0), .042, .12, m) for a, m in ((0, 'planks_dark'), (2.2, 'clay'))]; g.tube([V((-.2, .1, .0)), V((-.2, .1, .02))], [.1, .12], 'planks_dark', 12, 1, True); lathe(g, (-.2, .1, .02), [(0, 0), (.07, .02), (.06, .06), (0, .075)], 'bread', 8)
@one
def books(g): [book(g, (rnd(-.02, .02), rnd(-.02, .02), i * .046), rnd(-.4, .4)) for i in range(4)]; g.box((.3, .05, .003), (.22, .3, .004), 'paper', rz(.3)); g.box((.32, -.1, .008), (.2, .28, .004), 'paper', rz(-.5)); cup(g, (.12, .22, 0), .025, .05, 'clay_dark')
@one
def rug(g):
    n = 10
    for i in range(n):
        x0, x1 = -1.1 + 2.2 * i / n, -1.1 + 2.2 * (i + 1) / n; z = lambda x, y: .008 + .006 * noise.noise(V((x * 2, y * 2, 0))); g.add([(x0, -.72, z(x0, -.72)), (x1, -.72, z(x1, -.72)), (x1, .72, z(x1, .72)), (x0, .72, z(x0, .72))], [(0, 1, 2, 3)], [[(i / n, 0), ((i + 1) / n, 0), ((i + 1) / n, 1), (i / n, 1)]], 'rug')
@one
def herbs(g):
    g.tube([V((0, 0, .1)), V((0, 0, -.05))], [.006] * 2, 'rope', 4)
    for i in range(9): a = rnd(0, 6.3); e = V((math.cos(a) * .1, math.sin(a) * .1, -rnd(.3, .45))); g.tube([V((0, 0, -.03)), e], [.006, .003], 'straw', 4); g.card(V((0, 0, -.08)), e, V((-math.sin(a), math.cos(a), 0)), .42, .14, 'leaf_fern' if i % 2 else 'leaf_flower')
@one
def pots(g):
    beam(g, (-.6, 0, 0), (.6, 0, 0), .04, 'iron')
    for i, x in enumerate((-.45, -.1, .28)): g.tube([V((x, 0, 0)), V((x, 0, -.2))], [.006] * 2, 'iron', 4); cup(g, (x, 0, -.4 - i * .03), .11 + .02 * i, .2, ('copper', 'iron', 'copper')[i], 1.1, 12)
@one
def candle_lit(g): candle(g, (0, 0, 0)); lathe(g, (0, 0, 0), [(.07, 0), (.075, .012), (.02, .014)], 'brass', 10)
@one
def candelabra(g): lathe(g, (0, 0, 0), [(.2, 0), (.18, .03), (.03, .06), (.025, 1.3), (.05, 1.33)], 'iron', 8); [(g.tube([V((0, 0, 1.15)), V((x * .6, 0, 1.12)), V((x, 0, 1.3))], [.014] * 3, 'iron', 5), candle(g, (x, 0, 1.31), .2)) for x in (-.26, .26)]; candle(g, (0, 0, 1.33), .22)
@one
def chandelier(g):
    [g.tube([V((0, 0, .1)), V((math.cos(a) * .55, math.sin(a) * .55, -.7))], [.008] * 2, 'iron', 4) for a in (0, pi / 2, pi, -pi / 2)]; ring(g, (0, 0, -.72), .56, .045, 'planks_dark', 18); [candle(g, (math.cos(i * pi / 4) * .56, math.sin(i * pi / 4) * .56, -.68), .12) for i in range(8)]
@one
def lantern(g, glow='lamp_lit'):   # hangs from the origin
    ring(g, (0, 0, -.04), .035, .007, 'iron', 10, 1); hip = [(.02, -.08), (.12, -.16)]; lathe(g, (0, 0, -.16), [(.13, 0), (.02, .08), (0, .09)], 'iron', 4 + 2); [g.tube([V((math.cos(a) * .095, math.sin(a) * .095, -.16)), V((math.cos(a) * .095, math.sin(a) * .095, -.4))], [.008] * 2, 'iron', 4) for a in [i * pi / 3 for i in range(6)]]; lathe(g, (0, 0, -.43), [(0, 0), (.115, 0), (.115, .03), (0, .03)], 'iron', 6); g.tube([V((0, 0, -.39)), V((0, 0, -.18))], [.075, .075], glow, 6)
@one
def lantern_wall(g): g.box((0, 0, .1), (.08, .03, .34), 'iron'); g.tube([V((0, -.0, .2)), V((0, -.2, .27)), V((0, -.32, .2))], [.014] * 3, 'iron', 5); g.tube([V((0, 0, .0)), V((0, -.22, .24))], [.01] * 2, 'iron', 4); put(g, lantern('lamp_glow'), (0, -.32, .2))
def flowerbox():
    g = Geo(); boards(g, (0, 0, 0), (1.0, .22, .2), 1, 'planks_dark'); g.box((0, 0, .1), (.94, .17, .02), 'soil')
    for i in range(16): p = V((rnd(-.44, .44), rnd(-.07, .07), .1)); a = rnd(0, 6.3); g.card(p, V((math.cos(a) * .35, math.sin(a) * .35, 1)), V((-math.sin(a), math.cos(a), .2)), rnd(.2, .34), .2, 'leaf_flower' if i % 3 else 'leaf_fern', .2)
    return g
def planter():
    g = Geo(); [stones(g, a, b, .42, .16, 'masonry', .2) for a, b in (((-.8, -.4, 0), (.8, -.4, 0)), ((-.8, .4, 0), (.8, .4, 0)), ((-.8, -.4, 0), (-.8, .4, 0)), ((.8, -.4, 0), (.8, .4, 0)))]; g.box((0, 0, .36), (1.5, .75, .04), 'soil')
    for i in range(26): p = V((rnd(-.7, .7), rnd(-.32, .32), .37)); a = rnd(0, 6.3); g.card(p, V((math.cos(a) * .4, math.sin(a) * .4, 1)), V((-math.sin(a), math.cos(a), .2)), rnd(.25, .5), .28, random.choice(['leaf_flower', 'leaf_fern']), .3)
    return g
@one
def woodpile(g):   # against a wall at +Y
    for r in range(6): [pole(g, (-.95 + i * .18 + (r % 2) * .09, -.26 + rnd(-.03, .03), .09 + r * .155), (-.95 + i * .18 + (r % 2) * .09, .26 + rnd(-.03, .03), .09 + r * .155), rnd(.07, .088), random.choice(['bark_oak', 'bark_pine', 'bark_oak']), None, 6) for i in range(11 - r % 2)]
    [beam(g, (x, 0, 0), (x, 0, 1.15), .08, 'planks_dark') for x in (-1.08, 1.02)]
@one
def hay_bale(g): bump(g, (0, 0, .28), (1.15, .75, .6), 'straw', .05, 2, 6); [g.box((x, 0, .29), (.03, .78, .6), 'rope') for x in (-.3, .3)]
@one
def rack_store(g):
    W, H, D = 2.2, 2.3, .7; [beam(g, (x * W / 2, y * D / 2, 0), (x * W / 2, y * D / 2, H), .09, 'planks_dark') for x in (-1, 1) for y in (-1, 1)]
    for z in (.3, 1.05, 1.8):
        boards(g, (0, 0, z), (W, D, .04), 3, 'planks', 'y'); x = -W / 2 + .3
        while x < W / 2 - .2:
            k = random.random()
            if k < .35: bump(g, (x, 0, z + .2), (.42, .5, .38), 'sack', .04, x, 6); x += .46
            elif k < .6: g.box((x, 0, z + .2), (.44, .46, .36), 'planks', rz(rnd(-.1, .1)), .8); x += .52
            elif k < .8: [g.tube([V((x, -.3, z + .08 + i * .13)), V((x, .3, z + .08 + i * .13))], [.065] * 2, random.choice(['canvas_red', 'canvas_blue', 'canvas_green', 'canvas']), 9, 2, True) for i in range(3)]; x += .22
            else: cup(g, (x, 0, z + .02), .14, .36, 'clay', .8, 12); x += .36

# ------------------------------------------------------------------ crafts
@one
def forge(g):
    stones(g, (-.95, .35, 0), (.95, .35, 0), .95, .7, 'masonry', .3); stones(g, (-.95, -.25, 0), (.95, -.25, 0), .82, .55, 'masonry', .28); g.box((0, .0, .86), (1.9, 1.2, .1), 'soot', None, .6); [g.box((x * .62, .02, 1.0), (.18, .9, .22), 'masonry', None, .6) for x in (-1, 1)]; g.box((0, .42, 1.05), (1.2, .18, .4), 'soot'); random.seed(3)
    for i in range(34): p = V((rnd(-.42, .42), rnd(-.32, .3), .93 + rnd(0, .07))); g.box(p, (.09, .08, .07), 'embers' if p.length < .99 and i % 3 else 'coal', rz(rnd(0, 6)))
    [beam(g, (x * .85, -.35, 1.0), (x * .85, -.35, 2.1), .12, 'iron') for x in (-1, 1)]; P = [(-1.0, -.55, 1.95), (1.0, -.55, 1.95), (1.0, .7, 1.95), (-1.0, .7, 1.95)]; Q = [(-.55, .0, 2.75), (.55, .0, 2.75), (.55, .7, 2.75), (-.55, .7, 2.75)]; [g.quad([P[i], P[(i + 1) % 4], Q[(i + 1) % 4], Q[i]], 'masonry', .5, .08) for i in range(4)]; beam(g, (-.2, -.7, 1.02), (.25, .1, .98), .025, 'steel'); g.box((-.15, -.62, 1.02), (.0, .0, .0), 'steel') if False else None; socket('fire_forge', (0, 0, 1.0))
@one
def anvil(g):
    lathe(g, (0, 0, 0), [(.27, 0), (.25, .3), (.26, .55), (0, .56)], 'bark_oak', 11, 1, 1); g.box((0, 0, .6), (.3, .22, .08), 'iron'); g.box((0, 0, .69), (.17, .13, .12), 'iron'); g.box((.02, 0, .79), (.5, .16, .11), 'steel'); g.tube([V((-.22, 0, .8)), V((-.36, 0, .81)), V((-.5, 0, .835))], [.065, .045, .008], 'steel', 8); beam(g, (.05, -.05, .86), (.3, .12, .86), .03, 'planks'); g.box((.05, -.05, .875), (.07, .14, .07), 'iron', rz(.6))
@one
def quench(g): lathe(g, (0, 0, 0), [(.32, 0), (.38, .62), (.35, .62), (.3, .05), (0, .05)], 'planks', 16, 4); [ring(g, (0, 0, z), .33 + z * .09, .012, 'iron', 16) for z in (.1, .5)]; lathe(g, (0, 0, .52), [(0, 0), (.34, .0005)], 'water_dark', 16); beam(g, (.1, .1, .3), (.3, .3, 1.0), .02, 'steel')
@one
def bellows(g): [g.box((0, 0, .75 + s * .13), (1.2, .62, .04), 'planks', Matrix.Rotation(s * .13, 3, 'Y')) for s in (-1, 1)]; [g.box((0, 0, .75 + i * .045), (1.0 - abs(i) * .02, .56 + .03 * (i % 2), .035), 'leather') for i in range(-2, 3)]; g.tube([V((-.6, 0, .75)), V((-1.0, 0, .8))], [.07, .03], 'iron', 8); [beam(g, (x, y, 0), (x, y, .6), .08, 'planks_dark') for x in (-.45, .45) for y in (-.26, .26)]; beam(g, (.5, 0, .85), (.95, 0, 1.25), .06, 'planks_dark')
@one
def grindstone(g): g.tube([V((0, -.06, .72)), V((0, .06, .72))], [.36] * 2, 'masonry', 22, 1, True); [beam(g, (x, y * .16, 0), (0, y * .16, .74), .07, 'planks_dark') for x in (-.4, .4) for y in (-1, 1)]; g.tube([V((0, -.24, .72)), V((0, .3, .72)), V((.12, .32, .72)), V((.12, .42, .72))], [.02] * 4, 'iron', 6); boards(g, (0, 0, .3), (.7, .3, .03), 2, 'planks')
def sword(g, p, L=.95, rot=None):
    k = Geo(); k.box((0, 0, L * .56), (.05, .012, L * .78), 'steel', None, 1, None, .55); k.box((0, 0, L * .17), (.2, .03, .03), 'brass'); k.tube([V((0, 0, .02)), V((0, 0, L * .16))], [.016] * 2, 'leather', 6); lathe(k, (0, 0, -.02), [(0, 0), (.028, .02), (0, .045)], 'brass', 7); put(g, k, p, rot)
def axe(g, p, L=.9, rot=None): k = Geo(); k.tube([V((0, 0, 0)), V((.01, 0, L * .5)), V((0, 0, L))], [.018, .02, .018], 'planks_dark', 6, 1, True); k.add([(-.02, -.02, L - .17), (-.02, .02, L - .17), (-.02, .02, L - .03), (-.02, -.02, L - .03), (.2, 0, L - .26), (.2, 0, L + .02)], [(0, 4, 5, 3), (1, 2, 5, 4), (0, 1, 4), (3, 5, 2), (0, 3, 2, 1)], [[(0, 0), (1, 0), (1, 1), (0, 1)]] * 2 + [[(0, 0), (1, 0), (1, 1)]] * 2 + [[(0, 0), (1, 0), (1, 1), (0, 1)]], 'steel', False); put(g, k, p, rot)
def shield(g, p, r=.4, rot=None, mat='wood_red'): k = Geo(); k.tube([V((0, 0, 0)), V((0, .04, 0))], [r, r], mat, 18, .6, True); ring(k, (0, .02, 0), r, .022, 'iron', 20, 1); k.tube([V((0, 0, 0)), V((0, -.06, 0)), V((0, -.09, 0))], [.1, .08, .01], 'iron', 10); put(g, k, p, rot)
@one
def weapon_rack(g): [beam(g, (x, 0, 0), (x, .1, 1.5), .08, 'planks_dark') for x in (-.75, .75)]; [beam(g, (-.8, y, z), (.8, y, z), .07, 'planks_dark') for y, z in ((-.03, .35), (.03, 1.2))]; [sword(g, (-.55 + i * .22, -.1, .25), rnd(.85, 1.1), Matrix.Rotation(-.08, 3, 'X')) for i in range(3)]; [axe(g, (.15 + i * .25, -.1, .2), 1.0, Matrix.Rotation(-.08, 3, 'X')) for i in range(3)]; shield(g, (0, -.2, .38), .32, Matrix.Rotation(-.2, 3, 'X'))
@one
def workbench(g):
    boards(g, (0, 0, .88), (1.9, .7, .08), 4, 'planks', 'y', .005); legs(g, 1.6, .5, .86, .11); g.box((0, 0, .28), (1.6, .5, .04), 'planks'); [g.box((rnd(-.6, .6), rnd(-.1, .1), .33), (.3, .2, .08), 'planks_dark', rz(rnd(0, 3))) for i in range(3)]; g.box((-.75, -.4, .8), (.3, .12, .14), 'planks_dark'); g.tube([V((-.75, -.4, .8)), V((-.75, -.58, .8))], [.02] * 2, 'iron', 6)
    beam(g, (.2, .1, .94), (.5, .2, .94), .03, 'planks_dark'); g.box((.52, .21, .95), (.06, .13, .05), 'iron', rz(.3)); g.box((-.2, .05, .945), (.32, .07, .06), 'wood_pale', rz(-.3)); g.box((.75, -.05, .93), (.5, .1, .012), 'steel', rz(.5)); [g.box((rnd(-.8, .8), rnd(-.3, .3), .925), (.06, .02, .01), 'wood_pale', rz(rnd(0, 6))) for i in range(12)]
@one
def coal_pile(g): [g.box((rnd(-.7, .7) * (1 - k), rnd(-.5, .5) * (1 - k), k * .4), (.16, .14, .13), 'coal', rz(rnd(0, 6)) @ Matrix.Rotation(rnd(-.6, .6), 3, 'X')) for k in [random.random() for i in range(90)]]
@one
def ingots(g): [g.box((-.1 + i * .09, 0, .025), (.07, .2, .05), 'steel', None, 1, None, .8) for i in range(4)]; [g.box((0, -.05 + i * .09, .075), (.2, .07, .05), 'copper', None, 1, None, .85) for i in range(2)]
@one
def sawhorse(g):
    for x in (-.7, .7): [beam(g, (x + a * .06, y * .32, 0), (x, 0, .72), .07, 'planks_dark') for a in (-1, 1) for y in (-1, 1)]
    pole(g, (-1.4, 0, .82), (1.4, 0, .84), .15, 'bark_oak', .13, 10); g.box((.35, -.02, .98), (.9, .02, .16), 'steel', Matrix.Rotation(.25, 3, 'Y')); [g.box((rnd(-.6, .9), rnd(-.4, .4), .01), (.1, .05, .01), 'wood_pale', rz(rnd(0, 6))) for i in range(24)]
@one
def lumber(g): [boards(g, (0, 0, .15 + r * .1), (2.8, 1.0 - r * .1, .07), 4 - r % 2, 'planks' if r % 2 else 'wood_pale', 'y', .03, .01) for r in range(5)]; [beam(g, (x, -.5, .05), (x, .5, .05), .1, 'planks_dark') for x in (-1, 1)]
@one
def chopping(g): lathe(g, (0, 0, 0), [(.33, 0), (.29, .2), (.3, .48), (0, .485)], 'bark_oak', 12, 2, 1); axe(g, (-.34, .12, .98), .85, Matrix.Rotation(2.3, 3, 'Y') @ rz(.3)); [pole(g, (rnd(-1, 1), rnd(.4, 1), .07), (rnd(-1, 1), rnd(.4, 1.2), .08), .06, 'bark_oak', None, 5) for i in range(7)]
@one
def wheel(g, r=.52): ring(g, (0, 0, r), r - .03, .045, 'planks', 22, 1); ring(g, (0, 0, r), r, .02, 'iron', 22, 1); g.tube([V((0, -.1, r)), V((0, .1, r))], [.08, .08], 'planks_dark', 9, 1, True); [beam(g, (0, 0, r), (math.cos(a) * (r - .05), 0, r + math.sin(a) * (r - .05)), .04, 'planks') for a in [i * pi / 4 for i in range(8)]]
@one
def ladder(g, H=3.1): [beam(g, (x, -.7, 0), (x * .85, 0, H), .06, 'planks_dark') for x in (-.24, .24)]; [beam(g, (-.24, -.7 + .7 * t, H * t), (.24, -.7 + .7 * t, H * t), .04, 'planks') for t in [(i + .7) / 10 for i in range(9)]]
@one
def pitchfork(g): beam(g, (0, -.35, 0), (0, 0, 1.6), .032, 'planks'); [g.tube([V((x * .4, 0, 1.6)), V((x, .02, 1.72)), V((x, .08, 1.98))], [.01, .009, .003], 'iron', 4) for x in (-.12, -.04, .04, .12)]
@one
def trough(g): boards(g, (0, 0, .28), (1.7, .5, .05), 3, 'planks', 'y'); [g.box((0, y * .27, .42), (1.7, .05, .34), 'planks', Matrix.Rotation(-y * .15, 3, 'X')) for y in (-1, 1)]; [g.box((x * .82, 0, .4), (.05, .56, .36), 'planks_dark') for x in (-1, 1)]; [beam(g, (x * .7, y * .2, 0), (x * .7, y * .2, .3), .08, 'planks_dark') for x in (-1, 1) for y in (-1, 1)]; g.quad([(-.8, -.25, .5), (.8, -.25, .5), (.8, .25, .5), (-.8, .25, .5)], 'water_dark')
@one
def handcart(g): put(g, wheel(.45), (-.62, .1, 0), rz(pi / 2)); put(g, wheel(.45), (.62, .1, 0), rz(pi / 2)); boards(g, (0, .1, .55), (1.05, 1.5, .05), 5, 'planks'); [boards(g, (x * .54, .1, .74), (.04, 1.5, .34), 2, 'planks', 'z') for x in (-1, 1)]; boards(g, (0, .85, .74), (1.05, .04, .34), 2, 'planks', 'z'); [beam(g, (x * .4, -.6, .55), (x * .33, -1.7, .32), .06, 'planks_dark') for x in (-1, 1)]; beam(g, (-.33, -1.7, .32), (.33, -1.7, .32), .045, 'planks_dark'); beam(g, (-.6, .1, .45), (.6, .1, .45), .07, 'iron')

# ------------------------------------------------------------------ alchemy
@one
def alchemy_table(g):
    put(g, table(1.9, .9)); [bottle(g, (rnd(-.85, .85), rnd(.05, .38), .775), rnd(.14, .28)) for i in range(11)]; put(g, books(), (-.6, -.2, .775), rz(.4)); cup(g, (.1, -.2, .775), .08, .1, 'masonry', 1.2, 12); beam(g, (.1, -.2, .83), (.18, -.14, .98), .025, 'masonry'); candle(g, (.75, -.25, .775)); [g.tube([V((.45, -.2, .775 + a)), V((.45, -.2, .775 + a + .01))], [.07] * 2, 'brass', 10, 1, True) for a in (0, .22)]; g.tube([V((.45, -.2, .78)), V((.45, -.2, 1.05))], [.01] * 2, 'brass', 5); lathe(g, (-.1, .1, .775), [(0, 0), (.05, .01), (.075, .06), (.05, .12), (0, .14)], 'bone', 9)
@one
def still(g):
    lathe(g, (0, 0, 0), [(.42, 0), (.4, .4), (.36, .45), (0, .46)], 'masonry', 12, 3); g.box((0, -.36, .18), (.24, .16, .24), 'embers'); lathe(g, (0, 0, .46), [(.2, 0), (.32, .12), (.33, .35), (.2, .52), (.09, .62), (.08, .8), (0, .82)], 'copper', 16); g.tube([V((0, 0, 1.24)), V((.12, 0, 1.4)), V((.45, 0, 1.35)), V((.72, 0, .95)), V((.75, 0, .7))], [.05, .045, .035, .025, .02], 'copper', 8); [ring(g, (.75, 0, .62 - i * .08), .11, .016, 'copper', 12) for i in range(5)]; barrel(g, (.75, 0, 0), .32, 'planks', False); bottle(g, (.75, -.35, 0), .3, 'bottle_green')
@one
def cauldron(g, tripod=False):
    z = .18 if not tripod else .5; lathe(g, (0, 0, z), [(0, 0), (.2, .02), (.34, .16), (.38, .34), (.33, .5), (.37, .55), (.34, .56), (.3, .5), (.33, .4)], 'iron', 16); lathe(g, (0, 0, z + .43), [(0, 0), (.33, .0005)], 'broth', 16)
    if not tripod: [g.tube([V((math.cos(a) * .22, math.sin(a) * .22, z + .08)), V((math.cos(a) * .28, math.sin(a) * .28, 0))], [.035, .025], 'iron', 6) for a in (0, 2.09, 4.19)]
    else: [pole(g, (math.cos(a) * .85, math.sin(a) * .85, 0), (math.cos(a) * -.06, math.sin(a) * -.06, 1.9), .04, 'bark_dead') for a in (.3, 2.4, 4.5)]; g.tube([V((0, 0, 1.75)), V((0, 0, z + .62))], [.01] * 2, 'iron', 4); g.tube([V((math.cos(a) * .36, 0, z + .5 + math.sin(a) * .3)) for a in [pi * i / 8 for i in range(9)]], [.01] * 9, 'iron', 4)

# ------------------------------------------------------------------ outdoors
@one
def well(g):
    n = 14
    for r in range(4): [g.box((math.cos((i + r * .5) * 2 * pi / n) * 1.0, math.sin((i + r * .5) * 2 * pi / n) * 1.0, .12 + r * .23), (.3, .43, .22), 'masonry', rz((i + r * .5) * 2 * pi / n), .6) for i in range(n)]
    lathe(g, (0, 0, .25), [(0, 0), (.95, .0005)], 'water_dark', 16); ring(g, (0, 0, .97), 1.0, .09, 'masonry', 18); [beam(g, (x * 1.12, 0, -.2), (x * 1.12, 0, 2.3), .16, 'planks_dark') for x in (-1, 1)]; g.tube([V((-1.15, 0, 1.75)), V((1.4, 0, 1.75))], [.09, .09], 'planks', 9, 1, True); g.tube([V((1.4, 0, 1.75)), V((1.45, 0, 1.75)), V((1.45, .3, 1.6)), V((1.65, .3, 1.6))], [.02] * 4, 'iron', 6); [ring(g, (-.2 + i * .035, 0, 1.75), .1, .018, 'rope', 10, 0) for i in range(12)]; g.tube([V((.05, .1, 1.72)), V((.05, .1, 1.35))], [.014] * 2, 'rope', 5); put(g, bucket(), (.05, .1, .92)); gable_roof(g, 2.5, 1.9, 2.3, .85, .25, 'shingle', end=.25, sag=.03, rafters=False)
@one
def signpost(g): beam(g, (0, 0, -.4), (.04, 0, 2.6), .14, 'planks_dark'); [g.box((.35 * s, -.09, z), (.95, .04, .2), 'planks', rz(a) @ Matrix.Rotation(rnd(-.06, .06), 3, 'Y')) for s, z, a in ((1, 2.35, .3), (-1, 2.05, -.2), (1, 1.75, -.5))]; stones(g, (-.3, .1, 0), (.35, .1, 0), .22, .4)
@one
def notice(g): [beam(g, (x * .8, 0, -.4), (x * .8, 0, 2.1), .13, 'planks_dark') for x in (-1, 1)]; boards(g, (0, 0, 1.35), (1.6, .06, 1.0), 5, 'planks', 'z'); gable_roof(g, 1.9, .4, 2.1, .25, .2, 'shingle', end=.1, sag=0, rafters=False); [g.box((rnd(-.6, .6), -.04, rnd(1.0, 1.7)), (.22, .008, .3), 'paper', Matrix.Rotation(rnd(-.15, .15), 3, 'Y')) for i in range(7)]
@one
def fence_wattle(g):
    [pole(g, (x, 0, -.3), (x + rnd(-.03, .03), 0, 1.15), .045, 'bark_dead') for x in (-1.5, -1, -.5, 0, .5, 1, 1.5)]
    for r in range(11): z = .1 + r * .092; g.tube([V((-1.5 + i * .25, (.055 if (i // 2 + r) % 2 else -.055) * (1 if i % 2 == 0 else 0), z + rnd(-.015, .015))) for i in range(13)], [.022] * 13, 'straw' if r % 4 == 0 else 'bark_dead', 5)
@one
def fence_rail(g, gone=0): [beam(g, (x, 0, -.4), (x + rnd(-.04, .04), rnd(-.05, .05), 1.2), .13, 'planks_dark') for x in (-1.5, 1.5)]; [beam(g, (-1.6, -.05, z + rnd(-.05, .05)), (1.6, -.05, z + rnd(-.05, .05)), .06, 'planks', .13) for i, z in enumerate((.45, .92)) if i >= gone]; [beam(g, (-1.4, -.2, .1), (1.2, .3, .06), .06, 'planks', .13) for i in range(gone)]
@one
def fence_gate(g): [beam(g, (x, 0, -.4), (x, 0, 1.4), .17, 'planks_dark') for x in (-1.5, 1.5)]; [g.box((-.0 + 0, 0, z), (0, 0, 0), 'planks') for z in ()]; R = rz(1.15); [g.box(V((-1.4, 0, z)) + R @ V((1.3, 0, 0)), (2.5, .05, .12), 'planks', R) for z in (.3, .65, 1.0)]; beam(g, V((-1.4, 0, .28)) + R @ V((.1, .04, 0)), V((-1.4, 0, 1.0)) + R @ V((2.45, .04, 0)), .05, 'planks')
@one
def wall_stone(g, L=3.2, top=.0): stones(g, (-L / 2, 0, -.4), (L / 2, 0, -.4), 1.35, .5, 'masonry', .26, .04, top)
@one
def palisade(g):
    for i in range(9): x = -1.6 + i * .4; h = rnd(3.1, 3.5); r = rnd(.17, .21); g.tube([V((x, rnd(-.03, .03), -.8)), V((x, 0, h - .45)), V((x + rnd(-.03, .03), 0, h))], [r, r * .95, .02], 'bark_dead', 8, .5)
    [beam(g, (-1.8, .2, z), (1.8, .2, z), .12, 'planks_dark') for z in (.9, 2.2)]; [ring(g, (-1.6 + i * .8, .05, z), .24, .02, 'rope', 8) for i in range(5) for z in (.9, 2.2)] if False else None
@one
def scarecrow(g): pole(g, (0, 0, -.3), (0, 0, 2.0), .045, 'bark_dead'); pole(g, (-.75, 0, 1.45), (.75, 0, 1.5), .035, 'bark_dead'); bump(g, (0, 0, 1.25), (.45, .3, .65), 'sack', .04, 3); bump(g, (0, 0, 1.78), (.26, .26, .3), 'sack', .02, 4); lathe(g, (0, 0, 1.86), [(.3, 0), (.14, .03), (.11, .2), (0, .24)], 'straw', 10); [g.quad([(x * .25, -.06, 1.3), (x * .72, -.06, 1.32), (x * .72, -.02, 1.56), (x * .25, -.02, 1.56)][::x], 'cloth_dark', 1) for x in (-1, 1)]; [g.tube([V((x * .72, 0, 1.45)), V((x * .92 + rnd(-.03, .03), rnd(-.05, .05), 1.35))], [.02, .002], 'straw', 4) for x in (-1, 1) for i in range(4)]
@one
def beehive(g): [ring(g, (0, 0, .72 + i * .075), .25 * math.sqrt(max(.02, 1 - (i / 6.5) ** 2)), .045, 'straw', 16) for i in range(7)]; boards(g, (0, 0, .65), (.6, .6, .04), 4, 'planks'); legs(g, .46, .46, .64, .06)
@one
def cabbage(g):
    for i in range(5): x = -1.2 + i * .6; [g.card(V((x, 0, .04)), V((math.cos(a), math.sin(a), .55 + .5 * (k % 2))), V((-math.cos(a) * .5, -math.sin(a) * .5, 1)), .3 - .07 * (k % 2), .26, 'leaf_broad' if False else 'leaf_fern', .35) for k, a in enumerate([j * .78 + i for j in range(9)])]; lathe(g, (x, 0, .04), [(0, 0), (.09, .04), (.1, .12), (0, .2)], 'cabbage', 9)
    g.box((0, 0, .0), (3.2, .5, .1), 'soil', None, 1, None, .8)
@one
def pumpkins(g):
    g.box((0, 0, .0), (3.2, .5, .1), 'soil', None, 1, None, .8)
    for i in range(5):
        x = -1.2 + i * .6 + rnd(-.1, .1); r = rnd(.12, .22); lathe(g, (x, rnd(-.1, .1), .04), [(0, 0), (r * .8, r * .1), (r, r * .6), (r * .75, r * 1.25), (r * .15, r * 1.3), (r * .1, r * 1.7)], 'pumpkin', 11)
        for k in range(4): a = rnd(0, 6.3); g.card(V((x, 0, .05)), V((math.cos(a), math.sin(a), .5)), Z, rnd(.3, .5), .3, 'leaf_fern', .4)
@one
def hayrick(g): pole(g, (0, 0, 0), (0, 0, 3.1), .06, 'bark_dead'); lathe(g, (0, 0, 0), [(1.15, 0), (1.35, .5), (1.2, 1.3), (.75, 2.1), (.2, 2.75), (0, 2.8)], 'straw', 16, 6, 1)
@one
def graves(g, kind=0):
    if kind == 0: g.box((0, 0, .38), (.62, .15, .95), 'ancientstone', Matrix.Rotation(rnd(-.08, .08), 3, 'Y')); g.tube([V((0, -.075, .84)), V((0, .075, .84))], [.31, .31], 'ancientstone', 16, .5, True); g.box((0, -.08, .6), (.3, .02, .05), 'ancient_dark'); g.box((0, -.08, .48), (.38, .02, .05), 'ancient_dark')
    elif kind == 1: g.box((0, 0, .1), (.6, .4, .3), 'ancientstone'); beam(g, (0, 0, .2), (.03, 0, 1.45), .16, 'ancientstone'); beam(g, (-.32, 0, 1.08), (.36, 0, 1.12), .15, 'ancientstone'); ring(g, (.02, 0, 1.1), .24, .045, 'ancientstone', 16, 1)
    elif kind == 2: beam(g, (0, 0, -.2), (.05, .05, 1.1), .08, 'planks_dark'); beam(g, (-.25, 0, .8), (.32, .02, .86), .07, 'planks_dark'); [ring(g, (.03, 0, .83), .07, .012, 'rope', 8, 1)]
    else: g.box((0, .6, .2), (1.0, 2.1, .5), 'ancientstone', None, .5); g.box((.05, .62, .5), (1.15, 2.25, .14), 'masonry', rz(.04), .5)
    if kind < 3: bump(g, (0, .95, .02), (.85, 1.8, .34), 'soil', .06, kind)
@one
def boat(g, broken=False):
    L = 3.8; n = 12; rows = 6
    for s in (-1, 1):
        P = lambda i, j: V(((2 * i / n - 1) * L / 2 * (1 + .04 * j), s * .68 * (1 - abs(2 * i / n - 1) ** 2.4) * (.18 + .82 * math.sin(j / rows * pi / 2)) , .06 + .55 * (j / rows) ** 1.5 + .22 * abs(2 * i / n - 1) ** 2.5))
        for j in range(rows):
            for i in range(n):
                if broken and s > 0 and 3 < i < 7 and j > 1: continue
                a, b, c, d = P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1); u = [(j * .13, i * .3), (j * .13, i * .3 + .3), (j * .13 + .12, i * .3 + .3), (j * .13 + .12, i * .3)]; q = [a, b, c, d]; f = [(0, 1, 2, 3)] if s < 0 else [(3, 2, 1, 0)]; g.add(q, f, [u if s < 0 else u[::-1]], 'planks_dark', False); q = [x + V((0, -s * .035, .02)) for x in q]; g.add(q, [f[0][::-1]], [u[::-1] if s < 0 else u], 'planks', False)
        g.tube([P(i, rows) for i in range(n + 1)], [.035] * (n + 1), 'planks', 5) if not (broken and s > 0) else None
    [boards(g, (x, 0, .42), (.26, 1.1 - abs(x) * .32, .04), 1, 'planks') for x in (-.9, .1, 1.0)]; g.tube([V((L * (i / 8 - .5) * .98, 0, .03 + .4 * abs(i / 4 - 1) ** 3)) for i in range(9)], [.05] * 9, 'planks_dark', 6)
    if not broken: [beam(g, (-1.3, y, .52), (1.2, y * 1.2, .55), .04, 'planks') for y in (-.25, .28)]; [g.box((1.4, y * 1.2, .55), (.5, .14, .025), 'planks') for y in (-.25, .28)]
@one
def dock(g, L=4.0):
    boards(g, (0, 0, .9), (2.0, L, .07), 14, 'planks', 'y', .02, .012); [beam(g, (x * .85, -L / 2, .78), (x * .85, L / 2, .78), .15, 'planks_dark') for x in (-1, 1)]; [pole(g, (x * .95, y * (L / 2 - .3), -3.4), (x * .95, y * (L / 2 - .3), 1.35 if y > 0 else .85), .13, 'bark_dead') for x in (-1, 1) for y in (-1, 1)]; [beam(g, (-.95, y * (L / 2 - .3), .1), (.95, y * (L / 2 - .3), .5), .08, 'planks_dark') for y in (-1, 1)]
@one
def net_rack(g): [pole(g, (x, y, 0), (x, 0, 1.9), .05, 'bark_dead') for x in (-1.5, 1.5) for y in (-.45, .45)]; pole(g, (-1.8, 0, 1.88), (1.8, 0, 1.88), .05, 'bark_dead'); [g.tube([V((-1.4 + i * .2, .03, 1.86)), V((-1.4 + i * .2 + .1 * math.sin(j), .06, 1.0)), V((-1.4 + i * .2, .05, .45 + .2 * math.sin(i)))], [.007] * 3, 'rope', 3) for i in range(15) for j in (i,)]; [rope(g, (-1.4, .05, z), (1.4, .05, z), .1, .007, 'rope', 8) for z in (1.6, 1.4, 1.2, 1.0, .8)]; [lathe(g, (-1.3 + i * .5, .05, .42 + .2 * math.sin(i * 2.5)), [(0, 0), (.05, .03), (.05, .07), (0, .1)], 'wood_pale', 7) for i in range(6)]
@one
def fish_rack(g):
    [pole(g, (x, y, 0), (x, 0, 1.85), .045, 'bark_dead') for x in (-1.1, 1.1) for y in (-.4, .4)]; [pole(g, (-1.3, 0, z), (1.3, 0, z), .03, 'bark_dead') for z in (1.83, 1.2)]
    for z in (1.78, 1.15): [put(g, fish(rnd(.36, .46)), (-.95 + i * .2, 0, z - .22), Matrix.Rotation(pi / 2, 3, 'Y') @ Matrix.Rotation(rnd(0, 3), 3, 'X')) for i in range(10)]
@one
def tent(g, mat='canvas', L=2.6, W=2.2, H=1.8, torn=False):
    [pole(g, (0, y, 0), (0, y, H + .12), .04, 'bark_dead') for y in (-L / 2, L / 2)]; pole(g, (0, -L / 2 - .1, H + .02), (0, L / 2 + .1, H + .02), .035, 'bark_dead'); n = 8
    for s in (-1, 1):
        for i in range(n):
            if torn and s > 0 and i in (2, 3, 5): continue
            P = lambda t, k: V((s * W / 2 * k, -L / 2 + L * t, H * (1 - k) + .02 - .16 * math.sin(k * pi) - .06 * math.sin(t * pi * 2 + s) * math.sin(k * pi)))
            for k in range(4): q = [P(i / n, (k + 1) / 4), P((i + 1) / n, (k + 1) / 4), P((i + 1) / n, k / 4), P(i / n, k / 4)]; q = q if s > 0 else [q[1], q[0], q[3], q[2]]; g.add(q, [(0, 1, 2, 3)], [[(i * .3, k * .5), (i * .3 + .3, k * .5), (i * .3 + .3, k * .5 + .5), (i * .3, k * .5 + .5)]], mat)
        [rope(g, (s * W / 2, y, .1), (s * (W / 2 + .6), y * 1.1, 0), .0, .01) for y in (-L / 2, L / 2)]
    g.quad([(-W / 2, L / 2, .02), (0, L / 2, H), (0, L / 2, H), (W / 2, L / 2, .02)][:4], mat, 1); g.quad([(-W / 2 + .05, -L / 2, .02), (-.5, -L / 2 - .15, .02), (-.03, -L / 2, H - .05), (-.05, -L / 2, H)], mat, 1); bump(g, (0, .1, .1), (.8, 1.9, .16), 'fur', .03, 2)
@one
def pavilion(g, mat='canvas_red'):
    n = 10; R = 2.0; H = 2.1; T = 3.5; ang = lambda i: 2 * pi * i / n - pi / 2 + pi / n
    for i in range(n):
        a, b = ang(i), ang(i + 1); m = mat if i % 2 else 'canvas_white'; p = lambda t, r, z: V((math.cos(t) * r, math.sin(t) * r, z))
        if i != n - 1: g.add([p(a, R * 1.08, 0), p(b, R * 1.08, 0), p(b, R, H), p(a, R, H)], [(0, 1, 2, 3)], [[(0, 0), (1.2, 0), (1.2, 2), (0, 2)]], m)
        for (r0, z0), (r1, z1) in (((R * 1.15, H - .1), (R * .6, H + .55)), ((R * .6, H + .55), (.06, T))): g.add([p(a, r0, z0), p(b, r0, z0), p(b, r1, z1), p(a, r1, z1)], [(0, 1, 2, 3)], [[(0, 0), (1.2, 0), (.9, 1), (.3, 1)]], m)
        g.add([p(a, R * 1.15, H - .1), p((a + b) / 2, R * 1.16, H - .4), p(b, R * 1.15, H - .1)], [(0, 1, 2)], [[(0, 0), (.5, .4), (1, 0)]], m, False); pole(g, p(a, R, 0), p(a, R, H), .04, 'bark_dead'); rope(g, p(a, R * 1.12, H - .08), p(a, R * 1.7, 0), 0, .012)
    pole(g, (0, 0, 0), (0, 0, T + .5), .07, 'planks_dark'); g.quad([(0, 0, T + .2), (.7, .1, T + .22), (.7, .1, T + .48), (0, 0, T + .5)], mat, 1)
@one
def wagon(g, broken=False):
    R = Matrix.Rotation(.16 if broken else 0, 3, 'Y'); k = Geo(); boards(k, (0, 0, .85), (1.5, 3.0, .07), 7, 'planks'); [boards(k, (s * .77, 0, 1.18), (.05, 3.0, .56), 3, 'planks', 'z', .03) for s in (-1, 1)]; boards(k, (0, 1.5, 1.18), (1.5, .05, .56), 3, 'planks', 'z', .03); [beam(k, (s * .8, y, .8), (s * .8, y, 1.5), .08, 'planks_dark') for s in (-1, 1) for y in (-1.4, 0, 1.4)]; [beam(k, (-.95, y, .62), (.95, y, .62), .11, 'planks_dark') for y in (-1.0, 1.0)]
    if not broken:
        for i in range(7): y = -1.5 + i * .5; P = [V((math.cos(a) * .85, y, 1.45 + math.sin(a) * .95)) for a in [pi * j / 8 for j in range(9)]]; g.tube(P, [.02] * 9, 'planks_dark', 5)
        for i in range(6):
            y0, y1 = -1.5 + i * .5, -1.0 + i * .5
            for j in range(8): a, b = pi * j / 8, pi * (j + 1) / 8; f = lambda t, y: V((math.cos(t) * .88, y, 1.45 + math.sin(t) * .98)); g.add([f(a, y0), f(a, y1), f(b, y1), f(b, y0)], [(3, 2, 1, 0)], [[(j * .3, i * .5 + .5), (j * .3 + .3, i * .5 + .5), (j * .3 + .3, i * .5), (j * .3, i * .5)]], 'canvas')
    put(g, k, (0, 0, -.12 if broken else 0), R)
    for i, (s, y) in enumerate(((-1, -1), (1, -1), (-1, 1), (1, 1))):
        if broken and i == 3: put(g, wheel(.6), (1.7, .7, .06), Matrix.Rotation(1.45, 3, 'X')); continue
        put(g, wheel(.6), (s * .98, y, 0), rz(pi / 2))
    beam(g, (0, -1.4, .6), (0, -3.3, .15 if broken else .5), .1, 'planks_dark')
    if broken: [bump(g, (rnd(1.3, 2.5), rnd(-1.5, 0), .15), (.45, .5, .32), 'sack', .05, i) for i in range(2)]; g.box((1.9, 1.9, .25), (.6, .6, .5), 'planks', rz(.6) @ Matrix.Rotation(.3, 3, 'X'))
@one
def campfire(g, lit=True):
    [put(g, rock(i + 5, (.17, .14, .12), 8, 1, 'masonry'), (math.cos(i * .7) * .55, math.sin(i * .7) * .55, .05), rz(i)) for i in range(9)]; [pole(g, (math.cos(a) * .42, math.sin(a) * .42, .05), (math.cos(a) * -.05, math.sin(a) * -.05, .4), .05, 'charcoal', .03, 6) for a in [i * 1.05 for i in range(6)]]; lathe(g, (0, 0, .015), [(.45, 0), (0, .05)][::-1] and [(.45, 0), (.1, .04), (0, .045)], 'embers' if lit else 'charcoal', 12)
    if lit: socket('fire', (0, 0, .15))
@one
def cooking_spit(g): [pole(g, (x, y, 0), (x, 0, .95), .03, 'bark_dead') for x in (-.75, .75) for y in (-.18, .18)]; g.tube([V((-.95, 0, .93)), V((.95, 0, .93))], [.014] * 2, 'iron', 5); g.tube([V((-.35, 0, .93)), V((-.2, 0, .93)), V((.1, 0, .93)), V((.33, 0, .93))], [.05, .13, .12, .04], 'meat', 9)
def bones_human():
    g = Geo(); lathe(g, (.1, .0, .0), [(0, 0), (.06, .02), (.085, .1), (.05, .17), (0, .19)], 'bone', 10); [g.tube([V((0, .15 + i * .07, .05)), V((.12, .17 + i * .07, .13)), V((.2, .15 + i * .07, .03))], [.011] * 3, 'bone', 4) for i in range(6)]; [g.tube([V((x, y, .03)), V((x + rnd(-.2, .2), y + .4, .04))], [.022, .018], 'bone', 6) for x, y in ((0, .7), (.25, .65), (-.2, .3), (.4, .25))]; g.tube([V((.1, .1, .04)), V((.1, .65, .05))], [.02] * 2, 'bone', 5); return g
@one
def arms_ground(g): sword(g, (0, 0, .08), 1.0, Matrix.Rotation(1.1, 3, 'X')); shield(g, (.7, .2, .06), .42, Matrix.Rotation(1.4, 3, 'X')); axe(g, (-.8, .4, .03), .9, Matrix.Rotation(1.5, 3, 'Y')); [g.tube([V((rnd(-1.5, 1.5), rnd(-1, 1), 0)), V((rnd(-1.5, 1.5), rnd(-1, 1), .6))], [.007] * 2, 'planks', 4) for i in range(4)]; lathe(g, (-.3, -.5, 0), [(.13, 0), (.14, .1), (.08, .2), (0, .22)], 'rust', 12)
@one
def spears(g): [(beam(g, (x, 0, -.2), (x + rnd(-.4, .4), rnd(-.5, .5), 2.1), .035, 'planks_dark')) for x in (-.5, 0, .55)]; beam(g, (0, 0, 0), (0, 0, 3.2), .06, 'planks_dark'); g.quad([(0, 0, 1.9), (.9, .15, 1.75), (.85, .1, 2.9), (0, 0, 3.1)], 'canvas_red', 1)
@one
def stake_wall(g): [g.tube([V((-1.4 + i * .55, .5, -.2)), V((-1.4 + i * .55 + rnd(-.1, .1), -.6, 1.25))], [.075, .01], 'bark_dead', 7) for i in range(6)]; pole(g, (-1.7, .1, .35), (1.7, .1, .4), .09, 'bark_dead')
@one
def lamp_post(g): pole(g, (0, 0, -.4), (0, 0, 2.75), .075, 'planks_dark', .06, 8); beam(g, (0, 0, 2.55), (.62, 0, 2.62), .07, 'planks_dark'); beam(g, (0, 0, 2.15), (.4, 0, 2.55), .05, 'planks_dark'); put(g, lantern('lamp_glow'), (.55, 0, 2.56)); stones(g, (-.2, 0, 0), (.2, 0, 0), .2, .4)
def bridge(L=12.0):
    """Timber bridge on trestles along Y, deck at z = 0 in the middle; ends reach the ground."""
    g = Geo(); W = 3.4; n = int(L / .32); arch = lambda y: .35 * (1 - (2 * y / L) ** 2)
    for i in range(n): y = -L / 2 + L * (i + .5) / n; g.box((rnd(-.03, .03), y, arch(y) - .04), (W + rnd(-.08, .08), L / n - .02, .08), 'planks', None, .6)
    m = max(2, round(L / 4)); 
    for s in (-1, 1):
        for i in range(m * 2): a, b = -L / 2 + L * i / (m * 2), -L / 2 + L * (i + 1) / (m * 2); beam(g, (s * 1.35, a, arch(a) - .24), (s * 1.35, b, arch(b) - .24), .24, 'planks_dark'); beam(g, (s * 1.62, a, arch(a) + 1.0), (s * 1.62, b, arch(b) + 1.0), .1, 'planks'); beam(g, (s * 1.62, a, arch(a) + .5), (s * 1.62, b, arch(b) + .5), .07, 'planks')
        for i in range(m * 2 + 1): y = -L / 2 + L * i / (m * 2); beam(g, (s * 1.62, y, arch(y) - .3), (s * 1.62, y, arch(y) + 1.1), .13, 'planks_dark')
        HULLS.append(([(s * 1.55, -L / 2, -.2), (s * 1.75, -L / 2, -.2), (s * 1.75, L / 2, -.2), (s * 1.55, L / 2, -.2), (s * 1.55, -L / 2, 1.1), (s * 1.75, -L / 2, 1.1), (s * 1.75, L / 2, 1.1), (s * 1.55, L / 2, 1.1)], [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]))
    for s in (-1, 1): ramp((0, s * (L / 2 + 1.5), -.65), (0, s * (L / 2 - .1), .035), W)
    for i in range(1, m): y = -L / 2 + L * i / m; [beam(g, (s * 1.3, y, arch(y) - .3), (s * 1.75, y, -5.5), .3, 'bark_dead') for s in (-1, 1)]; beam(g, (-1.8, y, arch(y) - .42), (1.8, y, arch(y) - .42), .26, 'planks_dark'); beam(g, (-1.4, y, -.6), (1.6, y, -2.6), .14, 'planks_dark'); beam(g, (1.4, y, -.6), (-1.6, y, -2.6), .14, 'planks_dark')
    [stones(g, (-2.0, s * L / 2, -3.0), (2.0, s * L / 2, -3.0), 2.75, .9, 'masonry', .4) for s in (-1, 1)]; return g

MODELS = {'door_a': door, 'door_b': lambda: door(mat='planks_dark'), 'door_tavern': lambda: door(1.28, 2.23, 'wood_red', window=True, studs=True), 'door_barn': door_barn,
    'table_a': table, 'table_round': table_round, 'chair_a': chair, 'stool_a': stool, 'bench_a': bench, 'bed': bed, 'shelf_a': shelf, 'bookshelf': bookshelf, 'shelf_jars': shelf_jars, 'cupboard': cupboard, 'wardrobe': wardrobe, 'chest_a': chest, 'bar_counter': bar_counter, 'keg_rack': keg_rack, 'altar': altar, 'pew': pew, 'loom': loom,
    'crate_a': crate, 'crate_b': lambda: crate(.8, True), 'barrel_a': barrel_a, 'sack_a': sack, 'basket_a': basket, 'bucket_a': bucket, 'mugs': mugs, 'books': books, 'rug_a': rug, 'herbs_hang': herbs, 'pot_hang': pots, 'candle_lit': candle_lit, 'candelabra': candelabra, 'chandelier': chandelier, 'lantern_hang': lantern, 'lantern_wall': lantern_wall, 'flowerbox': flowerbox, 'planter': planter, 'woodpile': woodpile, 'hay_bale': hay_bale, 'rack_store': rack_store,
    'forge': forge, 'anvil': anvil, 'quench': quench, 'bellows': bellows, 'grindstone': grindstone, 'weapon_rack': weapon_rack, 'workbench': workbench, 'coal_pile': coal_pile, 'ingots': ingots, 'sawhorse': sawhorse, 'lumber': lumber, 'chopping': chopping, 'wheel_a': wheel, 'ladder_a': ladder, 'pitchfork': pitchfork, 'trough': trough, 'handcart': handcart, 'alchemy_table': alchemy_table, 'still': still, 'cauldron_a': cauldron, 'cauldron_tripod': lambda: cauldron(True),
    'well': well, 'signpost': signpost, 'notice': notice, 'fence_wattle': fence_wattle, 'fence_rail': fence_rail, 'fence_broken': lambda: fence_rail(1), 'fence_gate': fence_gate, 'wall_stone': wall_stone, 'wall_broken': lambda: wall_stone(3.4, .5), 'palisade': palisade, 'scarecrow': scarecrow, 'beehive': beehive, 'crop_cabbage': cabbage, 'crop_pumpkin': pumpkins, 'hayrick': hayrick,
    'grave_a': graves, 'grave_b': lambda: graves(1), 'grave_c': lambda: graves(2), 'tomb': lambda: graves(3), 'boat': boat, 'boat_broken': lambda: boat(True), 'dock': dock, 'net_rack': net_rack, 'fish_rack': fish_rack, 'tent_a': tent, 'tent_torn': lambda: tent('canvas_green', torn=True), 'pavilion': pavilion, 'wagon': wagon, 'wagon_broken': lambda: wagon(True), 'campfire': campfire, 'campfire_cold': lambda: campfire(False), 'cooking_spit': cooking_spit, 'bones_human': bones_human, 'arms_ground': arms_ground, 'war_banner': spears, 'stake_wall': stake_wall, 'lamp_post': lamp_post,
    'bridge_10': lambda: bridge(10), 'bridge_16': lambda: bridge(16), 'bridge_24': lambda: bridge(24), 'bridge_36': lambda: bridge(36)}
if __name__ == '__main__': run(MODELS, 'town', 'props')
