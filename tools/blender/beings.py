"""Builds every creature, one file per species, with its own skeleton, body and animations.
  blender -b --factory-startup -P tools/blender/beings.py -- assets/models/creatures [species ...]
All animals face -Y. Leg bones: fa fb fc fd (front: upper arm, forearm, cannon, foot), ha hb hc hd (hind).
"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from organic import *
ARGS = sys.argv[sys.argv.index('--') + 1:]; OUT = ARGS[0]; ONLY = ARGS[1:]
s2 = lambda u, n=1, p=0.: math.sin(2 * pi * (u * n + p))
bump = lambda a, b, c, d, u: float(ss(a, b, u) * ss(d, c, u))
HORN = (.16, .12, .08); HOOF = (.03, .025, .02); CLAW = (.05, .042, .035); BONE = (.5, .43, .32); TEETH = (.55, .48, .36); BLACK = (.008, .007, .006)

class Quad:
    """Four-legged rig. spine: hips, spine, chest, neck1, neck2, head, nose points; front/hind: five joints each."""
    def __init__(s, spine, front, hind, tail=(), jaw=None, zc=None, half=.2, pole_f=(0, 1, 0), pole_h=(0, -1, 0)):
        s.r = Rig(); r = s.r; s.front, s.hind, s.pf, s.ph, s.half = front, hind, pole_f, pole_h, half; r.bone('root', (0, 0, 0), (0, 0, .2)); r.chain(['hips', 'spine', 'chest', 'neck1', 'neck2', 'head'], spine, 'root')
        if jaw: r.bone('jaw', jaw[0], jaw[1], 'head')
        if tail: r.chain(['tail%d' % (i + 1) for i in range(len(tail) - 1)], tail, 'hips'); s.nt = len(tail) - 1
        else: s.nt = 0
        r.chain(['fa.L', 'fb.L', 'fc.L', 'fd.L'], front, 'chest'); r.chain(['ha.L', 'hb.L', 'hc.L', 'hd.L'], hind, 'hips'); r.make()
        s.mid = (V(spine[0]) + V(spine[3])) / 2; s.zc = zc or s.mid.z
    def legs(s, b, fr, hr, fm=None, hm=None, k=None, col=None, foot=None, sq=(1, 1, 1)):
        b.path(['fa.L', 'fb.L', 'fc.L', 'fd.L'], s.front, fr, k=k, col=col, sq=sq); b.path(['ha.L', 'hb.L', 'hc.L', 'hd.L'], s.hind, hr, k=k, col=col, sq=sq)
        for m, j, n in ((fm, s.front, 'f'), (hm, s.hind, 'h')):
            for seg, t, rr, off in m or (): p = V(j[seg]).lerp(V(j[seg + 1]), t) + V(off); b.ball(n + 'abcd'[seg] + '.L', p, rr)
    def body(s, P, dy=0., dz=0., dx=0., pitch=0., roll=0., yaw=0., bend=0., neck=0., nyaw=0., head=0., hyaw=0., hroll=0., jaw=0., tail=0., tyaw=0., sag=0.):
        q = Euler((pitch, roll, yaw)).to_matrix(); h = s.r.b['hips'][0]; P.rot('hips', pitch, roll, yaw); P.move('hips', *(V((dx, dy, dz)) + (s.mid - h) - q @ (s.mid - h)))
        P.rot('spine', sag, 0, bend); P.rot('chest', -sag, 0, bend); P.rot('neck1', neck * .55 - pitch * .5, 0, nyaw * .5); P.rot('neck2', neck * .45, 0, nyaw * .5); P.rot('head', head, hroll, hyaw)
        if jaw and 'jaw' in s.r.b: P.rot('jaw', jaw)
        for i in range(s.nt): P.rot('tail%d' % (i + 1), tail * (1 if i == 0 else .6), 0, tyaw * (.5 + .5 * i))
    def foot(s, P, w, sd, y=0., z=0., can=0., toe=0., x=0.):
        """w: 'f' or 'h'. can tilts the cannon, toe the foot itself; both positive when the lower end moves back."""
        J = s.front if w == 'f' else s.hind; S = '.L' if sd > 0 else '.R'; m = lambda p: V((p[0] * sd, p[1], p[2])); an, tp, wr = m(J[3]), m(J[4]), m(J[2]); pv = tp.copy()
        q = Euler((toe, 0, 0)).to_quaternion(); a = pv + q @ (an - pv) + V((x * sd, y, z)); c = Euler((can, 0, 0)).to_quaternion(); wt = a + c @ (wr - an); p = s.pf if w == 'f' else s.ph
        P.ik(w + 'a' + S, w + 'b' + S, w + 'c' + S, wt, (p[0] * sd, p[1], p[2]), c); P.q[w + 'd' + S] = c.inverted() @ q
    def plant(s, P, **kw):
        for w in 'fh':
            for sd in (1, -1): s.foot(P, w, sd, **kw.get(w + ('l' if sd > 0 else 'r'), kw.get(w, {})))
    def gait(s, P, u, ph, S, d, lift, can=(.35, .9), toe=.5, body=None, hS=None):
        """ph: phases of hind left, front left, hind right, front right."""
        s.body(P, **(body(u) if body else {}))
        for w, sd, p in (('h', 1, ph[0]), ('f', 1, ph[1]), ('h', -1, ph[2]), ('f', -1, ph[3])):
            v = (u + p) % 1; L = S * (hS or 1) if w == 'h' else S; fold = can[1] * (1. if w == 'f' else .55)
            if v < d: k = v / d; s.foot(P, w, sd, -L / 2 + L * k, 0, can[0] * (k - .5) * 1.5, toe * float(ss(.6, 1, k)))
            else: k = (v - d) / (1 - d); e = k * k * (3 - 2 * k); s.foot(P, w, sd, L / 2 - L * e, lift * math.sin(pi * k) ** .85, can[0] * .75 * (1 - 2 * e) + fold * math.sin(pi * min(k * 1.25, 1)), toe * (1 - float(ss(0, .8, k))) + toe * .8 * math.sin(pi * k))
    def die(s, P, u, curl=.5):
        k = curve([(0, dict(b=0., r=0.)), (.3, dict(b=1., r=.05)), (.7, dict(r=1.)), (.8, dict(r=.96)), (1, dict(r=1., b=1.))], u); a = 1.5 * k['r']; z = s.zc * (1 - .35 * k['b'] * (1 - k['r'])); P.rot('root', 0, a, 0); P.move('root', -s.zc * math.sin(a) * .85, 0, -s.zc * math.cos(a) + z * (1 - k['r']) + s.half * k['r'] + (0 if k['r'] > 0 else 0))
        P.rot('neck1', .25 * k['b'], 0, 0); P.rot('neck2', .15 * k['b'], 0, .25 * k['r']); P.rot('head', .1, 0, .3 * k['r']); P.rot('jaw', .25 * k['r'])
        for S, m in (('.L', 1.), ('.R', .6)):
            P.rot('fa' + S, .5 * curl * k['b'] * m); P.rot('fb' + S, -1.1 * curl * k['b'] * m); P.rot('fc' + S, 1.5 * curl * k['b'] * m); P.rot('ha' + S, -.6 * curl * k['b'] * m); P.rot('hb' + S, 1. * curl * k['b'] * m); P.rot('hc' + S, -.7 * curl * k['b'] * m)
        for i in range(s.nt): P.rot('tail%d' % (i + 1), .15 * k['b'])
    def clips(s, walk, run, neck_down=1.2, head_down=.3, attack='bite', H=1., skip=()):
        """walk/run: dict(S, d, v, lift, ...). H scales body motion."""
        B = lambda n, l, f: bake(s.r, n, l, f) if n not in skip else None; T = lambda g: g['S'] / (g['d'] * g['v'])
        def idle(P, u): s.body(P, dz=-.006 * H + .004 * H * s2(u, 2), sag=.008 * s2(u, 2), head=.03 * s2(u, 1, .2), hyaw=.16 * s2(u), nyaw=.12 * s2(u, 1, .1), tail=.03 * s2(u, 2), tyaw=.18 * s2(u, 3) * bump(0, .3, .5, .8, u), dx=.012 * H * s2(u)); s.plant(P)
        B('idle', 4., idle)
        def graze(P, u): k = .5 - .5 * math.cos(2 * pi * u); s.body(P, dz=-.02 * H, pitch=.05, neck=neck_down + .05 * s2(u, 3), head=head_down + .06 * s2(u, 6), nyaw=.25 * s2(u), jaw=.08 * (1 + s2(u, 6)), tyaw=.2 * s2(u, 2)); s.plant(P, fl=dict(y=-.08 * H), fr=dict(y=.05 * H, toe=.1))
        B('graze', 4.5, graze)
        def alert(P, u): s.body(P, dz=.012 * H, neck=-.18, head=.08, hyaw=.35 * curve([(0, dict(a=0.)), (.3, dict(a=1.)), (.45, dict(a=1.)), (.75, dict(a=-1.)), (.9, dict(a=-1.)), (1, dict(a=0.))], u)['a'], nyaw=.1 * s2(u), tail=-.15); s.plant(P)
        B('alert', 3.6, alert)
        wb = lambda u: dict(dz=-.015 * H + .012 * H * math.cos(4 * pi * u + 1.), dx=.018 * H * s2(u, 1, .1), roll=.02 * s2(u, 1, .1), bend=.045 * s2(u, 1, .2), neck=.05 + .05 * math.cos(4 * pi * u + .6) + walk.get('neck', 0), head=.03 * math.cos(4 * pi * u), tyaw=.12 * s2(u), tail=walk.get('tail', 0))
        B('walk_%d' % round(walk['v'] * 100), T(walk), lambda P, u: s.gait(P, u, walk.get('ph', (0, .75, .5, .25)), walk['S'], walk['d'], walk['lift'], walk.get('can', (.3, .7)), .4, wb))
        rp = run.get('pitch', .1); rb = lambda u: dict(dz=run.get('dz', -.03) * H + run.get('bob', .05) * H * s2(u, 1, -.05), pitch=rp * s2(u, 1, .2), sag=run.get('flex', .12) * s2(u, 1, .55), neck=run.get('neck', .15) - rp * .8 * s2(u, 1, .2), head=run.get('head', -.05) + .05 * s2(u), tail=run.get('tail', -.3) + .15 * s2(u, 1, .3))
        B('run_%d' % round(run['v'] * 100), T(run), lambda P, u: s.gait(P, u, run.get('ph', (0, .42, .9, .32)), run['S'], run['d'], run['lift'], run.get('can', (.5, 1.2)), .7, rb))
        def bite(P, u): k = curve([(0, dict(a=0., f=0., j=0.)), (.3, dict(a=-1., f=.0, j=.6)), (.5, dict(a=1., f=1., j=.1)), (.7, dict(a=.6, f=.7, j=0.)), (1, dict(a=0., f=0., j=0.))], u); a, f = k['a'], k['f']; s.body(P, dy=-.28 * H * f + .1 * H * max(-a, 0), dz=-.10 * H * abs(a), pitch=.08 * a, neck=.25 - .35 * max(-a, 0) + .1 * f, head=-.2 * k['j'], jaw=k['j'] * .9, tail=-.2); s.plant(P, fl=dict(y=-.35 * H * f, z=.08 * H * math.sin(pi * f)), fr=dict(y=-.22 * H * f), h=dict(toe=.35 * f))
        def gore(P, u): k = curve([(0, dict(a=0., f=0.)), (.35, dict(a=1., f=-.4)), (.52, dict(a=-1., f=1.)), (.7, dict(a=-.7, f=.8)), (1, dict(a=0., f=0.))], u); a, f = k['a'], k['f']; s.body(P, dy=-.3 * H * f, dz=-.06 * H * abs(a), pitch=.12 * a, neck=.55 * a, head=.45 * a, hroll=.25 * f, tail=-.2); s.plant(P, fl=dict(y=-.3 * H * max(f, 0)), fr=dict(y=-.15 * H * max(f, 0)), h=dict(toe=.3 * max(f, 0)))
        B('attack', .85 if attack == 'bite' else 1.0, bite if attack == 'bite' else gore)
        B('hurt', .45, lambda P, u: (s.body(P, dy=.10 * H * math.sin(pi * u), dz=-.08 * H * math.sin(pi * u), bend=.18 * math.sin(pi * u), neck=-.2 * math.sin(pi * u), hyaw=.4 * math.sin(pi * u), jaw=.4 * math.sin(pi * u)), s.plant(P)))
        B('die', 1.3, lambda P, u: s.die(P, u)); return lambda n, l, f: bake(s.r, n, l, f)

def coat(base, belly=None, back=None, legs=None, face=None, n=.35, f=6., rules=(), zb=.55, zt=1.):
    """Fur paint: belly below, darker back, darker legs. rules: extra (mask(v, N), colour)."""
    def fn(v, N, c):
        c = np.tile(np.asarray(base, float), (len(v), 1)); z = N[:, 2]
        if back is not None: c = mix(c, back, ss(.35, .95, z) * ss(zb, zt, v[:, 2]) * .9)
        if belly is not None: c = mix(c, belly, ss(.1, -.75, z) * ss(zb * .55, zb, v[:, 2]))
        if legs is not None: c = mix(c, legs, ss(zb, zb * .35, v[:, 2]))
        for m, col in rules: c = mix(c, col, np.clip(m(v, N), 0, 1))
        return c * (1 - n + 2 * n * fbm(v, f, 5))[:, None]
    return fn
def eyes(rig_bone, p, r, col=(.02, .013, .008), mat='being_eye'): return Hard(mat).ball(rig_bone, p, r, col, seg=10)
def hooves(h, q, r=.03, l=.055):
    for J, n in ((q.front, 'fd.L'), (q.hind, 'hd.L')):
        t = V(J[4]); 
        for x in (-.012, .012): h.tube(n, [t + V((x * r / .03, .035 * l / .055, l)), t + V((x * r / .03, -.002, .022)), t + V((x * r / .03, -.02 * l / .055, .0))], [r * .52, r * .62, r * .66], HOOF, sides=7)
def claws(h, q, n=4, w=.09, l=.05, r=.011, fwd=.03, col=CLAW):
    for J, b in ((q.front, 'fd.L'), (q.hind, 'hd.L')):
        t = V(J[4])
        for i in range(n): x = (i / (n - 1) - .5) * w; h.tube(b, [t + V((x, -fwd, l * .5)), t + V((x, -fwd - l * .6, l * .55)), t + V((x, -fwd - l, l * .12))], [r, r * .8, r * .12], col, sides=5)
def toes(b, q, n=4, w=.09, r=.03, fwd=.02, col=None):
    for J, nme in ((q.front, 'fd.L'), (q.hind, 'hd.L')):
        t = V(J[4])
        for i in range(n): x = (i / (n - 1) - .5) * w; b.ball(nme, t + V((x, -fwd + abs(x) * .35, r * .85)), (r * .8, r * 1.35, r * .85), k=r * .5, col=col)
def teeth(h, pts, l, r, bone='head', mirror=True):
    for p, d in pts: h.tube(bone, [p, V(p) + V((0, 0, d * l * .6)), V(p) + V((0, -.1 * l, d * l))], [r, r * .7, r * .1], TEETH, sides=5, mirror=mirror)
def save(q, name, parts, extra=()):
    assemble(q.r if isinstance(q, Quad) else q, 'Body', parts)
    for n, p in extra: assemble(q.r if isinstance(q, Quad) else q, n, p)
    export(f'{OUT}/{name}.glb')

# ------------------------------------------------------------------ grazing animals
def deer(stag=True):
    q = Quad([(0, .50, 1.05), (0, .16, 1.09), (0, -.20, 1.07), (0, -.47, 1.10), (0, -.64, 1.34), (0, -.76, 1.56), (0, -1.02, 1.49)], [(.10, -.42, .94), (.105, -.29, .73), (.095, -.33, .42), (.095, -.315, .12), (.095, -.375, .0)], [(.09, .46, 1.0), (.115, .29, .74), (.095, .57, .50), (.095, .50, .125), (.095, .435, .0)], [(0, .63, 1.08), (0, .70, 1.0), (0, .72, .9)], ((0, -.80, 1.50), (0, -.98, 1.43)), half=.17)
    b = Body(q.r, 'being_fur', .0125, 6500, .06); 
    for bn, p, r in (('hips', (0, .42, 1.0), (.165, .24, .19)), ('spine', (0, .1, .985), (.175, .33, .205)), ('chest', (0, -.24, .985), (.17, .25, .23)), ('chest', (0, -.42, 1.0), (.12, .15, .19)), ('chest', (0, -.3, 1.15), (.07, .2, .08))): b.ball(bn, p, r)
    b.path(['neck1', 'neck2'], [(0, -.40, 1.07), (0, -.62, 1.33), (0, -.755, 1.54)], [.135, .088, .068], sq=(.85, 1, 1)); b.ball('head', (0, -.80, 1.555), (.066, .088, .068), k=.03).cone('head', (0, -.83, 1.54), (0, -1.0, 1.485), .052, .031, k=.03).ball('head', (0, -1.005, 1.487), (.030, .028, .028), k=.012).cone('jaw', (0, -.82, 1.505), (0, -.985, 1.462), .034, .018, k=.012).ball('head', (.05, -.83, 1.565), (.018, .03, .02), k=.015)
    b.cone('head', (.045, -.745, 1.595), (.125, -.70, 1.665), .021, .026, sq=(1, .5, 1), k=.012).cone('head', (.125, -.70, 1.665), (.17, -.685, 1.69), .024, .006, sq=(1, .5, 1), k=.01)
    q.legs(b, [.085, .058, .034, .026, .022], [.13, .085, .042, .028, .022], fm=[(0, .3, (.055, .10, .13), (0, 0, 0)), (1, .25, (.044, .055, .09), (0, .01, 0))], hm=[(0, .4, (.07, .15, .18), (0, .04, 0)), (1, .35, (.048, .07, .11), (0, .02, 0))], k=.045)
    b.path(['tail1', 'tail2'], [(0, .60, 1.08), (0, .69, 1.0), (0, .71, .91)], [.045, .042, .02], sq=(1.1, .6, 1)); br = (.115, .066, .036) if stag else (.135, .083, .046)
    b.paint = coat(br, (.42, .34, .25), (.095, .05, .026), (.085, .052, .032), rules=((lambda v, N: ss(-.93, -.99, v[:, 1]), BLACK), (lambda v, N: ss(.62, .68, v[:, 1]) * ss(.2, .8, N[:, 1]) * ss(.7, .85, v[:, 2]) * (v[:, 2] < 1.15), (.55, .47, .37)), (lambda v, N: .8 * ss(-.42, -.5, v[:, 1]) * ss(1.45, 1.25, v[:, 2]) * ss(.95, 1.1, v[:, 2]), (.075, .045, .027)), (lambda v, N: .6 * ss(.0, -.6, N[:, 2]) * ss(-.8, -.86, v[:, 1]), (.4, .33, .25))), zb=.75, zt=1.1)
    b.fur(1500, lambda p: .035 + (.055 if p[1] < -.35 and p[2] < 1.4 and p[2] > .85 else 0) + (.05 if p[1] > .64 else 0), .5, lambda p, n: (0, .5, -1) if p[1] < -.45 or p[1] > .62 else (0, 1, -.35), where=lambda p, n: ss(.62, .8, p[:, 2]) * ss(-.86, -.78, p[:, 1]) + .15, lift=.12)
    h = Hard('being_horn'); hooves(h, q); parts = [b, h, eyes('head', (.056, -.835, 1.568), .0155)]; ex = []
    if stag:
        a = Hard('being_horn'); C, Tp = (.13, .085, .05), (.42, .34, .24); m = [(.032, -.755, 1.61), (.075, -.70, 1.72), (.17, -.62, 1.86), (.26, -.60, 2.02), (.285, -.66, 2.18), (.245, -.74, 2.30)]
        a.tube('head', m, [.024, .021, .019, .017, .013, .004], C, Tp, 7, ridges=.08)
        for i, d, l in ((1, (.02, -.2, .10), 1), (2, (.09, -.17, .12), 1), (3, (.13, .06, .10), .9), (4, (.12, .06, .12), .8), (4, (-.02, -.12, .14), .6)): p = V(m[i]); e = V(d) * l; a.tube('head', [p, p + e * .55 + V((0, 0, .015)), p + e + V((0, 0, .07 * l))], [.015, .011, .003], C, Tp, 6)
        ex = [('Antlers', [a])]
    q.clips(dict(S=.72, d=.62, v=1.3, lift=.10), dict(S=1.75, d=.26, v=11., lift=.32, dz=-.05, bob=.11, flex=.16, neck=.12, tail=-.9), 1.75, -.25, 'gore'); save(q, 'stag' if stag else 'doe', parts, ex)

def goat():
    q = Quad([(0, .36, .78), (0, .1, .80), (0, -.16, .80), (0, -.36, .84), (0, -.48, .98), (0, -.56, 1.10), (0, -.78, 1.02)], [(.095, -.32, .70), (.10, -.22, .53), (.09, -.25, .29), (.09, -.24, .09), (.09, -.285, 0)], [(.085, .33, .74), (.105, .20, .53), (.09, .39, .36), (.09, .345, .09), (.09, .30, 0)], [(0, .46, .84), (0, .53, .88), (0, .57, .86)], ((0, -.60, 1.03), (0, -.75, .955)), half=.17)
    b = Body(q.r, 'being_fur', .0115, 5000, .05)
    for bn, p, r in (('hips', (0, .30, .76), (.15, .18, .155)), ('spine', (0, .06, .735), (.175, .21, .175)), ('chest', (0, -.2, .74), (.16, .19, .19)), ('chest', (0, -.31, .74), (.12, .12, .16)), ('chest', (0, -.2, .89), (.06, .17, .05))): b.ball(bn, p, r)
    b.path(['neck1', 'neck2'], [(0, -.31, .82), (0, -.46, .97), (0, -.56, 1.08)], [.125, .092, .072], sq=(.85, 1, 1)); b.ball('head', (0, -.595, 1.085), (.062, .08, .066), k=.03).cone('head', (0, -.62, 1.06), (0, -.765, 1.0), .052, .036, k=.03).cone('jaw', (0, -.62, 1.02), (0, -.75, .968), .032, .022, k=.012).ball('head', (.045, -.63, 1.09), (.016, .025, .017), k=.012).cone('head', (.05, -.57, 1.09), (.15, -.56, 1.05), .02, .012, sq=(1, .9, .6), k=.01)
    q.legs(b, [.075, .052, .034, .028, .025], [.10, .07, .040, .029, .025], fm=[(0, .3, (.05, .08, .1), (0, 0, 0))], hm=[(0, .4, (.065, .11, .13), (0, .03, 0)), (1, .3, (.045, .06, .08), (0, .015, 0))], k=.04); b.path(['tail1', 'tail2'], [(0, .44, .84), (0, .52, .89), (0, .57, .88)], [.03, .028, .012])
    b.paint = coat((.25, .205, .155), (.31, .265, .21), (.17, .13, .095), (.08, .062, .05), rules=((lambda v, N: ss(-.735, -.775, v[:, 1]), (.05, .04, .035)), (lambda v, N: .8 * np.exp(-(np.abs(v[:, 0]) / .025) ** 4) * ss(-.58, -.64, v[:, 1]), (.1, .075, .055))), zb=.5, zt=.85)
    b.fur(2000, lambda p: .06 + (.07 if p[1] < -.25 and p[2] < .95 else 0) + (.05 if p[2] < .7 and p[2] > .55 else 0), .4, lambda p, n: (0, .4, -1), where=lambda p, n: ss(.42, .55, p[:, 2]) * ss(-.6, -.54, p[:, 1]) + .03, lift=.12); b.fur(60, .13, .22, lambda p, n: (0, .1, -1), where=lambda p, n: (p[:, 1] < -.68) * (p[:, 1] > -.75) * (n[:, 2] < -.5) * 1., lift=.3, seed=4)
    h = Hard('being_horn'); hooves(h, q, .03); P = [V((.034 + .012 * t + .10 * t * t, -.585 + .33 * math.sin(t * 2.3), 1.13 + .33 * math.sin(t * 2.75) * (1 - .12 * t))) for t in [i / 15 for i in range(16)]]; h.tube('head', P, [.031 * (1 - i / 15) ** .7 + .003 for i in range(16)], (.14, .11, .075), (.055, .045, .04), 8, ridges=.14)
    q.clips(dict(S=.5, d=.62, v=1.0, lift=.08), dict(S=1.2, d=.28, v=8., lift=.24, dz=-.04, bob=.09, tail=-.4), 1.7, -.1, 'gore', .75); save(q, 'goat', [b, h, eyes('head', (.052, -.635, 1.095), .013, (.12, .075, .02))])

def boar():
    q = Quad([(0, .42, .66), (0, .12, .72), (0, -.18, .76), (0, -.42, .72), (0, -.54, .68), (0, -.64, .64), (0, -1.0, .46)], [(.12, -.32, .56), (.125, -.20, .40), (.115, -.25, .22), (.115, -.24, .075), (.115, -.285, 0)], [(.105, .38, .58), (.125, .25, .40), (.11, .42, .27), (.11, .375, .075), (.11, .325, 0)], [(0, .56, .70), (0, .63, .64), (0, .65, .52)], ((0, -.66, .52), (0, -.95, .38)), half=.2)
    b = Body(q.r, 'being_fur', .0135, 5500, .07)
    for bn, p, r in (('hips', (0, .34, .60), (.18, .24, .19)), ('spine', (0, .06, .60), (.205, .26, .225)), ('chest', (0, -.24, .62), (.205, .24, .265)), ('chest', (0, -.22, .80), (.085, .24, .1)), ('neck1', (0, -.46, .62), (.155, .17, .19))): b.ball(bn, p, r)
    b.cone('neck2', (0, -.5, .62), (0, -.64, .60), .15, .125).cone('head', (0, -.66, .59), (0, -.98, .455), .115, .056, k=.05).ball('head', (0, -.985, .45), (.052, .022, .048), k=.012).cone('jaw', (0, -.68, .505), (0, -.92, .395), .07, .034, k=.02).ball('head', (.07, -.72, .625), (.025, .045, .022), k=.02).cone('head', (.085, -.62, .68), (.125, -.60, .80), .042, .008, sq=(1, .45, 1), k=.015)
    b.ball('head', (.017, -1.008, .455), (.009, .012, .013), k=.005, sub=True)
    q.legs(b, [.095, .062, .036, .03, .028], [.13, .085, .044, .031, .028], fm=[(0, .3, (.07, .1, .11), (0, 0, 0))], hm=[(0, .4, (.085, .14, .14), (0, .03, 0))], k=.05); b.path(['tail1', 'tail2'], [(0, .56, .69), (0, .62, .62), (0, .64, .52)], [.016, .012, .014])
    b.paint = coat((.062, .043, .03), (.075, .055, .04), (.028, .02, .015), (.018, .014, .012), rules=((lambda v, N: ss(-.93, -.99, v[:, 1]), (.075, .045, .038)), (lambda v, N: .5 * ss(-.7, -.8, v[:, 1]) * ss(.52, .44, v[:, 2]), (.16, .13, .1))), zb=.42, zt=.8)
    b.fur(2300, lambda p: .055 + (.10 if abs(p[0]) < .07 and p[2] > .72 and p[1] < .2 else 0) + (.07 if p[1] > .63 else 0), .32, lambda p, n: (0, 1, .5) if abs(p[0]) < .07 and p[2] > .72 else (0, 1, -.5), where=lambda p, n: (ss(.30, .4, p[:, 2]) * ss(-.86, -.72, p[:, 1]) + .02) * (1 + 3 * (np.abs(p[:, 0]) < .07) * (p[:, 2] > .72)), lift=.22)
    h = Hard('being_horn'); hooves(h, q, .034); h.tube('jaw', [(.045, -.865, .42), (.082, -.905, .425), (.10, -.915, .475), (.088, -.90, .535)], [.014, .013, .010, .002], BONE, sides=6); h.tube('head', [(.05, -.83, .45), (.082, -.85, .435), (.092, -.85, .475)], [.012, .010, .003], BONE, sides=6)
    q.clips(dict(S=.46, d=.62, v=1.0, lift=.06), dict(S=1.15, d=.29, v=8.2, lift=.18, dz=-.04, bob=.06, flex=.09, neck=.18, tail=-.6), .55, .35, 'gore', .7); save(q, 'boar', [b, h, eyes('head', (.083, -.735, .632), .012)])

def rabbit():
    q = Quad([(0, .10, .13), (0, .02, .165), (0, -.05, .16), (0, -.10, .145), (0, -.125, .165), (0, -.145, .185), (0, -.225, .165)], [(.032, -.085, .115), (.034, -.06, .075), (.028, -.085, .04), (.026, -.09, .014), (.026, -.115, 0)], [(.038, .09, .115), (.05, .0, .085), (.045, .10, .05), (.043, .05, .012), (.043, .0, 0)], [(0, .145, .13), (0, .17, .145), (0, .185, .16)], ((0, -.165, .165), (0, -.215, .15)), half=.055)
    b = Body(q.r, 'being_fur', .0046, 3000, .02)
    for bn, p, r in (('hips', (0, .075, .115), (.064, .08, .072)), ('spine', (0, .01, .12), (.055, .08, .065)), ('chest', (0, -.06, .115), (.046, .06, .055)), ('neck2', (0, -.115, .15), (.034, .04, .036)), ('head', (0, -.165, .18), (.034, .045, .034)), ('head', (0, -.20, .168), (.021, .022, .02)), ('tail1', (0, .165, .14), (.02, .02, .024))): b.ball(bn, p, r)
    b.cone('jaw', (0, -.17, .162), (0, -.205, .153), .016, .010, k=.006); b.ball('ha.L', (.046, .05, .095), (.026, .058, .05)); q.legs(b, [.022, .015, .012, .010, .008], [.028, .024, .015, .013, .011], k=.012); b.ball('hd.L', (.043, .012, .010), (.013, .04, .010)).ball('fd.L', (.026, -.105, .009), (.011, .018, .009))
    b.path('head', [(.014, -.145, .205), (.022, -.125, .255), (.024, -.112, .295)], [.010, .016, .006], sq=(1, .5, 1), k=.006)
    b.paint = coat((.20, .145, .095), (.5, .45, .38), (.12, .085, .055), (.24, .18, .125), rules=((lambda v, N: ss(.165, .18, v[:, 1]), (.6, .56, .5)), (lambda v, N: ss(.27, .295, v[:, 2]), (.03, .02, .015)), (lambda v, N: .6 * ss(.2, .22, v[:, 2]) * ss(0, -.6, N[:, 1]), (.38, .24, .18))), zb=.06, zt=.17, f=30.)
    b.fur(900, .017, .55, where=lambda p, n: ss(.03, .06, p[:, 2]) * ss(.235, .215, p[:, 2]) * ss(-.19, -.16, p[:, 1]) + .02, lift=.2); 
    B = q.clips(dict(S=.20, d=.45, v=.6, lift=.03, ph=(0, .5, 0, .55)), dict(S=.62, d=.24, v=8.5, lift=.10, ph=(0, .52, .02, .46), dz=.3, bob=.5, flex=.5, pitch=.28, neck=.1, tail=0.), .75, .3, 'bite', .12, ('attack',)); save(q, 'rabbit', [b, eyes('head', (.029, -.178, .187), .0085)])

# ------------------------------------------------------------------ hunters
def wolf():
    q = Quad([(0, .42, .76), (0, .12, .79), (0, -.18, .78), (0, -.40, .80), (0, -.53, .89), (0, -.65, .98), (0, -.94, .90)], [(.09, -.34, .68), (.095, -.22, .50), (.085, -.25, .24), (.085, -.27, .075), (.085, -.33, .02)], [(.08, .38, .70), (.105, .22, .48), (.09, .46, .31), (.09, .41, .075), (.09, .345, .02)], [(0, .50, .76), (0, .64, .66), (0, .75, .50), (0, .80, .34)], ((0, -.69, .93), (0, -.90, .845)), half=.15)
    b = Body(q.r, 'being_fur', .0115, 6000, .05)
    for bn, p, r in (('hips', (0, .34, .72), (.115, .18, .135)), ('spine', (0, .10, .71), (.12, .22, .14)), ('chest', (0, -.20, .69), (.135, .21, .195)), ('chest', (0, -.33, .72), (.12, .14, .17)), ('chest', (0, -.18, .84), (.07, .2, .06))): b.ball(bn, p, r)
    b.path(['neck1', 'neck2'], [(0, -.34, .77), (0, -.51, .87), (0, -.63, .95)], [.145, .125, .098], sq=(.9, 1, 1)); b.ball('head', (0, -.68, .97), (.078, .085, .07), k=.03).cone('head', (0, -.73, .955), (0, -.905, .905), .048, .03, k=.03).ball('head', (0, -.922, .915), (.02, .016, .015), k=.006).cone('jaw', (0, -.72, .905), (0, -.885, .868), .034, .02, k=.008).ball('head', (.06, -.69, .955), (.03, .05, .045), k=.02).ball('head', (.035, -.745, .985), (.022, .03, .015), k=.015)
    b.cone('head', (.052, -.645, 1.02), (.068, -.635, 1.115), .036, .007, sq=(1, .5, 1), k=.012).ball('head', (.066, -.668, 1.055), (.017, .018, .036), (.0, .1, 0), k=.006, sub=True)
    q.legs(b, [.075, .05, .034, .030, .032], [.105, .07, .036, .029, .032], fm=[(0, .3, (.05, .085, .11), (0, 0, 0)), (1, .25, (.04, .045, .08), (0, .01, 0))], hm=[(0, .45, (.06, .12, .14), (0, .02, 0)), (1, .35, (.04, .055, .09), (0, .02, 0))], k=.04); toes(b, q, 4, .062, .021, .012); b.path(['tail1', 'tail2', 'tail3'], [(0, .48, .76), (0, .64, .65), (0, .74, .50), (0, .79, .35)], [.045, .062, .06, .02])
    b.paint = coat((.155, .135, .115), (.36, .32, .27), (.045, .039, .035), (.21, .175, .14), rules=((lambda v, N: ss(-.905, -.925, v[:, 1]) * ss(.89, .9, v[:, 2]), BLACK), (lambda v, N: .8 * ss(-.70, -.76, v[:, 1]) * ss(.93, .90, v[:, 2]), (.38, .34, .29)), (lambda v, N: ss(.45, .36, v[:, 2]) * ss(.7, .76, v[:, 1]), (.025, .02, .018)), (lambda v, N: .7 * fbm(v, 9, 4) * ss(.75, .85, v[:, 2]) * ss(-.65, -.55, v[:, 1]), (.03, .027, .025))), zb=.5, zt=.84)
    b.fur(3000, lambda p: .05 + (.055 if p[1] < -.28 and p[1] > -.62 else 0) + (.05 if p[1] > .55 else 0) + (.03 if p[2] > .8 and p[1] > -.3 else 0), .42, lambda p, n: (0, .9, -1) if p[1] < -.28 else ((0, .6, -.9) if p[1] > .5 else (0, 1, -.3)), where=lambda p, n: ss(.42, .55, p[:, 2]) * ss(-.72, -.64, p[:, 1]) + .04 + (p[:, 1] > .55) * 1.2, lift=.2)
    h = Hard('being_horn'); claws(h, q, 4, .06, .026, .006, .036); teeth(h, [((.021, -.895, .885), -1)], .034, .006); teeth(h, [((.017, -.875, .872), 1)], .03, .0055, 'jaw'); teeth(h, [((.022 + .003 * i, -.87 + .025 * i, .888), -1) for i in range(4)], .012, .005)
    B = q.clips(dict(S=.62, d=.6, v=1.35, lift=.08, neck=.25, tail=.05), dict(S=1.35, d=.27, v=8.6, lift=.22, dz=-.06, bob=.08, flex=.2, neck=.4, head=-.25, tail=-.7), 1.2, .2, 'bite', .8)
    B('stalk_110', .52 / (.66 * 1.1), lambda P, u: q.gait(P, u, (0, .75, .5, .25), .52, .66, .07, (.3, .7), .4, lambda u: dict(dz=-.13, neck=.75, head=-.45, tail=.1, bend=.05 * s2(u, 1, .2))))
    B('howl', 3.2, lambda P, u: (lambda k: (q.body(P, pitch=-.06 * k, neck=-.55 * k, head=-.55 * k, jaw=.28 * k + .03 * k * s2(u, 6), tail=.1), q.plant(P)))(bump(0, .22, .82, 1, u))); save(q, 'wolf', [b, h, eyes('head', (.042, -.765, .982), .0125, (.30, .17, .03))])

def bear():
    q = Quad([(0, .62, 1.0), (0, .2, 1.10), (0, -.25, 1.16), (0, -.62, 1.08), (0, -.80, 1.08), (0, -.95, 1.08), (0, -1.27, .95)], [(.21, -.48, .90), (.24, -.33, .62), (.215, -.42, .28), (.21, -.42, .09), (.21, -.52, .03)], [(.18, .56, .90), (.235, .36, .56), (.21, .60, .28), (.20, .57, .08), (.20, .42, .03)], [(0, .84, .98), (0, .92, .93), (0, .95, .87)], ((0, -1.02, .98), (0, -1.22, .87)), half=.36)
    b = Body(q.r, 'being_fur', .021, 7000, .12)
    for bn, p, r in (('hips', (0, .52, .92), (.31, .36, .33)), ('spine', (0, .08, .92), (.35, .42, .37)), ('chest', (0, -.36, .94), (.33, .36, .37)), ('chest', (0, -.38, 1.19), (.17, .3, .17)), ('neck1', (0, -.68, 1.02), (.23, .24, .24))): b.ball(bn, p, r)
    b.cone('neck2', (0, -.72, 1.04), (0, -.94, 1.06), .22, .18).ball('head', (0, -1.0, 1.07), (.155, .17, .145), k=.06).cone('head', (0, -1.08, 1.02), (0, -1.215, .98), .092, .07, k=.05).ball('head', (0, -1.278, .995), (.036, .024, .028), k=.012).cone('jaw', (0, -1.05, .945), (0, -1.205, .90), .075, .042, k=.015).ball('head', (.09, -1.03, 1.03), (.07, .09, .08), k=.05).ball('head', (.05, -1.12, 1.10), (.035, .05, .025), k=.03).ball('head', (.125, -.95, 1.205), (.052, .03, .055), k=.025).ball('head', (.132, -.985, 1.21), (.03, .02, .034), k=.01, sub=True)
    q.legs(b, [.19, .145, .115, .10, .085], [.22, .17, .115, .10, .085], fm=[(0, .3, (.12, .18, .2), (0, 0, 0)), (1, .3, (.105, .13, .17), (0, .02, 0))], hm=[(0, .4, (.15, .24, .24), (0, .03, 0))], k=.10); toes(b, q, 5, .17, .042, .03)
    b.ball('hd.L', (.20, .52, .05), (.075, .13, .05)); b.path(['tail1', 'tail2'], [(0, .82, .98), (0, .9, .92), (0, .93, .87)], [.06, .05, .03])
    b.paint = coat((.085, .050, .028), (.05, .032, .02), (.115, .072, .04), (.028, .019, .013), rules=((lambda v, N: ss(-1.262, -1.28, v[:, 1]) * ss(.97, .985, v[:, 2]), BLACK), (lambda v, N: .7 * ss(-1.10, -1.18, v[:, 1]), (.19, .13, .08))), zb=.55, zt=1.2, f=4.)
    b.fur(3600, lambda p: .10 + (.05 if p[1] < -.3 and p[1] > -.9 else 0) + (.03 if p[2] < .75 else 0), .42, lambda p, n: (0, .7, -1), where=lambda p, n: ss(.28, .45, p[:, 2]) * ss(-1.12, -.98, p[:, 1]) + .05, lift=.2)
    h = Hard('being_horn'); claws(h, q, 5, .165, .085, .013, .075, (.1, .08, .06)); teeth(h, [((.038, -1.225, .94), -1)], .055, .011); teeth(h, [((.032, -1.205, .905), 1)], .048, .010, 'jaw'); teeth(h, [((.042 + .005 * i, -1.19 + .03 * i, .935), -1) for i in range(4)], .02, .009)
    B = q.clips(dict(S=.80, d=.64, v=1.15, lift=.10, ph=(0, .72, .5, .22), neck=.25), dict(S=1.6, d=.3, v=8.4, lift=.24, dz=-.05, bob=.08, flex=.14, neck=.3, head=-.2, tail=0.), .95, .25, 'bite', 1.3, ('attack',))
    def rear(P, k, sway=0.): q.body(P, dy=.20 * k, dz=.12 * k, pitch=-1.05 * k, neck=.35 * k, head=.75 * k, jaw=.55 * k, bend=sway); [q.foot(P, 'h', sd) for sd in (1, -1)]
    def roar(P, u):
        k = bump(0, .25, .75, 1, u); rear(P, k, .06 * s2(u, 3) * k)
        for sd in (1, -1): S = '.L' if sd > 0 else '.R'; f = Pose(q.r); q.body(f); q.foot(f, 'f', sd); [P.q.__setitem__(x + S, f.q[x + S].slerp(Euler(e).to_quaternion(), k)) for x, e in (('fa', (.1, 0, 0)), ('fb', (-.6, 0, 0)), ('fc', (.3, 0, 0)), ('fd', (.7, 0, 0)))]
    B('roar', 2.8, roar)
    def swipe(P, u):
        k = curve([(0, dict(a=0., r=0.)), (.35, dict(a=1., r=1.)), (.55, dict(a=-1., r=.35)), (.75, dict(a=-.6, r=.1)), (1, dict(a=0., r=0.))], u); a, r = k['a'], k['r']; q.body(P, dy=-.35 * (1 - abs(a)) * (u > .3), pitch=-.32 * r, dz=.05 * r, yaw=.18 * a, neck=.1 * r, jaw=.5 * r, head=-.1 * r); [q.foot(P, 'h', sd, toe=.1 * r) for sd in (1, -1)]; q.foot(P, 'f', 1, y=-.12 * r, z=.12 * r, can=.4 * r); q.foot(P, 'f', -1, y=-.55 * r - .35 * (u > .4) * max(0, 1 - abs(a)), z=.75 * r, can=-1.1 * r, x=.30 * max(a, 0) - .35 * max(-a, 0) * (r > .12))
    B('attack', 1.15, swipe); save(q, 'bear', [b, h, eyes('head', (.068, -1.135, 1.095), .0155)])

def hoarback():
    """Shaggy giant of the snowfields: a tusked grazer with a high shoulder hump."""
    q = Quad([(0, 1.05, 1.95), (0, .35, 2.25), (0, -.45, 2.45), (0, -1.05, 2.35), (0, -1.25, 2.38), (0, -1.45, 2.40), (0, -2.0, 2.1)], [(.42, -.75, 1.75), (.46, -.55, 1.20), (.42, -.68, .62), (.42, -.68, .2), (.42, -.78, .06)], [(.36, .95, 1.7), (.44, .70, 1.12), (.40, .95, .62), (.40, .93, .2), (.40, .83, .06)], [(0, 1.55, 1.95), (0, 1.72, 1.6), (0, 1.76, 1.2), (0, 1.75, .85)], ((0, -1.55, 1.95), (0, -1.85, 1.75)), half=.75)
    T = [(0, -1.92, 1.98), (0, -2.10, 1.62), (0, -2.15, 1.22), (0, -2.10, .82), (0, -2.2, .48), (0, -2.38, .32)]
    r = q.r; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.object.mode_set(mode='OBJECT'); r.chain(['trunk%d' % i for i in range(1, 6)], T, 'head'); bpy.data.objects.remove(r.arm); r.make()
    b = Body(r, 'being_fur', .042, 8000, .25)
    for bn, p, rr in (('hips', (0, .90, 1.68), (.62, .70, .66)), ('spine', (0, .2, 1.75), (.74, .85, .78)), ('chest', (0, -.62, 1.85), (.70, .70, .80)), ('chest', (0, -.55, 2.42), (.36, .60, .42)), ('neck1', (0, -1.15, 2.1), (.45, .4, .5)), ('head', (0, -1.62, 2.22), (.40, .42, .47)), ('head', (0, -1.55, 2.62), (.24, .27, .24))): b.ball(bn, p, rr)
    b.cone('jaw', (0, -1.55, 1.93), (0, -1.84, 1.74), .2, .1, k=.1).path(['trunk%d' % i for i in range(1, 6)], T, [.22, .17, .135, .11, .095, .08], k=.08).ball('head', (.27, -1.85, 1.98), (.11, .16, .13), k=.08).ball('head', (.45, -1.45, 2.22), (.06, .15, .20), (0, .25, .3), k=.05)
    q.legs(b, [.42, .30, .23, .23, .22], [.42, .31, .22, .22, .21], fm=[(0, .3, (.28, .38, .42), (0, 0, 0))], hm=[(0, .4, (.32, .45, .48), (0, 0, 0))], k=.18); b.path(['tail1', 'tail2', 'tail3'], [(0, 1.5, 1.95), (0, 1.70, 1.6), (0, 1.75, 1.2), (0, 1.74, .9)], [.10, .06, .045, .03])
    b.paint = coat((.072, .040, .022), (.035, .021, .013), (.10, .060, .034), (.03, .020, .014), n=.45, f=2.4, rules=((lambda v, N: ss(-1.95, -2.05, v[:, 1]) * .7, (.045, .034, .027)),), zb=.9, zt=2.3)
    b.fur(5200, lambda p: .22 + (.32 if p[2] < 1.75 and p[2] > .8 and p[1] > -1.4 else 0) + (.16 if p[1] < -1.0 and p[2] < 2.1 and p[1] > -1.8 else 0), .30, lambda p, n: (0, .22, -1), where=lambda p, n: ss(.55, .95, p[:, 2]) * ss(-1.95, -1.8, p[:, 1]) * (1 + 1.6 * (p[:, 2] < 1.6)) + .06 * (p[:, 2] > .2), lift=.13, bend=.12)
    h = Hard('being_horn'); P = [V((.25 + .42 * math.sin(t * 2.2), -1.95 - 1.15 * math.sin(t * 1.75), 1.88 - .95 * math.sin(t * 1.9) + 1.25 * t ** 2.6)) for t in [i / 13 for i in range(14)]]; h.tube('head', P, [.105 * (1 - i / 13) ** .55 + .006 for i in range(14)], (.42, .34, .22), (.55, .49, .38), 9)
    for J, n in ((q.front, 'fd.L'), (q.hind, 'hd.L')):
        for i in range(4): a = (i - 1.5) * .5; h.ball(n, (J[4][0] + math.sin(a) * .2, J[4][1] - math.cos(a) * .13, .05), (.05, .035, .055), (.12, .1, .075))
    ob = q.body
    def body(P, trunk=0., **kw): ob(P, **kw); sw = kw.get('nyaw', 0) + kw.get('bend', 0); [P.rot('trunk%d' % (i + 1), .05 * trunk + kw.get('head', 0) * -.1 + .06 * math.sin(i * .9 + sw * 8), 0, sw * (.35 + .1 * i)) for i in range(5)]
    q.body = body
    B = q.clips(dict(S=1.25, d=.68, v=1.15, lift=.16, can=(.18, .45), ph=(0, .77, .5, .27)), dict(S=1.75, d=.45, v=4.6, lift=.26, can=(.25, .7), ph=(0, .77, .5, .27), dz=-.02, bob=.04, pitch=.03, flex=.02, neck=.0, head=0., tail=-.2), .22, .25, 'gore', 1.6, ('graze', 'attack'))
    def eat(P, u):
        k = .5 - .5 * math.cos(2 * pi * u); body(P, neck=.12, head=.1 * k, jaw=.12 * (1 + s2(u, 5)) * (1 - k)); q.plant(P)
        for i in range(5): P.rot('trunk%d' % (i + 1), .22 * k * (1 if i < 3 else 2.2) - .03, 0, .1 * s2(u))
    B('graze', 6., eat)
    def gore(P, u):
        k = curve([(0, dict(a=0., f=0.)), (.4, dict(a=1., f=-.3)), (.58, dict(a=-1., f=1.)), (.75, dict(a=-.8, f=.8)), (1, dict(a=0., f=0.))], u); a, f = k['a'], k['f']; body(P, dy=-.5 * f, dz=-.08 * abs(a), pitch=.06 * a, neck=.3 * a, head=.35 * a, nyaw=.2 * f); q.plant(P, fl=dict(y=-.45 * max(f, 0)), fr=dict(y=-.2 * max(f, 0)))
        for i in range(5): P.rot('trunk%d' % (i + 1), -.45 * max(-a, 0) + .1 * max(a, 0))
    B('attack', 1.9, gore)
    B('roar', 3.2, lambda P, u: (lambda k: (body(P, neck=-.22 * k, head=-.35 * k, jaw=.35 * k, pitch=-.03 * k), q.plant(P), [P.rot('trunk%d' % (i + 1), (-.75 if i < 3 else -.35) * k, 0, .06 * s2(u, 3) * k) for i in range(5)]))(bump(0, .3, .75, 1, u))); save(q, 'hoarback', [b, h, eyes('head', (.355, -1.80, 2.32), .035)])

def fenmaw():
    """Ambush hunter of the swamp: a broad, slick body, sprawling legs and a mouth as wide as its head."""
    q = Quad([(0, .55, .42), (0, .15, .48), (0, -.25, .47), (0, -.55, .45), (0, -.68, .46), (0, -.80, .47), (0, -1.45, .42)], [(.27, -.42, .40), (.56, -.36, .42), (.60, -.50, .14), (.61, -.54, .06), (.64, -.68, .02)], [(.22, .52, .36), (.54, .38, .44), (.58, .62, .20), (.60, .58, .06), (.64, .42, .02)], [(0, .75, .40), (0, 1.10, .34), (0, 1.48, .26), (0, 1.88, .20), (0, 2.25, .18)], ((0, -.78, .36), (0, -1.40, .24)), half=.30, pole_f=(.7, .5, .8), pole_h=(.8, -.4, .8))
    b = Body(q.r, 'being_slick', .020, 7000, .10); b.disp = lambda P: .016 * ss(.52, .75, vnoise(P, 11, 2)) * ss(.25, .45, P[..., 2]) + .008 * (fbm(P, 6, 1) - .5)
    for bn, p, r in (('hips', (0, .48, .36), (.28, .36, .24)), ('spine', (0, .05, .36), (.36, .45, .28)), ('chest', (0, -.40, .37), (.36, .34, .27)), ('neck2', (0, -.68, .39), (.34, .26, .22)), ('head', (0, -.98, .44), (.36, .36, .15)), ('head', (0, -1.22, .41), (.31, .24, .10))): b.ball(bn, p, r)
    b.ball('jaw', (0, -.98, .29), (.345, .37, .11), k=.03).ball('jaw', (0, -1.2, .27), (.30, .22, .075), k=.05).ball('head', (.19, -1.0, .58), (.085, .1, .075), k=.05); b.path(['tail1', 'tail2', 'tail3', 'tail4'], [(0, .68, .38), (0, 1.10, .33), (0, 1.48, .27), (0, 1.88, .22), (0, 2.22, .19)], [.22, .15, .10, .06, .02], sq=(.6, 1, 1.25))
    for i in range(9): y = .55 + i * .19; b.ball('tail%d' % min(4, max(1, 1 + i // 2)) if i > 0 else 'hips', (0, y, .62 - .045 * i), (.02, .12, .12 - .006 * i), k=.05)
    q.legs(b, [.14, .10, .075, .06, .04], [.17, .115, .08, .06, .04], k=.06)
    for n, J in (('fd.L', q.front), ('hd.L', q.hind)):
        for i in range(4): a = (i - 1.2) * .42 + .25; t = V(J[3]); b.cone(n, t, t + V((math.sin(a) * .22, -math.cos(a) * .22, -.035)), .04, .022, k=.03).ball(n, t + V((math.sin(a) * .23, -math.cos(a) * .23, -.035)), .03, k=.015)
    def paint(v, N, c):
        c = mix(np.array([.052, .058, .026]), np.array([.022, .027, .015]), ss(.42, .6, fbm(v, 5, 3))); c = mix(c, np.array([.20, .17, .09]), ss(.05, -.6, N[:, 2])); c = mix(c, np.array([.13, .10, .03]), .6 * ss(.62, .74, vnoise(v, 11, 2)) * ss(0, .5, N[:, 2])); lip = np.exp(-((v[:, 2] - .355) / .025) ** 2) * ss(-.78, -.9, v[:, 1]); return mix(c, np.array([.16, .06, .045]), lip * .75) * (.75 + .5 * fbm(v, 14, 7))[:, None]
    b.paint = paint; h = Hard('being_horn'); t = []
    for i in range(11): a = (i + .3) / 10.8 * 1.5; t.append(((.315 * math.sin(a), -1.05 - .385 * math.cos(a), .365), -1))
    teeth(h, t, .055, .012); teeth(h, [((p[0] * .94, p[1] + .02, .325), 1) for p, _ in t], .045, .011, 'jaw')
    e = Hard('being_eye'); e.ball('head', (.215, -1.055, .60), .05, (.35, .22, .03), seg=12, fn=lambda v, n: np.where((np.abs(v[:, 2] - .60) < .010)[:, None], BLACK, (.33, .2, .03)))
    ob = q.body
    def body(P, wave=0., **kw): kw.setdefault('tyaw', 0); ob(P, **kw); [P.rot('tail%d' % (i + 1), kw.get('tail', 0), 0, .16 * math.sin(wave * 2 * pi - i * 1.1)) for i in range(4)]
    q.body = body
    B = q.clips(dict(S=.55, d=.64, v=.75, lift=.10, can=(.25, .5)), dict(S=.95, d=.46, v=4.4, lift=.16, can=(.3, .6), ph=(0, .5, .5, 0), dz=0., bob=.03, pitch=.03, flex=.03, neck=0., head=0., tail=0.), .1, .1, 'bite', .8, ('walk_75', 'run_440', 'attack', 'die', 'graze'))
    for n, S, d, v, l, ph, bd in (('walk', .55, .64, .75, .10, (0, .75, .5, .25), .16), ('run', .95, .46, 4.4, .16, (0, .55, .5, .05), .24)): B('%s_%d' % (n, v * 100 + .5), S / (d * v), lambda P, u, S=S, d=d, l=l, ph=ph, bd=bd: q.gait(P, u, ph, S, d, l, (.25, .5), .3, lambda u: dict(dz=.02 * s2(u, 2), yaw=bd * .5 * s2(u, 1, .1), bend=-bd * s2(u, 1, .1), wave=u, nyaw=bd * .7 * s2(u, 1, .1))))
    B('swim_260', 1.1, lambda P, u: (body(P, wave=u, yaw=.12 * s2(u), bend=-.2 * s2(u), nyaw=.12 * s2(u)), [P.rot(x + S, 1.0 if x[1] == 'a' else .4, 0, (-.7 if S == '.L' else .7) if x[1] == 'a' else 0) for x in ('fa', 'fb', 'ha', 'hb') for S in ('.L', '.R')]))
    B('hide', 5., lambda P, u: (body(P, dz=-.20 + .006 * s2(u), head=-.03, wave=u), q.plant(P, f=dict(x=.06), h=dict(x=.06))))
    def snap(P, u): k = curve([(0, dict(a=0., f=0., j=0.)), (.28, dict(a=-1., f=-.35, j=.9)), (.48, dict(a=1., f=1., j=1.)), (.56, dict(j=0.)), (.75, dict(a=.4, f=.7, j=0.)), (1, dict(a=0., f=0., j=0.))], u); f = k['f']; body(P, dy=-.6 * f, dz=.10 * max(f, 0) - .06 * max(-k['a'], 0), pitch=-.10 * max(k['a'], 0), head=-.45 * k['j'], jaw=.65 * k['j'], wave=u); q.plant(P, f=dict(y=-.45 * max(f, 0), z=.08 * math.sin(pi * max(f, 0))), h=dict(toe=.3 * max(f, 0)))
    B('attack', 1.0, snap)
    B('die', 1.6, lambda P, u: (lambda k: (body(P, dz=-.22 * k, roll=.22 * k, head=.12 * k, jaw=.3 * k, wave=.2), q.plant(P, f=dict(x=.12 * k, y=-.1 * k), h=dict(x=.12 * k, y=.15 * k))))(float(ss(0, .55, u)))); save(q, 'fenmaw', [b, h, e])

# ------------------------------------------------------------------ the forest monster
def hollow():
    """The Hollow: a starved, bark-skinned thing with a stag's skull for a face."""
    r = Rig(); r.bone('root', (0, 0, 0), (0, 0, .2)); r.chain(['hips', 'spine', 'chest', 'neck', 'head'], [(0, .05, 1.35), (0, .08, 1.62), (0, .02, 1.90), (0, -.12, 2.18), (0, -.22, 2.36), (0, -.62, 2.26)], 'root'); r.bone('jaw', (0, -.28, 2.27), (0, -.58, 2.14), 'head')
    H = [(.13, .05, 1.32), (.17, -.10, .86), (.16, .14, .46), (.16, .06, .10), (.17, -.14, .03)]; A = [(.25, -.04, 2.08), (.47, .03, 1.62), (.52, -.10, 1.14), (.54, -.16, .92)]; r.chain(['ha.L', 'hb.L', 'hc.L', 'hd.L'], H, 'hips'); r.chain(['fa.L', 'fb.L', 'fc.L'], A, 'chest'); r.make()
    b = Body(r, 'being_bark', .0165, 9000, .05); b.disp = lambda P: .017 * (1 - 3 * np.abs(fbm(P * np.array([1, 1, .22]), 13, 2, 2) - .5)) + .006 * vnoise(P, 40, 2)
    b.ball('hips', (0, .05, 1.36), (.155, .115, .12)).ball('spine', (0, .07, 1.58), (.10, .08, .2)).ball('chest', (0, -.0, 1.90), (.20, .155, .22)).cone('chest', (-.22, -.02, 2.08), (.22, -.02, 2.08), .07, mirror=False).path('neck', [(0, -.03, 2.12), (0, -.16, 2.28), (0, -.24, 2.35)], [.085, .062, .05])
    for i in range(5): z = 1.76 + i * .065; b.path('chest', [(.02, .13, z + .03), (.15 + .008 * i, .06, z), (.16 + .008 * i, -.08, z - .03), (.03, -.15, z - .035)], [.016, .018, .017, .012], k=.012)
    for i in range(9): z = 1.45 + i * .085; b.ball('spine' if z < 1.8 else 'chest', (0, .155 - max(0, z - 1.85) * .28, z), (.018, .04, .022), k=.02)
    b.path(['ha.L', 'hb.L', 'hc.L', 'hd.L'], H, [.085, .06, .042, .038, .03]).ball('ha.L', V(H[0]).lerp(V(H[1]), .4), (.07, .09, .16)).ball('hb.L', V(H[1]).lerp(V(H[2]), .3), (.05, .065, .11)); b.path(['fa.L', 'fb.L', 'fc.L'], A, [.062, .045, .036, .034]).ball('fa.L', V(A[0]).lerp(V(A[1]), .35), (.052, .058, .12)); b.ball('fc.L', (.535, -.13, 1.02), (.035, .055, .1))
    for i in range(3): a = (i - 1) * .38; b.cone('hd.L', H[3], (.17 + math.sin(a) * .2, -.14 - math.cos(a) * .07, .03), .036, .02)
    b.paint = lambda v, N, c: mix(mix(np.array([.040, .033, .026]), np.array([.10, .082, .062]), ss(.4, .7, fbm(v * np.array([1, 1, .2]), 14, 1))), np.array([.035, .055, .018]), .65 * ss(.45, .65, fbm(v, 5, 9)) * ss(-.2, .7, N[:, 2]))
    b.fur(420, lambda p: .22 if p[2] > 1.85 else .13, .30, lambda p, n: (0, .2, -1), where=lambda p, n: 1. * (p[:, 1] > -.05) * (p[:, 2] > 1.75) * (p[:, 2] < 2.35) + .7 * (p[:, 2] < 1.42) * (p[:, 2] > 1.2), lift=.18, tint=.7)
    s = Body(r, 'being_horn', .0085, 3600, .02, BONE); s.ball('head', (0, -.27, 2.37), (.088, .11, .085)).cone('head', (0, -.33, 2.355), (0, -.60, 2.265), .06, .03, k=.03).cone('head', (.045, -.34, 2.335), (.026, -.56, 2.265), .022, .014, k=.015).ball('head', (.055, -.325, 2.375), (.033, .05, .030), k=.012).ball('head', (.074, -.345, 2.378), (.030, .030, .026), k=.008, sub=True).ball('head', (.012, -.60, 2.285), (.012, .05, .014), k=.006, sub=True).cone('jaw', (.045, -.30, 2.275), (.014, -.55, 2.175), .016, .011, k=.01); s.disp = lambda P: .003 * (fbm(P, 40, 2) - .5)
    s.paint = lambda v, N, c: mix(np.array([.46, .40, .30]), np.array([.13, .095, .06]), ss(.42, .72, fbm(v, 18, 3)))
    h = Hard('being_horn'); teeth(h, [((.022 + .004 * i, -.54 + .035 * i, 2.255 + .01 * i), -1) for i in range(5)], .045, .008); teeth(h, [((.017 + .004 * i, -.525 + .035 * i, 2.195 + .012 * i), 1) for i in range(5)], .035, .007, 'jaw'); C, Tp = (.10, .075, .05), (.32, .26, .19)
    m = [(.04, -.24, 2.43), (.13, -.17, 2.56), (.28, -.12, 2.68), (.42, -.18, 2.83), (.46, -.30, 3.02), (.40, -.40, 3.16)]; h.tube('head', m, [.03, .027, .024, .02, .015, .004], C, Tp, 7, ridges=.12)
    for i, d in ((1, (.0, -.2, .14)), (2, (.05, -.2, .2)), (2, (.15, .1, .08)), (3, (.2, .02, .12)), (4, (.17, -.02, .16)), (3, (-.05, .05, .25))): p = V(m[i]); h.tube('head', [p, p + V(d) * .6, p + V(d) + V((0, 0, .05))], [.017, .012, .003], C, Tp, 5)
    for i in range(4):
        x = (i - 1.5) * .026; p = V(A[3]) + V((.01, -.02 + x * 1.3, 0)); h.tube('fc.L', [p + V((0, 0, .04)), p + V((.02, x * .5, -.09)), p + V((.0, x * .9 - .03, -.20)), p + V((-.05, x - .05, -.31))], [.014, .012, .010, .002], (.05, .042, .035), (.02, .017, .014), 5)
    for i in range(3): a = (i - 1) * .38; t = V((.17 + math.sin(a) * .2, -.14 - math.cos(a) * .07, .03)); h.tube('hd.L', [t, t + V((math.sin(a) * .05, -.06, .01)), t + V((math.sin(a) * .08, -.12, -.03))], [.018, .013, .002], CLAW, sides=5)
    g = Hard('being_glow').ball('head', (.064, -.342, 2.377), .0135, (1, .5, .15), seg=8); BK = lambda n, l, f: bake(r, n, l, f)
    def leg(P, sd, y=0., z=0., can=0., toe=0., x=0.):
        S = '.L' if sd > 0 else '.R'; mm = lambda p: V((p[0] * sd, p[1], p[2])); an, tp, wr = mm(H[3]), mm(H[4]), mm(H[2]); qq = Euler((toe, 0, 0)).to_quaternion(); a = tp + qq @ (an - tp) + V((x * sd, y, z)); c = Euler((can, 0, 0)).to_quaternion(); P.ik('ha' + S, 'hb' + S, 'hc' + S, a + c @ (wr - an), (.15 * sd, -1, 0), c); P.q['hd' + S] = c.inverted() @ qq
    def up(P, dz=-.06, lean=.18, yaw=0., head=0., hyaw=0., jaw=.1, dx=0., dy=0., hroll=0., twist=0.): P.move('hips', dx, dy, dz); P.rot('hips', lean * .5, 0, yaw); P.rot('spine', lean * .7, 0, twist * .5); P.rot('chest', lean * .5, 0, twist * .5); P.rot('neck', -lean * .8, 0, hyaw * .4); P.rot('head', -lean * .7 + head, hroll, hyaw * .6); P.rot('jaw', jaw)
    def arms(P, l=(0, .1, -.4), rr=(0, .1, -.4)):
        for S, sd, a in (('.L', 1, l), ('.R', -1, rr)): P.rot('fa' + S, a[0], -sd * a[1], 0); P.rot('fb' + S, a[2]); P.rot('fc' + S, -.15)
    def idle(P, u): up(P, -.06 + .012 * s2(u), .2, head=.05, hyaw=.35 * s2(u, 1, .2), hroll=.25 * bump(.3, .45, .6, .75, u), jaw=.08 + .06 * s2(u, 2)); [leg(P, sd, -.06 * sd) for sd in (1, -1)]; arms(P, (.05 * s2(u), .05, -.45), (.05 * s2(u, 1, .3), .05, -.45))
    BK('idle', 5.5, idle); BK('hide', 7., lambda P, u: (up(P, -.02, .02, head=.0, jaw=0., hyaw=.05 * s2(u)), [leg(P, sd) for sd in (1, -1)], arms(P, (-.0, .55, -.1), (.0, .55, -.1))))
    def go(P, u, S, d, lift, lean, dz, arm):
        up(P, dz + .035 * math.cos(4 * pi * u - 4 * pi * d / 2), lean, yaw=.12 * math.cos(2 * pi * u), twist=-.3 * math.cos(2 * pi * u), head=.05, jaw=.12 if arm < .7 else .45, dx=.04 * s2(u, 1, .4))
        for sd in (1, -1):
            v = (u + (0 if sd > 0 else .5)) % 1
            if v < d: k = v / d; leg(P, sd, -S / 2 + S * k, 0, .35 * (k - .5), .4 * float(ss(.6, 1, k)))
            else: k = (v - d) / (1 - d); e = k * k * (3 - 2 * k); leg(P, sd, S / 2 - S * e, lift * math.sin(pi * k), .17 - .35 * e + .7 * math.sin(pi * k), .4 * (1 - e) + .4 * math.sin(pi * k))
        c = math.cos(2 * pi * u); arms(P, (arm * c - .15, .1, -.5 - .3 * arm), (-arm * c - .15, .1, -.5 - .3 * arm))
    BK('walk_150', 1.05 / (.62 * 1.5), lambda P, u: go(P, u, 1.05, .62, .14, .28, -.10, .3)); BK('run_830', 1.75 / (.33 * 8.3), lambda P, u: go(P, u, 1.75, .33, .34, .75, -.24, .9)); BK('stalk_90', .75 / (.68 * .9), lambda P, u: go(P, u, .75, .68, .12, .65, -.34, .15))
    def claw(P, u): k = curve([(0, dict(a=0., f=0.)), (.36, dict(a=1., f=.1)), (.54, dict(a=-1., f=1.)), (.72, dict(a=-.8, f=.9)), (1, dict(a=0., f=0.))], u); a, f = k['a'], k['f']; up(P, -.10 - .14 * f, .25 + .4 * f, yaw=-.25 * a, twist=-.6 * a, jaw=.6 * abs(a), dy=-.35 * f, head=-.1); leg(P, 1, -.55 * f, .1 * math.sin(pi * f)); leg(P, -1, .12, 0, .1, .4 * f); arms(P, (.3 * a, .3, -.7), (-2.4 * max(a, 0) - 1.0 * f - .2, .25 * a, -.9 * max(a, 0) - .25))
    BK('attack', 1.05, claw); BK('roar', 2.6, lambda P, u: (lambda k: (up(P, -.05 * k - .05, .2 - .5 * k, head=-.35 * k, jaw=.1 + .7 * k + .05 * s2(u, 9) * k), [leg(P, sd, -.12 * sd) for sd in (1, -1)], arms(P, (.35 * k, .1 + .8 * k, -.8 * k - .3), (.35 * k, .1 + .8 * k, -.8 * k - .3))))(bump(0, .25, .8, 1, u)))
    BK('hurt', .5, lambda P, u: (lambda k: (up(P, -.1 - .1 * k, .2 - .35 * k, twist=.5 * k, hyaw=.5 * k, jaw=.5 * k, dy=.12 * k), [leg(P, sd, .06 * sd) for sd in (1, -1)], arms(P, (-.5 * k, .3 * k + .1, -.8), (-.2 * k, .5 * k + .1, -.6))))(math.sin(pi * u)))
    def die(P, u): k = curve([(0, dict(d=0., f=0.)), (.4, dict(d=1., f=.05)), (.85, dict(f=1.)), (1, dict(d=1., f=1.))], u); d, f = k['d'], k['f']; P.rot('root', 1.35 * f); P.move('root', 0, -.1 * f, .12 * f); P.move('hips', 0, .1 * d * (1 - f), -.75 * d * (1 - f)); P.rot('spine', .5 * d - .4 * f); P.rot('chest', .3 * d - .3 * f); P.rot('head', .3 * d - .5 * f, .5 * f); P.rot('jaw', .4 * d); [(P.rot('ha' + S, -1.2 * d * (1 - f) - .1 * f), P.rot('hb' + S, 2.0 * d * (1 - f) + .3 * f), P.rot('hc' + S, -.9 * d * (1 - f)), P.rot('fa' + S, -.5 * d - 1.4 * f, (-.5 if S == '.L' else .5) * d), P.rot('fb' + S, -.5 * d)) for S in ('.L', '.R')]
    BK('die', 1.9, die); save(r, 'hollow', [b, s, h, g])

