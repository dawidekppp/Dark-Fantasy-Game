"""Trees, bushes, ground plants, rocks and forest litter added in phase 2.
  blender -b --factory-startup -P tools/blender/vegetation.py -- assets/models [names]
"""
import os, sys, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

def path(n, H, bend, wob, lean=(0, 0)):
    """Trunk centre line with a gentle S-curve."""
    a, b = rnd(0, 6), rnd(0, 6)
    return [V((math.sin(i / n * 3 + a) * bend * i / n + lean[0] * (i / n) ** 1.6 * H + rnd(-wob, wob) * (i > 0), math.cos(i / n * 2.6 + b) * bend * i / n + lean[1] * (i / n) ** 1.6 * H + rnd(-wob, wob) * (i > 0), H * i / n - .4)) for i in range(n + 1)]
def along(pts, t):
    t = min(max(t, 0), .9999) * (len(pts) - 1); i = int(t); return pts[i].lerp(pts[i + 1], t - i)

def roots(g, R, n, bark, reach=(2.6, 4.2), rise=1.5):
    for i in range(n):
        a = 2 * pi * i / n + rnd(-.25, .25); d = V((math.cos(a), math.sin(a), 0)); s = d.cross(Z) * rnd(-.5, .5); l = R * rnd(*reach)
        g.tube([d * R * .45 + Z * R * rise, d * R * 1.2 + Z * R * .6, d * (R + l * .4) + s * l * .3 + Z * R * .24, d * (R + l * .75) + s * l * .6 + Z * R * .06, d * (R + l) + s * l - Z * .35], [R * .44, R * .4, R * .27, R * .16, R * .06], bark, 7, .3)

def crown_tree(H, R, bark, leaf, first=.35, boughs=9, reach=.42, card=2.3, leaves=5, up=.5, lean=(0, 0), bend=.5, root_n=0, droop=0.0, taper=.75, twig_bark=None, sides=10, inner=2):
    """Broadleaf tree: one readable trunk, boughs that spread and rise, leaf cards in clusters at bough ends."""
    g = Geo(); n = 8; pts = path(n, H, bend, .05 * R * 3, lean); g.tube(pts, [R * (1.5 if i == 0 else 1) * (1 - taper * i / n) + .01 for i in range(n + 1)], bark, sides, .3, uscale=2); tb = twig_bark or bark
    if root_n: roots(g, R, root_n, bark)
    a = rnd(0, 6)
    def cluster(p, s, k):
        for c in range(k):
            d = V((rnd(-1, 1), rnd(-1, 1), rnd(-.35, .8))); z = s * rnd(.75, 1.2); g.card(p + V((rnd(-1, 1), rnd(-1, 1), rnd(-.6, .6))) * s * .28 - d.normalized() * z * .3, d, V((rnd(-1, 1), rnd(-1, 1), rnd(.3, 1.2))), z, z, leaf, rnd(0, .25) + droop, 1)
    for b in range(boughs):
        t = first + (1 - first) * (b + .5) / boughs; p = along(pts, t); a += 2.4 + rnd(-.35, .35); L = H * reach * (1 - .55 * ((t - first) / (1 - first)) ** 1.4) * rnd(.8, 1.15); r = R * (1 - taper * t) * .55
        d = V((math.cos(a), math.sin(a), up * rnd(.6, 1.3) + .5 * t)).normalized(); q = [p]; dd = d.copy()
        for i in range(4): dd = (dd + V((rnd(-.22, .22), rnd(-.22, .22), rnd(-.1, .24) - droop * .4))).normalized(); q.append(q[-1] + dd * L / 4)
        g.tube(q, [max(r * (1 - .8 * i / 4), .015) for i in range(5)], tb, 5, .3)
        for i in range(inner):
            j = 2 + i % 2; sd = (dd.cross(Z) * rnd(-1, 1) * 1.4 + dd * .6 + Z * rnd(-.1, .5)).normalized(); e = q[j] + sd * L * rnd(.28, .45); g.tube([q[j], q[j].lerp(e, .5) + Z * .06 * L, e], [r * .45, r * .3, .015], tb, 4, .3); cluster(e, card * .85, max(2, leaves - 2))
        cluster(q[-1], card, leaves)
    cluster(pts[-1], card * .9, leaves)
    return g

