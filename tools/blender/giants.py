"""The giants and other large beasts of Phase 5, one file per species, with skeleton, body, animations, a light "Far" body and an editable .blend.
  blender -b --factory-startup -P tools/blender/giants.py -- assets/models/creatures [species ...]
Giants are modelled at 1 to 4 units and drawn SpeciesDef.model_scale times larger, so clip names carry model speed (walk_50 = 0.5 units/s).
Set BLEND=<folder> to keep the .blend sources. Toolkit: organic.py (volumes, rigs, fur) and beings.py (four-legged rig, paint).
"""
import sys, os, copy; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
if len(sys.argv[sys.argv.index('--') + 1:]) < 2: sys.argv.append('all')
from beings import *
ONLY = [a for a in ARGS[1:] if a != 'all']
KEY = lambda *k: (lambda u: curve(list(k), u))
RND = np.random.default_rng(5)

def far(b, tris=1500, mat=None):
    """The same body without fur and with a tenth of the triangles, for the distance."""
    f = copy.copy(b); f.tris = tris; f.h = b.h * 1.7; f.cardsets = []; f.mat = mat or b.mat; return f

def finish(rig, name, near, distant):
    assemble(rig, 'Body', near); assemble(rig, 'Far', distant); d = os.environ.get('BLEND')
    export(f'{OUT}/{name}.glb')
    if d: os.makedirs(d, exist_ok=True); bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(f'{d}/{name}.blend'), compress=True)

def mottled(a, b, up=None, f=2.2, zb=0., rules=(), n=.3):
    """Two hide colours in patches, `up` grows on everything that faces the sky."""
    def fn(v, N, c):
        c = mix(np.array(a), np.array(b), ss(.38, .62, fbm(v, f, 3)))
        for m, col in rules: c = mix(c, np.array(col), np.clip(m(v, N), 0, 1))
        if up is not None: c = mix(c, np.array(up), ss(.15, .75, N[:, 2] + .5 * (fbm(v, f * 2.5, 8) - .5)) * ss(zb - .1, zb + .15, v[:, 2]) * .92)
        return c * (1 - n + 2 * n * fbm(v, f * 6, 5))[:, None]
    return fn

def slow_clips(q, H, sit, walk, run, attack, feed, sleep_neck=(.9, .5), lie=.0, breath=.012, durs=None):
    """All clips of a four-legged giant. H body motion, sit: how far the body sinks when it sleeps, attack: function(P, u), feed: dict of a head-down (or head-up) pose."""
    B = lambda n, l, f: bake(q.r, n, l, f); T = lambda g: g['S'] / (g['d'] * g['v']); D = dict(idle=9., graze=11., alert=8., attack=3.4, roar=5.5, hurt=1.8, die=5.2); D.update(durs or {})
    B('idle', D['idle'], lambda P, u: (q.body(P, dz=breath * H * s2(u, 2), sag=.012 * s2(u, 2), dx=.02 * H * s2(u), neck=.05 * s2(u, 1, .3), head=.05 * s2(u, 2, .2), hyaw=.22 * s2(u), nyaw=.2 * s2(u, 1, .08), tail=.04 * s2(u, 2), tyaw=.22 * s2(u, 1, .3)), q.plant(P)))
    B('graze', D['graze'], lambda P, u: (lambda k: (q.body(P, dz=feed.get('dz', 0) * k, pitch=feed.get('pitch', 0) * k, neck=feed['neck'] * k, head=feed['head'] * k + .06 * s2(u, 7) * k, nyaw=.3 * s2(u, 1, .1), jaw=.13 * k * (1 + s2(u, 8)), tyaw=.15 * s2(u)), q.plant(P, fl=dict(y=-.1 * H * k), fr=dict(y=.05 * H * k))))(float(ss(0, .22, u) * ss(1, .8, u))))
    turn = KEY((0, dict(a=0.)), (.25, dict(a=1.)), (.45, dict(a=1.)), (.7, dict(a=-.8)), (.88, dict(a=-.8)), (1, dict(a=0.)))
    B('alert', D['alert'], lambda P, u: (q.body(P, dz=.02 * H, neck=-.16, head=.06, hyaw=.3 * turn(u)['a'], nyaw=.28 * turn(u)['a'], tail=-.08), q.plant(P)))
    wb = lambda g, k: (lambda u: dict(dz=-.03 * H * k + .022 * H * k * math.cos(4 * pi * u + 1.), dx=.04 * H * s2(u, 1, .1), roll=.03 * s2(u, 1, .1), bend=.05 * s2(u, 1, .2), pitch=.015 * s2(u, 2, .1), neck=g.get('neck', .0) + .07 * math.cos(4 * pi * u + .8), head=g.get('head', 0.) - .05 * math.cos(4 * pi * u + .3), nyaw=.06 * s2(u, 1, .3), tyaw=.2 * s2(u, 1, .2), tail=g.get('tail', 0), jaw=g.get('jaw', 0)))
    for n, g, k in (('walk', walk, 1.), ('run', run, 1.6)): B('%s_%d' % (n, round(g['v'] * 100)), T(g), lambda P, u, g=g, k=k: q.gait(P, u, g.get('ph', (0, .77, .5, .27)), g['S'], g['d'], g['lift'], g.get('can', (.16, .5)), .45, wb(g, k)))
    B('attack', D['attack'], attack)
    B('roar', D['roar'], lambda P, u: (lambda k: (q.body(P, neck=-.24 * k + .02 * s2(u, 14) * k, head=-.3 * k, jaw=.62 * k + .05 * s2(u, 11) * k, pitch=-.05 * k, dz=.02 * H * k, nyaw=.18 * s2(u, 1.5) * k, tail=-.15 * k), q.plant(P)))(bump(0, .22, .78, 1, u)))
    B('hurt', D['hurt'], lambda P, u: (lambda k: (q.body(P, dy=.06 * H * k, dz=-.07 * H * k, bend=.12 * k, neck=-.18 * k, hyaw=.4 * k, jaw=.4 * k), q.plant(P)))(math.sin(pi * u) ** .7))
    def doze(P, u, k=1.):
        r = float(ss(0, 1, k)); q.body(P, dz=-sit * r + breath * H * 1.6 * s2(u) * r, neck=sleep_neck[0] * r, head=sleep_neck[1] * r, nyaw=.5 * r, hyaw=.2 * r, tyaw=.5 * r, tail=.1 * r, roll=lie * r)
        q.plant(P, f=dict(y=-.25 * H * r, toe=.0, can=.55 * r, x=.10 * H * r), h=dict(y=-.18 * H * r, can=.8 * r, x=.08 * H * r))
    B('sleep', 8., lambda P, u: doze(P, u)); B('wake', 6., lambda P, u: doze(P, 0, 1 - u))
    def die(P, u):
        k = KEY((0, dict(a=0., r=0., n=0.)), (.3, dict(a=.35, n=-.5)), (.62, dict(a=1., r=.35, n=.3)), (.72, dict(a=.97)), (1, dict(a=1., r=1., n=1.)))(u); a, r = k['a'], k['r']
        q.body(P, dz=-sit * 1.05 * a, roll=.34 * r, neck=sleep_neck[0] * max(k['n'], -.4), head=sleep_neck[1] * max(k['n'], 0) + .15 * r, hroll=.4 * r, nyaw=.35 * r, jaw=.35 * a, tail=.15 * a); q.plant(P, f=dict(y=-.3 * H * a, can=.55 * a, x=.18 * H * a), h=dict(y=-.1 * H * a, can=.8 * a, x=.14 * H * a))
    B('die', D['die'], die); return B

def feet_blocks(h, q, n, w, r, col, fwd=.05, z=None, spread=.5):
    """Broad nails round the edge of a foot."""
    for J, b in ((q.front, 'fd.L'), (q.hind, 'hd.L')):
        t = V(J[4])
        for i in range(n): a = (i / (n - 1) - .5) * 2 * spread; h.ball(b, t + V((math.sin(a) * w, -math.cos(a) * w * .8 + fwd, r * .55)), (r * .95, r * .8, r * 1.1), col, seg=8)