# ------------------------------------------------------------------ many legs
class Bug:
    """legs: list of (name, hip, knee, tip). Two-bone legs with planted tips."""
    def __init__(s, bones, legs):
        s.r = Rig(); s.r.bone('root', (0, 0, 0), (0, 0, .1)); s.legs = legs
        for n, h, t, p in bones: s.r.bone(n, h, t, p)
        for n, a, k, t in legs: s.r.chain([n + 'a.L', n + 'b.L', n + 'c.L'], [a, k, t, V(t) + V((.02, 0, -.02))], 'body')
        s.r.make()
    def feet(s, P, fn):
        for i, (n, a, k, t) in enumerate(s.legs):
            for sd in (1, -1): S = '.L' if sd > 0 else '.R'; o = fn(i, sd); P.ik(n + 'a' + S, n + 'b' + S, n + 'c' + S, V((t[0] * sd, t[1], t[2])) + V(o), (sd * .6, (k[1] - a[1]) * .5, 1))
    def walk(s, P, u, S, d, lift, axis=(0, -1), groups=None):
        def f(i, sd):
            v = (u + (.5 if (i + (sd > 0)) % 2 else 0) + .04 * i) % 1
            if v < d: k = v / d; m, z = S / 2 - S * k, 0
            else: k = (v - d) / (1 - d); e = k * k * (3 - 2 * k); m, z = -S / 2 + S * e, lift * math.sin(pi * k)
            return (axis[0] * m, axis[1] * m, z)
        s.feet(P, f)