def birch(H, twin=False):
    g = crown_tree(H, H * .0125 + .03, 'bark_birch', 'leaf_birch', .38, 11, .24, 1.75, 4, .9, (rnd(-.06, .06), rnd(-.06, .06)), .35, 0, .1, .8, 'bark_dead', 8, 1)
    if twin: put(g, crown_tree(H * .8, H * .010 + .02, 'bark_birch', 'leaf_birch', .42, 8, .24, 1.6, 4, .9, (.14, .05), .3, 0, .1, .8, 'bark_dead', 7, 1), (.35, .2, 0))
    return g
def willow():
    g = Geo(); H = 11; pts = path(7, H * .62, .7, .08, (.08, .02)); g.tube(pts, [.62 * (1.6 if i == 0 else 1) * (1 - .55 * i / 7) for i in range(8)], 'bark_oak', 10, .3, uscale=2); roots(g, .6, 7, 'bark_oak')
    for b in range(11):
        a = b * 2.4; p = along(pts, .55 + .45 * b / 11); L = rnd(3.2, 5.2); d = V((math.cos(a), math.sin(a), .95)).normalized(); q = [p]
        for i in range(5): d = (d + V((0, 0, -.30)) + V((rnd(-.1, .1), rnd(-.1, .1), 0))).normalized(); q.append(q[-1] + d * L / 5)
        g.tube(q, [.2 * (1 - .8 * i / 5) + .01 for i in range(6)], 'bark_oak', 5, .3)
        for i in range(1, 6):
            for s in (-1, 1): h = V((-math.sin(a), math.cos(a), 0)) * s; b0 = q[i] + h * .4 + Z * .15; g.card(b0, (-Z + V((math.cos(a), math.sin(a), 0)) * .12 + h * .1), V((math.cos(a + s * .6), math.sin(a + s * .6), 0)), rnd(2.4, 4.0), 2.0, 'leaf_willow', -.02, 2)
    return g
def snow_pine(H, spread, whorls):
    g = Geo(); R = H * .017 + .05; n = 7; pts = path(n, H, .12, .02); g.tube(pts, [R * (1.4 if i == 0 else 1) * (1 - i / n) ** .85 + .015 for i in range(n + 1)], 'bark_pine', 8, .3, uscale=2)
    for w in range(whorls):
        t = w / (whorls - 1); p = along(pts, .13 + .84 * t); L = spread * ((1 - t) ** .75 * .95 + .1) * rnd(.85, 1.1); k = 6 if t < .5 else 5 if t < .85 else 4; a0 = rnd(0, 6)
        for j in range(k):
            a = a0 + 2 * pi * j / k + rnd(-.2, .2); d = V((math.cos(a), math.sin(a), -.42 + .7 * t)); l = L * rnd(.8, 1.1); g.card(p, d, Z + d.cross(Z).normalized() * rnd(-.3, .3), l, l * .85, 'leaf_snowneedle', .32 * (1 - t) + .06, 2)
            if t < .8: g.card(p - Z * .22, d + V((rnd(-.2, .2), rnd(-.2, .2), -.05)), Z + d.cross(Z).normalized() * rnd(-1.4, 1.4), l * .85, l * .62, 'leaf_needle', .3 * (1 - t), 1)
    for j in range(2): a = j * pi / 2; g.card(pts[-1] - Z * spread * .25, Z, V((math.cos(a), math.sin(a), 0)), spread * .5, spread * .3, 'leaf_snowneedle', 0, 1)
    return g