# ------------------------------------------------------------------ Elderhorn: the walking grove
def elderhorn():
    """Peaceful browser of the old forests. Stands over the crowns, carries moss, shrubs and fungi on its back."""
    q = Quad([(0, .78, 1.60), (0, .28, 1.72), (0, -.30, 1.84), (0, -.72, 1.94), (0, -1.02, 2.26), (0, -1.20, 2.60), (0, -1.78, 2.40)], [(.27, -.52, 1.56), (.30, -.40, 1.05), (.27, -.49, .52), (.27, -.47, .13), (.27, -.60, .02)], [(.24, .72, 1.46), (.30, .52, 1.02), (.27, .76, .56), (.27, .73, .13), (.27, .62, .02)], [(0, 1.12, 1.62), (0, 1.26, 1.38), (0, 1.28, 1.08)], ((0, -1.27, 2.46), (0, -1.68, 2.27)), half=.5)
    b = Body(q.r, 'giant_hide', .036, 9500, .17)
    for bn, p, r in (('hips', (0, .72, 1.50), (.35, .44, .36)), ('spine', (0, .20, 1.54), (.43, .58, .43)), ('chest', (0, -.38, 1.64), (.40, .46, .46)), ('chest', (0, -.42, 1.98), (.20, .42, .20)), ('chest', (0, -.66, 1.66), (.25, .26, .34))): b.ball(bn, p, r)
    b.path(['neck1', 'neck2'], [(0, -.62, 1.86), (0, -.98, 2.22), (0, -1.18, 2.55)], [.27, .17, .13], sq=(.85, 1, 1)); b.ball('head', (0, -1.24, 2.60), (.13, .17, .13), k=.07).cone('head', (0, -1.30, 2.57), (0, -1.66, 2.42), .105, .085, k=.07).ball('head', (0, -1.73, 2.38), (.10, .10, .10), k=.06).ball('head', (0, -1.79, 2.31), (.075, .05, .075), k=.04).cone('jaw', (0, -1.28, 2.47), (0, -1.64, 2.29), .07, .05, k=.03)
    b.cone('head', (.10, -1.16, 2.62), (.30, -1.08, 2.55), .05, .015, sq=(1, .45, 1), k=.02).ball('neck2', (0, -1.13, 2.24), (.05, .10, .18), k=.08)
    q.legs(b, [.21, .125, .080, .072, .11], [.25, .14, .080, .072, .11], fm=[(0, .35, (.14, .19, .28), (0, .03, 0)), (1, .12, (.10, .12, .15), (0, 0, 0))], hm=[(0, .4, (.17, .26, .30), (0, .04, 0)), (1, .12, (.10, .13, .15), (0, 0, 0))], k=.11)
    for J, n in ((q.front, 'fd.L'), (q.hind, 'hd.L')): b.ball(n, V(J[4]) + V((0, .06, .07)), (.15, .17, .09), k=.06)
    b.path(['tail1', 'tail2'], [(0, 1.05, 1.62), (0, 1.24, 1.38), (0, 1.27, 1.12)], [.09, .06, .03]); b.disp = lambda P: .022 * (fbm(P, 5, 2) - .5) + .014 * (1 - 2 * np.abs(fbm(P * np.array([1, 1, .35]), 9, 4, 2) - .5))
    b.paint = mottled((.070, .050, .032), (.036, .028, .020), (.034, .047, .016), zb=1.35, rules=((lambda v, N: .85 * ss(.55, .12, v[:, 2]), (.024, .019, .014)), (lambda v, N: .8 * ss(-1.45, -1.7, v[:, 1]), (.13, .10, .07)), (lambda v, N: .6 * ss(.0, -.7, N[:, 2]) * ss(1.0, 1.3, v[:, 2]), (.12, .095, .065))))
    b.fur(3600, lambda p: .10 + (.13 if p[2] > 1.05 and p[2] < 1.75 and p[1] > -1. else 0) + (.12 if p[1] < -.55 and p[2] > 1.7 and p[1] > -1.2 else 0), .22, lambda p, n: (0, .12, -1), where=lambda p, n: ss(.95, 1.25, p[:, 2]) * ss(-1.32, -1.1, p[:, 1]) * (1 + 1.5 * (n[:, 2] < .1)), lift=.10, bend=.08, mat='giant_card', tint=1.25)
    g = Body(q.r, 'giant_hide', .034, 2600, .05, (.030, .046, .014)); g.disp = lambda P: .03 * (fbm(P, 9, 6) - .4)
    for bn, y0, y1, z, n in (('hips', .45, 1.0, 1.83, 6), ('spine', -.1, .45, 1.93, 8), ('chest', -.75, -.1, 2.12, 8)):
        for i in range(n): x = RND.uniform(-.26, .26); y = RND.uniform(y0, y1); r = RND.uniform(.06, .14); g.ball(bn, (x, y, z - .9 * x * x - .12 * abs(y - (y0 + y1) / 2)), (r * 1.3, r * 1.3, r * .8), mirror=False)
    g.fur(1500, lambda p: .13 + .12 * vnoise(np.array([p]), 6, 3)[0], .42, lambda p, n: (0, .1, 1), where=lambda p, n: ss(-.1, .4, n[:, 2]) + .02, lift=.75, bend=.5, mat='giant_card', seed=9, tint=1.15)
    h = Hard('giant_horn'); feet_blocks(h, q, 4, .135, .055, (.03, .025, .02), .06, spread=.95); C, Tp = (.085, .062, .040), (.30, .25, .17)
    m = [(.07, -1.20, 2.70), (.20, -1.12, 2.86), (.42, -1.02, 2.98), (.66, -1.02, 3.12), (.84, -1.12, 3.30), (.92, -1.26, 3.50)]; h.tube('head', m, [.062, .055, .047, .038, .026, .006], C, Tp, 8, ridges=.12)
    for i, d, l in ((1, (.02, -.30, .16), 1), (2, (.04, -.30, .26), 1), (2, (.10, .26, .20), 1), (3, (.05, -.26, .32), 1), (3, (.14, .20, .24), 1.1), (4, (.18, .06, .20), .9), (1, (-.02, .16, .30), .9)):
        p = V(m[i]); e = V(d) * l; h.tube('head', [p, p + e * .5 + V((0, 0, .02)), p + e, p + e * 1.25 + V((0, 0, .10))], [.036, .029, .020, .004], C, Tp, 6); w = p + e; h.tube('head', [w, w + V((.03, -.09, .06)), w + V((.02, -.13, .16))], [.016, .012, .002], C, Tp, 5)
    drape = Body(q.r, 'giant_hide', .03, 500, .02, (.036, .050, .018)); [drape.ball('head', V(m[i]) + V((0, 0, -.02)), (.07, .06, .03)) for i in (1, 2, 3)]
    drape.fur(260, .34, .16, lambda p, n: (0, 0, -1), where=lambda p, n: ss(.2, -.4, n[:, 2]) + .1, lift=.03, bend=.03, mat='giant_card', seed=3, tint=1.1)
    k = Hard('giant_horn')
    for bn, x, y, z, r in (('spine', .40, .12, 1.72, .10), ('chest', .37, -.32, 1.86, .12), ('hips', .32, .70, 1.72, .09), ('spine', .42, .34, 1.60, .07)): k.ball(bn, (x, y, z), (r, r, r * .28), (.20, .11, .045), rot=(0, .25, 0), seg=10)
    ey = eyes('head', (.112, -1.33, 2.62), .026, (.05, .03, .012), 'being_eye')
    def stomp(P, u):
        k = KEY((0, dict(a=0., f=0.)), (.42, dict(a=1., f=0.)), (.52, dict(a=1., f=0.)), (.60, dict(a=0., f=1.)), (.75, dict(a=0., f=.8)), (1, dict(a=0., f=0.)))(u); a, f = k['a'], k['f']
        q.body(P, dy=.10 * a - .12 * f, dz=.05 * a - .09 * f, pitch=-.17 * a + .05 * f, neck=.12 * a + .25 * f, head=.25 * a, roll=.05 * a, jaw=.25 * a); q.plant(P, fr=dict(y=-.30 * max(a, f), z=.62 * a, can=-.35 * a), h=dict(toe=0))
    slow_clips(q, 1., 1.02, dict(S=1.05, d=.67, v=.46, lift=.20), dict(S=1.25, d=.56, v=.80, lift=.26, neck=.10), stomp, dict(neck=-.34, head=-.42, pitch=-.03), (1.35, .15))
    finish(q.r, 'elderhorn', [b, g, h, drape, k, ey], [far(b), far(g, 300), h])