def ashback():
    """Plated burrower of the wasteland, as long as a horse, with crushing jaws."""
    L = [('l1', (.28, -.42, .55), (.78, -.78, .86), (1.02, -1.02, .0)), ('l2', (.32, -.08, .55), (.92, -.10, .92), (1.24, -.12, .0)), ('l3', (.28, .28, .55), (.80, .62, .88), (1.05, .98, .0))]
    q = Bug([('body', (0, .2, .62), (0, -.4, .62), 'root'), ('head', (0, -.62, .56), (0, -.98, .48), 'body'), ('ab1', (0, .4, .64), (0, .9, .66), 'body'), ('ab2', (0, .9, .66), (0, 1.35, .52), 'ab1'), ('man.L', (.13, -.98, .44), (.10, -1.42, .36), 'head'), ('ant.L', (.12, -.95, .60), (.35, -1.5, .85), 'head')], L)
    b = Body(q.r, 'being_shell', .019, 9000, .05); b.disp = lambda P: .012 * ss(.55, .8, vnoise(P, 9, 1)) + .006 * (fbm(P, 16, 4) - .5)
    for bn, p, r in (('body', (0, -.18, .55), (.36, .5, .24)), ('ab1', (0, .55, .56), (.40, .5, .29)), ('ab2', (0, 1.05, .50), (.30, .42, .23)), ('head', (0, -.80, .50), (.25, .26, .18))): b.ball(bn, p, r)
    for i, (bn, y, z, w) in enumerate((('body', -.52, .62, .38), ('body', -.22, .68, .46), ('body', .10, .72, .50), ('ab1', .42, .74, .51), ('ab1', .74, .70, .47), ('ab2', 1.03, .62, .39), ('ab2', 1.30, .50, .27))): b.ball(bn, (0, y, z - .035), (w, .235, .255), (.30, 0, 0), k=.006).ball(bn, (w * .5, y + .13, z + .09 - .02 * i), (.045, .1, .05), (-.5, 0, 0), k=.03)
    b.ball('head', (0, -.80, .60), (.27, .27, .13), (.15, 0, 0), k=.015).cone('head', (.10, -.9, .68), (.17, -1.08, .80), .05, .012, k=.03).ball('head', (.0, -1.0, .46), (.17, .08, .09), k=.03)
    for n, a, k, t in L: a, k, t = V(a), V(k), V(t); b.path([n + 'a.L', n + 'a.L', n + 'b.L', n + 'b.L'], [a, a.lerp(k, .6), k, k.lerp(t, .55), t], [.095, .075, .065, .050, .012], k=.03).ball(n + 'a.L', a.lerp(k, .5) + V((0, 0, .03)), (.09, .09, .07), k=.03).cone(n + 'b.L', k + V((0, 0, .02)), k + V((.10, 0, .12)), .04, .008, k=.02)
    b.path('man.L', [(.13, -.95, .44), (.27, -1.16, .42), (.25, -1.36, .39), (.09, -1.48, .37)], [.065, .06, .042, .008], k=.02).cone('man.L', (.25, -1.22, .41), (.15, -1.25, .40), .03, .006, k=.015).cone('man.L', (.25, -1.33, .39), (.13, -1.36, .385), .026, .006, k=.012)
    b.paint = lambda v, N, c: mix(mix(np.array([.055, .036, .028]), np.array([.16, .105, .07]), ss(.35, .75, fbm(v, 5, 2)) * ss(-.1, .7, N[:, 2])), np.array([.22, .16, .11]), .5 * ss(.6, .8, fbm(v, 12, 6)) * ss(.3, .9, N[:, 2])) * (.45 + .55 * ss(-.2, .5, N[:, 2] - .8 * N[:, 1]))[:, None] * (1 - .55 * ss(.3, .0, v[:, 2]))[:, None]
    h = Hard('being_shell'); h.tube('ant.L', [(.12, -1.0, .60), (.22, -1.2, .78), (.36, -1.45, .84), (.5, -1.72, .76)], [.014, .011, .008, .002], (.06, .04, .03), sides=5); g = Hard('being_glow').ball('head', (.165, -1.0, .55), .022, (1, .35, .1), seg=8).ball('head', (.20, -.95, .57), .015, (1, .35, .1), seg=8)
    BK = lambda n, l, f: bake(q.r, n, l, f); zero = lambda i, sd: (0, 0, 0)
    def body(P, dz=0., pitch=0., yaw=0., man=0., head=0., hyaw=0., ab=0., aby=0., dy=0., roll=0., u=0.):
        P.move('body', 0, dy, dz); P.rot('body', pitch, roll, yaw); P.rot('head', head, 0, hyaw); P.rot('ab1', ab * .6, 0, aby); P.rot('ab2', ab, 0, aby)
        for S, sd in (('.L', 1), ('.R', -1)): P.rot('man' + S, 0, 0, -sd * man * -1); P.rot('ant' + S, .12 * s2(u, 3, .2 * sd), 0, .12 * s2(u, 2, .3 * sd))
    BK('idle', 4., lambda P, u: (body(P, .012 * s2(u), hyaw=.12 * s2(u), man=.06 * s2(u, 4), ab=.03 * s2(u), u=u), q.feet(P, zero))); BK('graze', 3., lambda P, u: (body(P, -.10, .10, head=.25 + .06 * s2(u, 3), man=.22 * s2(u, 6), u=u), q.feet(P, zero)))
    BK('walk_130', .62 / (.55 * 1.3), lambda P, u: (body(P, .015 * s2(u, 2), yaw=.03 * s2(u), aby=-.05 * s2(u), u=u), q.walk(P, u, .62, .55, .22))); BK('run_640', 1.0 / (.42 * 6.4), lambda P, u: (body(P, .03 * s2(u, 2) + .03, -.05, .05 * s2(u), man=.3, aby=-.08 * s2(u), u=u), q.walk(P, u, 1.0, .42, .30)))
    def snap(P, u): k = curve([(0, dict(a=0., m=0.)), (.38, dict(a=-1., m=.65)), (.55, dict(a=1., m=.55)), (.62, dict(m=-.15)), (.8, dict(a=.6)), (1, dict(a=0., m=0.))], u); a = k['a']; body(P, .10 * max(-a, 0), -.22 * max(-a, 0) + .08 * max(a, 0), man=k['m'], dy=-.45 * max(a, 0) + .2 * max(-a, 0), head=-.2 * max(-a, 0), ab=.2 * max(-a, 0), u=u); q.feet(P, lambda i, sd: (0, 0, .45 * max(-a, 0)) if i == 0 else (0, 0, 0))
    BK('attack', 1.15, snap); BK('roar', 2.2, lambda P, u: (lambda k: (body(P, .22 * k, -.38 * k, man=.6 * k + .2 * k * s2(u, 9), head=-.3 * k, ab=.45 * k, u=u), q.feet(P, lambda i, sd: (sd * .15 * k, -.1 * k, (.75 + .06 * s2(u, 6)) * k) if i == 0 else (0, 0, 0))))(bump(0, .25, .8, 1, u)))
    BK('hurt', .4, lambda P, u: (body(P, -.12 * math.sin(pi * u), .05, .12 * math.sin(pi * u), man=.4 * math.sin(pi * u), dy=.1 * math.sin(pi * u)), q.feet(P, zero)))
    def die(P, u):
        k = float(ss(.1, .75, u)); P.rot('root', 0, pi * .97 * k); P.move('root', -.2 * math.sin(pi * k), 0, .80 * k + .35 * math.sin(pi * k)); P.rot('ab2', -.4 * k)
        for i, l in enumerate(L):
            for S, sd in (('.L', 1), ('.R', -1)): P.rot(l[0] + 'a' + S, 0, sd * -.55 * k, 0); P.rot(l[0] + 'b' + S, 0, sd * 1.15 * k, 0)
    BK('die', 1.5, die); save(q.r, 'ashback', [b, h, g])