def thorn_tree():
    """Twisted black tree of the Gallowmere Wood."""
    g = Geo(); H = 10; pts = [V((0, 0, -.4))]; d = V((.15, .1, 1)).normalized()
    for i in range(8): d = (d + V((math.sin(i * 1.7) * .5, math.cos(i * 1.3) * .5, .25))).normalized(); pts.append(pts[-1] + d * H * .085)
    g.tube(pts, [.62, .42, .4, .36, .34, .3, .26, .2, .12], 'bark_dead', 9, .3, uscale=2); roots(g, .42, 7, 'bark_dead', (3, 5.5), 1.3)
    for b in range(9):
        a = b * 2.4 + rnd(-.3, .3); p = along(pts, .42 + .58 * b / 9); q = [p]; dd = V((math.cos(a), math.sin(a), rnd(.1, .9))).normalized(); L = rnd(2.6, 4.4)
        for i in range(6): dd = (dd + V((rnd(-.55, .55), rnd(-.55, .55), rnd(-.4, .45)))).normalized(); q.append(q[-1] + dd * L / 6)
        g.tube(q, [.17 * (1 - .85 * i / 6) + .012 for i in range(7)], 'bark_dead', 5, .3)
        for i in (3, 5, 6):
            for k in range(2): e = V((rnd(-1, 1), rnd(-1, 1), rnd(-.3, .8))); g.card(q[i] - e.normalized() * .2, e, V((rnd(-1, 1), rnd(-1, 1), .5)), 1.7, 1.6, 'leaf_thorn', .1, 1)
    return g
def scrub_tree():
    """Flat-topped tree of the wastes."""
    g = Geo(); trunks = 2
    for k in range(trunks):
        pts = path(5, rnd(3.0, 4.2), .5, .1, (rnd(-.25, .25), rnd(-.25, .25))); g.tube(pts, [.26 * (1.5 if i == 0 else 1) * (1 - .55 * i / 5) for i in range(6)], 'bark_dead', 7, .3)
        for b in range(6):
            a = b * 1.05 + k; p = pts[-1] - Z * rnd(0, .8); e = p + V((math.cos(a) * rnd(1.4, 2.4), math.sin(a) * rnd(1.4, 2.4), rnd(.7, 1.3))); g.tube([p, p.lerp(e, .5) - Z * .12, e], [.1, .07, .02], 'bark_dead', 5, .3)
            for c in range(4): d = V((rnd(-1, 1), rnd(-1, 1), rnd(-.05, .3))); g.card(e - d.normalized() * .6 + Z * rnd(-.1, .25), d, V((rnd(-.5, .5), rnd(-.5, .5), 1)), 1.8, 1.7, 'leaf_scrub', .05, 1)
    return g
def giant():
    """Third giant of the Hoarwood: hollow, mossy, leaning on its roots."""
    g = crown_tree(30, 1.55, 'bark_moss', 'leaf_broad_dark', .42, 13, .40, 4.4, 6, .35, (.05, .02), 1.6, 0, .05, .7, 'bark_oak', 12, 2); roots(g, 1.5, 11, 'bark_moss', (2.4, 4.4), 2.0)
    for i in range(10): a = rnd(0, 6.28); p = V((math.cos(a) * 1.5, math.sin(a) * 1.5, rnd(4, 11))); g.card(p, -Z, V((math.cos(a), math.sin(a), 0)), rnd(2, 4), 1.4, 'leaf_vine', .0, 2)
    return g
def sapling(leaf, bark):
    return crown_tree(4.6, .06, bark, leaf, .25, 8, .26, 1.1, 3, .8, (rnd(-.05, .05), 0), .2, 0, .05, .7, None, 6, 0)
def pine_sapling():
    g = Geo(); g.tube([V((0, 0, -.2)), V((.03, 0, 1.4)), V((0, .02, 3.1))], [.06, .04, .012], 'bark_pine', 6, .3)
    for w in range(9):
        t = w / 8; L = 1.05 * (1 - t) ** .8 + .14
        for j in range(5): a = w * .7 + j * 1.257; g.card(V((0, 0, .25 + 2.6 * t)), V((math.cos(a), math.sin(a), .1 + .5 * t)), Z, L, L * .8, 'leaf_needle', .2, 1)
    g.card(V((0, 0, 2.6)), Z, V((1, 0, 0)), .7, .35, 'leaf_needle', 0, 1); return g

# ------------------------------------------------------------------ bushes and ground plants
def bush(S, leaf, n=12, low=.35):
    g = Geo()
    for i in range(n):
        a = rnd(0, 6.28); g.card(V((rnd(-.25, .25) * S, rnd(-.25, .25) * S, -.12 * S)), V((math.cos(a), math.sin(a), rnd(low, 1.5))), V((rnd(-1, 1), rnd(-1, 1), .4)), S * rnd(.8, 1.15), S * rnd(.8, 1.1), leaf, rnd(0, .3), 1)
    return g