# ------------------------------------------------------------------ Fenstrider: stilts in the mist
def fenstrider():
    """Wades through the deep fen on legs that fold high above its body and picks prey out of the water."""
    q = Quad([(0, .42, 1.42), (0, .16, 1.52), (0, -.14, 1.56), (0, -.38, 1.50), (0, -.72, 1.56), (0, -1.02, 1.30), (0, -1.92, .92)], [(.17, -.24, 1.46), (.60, -.44, 2.12), (.66, -.66, 1.02), (.67, -.64, .12), (.67, -.80, .015)], [(.16, .34, 1.36), (.58, .62, 2.02), (.64, .86, .98), (.65, .84, .12), (.65, .70, .015)], [(0, .62, 1.38), (0, .84, 1.20), (0, 1.02, .96), (0, 1.12, .66)], ((0, -1.06, 1.23), (0, -1.86, .86)), half=.4, pole_f=(.75, 0, 1.), pole_h=(.75, 0, 1.))
    b = Body(q.r, 'giant_slick', .026, 9000, .10)
    for bn, p, r in (('hips', (0, .38, 1.38), (.20, .30, .19)), ('spine', (0, .10, 1.42), (.24, .34, .23)), ('chest', (0, -.18, 1.44), (.22, .26, .24)), ('spine', (0, .12, 1.22), (.17, .30, .16))): b.ball(bn, p, r)
    b.path(['neck1', 'neck2'], [(0, -.30, 1.48), (0, -.52, 1.60), (0, -.76, 1.55), (0, -1.0, 1.32)], [.15, .095, .08, .08], k=.06); b.ball('head', (0, -1.06, 1.30), (.105, .15, .10), k=.05).cone('head', (0, -1.14, 1.27), (0, -1.90, .94), .075, .018, sq=(1, 1, .75), k=.04).cone('jaw', (0, -1.12, 1.20), (0, -1.84, .885), .055, .014, sq=(1, 1, .7), k=.02).ball('jaw', (0, -1.16, 1.12), (.06, .22, .11), rot=(.42, 0, 0), k=.06)
    for i in range(6): y = -.24 + i * .11; b.path('chest' if y < -.05 else 'spine', [(.03, y, 1.66 - .02 * i), (.20, y + .02, 1.55 - .02 * i), (.245, y + .05, 1.38 - .02 * i), (.13, y + .06, 1.20 - .01 * i)], [.018, .024, .022, .012], k=.03)
    for i in range(10): y = -.42 + i * .115; b.ball('neck1' if y < -.3 else 'chest' if y < 0 else 'spine' if y < .3 else 'hips', (0, y, 1.69 - .32 * max(0, y - .1) - .22 * max(0, -.2 - y)), (.018, .05, .055), k=.03)
    q.legs(b, [.085, .058, .034, .030, .036], [.095, .060, .034, .030, .036], fm=[(0, .25, (.07, .08, .12), (0, 0, 0)), (1, .12, (.05, .055, .12), (0, 0, 0))], hm=[(0, .25, (.075, .09, .13), (0, 0, 0)), (1, .12, (.052, .055, .12), (0, 0, 0))], k=.05)
    for n, J in (('fd.L', q.front), ('hd.L', q.hind)):
        for a, l in ((-.55, .20), (0, .25), (.55, .20), (pi, .14)): t = V(J[3]); e = V((t.x + math.sin(a) * l, t.y - math.cos(a) * l, .018)); b.cone(n, t + V((0, 0, -.03)), e, .026, .012, k=.03)
    b.path(['tail1', 'tail2', 'tail3'], [(0, .60, 1.38), (0, .84, 1.20), (0, 1.02, .96), (0, 1.12, .68)], [.10, .06, .035, .012]); b.disp = lambda P: .008 * (fbm(P, 12, 2) - .5)
    b.paint = mottled((.050, .058, .048), (.024, .030, .027), (.045, .060, .022), f=3., zb=1.4, rules=((lambda v, N: .75 * ss(.1, -.6, N[:, 2]) * ss(1.0, 1.2, v[:, 2]), (.15, .13, .095)), (lambda v, N: ss(-1.2, -1.45, v[:, 1]), (.17, .14, .085)), (lambda v, N: .8 * ss(.75, .2, v[:, 2]) * (v[:, 1] > -.95), (.016, .02, .016)), (lambda v, N: .55 * ss(.62, .70, vnoise(v, 14, 2)), (.12, .11, .05))))
    b.fur(520, lambda p: .20 + .16 * (p[2] < 1.3), .16, lambda p, n: (0, .05, -1), where=lambda p, n: ss(-.1, -.5, n[:, 2]) * ss(1.0, 1.1, p[:, 2]) * (p[:, 1] > -.5) * (np.abs(p[:, 0]) < .3) + .8 * (p[:, 2] > 1.85), lift=.03, bend=.03, mat='giant_card', tint=1.5)
    h = Hard('giant_horn'); s = (.30, .24, .14)
    for i in range(9): t = i / 8; y = -1.24 - .60 * t; z = 1.185 - .27 * t; h.tube('head', [(.055 - .035 * t, y, z + .02), (.05 - .032 * t, y - .01, z - .055 + .02 * t)], [.008, .002], s, sides=4)
    e = Hard('being_eye'); [e.ball('head', p, r, (.30, .26, .10), seg=8) for p, r in (((.092, -1.10, 1.335), .022), ((.078, -1.17, 1.32), .014))]
    d = Hard('giant_horn'); d.tube('head', [(.05, -.99, 1.38), (.14, -.86, 1.52), (.18, -.66, 1.60), (.16, -.46, 1.62)], [.030, .024, .015, .003], (.10, .08, .05), (.28, .23, .15), 6, ridges=.1)
    def spear(P, u):
        k = KEY((0, dict(a=0., f=0., j=0.)), (.45, dict(a=1., f=0., j=.2)), (.54, dict(a=1., f=0.)), (.62, dict(a=0., f=1., j=.0)), (.72, dict(f=1.)), (1, dict(a=0., f=0., j=0.)))(u); a, f = k['a'], k['f']
        q.body(P, dy=.16 * a - .26 * f, dz=.10 * a - .28 * f, pitch=-.10 * a + .20 * f, neck=-.75 * a + .45 * f, head=.95 * a + .10 * f, jaw=k['j']); q.plant(P)
    ob = q.body
    def body(P, **kw): ob(P, **kw)
    q.body = body
    slow_clips(q, .8, .98, dict(S=1.10, d=.68, v=.52, lift=.34, can=(.10, .30), neck=-.08), dict(S=1.35, d=.58, v=.86, lift=.42, can=(.12, .38), neck=-.1), spear, dict(neck=.42, head=.42, dz=-.22, pitch=.06), (.25, .15), durs=dict(attack=3.0))
    finish(q.r, 'fenstrider', [b, h, e, d], [far(b, 1700), d])