def crab():
    L = [('l%d' % (i + 1), (.10, -.05 + .055 * i, .115), (.22 + .012 * (1.5 - abs(i - 1.5)), -.13 + .10 * i, .185), (.31 + .015 * (1.5 - abs(i - 1.5)), -.19 + .14 * i, 0)) for i in range(4)]
    q = Bug([('body', (0, .1, .12), (0, -.1, .12), 'root'), ('ca.L', (.10, -.12, .115), (.20, -.22, .14), 'body'), ('cb.L', (.20, -.22, .14), (.11, -.38, .12), 'ca.L'), ('cc.L', (.12, -.30, .14), (.07, -.40, .13), 'cb.L')], L)
    b = Body(q.r, 'being_shell', .0072, 4500, .02); b.disp = lambda P: .004 * ss(.55, .8, vnoise(P, 45, 1)) * (P[..., 2] > .11)
    b.ball('body', (0, 0, .118), (.165, .125, .055)).ball('body', (0, .01, .145), (.14, .10, .04))
    for i in range(6): a = -.95 + i * .38; b.cone('body', (.15 * math.cos(a) if i else .14, .11 * math.sin(a), .12), (.185 * math.cos(a), .14 * math.sin(a), .125), .012, .003, k=.008)
    for n, a, k, t in L: a, k, t = V(a), V(k), V(t); b.path([n + 'a.L', n + 'b.L', n + 'b.L'], [a, k, k.lerp(t, .5), t], [.021, .019, .014, .003], k=.01)
    b.path(['ca.L', 'cb.L'], [(.10, -.10, .115), (.20, -.21, .14), (.17, -.28, .135)], [.024, .028, .026], k=.012).ball('cb.L', (.155, -.30, .13), (.042, .06, .040), (0, 0, .45), k=.012).path('cb.L', [(.145, -.33, .115), (.115, -.39, .105), (.075, -.42, .108)], [.024, .016, .004], k=.01).path('cc.L', [(.15, -.33, .152), (.115, -.395, .15), (.072, -.425, .125)], [.02, .014, .003], k=.004)
    b.paint = lambda v, N, c: mix(mix(np.array([.17, .055, .03]), np.array([.07, .035, .03]), ss(.4, .7, fbm(v, 22, 2))), np.array([.42, .32, .2]), .9 * ss(.1, -.6, N[:, 2])) * (.8 + .4 * vnoise(v, 60, 3))[:, None]
    e = Hard('being_eye').ball('body', (.035, -.125, .165), .011, (.01, .008, .008), seg=8); h = Hard('being_shell').tube('body', [(.03, -.105, .14), (.035, -.123, .162)], [.007, .006], (.12, .05, .03), sides=5); BK = lambda n, l, f: bake(q.r, n, l, f); z = lambda i, sd: (0, 0, 0)
    def body(P, dz=0., pitch=0., up=0., open_=0., u=0., roll=0.):
        P.move('body', 0, 0, dz); P.rot('body', pitch, roll)
        for S, sd in (('.L', 1), ('.R', -1)): P.rot('ca' + S, -.9 * up, 0, sd * .25 * up); P.rot('cc' + S, -.5 * open_)
    BK('idle', 3., lambda P, u: (body(P, .004 * s2(u), up=.1 + .08 * s2(u), open_=.3 + .3 * s2(u, 2)), q.feet(P, z))); BK('graze', 2.4, lambda P, u: (body(P, -.02, .15, up=-.25 + .2 * s2(u), open_=.4 + .4 * s2(u, 3)), q.feet(P, z)))
    def crabfeet(P, u, S, d):
        R = Euler((0, 0, pi / 2)).to_matrix()
        for i, (n, a, k, t) in enumerate(L):
            for sd in (1, -1):
                v = (u + (.5 if (i + (sd > 0)) % 2 else 0)) % 1; SS = '.L' if sd > 0 else '.R'
                if v < d: m, zz = S / 2 - S * v / d, 0
                else: e = (v - d) / (1 - d); m, zz = -S / 2 + S * (e * e * (3 - 2 * e)), .045 * math.sin(pi * e)
                o = R @ V((-m, 0, 0)) + V((0, 0, zz)); P.ik(n + 'a' + SS, n + 'b' + SS, n + 'c' + SS, R @ V((t[0] * sd, t[1], t[2])) + V((0, -m, zz)), R @ V((sd * .6, (k[1] - a[1]) * .5, 1)))
    for n, S, d, v in (('walk', .10, .55, .45), ('run', .17, .42, 2.6)):
        BK('%s_%d' % (n, v * 100 + .5), S / (d * v), lambda P, u, S=S, d=d: (P.rot('root', 0, 0, pi / 2), body(P, .008 * s2(u, 2), up=.3, open_=.4), crabfeet(P, u, S, d)))
    BK('attack', .8, lambda P, u: (lambda k: (body(P, .02 * k, -.25 * k, up=1.2 * k, open_=1.2 * k * (u < .55)), q.feet(P, z)))(bump(0, .4, .6, 1, u))); BK('roar', 1.8, lambda P, u: (lambda k: (body(P, .025 * k, -.25 * k, up=1.3 * k, open_=.6 * k * (1 + s2(u, 5))), q.feet(P, z)))(bump(0, .2, .85, 1, u)))
    BK('hurt', .3, lambda P, u: (body(P, -.03 * math.sin(pi * u), .1), q.feet(P, z))); BK('die', .9, lambda P, u: (lambda k: (P.rot('root', 0, pi * k), P.move('root', -.06 * math.sin(pi * k), 0, .16 * k + .08 * math.sin(pi * k)), [(P.rot(l[0] + 'a' + S, 0, sd * -.5 * k), P.rot(l[0] + 'b' + S, 0, sd * 1.3 * k)) for l in L for S, sd in (('.L', 1), ('.R', -1))]))(float(ss(0, .7, u)))); save(q.r, 'crab', [b, e, h])