def tuft(leaf, S, n=3, w=1.0):
    g = Geo()
    for i in range(n): a = pi * i / n + .2; g.card(V((0, 0, -.04)), V((0, 0, 1)), V((math.cos(a), math.sin(a), 0)), S, S * w, leaf, 0, 1)
    return g
def big_fern():
    g = Geo()
    for i in range(12): a = 2 * pi * i / 12 + rnd(-.2, .2); g.card(V((0, 0, .1)), V((math.cos(a), math.sin(a), rnd(.9, 1.7))), V((-math.cos(a), -math.sin(a), 1)), rnd(1.5, 2.1), .75, 'leaf_fern', .7, 4)
    g.tube([V((0, 0, -.2)), V((0, 0, .25))], [.16, .1], 'bark_moss', 7); return g
def flat_plant(leaf, S, n):
    g = Geo()
    for i in range(n): a = 2 * pi * i / n; g.card(V((0, 0, .02)), V((math.cos(a), math.sin(a), .45)), V((-math.cos(a), -math.sin(a), 1)), S, S, leaf, .35, 2)
    return g
def lily():
    g = Geo(); g.card(V((-1.1, -1.1, .02)), V((0, 1, 0)), Z, 2.2, 2.2, 'leaf_lily', 0, 1); return g
def succulent():
    """Pale spiny rosettes that live on nothing in the wastes."""
    g = Geo()
    for k in range(5):
        c = V((rnd(-.7, .7), rnd(-.7, .7), 0)); s = rnd(.5, 1.1)
        for i in range(16): a = i * 2.4; e = .25 + i / 16 * 1.3; d = V((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))); g.tube([c, c + d * .28 * s, c + d * .62 * s], [.05 * s, .06 * s, .004], 'succulent', 4, 1)
    return g
def shroom(g, p, h, c, cap, stem, tilt=0.0, sides=12):
    t = V(p) + V((rnd(-1, 1) * tilt, rnd(-1, 1) * tilt, h)); g.tube([V(p) - Z * .05, V(p).lerp(t, .5) + V((rnd(-.1, .1) * h, rnd(-.1, .1) * h, 0)), t], [c * .24, c * .16, c * .18], stem, min(sides, 8), 1)
    lathe(g, t, [(c * .2, -c * .05), (c * .96, -c * .16), (c, -c * .06), (c * .86, c * .16), (c * .5, c * .36), (0, c * .42)], cap, sides, 1, 1)
def mushrooms(cap, n, lo, hi, spread, wide=.55, stem='mushroom_stem'):
    g = Geo()
    for i in range(n): a, r = rnd(0, 6.28), rnd(.02, spread); h = rnd(lo, hi); shroom(g, (math.cos(a) * r, math.sin(a) * r, 0), h, h * wide * rnd(.7, 1.2), cap, stem, .05, 12 if hi > 1 else 7)
    return g
def bracket_stump():
    g = stump(); 
    for i in range(9): a = rnd(0, 3.6); z = rnd(.15, 1.0); r = rnd(.14, .3); p = V((math.cos(a) * .44, math.sin(a) * .44, z)); lathe(g, p, [(0, -.05), (r, -.01), (r * .9, .05), (0, .08)], 'mushroom_shelf', 9, 1, 1)
    return g

# ------------------------------------------------------------------ litter
def stump():
    g = Geo(); g.tube([V((0, 0, -.3)), V((0, 0, .2)), V((.02, 0, .8)), V((.04, 0, 1.0))], [.68, .48, .44, .43], 'bark_moss', 11, .3, True, 2); roots(g, .46, 6, 'bark_moss', (1.6, 3), 1.0)
    for i in range(7): a = i * .9; g.box((math.cos(a) * .36, math.sin(a) * .36, 1.08), (.12, .1, rnd(.2, .5)), 'planks_dark', rz(a), 1, None, .3)
    return g