# ------------------------------------------------------------------ Cragback: a hill that gets up
def cragback():
    """Walks on its knuckles, eats ore and lichen, sleeps for days and looks like an outcrop while it does."""
    q = Quad([(0, .72, 1.05), (0, .36, 1.38), (0, -.18, 1.72), (0, -.58, 1.74), (0, -.76, 1.68), (0, -.92, 1.62), (0, -1.38, 1.30)], [(.52, -.34, 1.62), (.80, -.22, 1.02), (.74, -.48, .44), (.74, -.50, .15), (.74, -.68, .04)], [(.32, .72, .95), (.43, .48, .60), (.38, .78, .30), (.38, .76, .10), (.38, .56, .03)], [(0, .98, .98), (0, 1.12, .82), (0, 1.18, .62)], ((0, -.96, 1.42), (0, -1.32, 1.12)), half=.6, pole_f=(.5, 1, 0))
    b = Body(q.r, 'giant_hide', .036, 9500, .16)
    for bn, p, r in (('hips', (0, .66, .98), (.38, .36, .34)), ('spine', (0, .28, 1.22), (.48, .48, .44)), ('chest', (0, -.24, 1.46), (.60, .46, .50)), ('chest', (.42, -.34, 1.60), (.26, .28, .28)), ('neck1', (0, -.62, 1.60), (.34, .28, .32))): b.ball(bn, p, r)
    b.ball('head', (0, -.96, 1.55), (.24, .26, .20), k=.08).ball('head', (0, -1.12, 1.62), (.23, .12, .075), k=.05).cone('head', (0, -1.05, 1.47), (0, -1.33, 1.34), .16, .13, sq=(1.1, 1, .8), k=.07).cone('jaw', (0, -.98, 1.32), (0, -1.34, 1.14), .17, .15, sq=(1.15, 1, .75), k=.05)
    q.legs(b, [.26, .20, .17, .16, .17], [.24, .17, .125, .12, .10], fm=[(0, .35, (.22, .24, .30), (0, .02, 0)), (1, .45, (.22, .23, .32), (0, .02, 0))], hm=[(0, .4, (.20, .26, .26), (0, 0, 0))], k=.12)
    b.ball('fd.L', (.74, -.60, .13), (.20, .19, .14), k=.06); [b.ball('fd.L', (.74 + (i - 1.5) * .10, -.77 + abs(i - 1.5) * .03, .09), (.058, .075, .085), k=.03) for i in range(4)]; b.ball('hd.L', (.38, .60, .07), (.14, .19, .08), k=.05); b.path(['tail1', 'tail2'], [(0, .94, .98), (0, 1.10, .82), (0, 1.17, .64)], [.14, .09, .04])
    b.disp = lambda P: .035 * (fbm(P, 4, 2) - .5) + .02 * (1 - 3 * np.abs(fbm(P, 8, 4, 2) - .5))
    b.paint = mottled((.088, .080, .070), (.042, .038, .034), (.075, .082, .038), zb=1.1, rules=((lambda v, N: .7 * ss(.62, .72, fbm(v, 5, 9)), (.17, .10, .035)), (lambda v, N: .7 * ss(.45, .1, v[:, 2]), (.028, .025, .022))))
    st = Body(q.r, 'giant_stone', .030, 5200, .012, (.10, .094, .086)); r2 = np.random.default_rng(12)
    st.disp = lambda P: .05 * (fbm(P, 6, 5) - .5) + .02 * (np.abs(fbm(P, 11, 7, 2) - .5) - .1)
    rows = [('hips', .80, 1.26, .36), ('hips', .58, 1.38, .42), ('spine', .32, 1.62, .48), ('spine', .06, 1.80, .55), ('chest', -.20, 1.94, .60), ('chest', -.44, 1.96, .54)]
    for bn, y, z, w in rows:
        for i in range(4): x = (i - 1.5) / 1.5 * w * .85; s = r2.uniform(.75, 1.25); st.ball(bn, (x + r2.normal(0, .02), y + r2.normal(0, .04), z - .62 * x * x / max(w, .1) + .02), (.15 * s, .10 * s, .22 * s), rot=(-.55 + r2.normal(0, .15), x * .9, r2.normal(0, .3)), mirror=False)
    [st.ball('fa.L', (.70, -.32, 1.52 - .2 * i), (.13, .15, .13), rot=(0, .6, .3 * i)) for i in range(2)]; st.ball('fb.L', (.93, -.28, .80), (.09, .13, .20), rot=(.2, .1, 0)); [st.ball('head', (.09 * i, -1.0 + .04 * abs(i), 1.75), (.055, .10, .07), mirror=False) for i in (-1.5, -.5, .5, 1.5)]
    st.paint = mottled((.115, .108, .098), (.052, .048, .045), (.060, .078, .026), f=3., zb=1.25, rules=((lambda v, N: .8 * ss(.60, .68, fbm(v, 7, 4)), (.22, .13, .05)),), n=.4)
    st.fur(520, lambda p: .10, .5, lambda p, n: (0, .1, 1), where=lambda p, n: ss(.5, .9, n[:, 2]) * ss(1.3, 1.5, p[:, 2]), lift=.7, bend=.5, mat='giant_card', seed=6, tint=1.2)
    h = Hard('giant_horn'); h.tube('jaw', [(.13, -1.28, 1.20), (.17, -1.40, 1.26), (.16, -1.42, 1.42), (.13, -1.36, 1.54)], [.055, .05, .036, .008], (.24, .20, .14), (.36, .31, .22), 7); teeth(h, [((.05 * i + .025, -1.39, 1.22), 1) for i in range(2)], .07, .024, 'jaw')
    e = Hard('being_eye').ball('head', (.115, -1.195, 1.565), .020, (.34, .16, .03), seg=8)
    def slam(P, u):
        k = KEY((0, dict(a=0., f=0.)), (.40, dict(a=1., f=0.)), (.54, dict(a=1., f=0.)), (.61, dict(a=0., f=1.)), (.78, dict(f=.9)), (1, dict(a=0., f=0.)))(u); a, f = k['a'], k['f']
        q.body(P, dy=.22 * a - .14 * f, dz=.10 * a - .14 * f, pitch=-.62 * a + .12 * f, neck=.25 * a + .1 * f, head=.25 * a, jaw=.5 * a); [q.foot(P, 'h', sd) for sd in (1, -1)]; [q.foot(P, 'f', sd, y=-.18 * a - .32 * f, z=1.35 * a, can=-1.0 * a, x=-.05 * a) for sd in (1, -1)]
    B = slow_clips(q, .9, .52, dict(S=.80, d=.68, v=.42, lift=.16, neck=.05), dict(S=1.05, d=.55, v=.90, lift=.22, neck=.1, ph=(0, .62, .45, .12)), slam, dict(neck=.55, head=.55, dz=-.10, pitch=.08), (.55, .35), durs=dict(attack=3.2))
    finish(q.r, 'cragback', [b, st, h, e], [far(b), far(st, 900), h])