# ------------------------------------------------------------------ birds and fish
def fold_f(h, i, Q, wingc):
    a, tip = V(Q(.046 - .003 * i, .08 + .004 * i, .188 - .011 * i)), V(Q(.022 + .002 * i, .275 - .022 * i, .148 - .007 * i)); d = tip - a; s = V((0, .3, 1)).cross(d).normalized().cross(d.normalized()) * .013 * Q(1, 0, 0)[0]
    for m in (0, 1):
        P = [a - s, a + s, a + d * .7 + s, tip, a + d * .7 - s]; P = [V(mx(p)) if m else p for p in P]; n = (P[1] - P[0]).cross(P[2] - P[0]).normalized()
        for g in (1, -1): h.p.add([list(p + n * g * .0008) for p in P], [list(n * g)] * 5, [(0, 1, 2, 3, 4)[::g]], np.array([wingc(.95)] * 5) * (1 - .07 * i), {'body': 1})
def bird(name, sc, col, wingc, beak, span=.52, bl=.075, bh=.018):
    r = Rig(); Q = lambda *p: tuple(x * sc for x in p); r.bone('root', (0, 0, 0), Q(0, 0, .05)); r.chain(['body', 'neck', 'head'], [Q(0, .05, .165), Q(0, -.08, .20), Q(0, -.125, .245), Q(0, -.19, .25)], 'root'); r.bone('jaw', Q(0, -.15, .238), Q(0, -.2, .235), 'head'); r.bone('tail1', Q(0, .11, .155), Q(0, .30, .13), 'body')
    W = [Q(.045, -.05, .205), Q(.045 + span * .3, -.075, .212), Q(.045 + span * .56, -.03, .212), Q(.045 + span, .03, .21)]; r.chain(['w1.L', 'w2.L', 'w3.L'], W, 'body'); LG = [Q(.03, .02, .13), Q(.032, .0, .07), Q(.032, .01, .012), Q(.032, -.03, .004)]; r.chain(['ha.L', 'hb.L', 'hc.L'], LG, 'body'); r.make()
    b = Body(r, 'being_feather', .0066 * sc, 2200, .02 * sc); b.ball('body', Q(0, .02, .165), Q(.058, .115, .06), (.28, 0, 0)).ball('body', Q(0, -.055, .18), Q(.052, .06, .056)).cone('neck', Q(0, -.08, .20), Q(0, -.125, .24), .038 * sc, .032 * sc).ball('head', Q(0, -.14, .25), Q(.031, .038, .03)).cone('ha.L', Q(.03, .02, .14), Q(.032, .0, .08), .025 * sc, .011 * sc)
    wb = Body(r, 'being_feather', .0066 * sc, 700, .02 * sc); wb.path(['w1.L', 'w2.L', 'w3.L'], [W[0], W[1], W[2], tuple(V(W[2]).lerp(V(W[3]), .4))], [.02 * sc, .015 * sc, .011 * sc, .004 * sc], sq=(1, 1, .6)); wb.col = tuple(wingc(0))
    fb = Body(r, 'being_feather', .006 * sc, 900, .02 * sc, tuple(wingc(0))); fb.ball('body.L' if False else 'body', Q(.047, .03, .178), Q(.018, .115, .048), (.22, 0, -.10)); fb.paint = lambda v, N, c: c * (.55 + .9 * vnoise(v / sc * np.array([1, .35, 1.6]), 42, 3))[:, None]; ff = Hard('being_feather')
    for i in range(6): fold_f(ff, i, Q, wingc)
    b.paint = lambda v, N, c: np.asarray(col(v, N)) * (.75 + .5 * fbm(v / sc, 40, 2))[:, None]; b.fur(420, .032 * sc, .7, lambda p, n: (0, 1, -.35), where=lambda p, n: 1. * (np.abs(p[:, 0]) < .06 * sc) * (p[:, 1] > -.12 * sc), lift=.06)
    f = wingf = Hard('being_feather'); tailf = Hard('being_feather')
    def feather(bone, a, tip, w, c):   # flat blade, both sides
        f = tailf if bone == 'tail1' else wingf
        a, tip = V(a), V(tip); d = tip - a; s = V((0, 0, 1)).cross(d).normalized() * w * sc; M = [a - s * .5, a + s * .5, a + d * .75 + s * .95, tip, a + d * .75 - s * .8]
        for m in (0, 1):
            pts = [V(mx(p)) if m else p for p in M]; bn = mir(bone) if m else bone
            if m and bn == bone and abs(a.x) < 1e-6 and abs(tip.x) < 1e-6: continue
            for up in (1, -1): p2 = [p + V((0, 0, .0006 * sc * up)) for p in pts]; o = (0, 1, 2, 3, 4); fw = (pts[1] - pts[0]).cross(pts[2] - pts[0]).z * up > 0; f.p.add([list(p) for p in p2], [[0, 0, up]] * 5, [o if fw else o[::-1]], np.array([c] * 5) * np.array([[.75], [.75], [1], [.85], [1]]), {bn: 1})
    n = 24
    for i in range(n):
        t = i / (n - 1); k = min(int(t * 3), 2); lens = (.135 + .02 * t) if t < .62 else .15 + .19 * ((t - .62) / .38) ** .8; seg = t * 3 - k; a = V(W[k]).lerp(V(W[k + 1]), min(seg, .85 if k == 2 else 1)); ang = .05 + max(0, t - .45) * 2.35; feather('w%d.L' % (k + 1), a + V((0, 0, .002 * sc * (i % 2))), a + V((math.sin(ang), math.cos(ang), 0)) * lens * sc * span / .52, .036, wingc(t))
        if i % 2 == 0 and t < .8: feather('w%d.L' % (k + 1), a + V((0, -.012 * sc, .009 * sc)), a + V((math.sin(ang) * .6, 1, 0)) * .075 * sc + V((0, 0, .006 * sc)), .042, np.asarray(wingc(0)) * 1.15)
    for i in range(9): a = (i - 4) * .085; feather('tail1', Q((i - 4) * .005, .10, .158 + .001 * (i % 2)), Q(math.sin(a) * .2 + (i - 4) * .004, .10 + math.cos(a) * .2, .132 + .001 * (i % 2)), .03, wingc(.0))
    h = Hard('being_horn'); h.tube('head', [Q(0, -.158, .253), Q(0, -.158 - bl * .6, .25), Q(0, -.158 - bl, .238)], [bh * sc, bh * .75 * sc, .002 * sc], beak, sides=7, mirror=False); h.tube('jaw', [Q(0, -.155, .243), Q(0, -.158 - bl * .85, .238)], [bh * .6 * sc, .002 * sc], beak, sides=6, mirror=False); leg = (.02, .018, .017) if name == 'raven' else (.35, .16, .04)
    h.tube('hb.L', [LG[1], LG[2]], [.006 * sc, .004 * sc], leg, sides=5)
    for a in (-.5, 0, .5, pi): h.tube('hc.L', [LG[2], V(LG[2]) + V((math.sin(a) * .035, -math.cos(a) * .035, -.009)) * sc], [.0042 * sc, .002 * sc], leg, sides=4)
    BK = lambda nm, l, fn: bake(r, nm, l, fn)
    def fold(P, k=1.): pass   # on the ground the game shows the Folded mesh instead of Wings
    def ground(P, dz=0., pitch=0., head=0., hyaw=0.):
        P.move('body', 0, 0, dz * sc); P.rot('body', pitch); P.rot('neck', -pitch * .5 + head * .5); P.rot('head', -pitch * .5 + head * .5, 0, hyaw); fold(P)
        for S, sd in (('.L', 1), ('.R', -1)): P.ik('ha' + S, 'hb' + S, 'hc' + S, V((LG[2][0] * sd, LG[2][1], LG[2][2])), (0, 1, 0), (0, 0, 0))
    BK('idle', 3.5, lambda P, u: ground(P, .003 * s2(u, 2), 0, .1 * s2(u, 3), .7 * curve([(0, dict(a=0.)), (.1, dict(a=1.)), (.35, dict(a=1.)), (.42, dict(a=-.8)), (.7, dict(a=-.8)), (.8, dict(a=0.)), (1, dict(a=0.))], u)['a'])); BK('graze', 1.6, lambda P, u: (lambda k: ground(P, -.02 * k, .75 * k, .55 * k))(max(0, s2(u, 2)) ** .5 if u < .75 else 0))
    BK('walk_50', .5, lambda P, u: (ground(P, 0, .1), P.move('root', 0, 0, .035 * sc * math.sin(pi * u))))
    def fly(P, u, amp, gl=0.):
        a = math.cos(2 * pi * u); P.rot('body', -.22 * (1 - gl) * .5); P.move('body', 0, 0, -.018 * a * amp * sc); P.rot('tail1', .1)
        for S, sd in (('.L', 1), ('.R', -1)): P.rot('w1' + S, 0, -sd * (.75 * amp * a + .10 + .06 * gl), 0); P.rot('w2' + S, 0, -sd * (.35 * amp * math.cos(2 * pi * u - .7) - .06), sd * .12 * amp * (1 - a)); P.rot('w3' + S, 0, -sd * .45 * amp * math.cos(2 * pi * u - 1.3), sd * -.2 * amp * (1 - a) * .5); P.rot('ha' + S, 1.0); P.rot('hb' + S, .6); P.rot('hc' + S, .7)
    BK('fly', .42 * sc ** .5, lambda P, u: fly(P, u, 1.)); BK('glide', 3., lambda P, u: fly(P, u, .06, 1.)); BK('die', .8, lambda P, u: (lambda k: (P.rot('root', 0, 1.7 * k), P.move('root', -.1 * k * sc, 0, .06 * k * sc), fold(P, 1 - .45 * k), P.rot('neck', .6 * k), P.rot('ha.L', .7 * k), P.rot('ha.R', .5 * k)))(float(ss(0, .8, u)))); save(r, name, [b, tailf, h, eyes('head', Q(.0265, -.153, .257), .0058 * sc, (.02, .012, .008) if name == 'raven' else (.4, .3, .1))], [('Wings', [wb, f]), ('Folded', [fb, ff])])