def fallen_tree():
    """A whole uprooted trunk with its root plate standing up."""
    g = Geo(); P = [V((-1, 0, .7)), V((1.5, .1, .66)), V((4.5, -.15, .6)), V((7.5, .2, .52)), V((10.5, -.1, .42))]; g.tube(P, [.72, .62, .55, .46, .3], 'bark_moss', 12, .3, True, 2)
    for i in range(17):
        a = i * 2.4; d = V((rnd(-.35, .1), math.cos(a), math.sin(a))); l = rnd(1.0, 2.1); g.tube([V((-.9, 0, .7)), V((-1.1, 0, .7)) + d * l * .5, V((-1.25, 0, .7)) + d * l + V((0, rnd(-.3, .3), rnd(-.3, .3)))], [.26, .15, .03], 'bark_dead', 6, .3)
    put(g, rock(5, (.45, 1.25, 1.2), 6, 2, 'mud_clod'), (-1.05, 0, .75))
    for i in range(6): x = rnd(4, 10); a = rnd(.2, 2.9); q = V((x, 0, .55)); g.tube([q, q + V((.5, math.cos(a), math.sin(a))) * rnd(.7, 1.6), q + V((1.2, math.cos(a) * 1.6, math.sin(a) * 1.5)) * rnd(.8, 1.4)], [.13, .08, .02], 'bark_dead', 5, .3)
    for i in range(9): g.card(V((rnd(0, 9), rnd(-.4, .4), .95)), V((rnd(-1, 1), rnd(-1, 1), .8)), Z, .7, .3, 'leaf_fern', .6, 2)
    return g
def mossy_log():
    g = Geo(); g.tube([V((-2.8, 0, .3)), V((-1, .08, .34)), V((1, -.06, .3)), V((2.9, .04, .2))], [.42, .4, .36, .27], 'bark_moss', 11, .3, True, 2)
    for i in range(3): x = rnd(-2, 2); a = rnd(.3, 2.8); g.tube([V((x, 0, .35)), V((x + .3, math.cos(a) * .9, .35 + math.sin(a) * .9))], [.08, .02], 'bark_dead', 5)
    for i in range(7): shroom(g, (rnd(-2.4, 2.4), rnd(-.25, .25), .6), rnd(.06, .14), rnd(.05, .1), 'mushroom_pale', 'mushroom_stem')
    return g
def branches(n=5):
    g = Geo()
    for i in range(n):
        a = rnd(0, 6.28); c = V((rnd(-.9, .9), rnd(-.9, .9), .05)); d = V((math.cos(a), math.sin(a), rnd(-.02, .08))); L = rnd(.8, 2.2); q = [c, c + d * L * .5 + V((0, rnd(-.1, .1), .05)), c + d * L]; g.tube(q, [.055, .04, .012], 'bark_dead', 5, .5)
        for k in range(3): p = q[0].lerp(q[2], rnd(.3, .9)); e = (d + V((rnd(-1, 1), rnd(-1, 1), rnd(0, .4)))).normalized(); g.tube([p, p + e * L * .28], [.025, .006], 'bark_dead', 4, .5)
    return g
def surface_roots():
    g = Geo()
    for i in range(6):
        a = i * 1.05 + rnd(-.3, .3); d = V((math.cos(a), math.sin(a), 0)); s = d.cross(Z); L = rnd(2.4, 4.2); P = []
        for k in range(7): t = k / 6; P.append(d * L * t + s * math.sin(t * 5 + i) * .35 + Z * (math.sin(t * pi * 2.2 + i) * .16 + .02 - t * .2))
        g.tube(P, [.2 * (1 - .75 * k / 6) for k in range(7)], 'bark_moss', 7, .3)
    return g
def pebbles():
    g = Geo()
    for i in range(16): s = rnd(.05, .2) * (1.6 if i < 3 else 1); a, r = rnd(0, 6.28), rnd(0, 1.5) ** .8; put(g, rock(random.randint(1, 999) if False else 60 + i, (s, s * .8, s * .55), 7, 1), (math.cos(a) * r, math.sin(a) * r, s * .15), rz(a))
    return g
def boulder():
    g = rock(71, (2.1, 1.7, 1.5), 18, 3); put(g, rock(72, (1.0, .9, .7), 14, 2), (2.2, .6, -.25)); put(g, rock(73, (.6, .5, .4), 10, 2), (-1.7, 1.3, -.3)); return g