# ------------------------------------------------------------------ Rimefang: hunter of the snowfields
def rimefang():
    """The only giant that hunts. Long, low and heavy in the shoulder, with ice in its coat and sabres in both jaws."""
    q = Quad([(0, .98, 1.12), (0, .35, 1.20), (0, -.34, 1.34), (0, -.80, 1.36), (0, -1.00, 1.38), (0, -1.18, 1.38), (0, -1.86, 1.16)], [(.26, -.58, 1.12), (.32, -.42, .76), (.28, -.55, .36), (.28, -.55, .12), (.28, -.72, .03)], [(.23, .90, 1.02), (.31, .64, .68), (.26, 1.0, .40), (.26, .97, .12), (.26, .80, .03)], [(0, 1.22, 1.12), (0, 1.55, 1.05), (0, 1.90, .92), (0, 2.22, .80), (0, 2.50, .74)], ((0, -1.22, 1.24), (0, -1.78, 1.02)), half=.5)
    b = Body(q.r, 'giant_fur', .034, 9500, .14)
    for bn, p, r in (('hips', (0, .84, 1.02), (.29, .38, .32)), ('spine', (0, .30, 1.04), (.30, .55, .32)), ('chest', (0, -.38, 1.12), (.37, .46, .42)), ('chest', (0, -.42, 1.46), (.18, .40, .20)), ('neck1', (0, -.82, 1.28), (.29, .30, .30))): b.ball(bn, p, r)
    b.cone('neck2', (0, -.88, 1.32), (0, -1.12, 1.36), .25, .20).ball('head', (0, -1.24, 1.38), (.19, .23, .165), k=.08).cone('head', (0, -1.34, 1.33), (0, -1.78, 1.20), .135, .085, sq=(1, 1, .85), k=.06).ball('head', (0, -1.83, 1.215), (.065, .045, .045), k=.03).cone('jaw', (0, -1.26, 1.20), (0, -1.74, 1.05), .11, .062, k=.03).ball('head', (.12, -1.28, 1.30), (.09, .13, .12), k=.07).ball('head', (.075, -1.42, 1.44), (.045, .08, .035), k=.04)
    b.cone('head', (.13, -1.12, 1.50), (.21, -1.02, 1.62), .06, .012, sq=(1, .5, 1), k=.03)
    q.legs(b, [.20, .135, .098, .092, .085], [.23, .15, .092, .088, .080], fm=[(0, .3, (.14, .19, .24), (0, 0, 0)), (1, .3, (.11, .13, .18), (0, .02, 0))], hm=[(0, .42, (.15, .26, .26), (0, .02, 0)), (1, .3, (.10, .13, .17), (0, .02, 0))], k=.10); toes(b, q, 4, .17, .052, .03)
    b.path(['tail1', 'tail2', 'tail3', 'tail4'], [(0, 1.18, 1.10), (0, 1.55, 1.05), (0, 1.90, .92), (0, 2.22, .82), (0, 2.46, .76)], [.12, .10, .09, .08, .03])
    b.paint = coat((.20, .205, .21), (.32, .31, .29), (.070, .078, .092), (.11, .11, .115), n=.32, f=2.6, rules=((lambda v, N: ss(-1.80, -1.84, v[:, 1]), (.02, .02, .025)), (lambda v, N: .75 * ss(-1.42, -1.66, v[:, 1]) * ss(1.24, 1.14, v[:, 2]), (.20, .055, .045)), (lambda v, N: .85 * np.exp(-((np.abs(v[:, 0]) - .10) / .05) ** 2) * ss(-1.2, -1.4, v[:, 1]) * ss(1.3, 1.4, v[:, 2]), (.05, .055, .065)), (lambda v, N: .55 * ss(.52, .6, np.abs(((v[:, 1] * 2.6 + fbm(v, 3, 2) * 1.2) % 1) - .5) * 2) * ss(.9, 1.15, v[:, 2]) * (v[:, 1] > -.6), (.075, .085, .10))), zb=.7, zt=1.35)
    b.fur(5200, lambda p: .13 + (.20 if -1.05 < p[1] < -.35 else 0) + (.17 if p[1] > 1.2 else 0) + (.10 if p[2] < .95 and p[2] > .5 else 0), .34, lambda p, n: (0, .75, -.8) if p[1] < 1.2 else (0, .8, -.5), where=lambda p, n: ss(.35, .55, p[:, 2]) * ss(-1.42, -1.15, p[:, 1]) * (1 + 1.2 * ((p[:, 1] < -.35) | (p[:, 1] > 1.2))) + .03, lift=.20, bend=.2, mat='giant_card')
    ice = Hard('giant_ice')
    for i in range(17):
        y = -.95 + i * .13; z = 1.60 - .34 * max(0, y + .35) ** .8 if y < 1.0 else 1.22; x = (.05, .13, .09)[i % 3] * (1 if i % 2 else -1); l = (.26, .17, .22)[i % 3] * (1.25 if y < 0 else .85); bn = 'neck1' if y < -.78 else 'chest' if y < -.05 else 'spine' if y < .55 else 'hips'
        ice.tube(bn, [(x, y, z - .05), (x * 1.4, y + .05, z + l * .5), (x * 1.8, y + .16, z + l)], [.052, .036, .002], (.42, .52, .60), (.72, .82, .90), 5, mirror=False)
    h = Hard('giant_horn'); claws(h, q, 4, .17, .12, .022, .10, (.06, .055, .05)); sab = (.50, .45, .36)
    h.tube('head', [(.085, -1.66, 1.19), (.105, -1.70, 1.06), (.10, -1.68, .92), (.09, -1.62, .80)], [.030, .028, .020, .002], sab, (.62, .58, .50), 7); h.tube('head', [(.10, -1.50, 1.20), (.13, -1.52, 1.10), (.13, -1.49, 1.02)], [.022, .018, .002], sab, sides=6); h.tube('jaw', [(.062, -1.72, 1.07), (.078, -1.78, 1.14), (.075, -1.78, 1.26)], [.024, .020, .002], sab, sides=6)
    teeth(h, [((.075 + .010 * i, -1.60 + .055 * i, 1.185 + .008 * i), -1) for i in range(5)], .05, .014); teeth(h, [((.055 + .010 * i, -1.62 + .06 * i, 1.10 + .02 * i), 1) for i in range(5)], .045, .013, 'jaw'); e = Hard('being_eye').ball('head', (.108, -1.46, 1.385), .021, (.42, .62, .70), seg=8)
    def lunge(P, u):
        k = KEY((0, dict(a=0., f=0., j=0.)), (.42, dict(a=1., f=0., j=.75)), (.52, dict(a=1., j=1.)), (.60, dict(a=0., f=1., j=.9)), (.65, dict(j=0.)), (.80, dict(f=.7)), (1, dict(a=0., f=0., j=0.)))(u); a, f = k['a'], k['f']
        q.body(P, dy=.26 * a - .50 * f, dz=-.16 * a - .10 * f, pitch=.08 * a + .06 * f, neck=-.20 * a + .35 * f, head=-.10 * a - .05 * f, jaw=.85 * k['j'], nyaw=.10 * a, tail=-.25 * a); q.plant(P, fl=dict(y=-.46 * f, z=.10 * math.sin(pi * min(f, 1))), fr=dict(y=-.34 * f), h=dict(toe=.3 * f))
    B = slow_clips(q, .8, .66, dict(S=.98, d=.63, v=.62, lift=.17, neck=.16), dict(S=1.70, d=.40, v=1.42, lift=.26, neck=.18, head=-.12, tail=-.1, ph=(0, .46, .80, .28), can=(.35, .9)), lunge, dict(neck=.62, head=.30, dz=-.12, pitch=.05), (.62, .30), durs=dict(attack=2.1, hurt=1.2, die=4., roar=4.5, idle=7.))
    B('stalk_38', .80 / (.68 * .38), lambda P, u: q.gait(P, u, (0, .77, .5, .27), .80, .68, .13, (.2, .5), .4, lambda u: dict(dz=-.22 + .01 * s2(u, 2), neck=.35, head=-.25, bend=.05 * s2(u, 1, .2), tail=.05, tyaw=.12 * s2(u))))
    finish(q.r, 'rimefang', [b, ice, h, e], [far(b, mat='giant_fur'), ice, h])

# ------------------------------------------------------------------ Thornhide: the large reptile
def thornhide():
    """Armoured grazer of the dry lands with a wall of quills and a club for a tail. Real size about 2.4 times the model."""
    q = Quad([(0, .55, .66), (0, .16, .78), (0, -.26, .74), (0, -.54, .62), (0, -.68, .56), (0, -.80, .52), (0, -1.20, .36)], [(.24, -.38, .58), (.38, -.28, .38), (.34, -.40, .18), (.34, -.40, .07), (.34, -.50, .02)], [(.24, .50, .56), (.36, .34, .36), (.32, .54, .20), (.32, .53, .07), (.32, .44, .02)], [(0, .78, .60), (0, 1.12, .48), (0, 1.46, .38), (0, 1.80, .32), (0, 2.08, .30)], ((0, -.84, .43), (0, -1.14, .28)), half=.36, pole_f=(.6, 1, .1))
    b = Body(q.r, 'being_hide', .020, 8500, .08); b.disp = lambda P: .012 * ss(.5, .7, vnoise(P, 13, 2)) + .010 * (fbm(P, 7, 1) - .5)
    for bn, p, r in (('hips', (0, .48, .56), (.27, .33, .25)), ('spine', (0, .10, .60), (.33, .38, .29)), ('chest', (0, -.30, .57), (.29, .30, .26)), ('neck1', (0, -.58, .54), (.19, .20, .18))): b.ball(bn, p, r)
    b.ball('head', (0, -.86, .50), (.15, .17, .115), k=.05).cone('head', (0, -.94, .47), (0, -1.16, .385), .10, .060, sq=(1, 1, .8), k=.04).cone('jaw', (0, -.86, .41), (0, -1.12, .315), .10, .052, sq=(1, 1, .7), k=.02).ball('head', (.095, -.96, .555), (.045, .08, .030), k=.03).ball('head', (0, -.72, .64), (.24, .055, .16), rot=(-.5, 0, 0), k=.05)
    q.legs(b, [.14, .095, .075, .070, .06], [.17, .11, .075, .070, .06], hm=[(0, .4, (.12, .19, .17), (0, 0, 0))], k=.06); toes(b, q, 4, .15, .036, .02); b.path(['tail1', 'tail2', 'tail3', 'tail4'], [(0, .74, .56), (0, 1.12, .46), (0, 1.46, .38), (0, 1.80, .32), (0, 2.02, .31)], [.20, .14, .095, .07, .07]); b.ball('tail4', (0, 2.06, .32), (.17, .17, .12), k=.05)
    b.paint = mottled((.150, .088, .042), (.070, .045, .028), (.050, .036, .026), f=3., zb=.55, rules=((lambda v, N: ss(.0, -.6, N[:, 2]) * ss(.15, .3, v[:, 2]), (.28, .20, .11)), (lambda v, N: .8 * np.exp(-((v[:, 1] + .72) / .06) ** 2) * ss(.55, .62, v[:, 2]), (.33, .10, .03))))
    h = Hard('being_horn'); C, Tp = (.09, .06, .04), (.46, .38, .24); r3 = np.random.default_rng(4)
    for j, (x0, l0) in enumerate(((.07, .34), (.19, .26), (.28, .17))):
        for i in range(9):
            y = -.42 + i * .135 + .05 * (j % 2); z = .60 + .29 * math.sqrt(max(.05, 1 - (x0 / .34) ** 2)) * (1 - 1.1 * max(0, y - .3) ** 1.5) - .08 * max(0, -.2 - y); l = l0 * (1 - .4 * abs(i - 4) / 4) * r3.uniform(.85, 1.15); bn = 'chest' if y < -.08 else 'spine' if y < .35 else 'hips'
            h.tube(bn, [(x0, y, z - .03), (x0 * 1.3 + .02, y + l * .25, z + l * .5), (x0 * 1.5 + .06 + .10 * j, y + l * .65, z + l * .9)], [.024, .017, .002], C, Tp, 5)
    for i in range(6): a = i / 5 * 1.4 - .1; h.tube('head', [(.21 * math.sin(a), -.72, .68 + .10 * math.cos(a)), (.31 * math.sin(a), -.68, .72 + .22 * math.cos(a))], [.026, .003], C, Tp, 5, mirror=a > .05)
    for a in (.5, 1.3, 2.2): h.tube('tail4', [(.13 * math.sin(a), 2.06 - .10 * math.cos(a), .34), (.30 * math.sin(a), 2.06 - .26 * math.cos(a), .42)], [.035, .003], C, Tp, 6)
    h.tube('head', [(0, -1.10, .44), (0, -1.16, .56), (0, -1.12, .68)], [.045, .030, .003], C, Tp, 7, mirror=False); claws(h, q, 4, .15, .06, .014, .05, (.06, .05, .04)); e = Hard('being_eye').ball('head', (.115, -.985, .53), .018, (.40, .22, .03), seg=8)
    def sweep(P, u):
        k = KEY((0, dict(a=0., f=0.)), (.36, dict(a=1., f=-.3)), (.56, dict(a=-1., f=1.)), (.72, dict(a=-.7, f=.6)), (1, dict(a=0., f=0.)))(u); a, f = k['a'], k['f']; q.body(P, dy=-.30 * f, dz=-.05 * abs(a), pitch=.10 * a, neck=.35 * a, head=.45 * a, hroll=.3 * f, tail=-.15 * abs(a), tyaw=.5 * a); q.plant(P, f=dict(y=-.22 * max(f, 0)), h=dict(toe=.2 * max(f, 0)))
    q.clips(dict(S=.46, d=.65, v=.48, lift=.07, can=(.2, .5)), dict(S=.72, d=.45, v=2.3, lift=.10, can=(.3, .7), ph=(0, .55, .5, .05), dz=0., bob=.03, pitch=.04, flex=.03, neck=.1, head=0., tail=-.1), .42, .25, 'gore', .8, ('attack', 'die')); B = lambda n, l, f: bake(q.r, n, l, f); B('attack', 1.5, sweep)
    B('roar', 2.6, lambda P, u: (lambda k: (q.body(P, neck=-.25 * k, head=-.25 * k, jaw=.6 * k, pitch=-.06 * k, tail=-.35 * k, tyaw=.7 * s2(u, 3) * k), q.plant(P)))(bump(0, .2, .8, 1, u)))
    B('die', 2.0, lambda P, u: (lambda k: (q.body(P, dz=-.30 * k, roll=.18 * k, neck=.3 * k, head=.1 * k, jaw=.3 * k, tyaw=.3 * k), q.plant(P, f=dict(x=.12 * k, y=-.1 * k), h=dict(x=.12 * k, y=.12 * k))))(float(ss(0, .6, u)))); finish(q.r, 'thornhide', [b, h, e], [far(b, 1200), h])