def raven(): bird('raven', 1.25, lambda v, N: np.tile((.012, .012, .016), (len(v), 1)), lambda t: (.013, .013, .018), (.02, .019, .02), .46, .07, .017)
def gull(): bird('gull', 1.2, lambda v, N: mix(np.array([.62, .61, .58]), np.array([.26, .28, .3]), ss(.2, .7, N[:, 2]) * ss(-.12, -.06, v[:, 1])), lambda t: (.27, .29, .31) if t < .82 else (.03, .03, .035), (.55, .33, .05), .60, .06, .012)

# ------------------------------------------------------------------ small ones of the later expeditions
def fox():
    q = Quad([(0, .22, .40), (0, .06, .415), (0, -.10, .41), (0, -.215, .42), (0, -.28, .47), (0, -.34, .52), (0, -.50, .475)], [(.045, -.18, .35), (.048, -.12, .255), (.042, -.135, .125), (.042, -.145, .038), (.042, -.175, .008)], [(.04, .20, .36), (.052, .12, .25), (.045, .24, .16), (.045, .215, .038), (.045, .18, .008)], [(0, .26, .40), (0, .36, .36), (0, .47, .30), (0, .56, .27)], ((0, -.365, .495), (0, -.475, .45)), half=.075)
    b = Body(q.r, 'being_fur', .0066, 5200, .026)
    for bn, p, r in (('hips', (0, .18, .375), (.058, .09, .068)), ('spine', (0, .05, .375), (.058, .11, .068)), ('chest', (0, -.11, .365), (.064, .105, .088)), ('chest', (0, -.17, .38), (.056, .07, .08))): b.ball(bn, p, r)
    b.path(['neck1', 'neck2'], [(0, -.18, .40), (0, -.27, .455), (0, -.33, .50)], [.066, .056, .046], sq=(.9, 1, 1)); b.ball('head', (0, -.355, .515), (.046, .046, .038), k=.015).cone('head', (0, -.385, .505), (0, -.49, .478), .025, .012, k=.015).ball('head', (0, -.499, .483), (.009, .008, .007), k=.003).cone('jaw', (0, -.375, .482), (0, -.47, .462), .016, .008, k=.004).ball('head', (.03, -.36, .505), (.02, .028, .024), k=.012)
    b.cone('head', (.03, -.335, .54), (.042, -.328, .615), .024, .004, sq=(1, .45, 1), k=.008).ball('head', (.039, -.347, .57), (.012, .010, .025), (0, .1, 0), k=.004, sub=True)
    q.legs(b, [.036, .023, .015, .014, .015], [.052, .032, .016, .014, .015], k=.02); toes(b, q, 4, .030, .011, .006); b.path(['tail1', 'tail2', 'tail3'], [(0, .24, .40), (0, .36, .355), (0, .47, .30), (0, .56, .27)], [.026, .052, .056, .014])
    b.paint = coat((.34, .125, .035), (.52, .46, .38), (.24, .085, .03), (.38, .15, .045), rules=((lambda v, N: ss(-.489, -.499, v[:, 1]) * ss(.468, .474, v[:, 2]), BLACK), (lambda v, N: ss(-.37, -.40, v[:, 1]) * ss(.49, .475, v[:, 2]), (.6, .56, .5)), (lambda v, N: ss(.24, .18, v[:, 2]) * ss(.5, .4, np.abs(v[:, 1])), (.03, .022, .018)), (lambda v, N: ss(.50, .535, v[:, 1]), (.62, .58, .52)), (lambda v, N: ss(.575, .60, v[:, 2]), (.03, .022, .018))), zb=.28, zt=.45, f=16.)
    b.fur(2300, lambda p: .026 + (.02 if p[1] > .28 else 0) + (.012 if -.32 < p[1] < -.15 else 0), .45, lambda p, n: (0, .9, -.7) if p[1] < -.15 else (0, 1, -.35), where=lambda p, n: ss(.22, .29, p[:, 2]) * ss(-.38, -.33, p[:, 1]) + .04 + (p[:, 1] > .28) * 1.0, lift=.2)
    h = Hard('being_horn'); claws(h, q, 4, .028, .013, .003, .018); teeth(h, [((.010, -.478, .467), -1)], .014, .0028)
    q.clips(dict(S=.34, d=.58, v=.9, lift=.045, neck=.2, tail=.05), dict(S=.95, d=.25, v=8.0, lift=.13, dz=-.02, bob=.35, flex=.3, neck=.35, head=-.2, tail=-.5), 1.15, .25, 'bite', .42); save(q, 'fox', [b, h, eyes('head', (.0235, -.393, .521), .0066, (.42, .24, .04))])