def slabs():
    """Tilted layered outcrop."""
    g = Geo(); z = -.4; R = Matrix.Rotation(.22, 3, 'Y') @ Matrix.Rotation(-.12, 3, 'X')
    for i in range(6): s = 2.6 - i * .28 + rnd(-.3, .3); h = rnd(.35, .7); r = rock(80 + i, (s, s * .72, h * .8), 9, 2); put(g, r, R @ V((rnd(-.4, .4) + i * .12, rnd(-.3, .3), z + h * .5)), R @ rz(rnd(-.5, .5))); z += h * .82
    return g
def cliff_block():
    """Big outcrop with vertical joints for mountains and shores."""
    g = Geo()
    for i in range(9): a = i * 2.4; r = 1.9 * math.sqrt(i / 9) * 1.5; h = rnd(4.5, 8.5) * (1 - r / 7); q = rock(90 + i, (rnd(1.2, 1.9), rnd(1.1, 1.7), h * .62), 14, 3); put(g, q, (math.cos(a) * r, math.sin(a) * r, h * .30 - .8), rz(a) @ Matrix.Rotation(rnd(-.08, .08), 3, 'X'))
    return g
def hoodoo():
    g = Geo(); z = -.6; r = 1.5
    for i in range(7): h = rnd(.9, 1.5); w = r * (1 - .1 * i) * rnd(.72, 1.1) * (1.55 if i == 6 else 1); put(g, rock(110 + i, (w, w * rnd(.85, 1.1), h * .72), 9, 2, 'rock_red'), (rnd(-.12, .12) * i, rnd(-.1, .1) * i, z + h * .5), rz(rnd(0, 6))); z += h
    return g
def rock_arch():
    g = Geo(); n = 11
    for i in range(n): a = pi * i / (n - 1); s = 1.25 + .9 * abs(math.cos(a)) + rnd(-.15, .2); put(g, rock(130 + i, (s, s * 1.15, s * 1.0), 10, 2, 'rock_red'), (math.cos(a) * 6.2, rnd(-.3, .3), math.sin(a) * 6.4 - .5), Matrix.Rotation(-a, 3, 'Y'))
    return g
def ice_spikes():
    g = Geo()
    for i in range(9): a = rnd(0, 6.28); r = rnd(0, 1.1); h = rnd(.9, 3.2) * (1.3 - r * .6); d = V((math.cos(a) * r, math.sin(a) * r, 0)); t = d * 1.5 + Z * h; g.tube([d - Z * .4, d.lerp(t, .5), t], [h * .15 + .06, h * .1 + .03, .01], 'ice_block', 6, .4)
    return g
def snow_rock():
    g = rock(74, (1.5, 1.2, 1.0), 16, 3, 'rock_snow'); put(g, rock(75, (.7, .6, .45), 10, 2, 'rock_snow'), (1.4, .7, -.2)); return g
def driftwood():
    g = Geo(); g.tube([V((-1.9, 0, .1)), V((-.6, .25, .22)), V((.7, .1, .16)), V((2.0, -.3, .34))], [.17, .2, .15, .05], 'driftwood', 8, .4, True)
    for i in range(5): x = rnd(-1.2, 1.6); g.tube([V((x, .1, .2)), V((x + rnd(-.3, .5), rnd(-.9, .9), rnd(.2, .9)))], [.07, .015], 'driftwood', 5, .4)
    return g
def tracks(mat):   # a strip of foot prints that bends a little with the ground
    g = Geo()
    for i in range(8): y0, y1 = -2 + i * .5, -1.5 + i * .5; g.add([(-.5, y0, 0), (.5, y0, 0), (.5, y1, 0), (-.5, y1, 0)], [(0, 1, 2, 3)], [[(0, i / 8), (1, i / 8), (1, (i + 1) / 8), (0, (i + 1) / 8)]], mat, True)
    return g
def shells():
    g = Geo()
    for i in range(12): a, r = rnd(0, 6.28), rnd(0, 1.1); s = rnd(.04, .09); lathe(g, (math.cos(a) * r, math.sin(a) * r, 0), [(s, 0), (s * .8, s * .4), (0, s * .6)], 'bone', 7, 1, 1)
    for i in range(6): a, r = rnd(0, 6.28), rnd(0, 1.0); g.card(V((math.cos(a) * r, math.sin(a) * r, .02)), V((rnd(-1, 1), rnd(-1, 1), .06)), Z, rnd(.5, .9), .35, 'leaf_vine', .05, 1)
    return g