# ------------------------------------------------------------------ The Pale Shepherd
def shepherd():
    """Legend of the dark woods. Walks upright at night in a cloak of its own white lichen, and the deer follow it."""
    r = Rig(); r.bone('root', (0, 0, 0), (0, 0, .2)); r.chain(['hips', 'spine', 'chest', 'neck1', 'neck2', 'head'], [(0, .06, 1.42), (0, .08, 1.72), (0, .02, 2.05), (0, -.10, 2.34), (0, -.26, 2.56), (0, -.40, 2.72), (0, -.80, 2.50)], 'root'); r.bone('jaw', (0, -.46, 2.60), (0, -.72, 2.45), 'head')
    H = [(.13, .05, 1.38), (.17, -.08, .84), (.16, .14, .40), (.16, .08, .10), (.17, -.10, .02)]; A = [(.27, -.02, 2.22), (.46, .06, 1.58), (.50, -.10, .92), (.51, -.16, .62)]; r.chain(['ha.L', 'hb.L', 'hc.L', 'hd.L'], H, 'hips'); r.chain(['fa.L', 'fb.L', 'fc.L'], A, 'chest'); r.make()
    W, W2 = (.40, .38, .33), (.20, .19, .165)
    b = Body(r, 'giant_bark', .026, 8000, .07); b.disp = lambda P: .014 * (1 - 3 * np.abs(fbm(P * np.array([1, 1, .25]), 11, 2, 2) - .5))
    b.ball('hips', (0, .06, 1.44), (.19, .15, .17)).ball('spine', (0, .08, 1.72), (.15, .12, .24)).ball('chest', (0, .0, 2.08), (.26, .19, .27)).cone('chest', (-.27, -.02, 2.24), (.27, -.02, 2.24), .10, mirror=False).path(['neck1', 'neck2'], [(0, -.04, 2.30), (0, -.24, 2.54), (0, -.38, 2.70)], [.11, .075, .065])
    b.path(['ha.L', 'hb.L', 'hc.L', 'hd.L'], H, [.10, .065, .042, .038, .05]).ball('ha.L', V(H[0]).lerp(V(H[1]), .4), (.08, .10, .18)); b.path(['fa.L', 'fb.L', 'fc.L'], A, [.075, .050, .036, .040]); [b.cone('hd.L', H[3], (.17 + math.sin(a) * .16, -.10 - math.cos(a) * .08, .02), .040, .022) for a in (-.6, 0, .6)]
    b.paint = mottled(W2, (.09, .085, .075), W, f=4., zb=1.2)
    b.fur(4200, lambda p: .30 + (.34 if 1.2 < p[2] < 2.0 else 0) + (.14 if p[2] > 2.0 else 0) - (.12 if abs(p[0]) > .34 else 0), .15, lambda p, n: (0, .06, -1), where=lambda p, n: ss(1.15, 1.35, p[:, 2]) * (1 + 1.4 * (p[:, 2] < 1.75)) * (p[:, 1] > -.42) + .5 * (np.abs(p[:, 0]) > .34) * (p[:, 2] > .95), lift=.07, bend=.05, mat='giant_card', tint=1.7)
    s = Body(r, 'giant_horn', .014, 4200, .035, (.52, .49, .42)); s.ball('head', (0, -.44, 2.72), (.105, .14, .10)).cone('head', (0, -.52, 2.69), (0, -.80, 2.50), .078, .040, k=.05).cone('jaw', (0, -.48, 2.60), (0, -.73, 2.45), .045, .025, k=.02).ball('head', (.072, -.545, 2.715), (.042, .050, .034), k=.015, sub=True); s.disp = lambda P: .005 * (fbm(P, 22, 2) - .5); s.paint = lambda v, N, c: mix(np.array([.55, .52, .45]), np.array([.22, .19, .15]), ss(.45, .72, fbm(v, 10, 3)))
    g = Hard('giant_moon').ball('head', (.066, -.535, 2.712), .017, (.7, .85, 1.), seg=8); h = Hard('giant_horn'); C, Tp = (.30, .27, .22), (.56, .53, .46)
    m = [(.06, -.40, 2.80), (.20, -.30, 2.94), (.44, -.22, 3.02), (.70, -.24, 3.16), (.84, -.34, 3.42), (.78, -.44, 3.70), (.60, -.48, 3.90)]; h.tube('head', m, [.044, .040, .036, .031, .025, .016, .004], C, Tp, 8, ridges=.1)
    for i, d in ((1, (0, -.26, .18)), (2, (.02, -.14, .40)), (3, (.05, .10, .50)), (3, (.22, .02, .06)), (4, (.24, .04, .14)), (4, (-.20, .02, .22)), (5, (.20, .0, .16)), (5, (-.18, .02, .02))): p = V(m[i]); e = V(d); h.tube('head', [p, p + e * .55, p + e, p + e * 1.2 + V((-.02, 0, .05))], [.026, .020, .013, .003], C, Tp, 6)
    for i in range(4): x = (i - 1.5) * .034; p = V(A[3]) + V((0, x * 1.2, 0)); h.tube('fc.L', [p + V((0, 0, .04)), p + V((.02, x, -.12)), p + V((0, x * 1.3 - .03, -.26)), p + V((-.05, x * 1.3 - .06, -.38))], [.018, .015, .012, .002], C, Tp, 5)
    BK = lambda n, l, f: bake(r, n, l, f)
    def leg(P, sd, y=0., z=0., can=0., toe=0.):
        S = '.L' if sd > 0 else '.R'; mm = lambda p: V((p[0] * sd, p[1], p[2])); an, tp, wr = mm(H[3]), mm(H[4]), mm(H[2]); qq = Euler((toe, 0, 0)).to_quaternion(); a = tp + qq @ (an - tp) + V((0, y, z)); c = Euler((can, 0, 0)).to_quaternion(); P.ik('ha' + S, 'hb' + S, 'hc' + S, a + c @ (wr - an), (.15 * sd, -1, 0), c); P.q['hd' + S] = c.inverted() @ qq
    def up(P, dz=-.03, lean=.06, yaw=0., head=0., hyaw=0., jaw=0., dx=0., dy=0., hroll=0., twist=0.): P.move('hips', dx, dy, dz); P.rot('hips', lean * .5, 0, yaw); P.rot('spine', lean * .7, 0, twist * .5); P.rot('chest', lean * .6, 0, twist * .5); P.rot('neck1', -lean * .7 + head * .3, 0, hyaw * .35); P.rot('neck2', head * .3, 0, hyaw * .35); P.rot('head', head * .5, hroll, hyaw * .4); P.rot('jaw', jaw)
    def arms(P, l=(0, .05, -.15), rr=(0, .05, -.15)):
        for S, sd, a in (('.L', 1, l), ('.R', -1, rr)): P.rot('fa' + S, a[0], -sd * a[1], 0); P.rot('fb' + S, a[2]); P.rot('fc' + S, -.1)
    BK('idle', 10., lambda P, u: (up(P, -.03 + .012 * s2(u, 2), .06 + .01 * s2(u, 2), hyaw=.5 * s2(u), hroll=.10 * s2(u, 1, .2)), [leg(P, sd, -.04 * sd) for sd in (1, -1)], arms(P, (.03 * s2(u), .05, -.15), (.03 * s2(u, 1, .3), .05, -.15))))
    BK('alert', 9., lambda P, u: (up(P, .0, .0, head=.12, hroll=.22 * bump(.1, .3, .6, .8, u)), [leg(P, sd) for sd in (1, -1)], arms(P)))
    BK('graze', 12., lambda P, u: (lambda k: (up(P, -.10 * k, .06 + .55 * k, head=.35 * k, hyaw=.2 * s2(u) * k), [leg(P, sd, -.10 * sd * k) for sd in (1, -1)], arms(P, (-.9 * k, .05, -.45 * k), (-.35 * k, .05, -.2))))(bump(0, .3, .7, 1, u)))
    def go(P, u, S, d, lift, lean, dz, arm):
        up(P, dz + .03 * math.cos(4 * pi * u - 2 * pi * d), lean, yaw=.10 * math.cos(2 * pi * u), twist=-.18 * math.cos(2 * pi * u), dx=.05 * s2(u, 1, .4), head=.04 * math.cos(4 * pi * u))
        for sd in (1, -1):
            v = (u + (0 if sd > 0 else .5)) % 1
            if v < d: k = v / d; leg(P, sd, -S / 2 + S * k, 0, .30 * (k - .5), .35 * float(ss(.6, 1, k)))
            else: k = (v - d) / (1 - d); e = k * k * (3 - 2 * k); leg(P, sd, S / 2 - S * e, lift * math.sin(pi * k), .15 - .3 * e + .55 * math.sin(pi * k), .35 * (1 - e) + .35 * math.sin(pi * k))
        c = math.cos(2 * pi * u); arms(P, (arm * c, .06, -.15 - .2 * arm), (-arm * c, .06, -.15 - .2 * arm))
    BK('walk_50', .98 / (.64 * .50), lambda P, u: go(P, u, .98, .64, .13, .10, -.06, .16)); BK('run_95', 1.45 / (.52 * .95), lambda P, u: go(P, u, 1.45, .52, .20, .30, -.12, .35))
    def grasp(P, u): k = KEY((0, dict(a=0., f=0.)), (.44, dict(a=1., f=0.)), (.54, dict(a=1.)), (.62, dict(a=0., f=1.)), (.78, dict(f=.9)), (1, dict(a=0., f=0.)))(u); a, f = k['a'], k['f']; up(P, -.03 - .22 * f, .06 - .28 * a + .70 * f, twist=-.5 * a + .4 * f, jaw=.5 * a, dy=-.15 * f, head=-.2 * f); leg(P, 1, -.40 * f); leg(P, -1, .08); arms(P, (.2 * a, .2, -.3), (-2.7 * a - 1.25 * f, .12, -.3 * a))
    BK('attack', 3.0, grasp); BK('roar', 6., lambda P, u: (lambda k: (up(P, .0, .06 - .22 * k, head=-.55 * k, jaw=.75 * k), [leg(P, sd, -.05 * sd) for sd in (1, -1)], arms(P, (.15 * k, .05 + .55 * k, -.5 * k), (.15 * k, .05 + .55 * k, -.5 * k))))(bump(0, .25, .8, 1, u))); BK('hurt', 1.6, lambda P, u: (lambda k: (up(P, -.05 - .05 * k, .06 - .2 * k, twist=.35 * k, hyaw=.5 * k, dy=.06 * k), [leg(P, sd, .04 * sd) for sd in (1, -1)], arms(P, (-.3 * k, .2 * k, -.4 * k), (-.2 * k, .3 * k, -.4 * k))))(math.sin(pi * u)))
    def die(P, u): k = KEY((0, dict(d=0., f=0.)), (.45, dict(d=1., f=.03)), (.88, dict(f=1.)), (1, dict(d=1., f=1.)))(u); d, f = k['d'], k['f']; P.rot('root', 1.42 * f); P.move('root', 0, -.1 * f, .16 * f); P.move('hips', 0, .1 * d * (1 - f), -.70 * d * (1 - f)); P.rot('spine', .35 * d - .3 * f); P.rot('chest', .25 * d - .25 * f); P.rot('neck1', .3 * d - .4 * f); P.rot('head', .3 * d - .6 * f, .5 * f); [(P.rot('ha' + S, -1.2 * d * (1 - f)), P.rot('hb' + S, 2.0 * d * (1 - f) + .2 * f), P.rot('hc' + S, -.9 * d * (1 - f)), P.rot('fa' + S, -.4 * d - 1.2 * f, (-.4 if S == '.L' else .4) * d)) for S in ('.L', '.R')]
    BK('die', 5.5, die); fb = far(b, 1300); fb.paint = mottled(W, W2, W, f=4.); cloak = Body(r, 'giant_bark', .05, 500, .1, W); cloak.ball('spine', (0, .08, 1.62), (.26, .20, .45)).ball('hips', (0, .08, 1.15), (.22, .18, .35)); finish(r, 'shepherd', [b, s, g, h], [fb, cloak, far(s, 500), h])