def rat():
    """Barrow rat: as big as a cat, lives in ruins and digs up what others buried."""
    q = Quad([(0, .15, .17), (0, .04, .195), (0, -.07, .185), (0, -.14, .175), (0, -.18, .18), (0, -.215, .19), (0, -.33, .15)], [(.045, -.11, .13), (.052, -.07, .085), (.045, -.10, .045), (.045, -.108, .016), (.045, -.14, .003)], [(.045, .14, .14), (.066, .06, .10), (.058, .15, .055), (.058, .11, .015), (.058, .06, .003)], [(0, .21, .15), (0, .32, .10), (0, .45, .06), (0, .60, .045)], ((0, -.235, .165), (0, -.31, .135)), half=.075)
    b = Body(q.r, 'being_fur', .0056, 4200, .024)
    for bn, p, r in (('hips', (0, .13, .15), (.082, .10, .085)), ('spine', (0, .03, .158), (.078, .10, .082)), ('chest', (0, -.08, .155), (.066, .09, .07)), ('neck2', (0, -.165, .17), (.05, .055, .05)), ('head', (0, -.225, .178), (.042, .052, .038))): b.ball(bn, p, r)
    b.cone('head', (0, -.255, .168), (0, -.325, .150), .028, .011, k=.012).ball('head', (0, -.335, .152), (.009, .008, .008), k=.004).cone('jaw', (0, -.24, .15), (0, -.305, .136), .018, .009, k=.004)
    b.ball('head', (.036, -.20, .222), (.024, .008, .026), (.2, .35, .3), k=.006).ball('head', (.037, -.210, .222), (.016, .006, .018), (.2, .35, .3), k=.003, sub=True)
    q.legs(b, [.028, .019, .013, .011, .010], [.042, .028, .014, .012, .011], k=.014); toes(b, q, 4, .028, .008, .006); b.ball('hd.L', (.058, .08, .009), (.013, .035, .009)); b.path(['tail1', 'tail2', 'tail3'], [(0, .19, .15), (0, .32, .10), (0, .45, .06), (0, .60, .045)], [.024, .014, .010, .004], k=.01)
    b.paint = coat((.075, .062, .052), (.17, .145, .125), (.03, .025, .022), (.12, .095, .075), rules=((lambda v, N: ss(.225, .27, v[:, 1]), (.26, .15, .125)), (lambda v, N: ss(-.318, -.33, v[:, 1]), (.30, .16, .14)), (lambda v, N: ss(.045, .03, v[:, 2]) * ss(.2, .15, v[:, 1]), (.25, .15, .125)), (lambda v, N: .85 * ss(.205, .215, v[:, 2]) * ss(-.17, -.19, v[:, 1]), (.25, .15, .125)), (lambda v, N: .8 * ss(.62, .72, fbm(v, 13, 5)) * ss(.2, .1, v[:, 1]), (.2, .13, .11))), zb=.08, zt=.22, f=22.)
    b.fur(1700, .024, .5, lambda p, n: (0, 1, -.25), where=lambda p, n: ss(.06, .11, p[:, 2]) * ss(-.29, -.24, p[:, 1]) * ss(.23, .19, p[:, 1]) + .01, lift=.3)
    h = Hard('being_horn'); claws(h, q, 4, .026, .012, .0028, .016); teeth(h, [((.004, -.322, .142), -1)], .016, .0032); teeth(h, [((.004, -.302, .140), 1)], .012, .003, 'jaw')
    q.clips(dict(S=.17, d=.55, v=.7, lift=.022, neck=.1, tail=.02), dict(S=.42, d=.28, v=5.0, lift=.05, dz=.0, bob=.25, flex=.3, neck=.1, tail=-.1), .55, .25, 'bite', .25); save(q, 'rat', [b, h, eyes('head', (.028, -.262, .188), .0075, (.12, .012, .008))])