def bones():
    g = Geo(); g.tube([V((-.7, 0, .12)), V((0, .05, .2)), V((.75, 0, .1))], [.05, .06, .04], 'bone', 6, .8)
    for i in range(6):
        for s in (-1, 1): x = -.5 + i * .2; g.tube([V((x, 0, .17)), V((x + .04, s * .28, .34 - .02 * i)), V((x + .08, s * .36, .02))], [.022, .02, .008], 'bone', 5, .8)
    put(g, rock(5, (.2, .13, .13), 5, 2, 'bone'), (1.0, .08, .12)); g.box((1.18, .08, .08), (.18, .12, .06), 'bone', None, 1, None, .7); return g

TREES = {'birch_a': lambda: birch(15), 'birch_b': lambda: birch(11, True), 'maple_a': lambda: crown_tree(15, .36, 'bark_oak', 'leaf_rust', .34, 11, .36, 2.5, 5, .7, (.02, .03), .5, 5), 'willow_a': willow, 'pine_snow_a': lambda: snow_pine(16, 3.9, 14), 'pine_snow_b': lambda: snow_pine(10, 2.9, 11), 'thorn_a': thorn_tree, 'scrub_a': scrub_tree, 'ancient_c': giant,
    'beech_a': lambda: crown_tree(19, .5, 'bark_oak', 'leaf_broad', .30, 13, .34, 2.6, 6, .75, (.03, 0), .6, 7), 'sapling_a': lambda: sapling('leaf_birch', 'bark_birch'), 'sapling_pine': pine_sapling}
PLANTS = {'bush_berry': lambda: bush(1.35, 'leaf_bramble', 13, .1), 'bush_scrub': lambda: bush(1.1, 'leaf_scrub', 10), 'bush_thorn': lambda: bush(1.4, 'leaf_thorn', 11, .1), 'bush_rust': lambda: bush(1.3, 'leaf_rust', 11), 'fern_b': big_fern, 'ivy_a': lambda: flat_plant('leaf_vine', 1.0, 6), 'toxic_a': lambda: flat_plant('leaf_toxic', .8, 5),
    'heather_a': lambda: tuft('leaf_heather', .62), 'daisy_a': lambda: tuft('leaf_daisy', .62), 'foxglove_a': lambda: tuft('leaf_foxglove', 1.15), 'poppy_a': lambda: tuft('leaf_poppy', .66), 'tallgrass_a': lambda: tuft('leaf_tallgrass', 1.25, 3, .9), 'lily_a': lily, 'succulent_a': succulent,
    'mushroom_b': lambda: mushrooms('mushroom_pale', 9, .12, .3, .45), 'mushroom_red': lambda: mushrooms('mushroom_red', 5, .12, .34, .4, .7), 'mushroom_giant': lambda: mushrooms('mushroom_giant', 3, 1.3, 2.9, 1.0, .42), 'mushroom_glow': lambda: mushrooms('mushroom_glow', 8, .1, .3, .5, .5, 'mushroom_glow')}
LITTER = {'tracks_paw': lambda: tracks('tracks_paw'), 'tracks_hoof': lambda: tracks('tracks_hoof'), 'tracks_claw': lambda: tracks('tracks_claw'), 'stump_b': stump, 'stump_shelf': bracket_stump, 'fallen_tree': fallen_tree, 'log_b': mossy_log, 'branches_a': branches, 'branches_b': lambda: branches(8), 'roots_a': surface_roots, 'pebbles_a': pebbles, 'boulder_a': boulder, 'slabs_a': slabs, 'crag_b': cliff_block, 'hoodoo_a': hoodoo, 'arch_rock': rock_arch, 'ice_a': ice_spikes, 'rock_snow_a': snow_rock, 'driftwood_a': driftwood, 'shells_a': shells, 'bones_a': bones}
run(TREES, 'nature', 'trees'); run(PLANTS, 'nature', 'plants'); run(LITTER, 'nature', 'litter')