# ------------------------------------------------------------------ The Cinderwyrm
def cinderwyrm():
    """Legend of the wastes. Only the front half ever leaves the ground; five jaws open like a flower."""
    r = Rig(); r.bone('root', (0, 0, -3.4), (0, 0, -3.2)); N = 11; Z = [-3.2 + i * .56 for i in range(N + 1)]; r.chain(['s%d' % i for i in range(N)], [(0, 0, z) for z in Z], 'root'); top = Z[-1]; R0 = lambda z: float(np.interp(z, [-3.4, -1.5, .5, 2.0, 2.96], [.40, .47, .46, .42, .38]))
    J = [('jawT', 0., False), ('jawA.L', 1.257, True), ('jawB.L', 2.513, True)]; L = .72
    for n, a, m in J: c = V((math.sin(a) * .30, math.cos(a) * .30, top)); r.bone(n, c, c + V((math.sin(a) * .06, math.cos(a) * .06, L)), 's%d' % (N - 1))
    r.make(); bone = lambda z: 's%d' % int(np.clip((z + 3.2) / .56, 0, N - 1))
    b = Body(r, 'giant_hide', .034, 8000, .10); b.path(['s%d' % i for i in range(N)], [(0, 0, z) for z in Z], [R0(z) * .86 for z in Z], k=.12); b.ball('s%d' % (N - 1), (0, 0, top), (.36, .36, .12), k=.05, sub=True)
    b.disp = lambda P: .02 * (fbm(P, 5, 2) - .5) - .045 * np.exp(-(((P[..., 2] / .28) % 1 - .5) / .16) ** 2)
    belly = lambda v, N: ss(-.45, -.85, N[:, 1])
    b.paint = mottled((.055, .042, .036), (.028, .022, .021), None, f=3., rules=((lambda v, N: .9 * belly(v, N), (.24, .15, .085)), (lambda v, N: ss(2.75, 2.95, v[:, 2]) * ss(.36, .22, np.hypot(v[:, 0], v[:, 1])), (.15, .025, .012))))
    p = Body(r, 'giant_stone', .034, 9000, .012, (.05, .044, .042)); p.disp = lambda P: .035 * (fbm(P, 7, 5) - .5)
    for i in range(21):
        z = -2.9 + i * .28; n = 5
        for j in range(n): a = (j - 2) * .52 + (.26 if i % 2 else 0) + pi; q0 = R0(z); x, y = -math.sin(a) * q0 * .93, -math.cos(a) * q0 * .93; p.ball(bone(z), (x, y, z), (.17, .07, .20), rot=(-.30, 0, -a + pi) if True else 0, mirror=False)
    p.paint = mottled((.070, .060, .056), (.030, .026, .025), (.15, .13, .12), f=4., zb=-9., n=.4, rules=((lambda v, N: .9 * ss(.70, .76, fbm(v, 6, 4)), (.35, .09, .02)),))
    jw = Body(r, 'giant_hide', .026, 5200, .05); h = Hard('giant_horn'); gl = Hard('giant_ember')
    for n, a, m in J:
        d = V((math.sin(a), math.cos(a), 0)); t = V((math.cos(a), -math.sin(a), 0)); c = d * .30 + V((0, 0, top))
        jw.path(n, [c, c + d * .13 + V((0, 0, .26)), c + d * .10 + V((0, 0, .52)), c - d * .04 + V((0, 0, .76))], [.15, .15, .10, .03], sq=(1, 1, 1), mirror=m, k=.05)
        for i in range(6):
            k = (i + .5) / 6
            for sd in (1, -1): w = .115 * (1 - .65 * k); o = c + d * (.02 + .10 * math.sin(k * 2.6)) + V((0, 0, .08 + .60 * k)) + t * w * sd; h.tube(n, [o, o - d * .07 + V((0, 0, .02)), o - d * .15 + V((0, 0, .06))], [.022, .016, .002], (.42, .36, .26), (.60, .54, .42), 5, mirror=m)
        h.tube(n, [c - d * .02 + V((0, 0, .70)), c - d * .08 + V((0, 0, .84)), c - d * .20 + V((0, 0, .96))], [.045, .032, .003], (.09, .07, .055), (.40, .34, .25), 7, mirror=m)
        h.tube(n, [c + d * .20 + V((0, 0, .12)), c + d * .40 + V((0, 0, .10)), c + d * .56 + V((0, 0, -.04))], [.06, .04, .003], (.07, .055, .045), (.28, .23, .17), 7, mirror=m)
    jw.paint = lambda v, N, c: mix(np.array([.052, .038, .032]), np.array([.17, .028, .015]), ss(.1, -.5, (N[:, 0] * v[:, 0] + N[:, 1] * v[:, 1]) / np.maximum(np.hypot(v[:, 0], v[:, 1]), .01))) * (.7 + .6 * fbm(v, 9, 5))[:, None]
    gl.ball('s%d' % (N - 1), (0, 0, top - .10), (.21, .21, .07), (1., .45, .12), mirror=False, seg=12)
    for sd in range(3): gl.ball('s9', (.375, -.12 + .12 * sd, 2.40 + .10 * sd), .026, (1., .5, .15), seg=6)
    up0 = 6; dn = -3.75
    def pose(P, out=1., bends=(), sway=0., open_=.15, twist=0.):
        """out 1 = standing out of the ground, 0 = gone. bends: forward bend per segment above the ground."""
        P.move('root', 0, 0, dn * (1 - out)); above = range(up0, N)
        for i in range(N): P.rot('s%d' % i, 0, 0, 0)
        for i, sg in enumerate(above): P.rot('s%d' % sg, (bends[i] if i < len(bends) else 0), sway * (1 - .25 * i), twist)
        for n, a, m in J:
            for S, sd in ((('.L', 1), ('.R', -1)) if m else (('', 1),)): nn = n.replace('.L', '') + S; P.rot(nn, -math.cos(a) * open_, sd * math.sin(a) * open_, 0)
    REST = (-.55, -.25, .35, .95, .85); BK = lambda n, l, f: bake(r, n, l, f); mul = lambda a, k: tuple(x * k for x in a); lerp = lambda a, b_, k: tuple(x + (y - x) * k for x, y in zip(a, b_))
    BK('idle', 7., lambda P, u: pose(P, 1. + .012 * s2(u, 2), tuple(x + .05 * s2(u, 1, .1 * i) for i, x in enumerate(REST)), .10 * s2(u), .16 + .10 * s2(u, 2), .06 * s2(u, 1, .3)))
    BK('alert', 5., lambda P, u: pose(P, 1.03, tuple(x + .03 * s2(u, 2, .1 * i) for i, x in enumerate((-.45, -.35, .10, .85, 1.0))), .05 * s2(u), .30 + .12 * s2(u, 3)))
    BK('hide', 4., lambda P, u: pose(P, 0., (0,) * 5, 0, .0)); BK('rise', 3.2, lambda P, u: (lambda o: pose(P, o, mul(REST, float(ss(.45, 1, u))), .12 * math.sin(pi * u * 2) * (1 - u), .1 + .8 * bump(.2, .45, .7, .95, u), .4 * (1 - float(ss(0, .8, u)))))(float(ss(0, .55, u) * 1.10 - .10 * ss(.55, .9, u))))
    BK('dive', 2.8, lambda P, u: (lambda k: pose(P, 1 - float(ss(.35, 1, u)), lerp(REST, (.1, .1, .1, .1, .1), k), 0, .1 * (1 - k)))(float(ss(0, .55, u))))
    SL = (.75, .55, .30, .15, .05); BACK = (-.75, -.45, .0, .55, .8)
    def slam(P, u): k = KEY((0, dict(a=0., f=0., j=.16)), (.42, dict(a=1., f=0., j=.9)), (.54, dict(a=1., j=1.)), (.62, dict(a=0., f=1., j=.75)), (.66, dict(j=.1)), (.80, dict(f=1.)), (1, dict(a=0., f=0., j=.16)))(u); pose(P, 1. - .10 * k['f'], lerp(lerp(REST, BACK, k['a']), SL, k['f']), 0, k['j'])
    BK('attack', 3.4, slam); BK('roar', 4.8, lambda P, u: (lambda k: pose(P, 1 + .10 * k, lerp(REST, (-.25, -.15, .05, .45, .55), k), .10 * s2(u, 3) * k, .16 + .95 * k + .08 * s2(u, 13) * k))(bump(0, .22, .8, 1, u)))
    BK('hurt', 1.4, lambda P, u: (lambda k: pose(P, 1., lerp(REST, BACK, .6 * k), .25 * k, .16 + .5 * k))(math.sin(pi * u))); BK('walk_90', 2., lambda P, u: pose(P, 0., (0,) * 5)); BK('run_150', 2., lambda P, u: pose(P, 0., (0,) * 5))
    DEAD = (.95, .60, .06, -.02, .02); BK('die', 5., lambda P, u: (lambda k: pose(P, 1. - .06 * k['f'], lerp(lerp(REST, (-.3, -.2, 0, .2, .2), k['a']), DEAD, k['f']), .2 * k['a'], .16 + .7 * k['a'] - .3 * k['f'], .08 * k['f']))(KEY((0, dict(a=0., f=0.)), (.35, dict(a=1., f=0.)), (.8, dict(a=0., f=1.)), (.87, dict(f=.95)), (1, dict(a=0., f=1.)))(u)))
    finish(r, 'cinderwyrm', [b, p, jw, h, gl], [far(b, 700), far(p, 900), far(jw, 600), h, gl])

GIANTS = dict(elderhorn=elderhorn, fenstrider=fenstrider, cragback=cragback, rimefang=rimefang, thornhide=thornhide, shepherd=shepherd, cinderwyrm=cinderwyrm)
for n, f in GIANTS.items():
    if not ONLY or n in ONLY: clear(); f()