def spider():
    """Gloomspinner: dog-sized hunting spider of the dark woods."""
    L = [('l1', (.075, -.17, .25), (.27, -.40, .42), (.40, -.66, 0)), ('l2', (.085, -.11, .25), (.36, -.20, .45), (.60, -.30, 0)), ('l3', (.085, -.04, .25), (.35, .08, .44), (.58, .20, 0)), ('l4', (.07, .02, .25), (.27, .33, .45), (.40, .64, 0))]
    q = Bug([('body', (0, .04, .25), (0, -.20, .25), 'root'), ('ab1', (0, .06, .26), (0, .42, .30), 'body'), ('man.L', (.03, -.24, .235), (.035, -.285, .15), 'body')], L)
    b = Body(q.r, 'being_fur', .0085, 6200, .025)
    b.ball('body', (0, -.08, .25), (.10, .135, .062)).ball('body', (0, -.17, .262), (.066, .07, .052)).ball('ab1', (0, .10, .265), (.04, .05, .035)).ball('ab1', (0, .28, .30), (.145, .20, .13)).cone('ab1', (0, .44, .27), (0, .50, .25), .04, .012)
    b.ball('man.L', (.034, -.245, .222), (.028, .034, .045), k=.012)
    for n, a, k, t in L:
        a, k, t = V(a), V(k), V(t); b.path([n + 'a.L', n + 'b.L', n + 'b.L', n + 'b.L'], [a, a.lerp(k, .55), k, k.lerp(t, .45), t], [.024, .027, .019, .014, .004], k=.012)
    b.path(['body', 'body'], [(.05, -.215, .235), (.085, -.31, .22), (.075, -.36, .15)], [.013, .012, .006], k=.008)
    b.paint = lambda v, N, c: mix(mix(np.array([.035, .030, .034]), np.array([.105, .085, .075]), ss(.45, .75, fbm(v, 18, 3))), np.array([.42, .36, .27]), .8 * ss(.02, .012, np.abs(np.abs(v[:, 0]) - .055 - .03 * np.sin(v[:, 1] * 34))) * ss(.12, .16, v[:, 1]) * ss(.3, .7, N[:, 2])) * (.8 + .4 * vnoise(v, 50, 3))[:, None]
    b.fur(2300, lambda p: .032 if p[1] > .1 and abs(p[0]) < .16 else .02, .5, lambda p, n: (0, .8, -.4), where=lambda p, n: ss(.05, .16, p[:, 2]) * .8 + .1, lift=.5)
    h = Hard('being_horn').tube('man.L', [(.034, -.268, .195), (.034, -.285, .155), (.026, -.268, .115)], [.012, .009, .001], (.02, .012, .012), sides=6)
    e = Hard('being_eye')
    for p, r in (((.022, -.232, .285), .0135), ((.046, -.215, .288), .010), ((.018, -.215, .305), .008), ((.052, -.19, .295), .007)): e.ball('body', p, r, (.10, .008, .006), seg=8)
    BK = lambda n, l, f: bake(q.r, n, l, f); z = lambda i, sd: (0, 0, 0); rear = lambda k: (lambda i, sd: (0, -.10 * k, .30 * k) if i == 0 else (0, 0, 0))
    def body(P, dz=0., pitch=0., ab=0., man=0., roll=0.):
        P.move('body', 0, 0, dz); P.rot('body', pitch, roll); P.rot('ab1', ab - pitch * .6)
        for S in ('.L', '.R'): P.rot('man' + S, -man)
    BK('idle', 3.2, lambda P, u: (body(P, .008 * s2(u), 0, .03 * s2(u, 2), .15 * max(0, s2(u, 2))), q.feet(P, lambda i, sd: (0, 0, .05 * max(0, s2(u, 1, .2)) if i == 0 and sd > 0 else 0))))
    BK('graze', 2.6, lambda P, u: (body(P, -.05, .12, .05 * s2(u, 2), .3 + .3 * s2(u, 3)), q.feet(P, z)))
    for n, S, d, v, l in (('walk', .30, .56, .8, .07), ('run', .52, .40, 4.2, .12)):
        BK('%s_%d' % (n, v * 100 + .5), S / (d * v), lambda P, u, S=S, d=d, l=l: (body(P, .012 * s2(u, 2), -.03, .04 * s2(u, 2), .1), q.walk(P, u, S, d, l)))
    BK('attack', .75, lambda P, u: (lambda k, j: (body(P, .06 * k - .05 * j, -.45 * k + .25 * j, -.2 * k, 1.0 * k), P.move('body', 0, .08 * k - .22 * j, .06 * k - .05 * j), q.feet(P, rear(k))))(bump(0, .3, .38, .5, u), bump(.36, .5, .65, 1, u)))
    BK('roar', 1.6, lambda P, u: (lambda k: (body(P, .07 * k, -.5 * k, -.25 * k, .9 * k * (.7 + .3 * s2(u, 6))), q.feet(P, rear(k * (1 + .15 * s2(u, 5))))))(bump(0, .2, .82, 1, u)))
    BK('hurt', .3, lambda P, u: (body(P, -.05 * math.sin(pi * u), .12, .2 * math.sin(pi * u)), q.feet(P, z)))
    def die(P, u):
        k = float(ss(0, .75, u)); P.rot('root', 0, pi * k); P.move('root', -.1 * math.sin(pi * k), 0, .40 * k + .10 * math.sin(pi * k))
        for n, a, kk, t in L:
            for S, sd in (('.L', 1), ('.R', -1)): P.rot(n + 'a' + S, 0, sd * -.55 * k); P.rot(n + 'b' + S, 0, sd * 1.5 * k)
    BK('die', 1.0, die); save(q.r, 'spider', [b, h, e])

SPECIES = dict(stag=lambda: deer(True), doe=lambda: deer(False), goat=goat, boar=boar, rabbit=rabbit, wolf=wolf, bear=bear, hoarback=hoarback, fenmaw=fenmaw, hollow=hollow, ashback=ashback, crab=crab, raven=raven, gull=gull, fox=fox, rat=rat, spider=spider)
for n, f in SPECIES.items():
    if not ONLY or n in ONLY: clear(); f()
