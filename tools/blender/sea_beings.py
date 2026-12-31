"""Builds the animals of the sea, one file each, with skeleton, body and animations.
  blender -b --factory-startup -P tools/blender/sea_beings.py -- assets/models/creatures [species ...]   (add `blend=dir` for editable .blend files)
All face -Y with the middle of the body at the origin, because they swim. Tail bones t1.. run backwards from `body`.
The kraken is two models: the body here and one arm (`kraken_arm`), which src/ocean/tentacle.gd bends at runtime.
"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from organic import *
ARGS = sys.argv[sys.argv.index('--') + 1:]; BLEND = next((a[6:] for a in ARGS if a.startswith('blend=')), ''); ARGS = [a for a in ARGS if '=' not in a]; OUT = ARGS[0]; ONLY = ARGS[1:]
s2 = lambda u, n=1, p=0.: math.sin(2 * pi * (u * n + p))
bump = lambda a, b, c, d, u: float(ss(a, b, u) * ss(d, c, u))
TEETH = (.62, .55, .42); BLACK = (.006, .006, .007); A = np.array

def save(r, name, parts):
    assemble(r, 'Body', parts); export(f'{OUT}/{name}.glb')
    if BLEND: os.makedirs(BLEND, exist_ok=True); bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(f'{BLEND}/{name}.blend'), compress=True)

def fin(h, rows, thick, w, paint, mirror=True, nc=7, ns=9, ragged=0., seed=0):
    """Thin swept surface. rows: (leading edge, trailing edge) from root to tip. w(k) -> weights at span k. ragged tears the trailing edge."""
    L = A([r[0] for r in rows], float); T = A([r[1] for r in rows], float); x = np.linspace(0, len(rows) - 1, ns); I = np.arange(len(rows)); cr = lambda M: np.stack([np.interp(x, I, M[:, i]) for i in range(3)], 1); L, T = cr(L), cr(T); r = np.random.default_rng(seed)
    if ragged: T = T + (L - T) * (ragged * r.random(ns) * np.linspace(.2, 1, ns))[:, None]
    c = np.linspace(0, 1, nc); P = L[:, None] * (1 - c)[None, :, None] + T[:, None] * c[None, :, None]
    N = np.cross(np.gradient(P, axis=0), np.gradient(P, axis=1)); N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
    pr = (np.sqrt(np.clip(c, 0, 1)) * (1 - c) * 2.6)[None, :] * np.linspace(1, .22, ns)[:, None] * thick
    v = np.concatenate([(P + N * pr[..., None]).reshape(-1, 3), (P - N * pr[..., None]).reshape(-1, 3)]); n = np.concatenate([N.reshape(-1, 3), -N.reshape(-1, 3)]); m = ns * nc; f = []
    for j in range(ns - 1):
        for i in range(nc - 1): a = j * nc + i; f += [(a, a + nc, a + nc + 1, a + 1), (m + a, m + a + 1, m + a + nc + 1, m + a + nc)]
    for i in range(nc - 1): a = (ns - 1) * nc + i; f.append((a, m + a, m + a + 1, a + 1)[::-1])
    W = [w(j / (ns - 1)) for j in range(ns) for _ in range(nc)] * 2; f = [q for q in f]
    # Faces have to agree with the normals.
    q = f[0]; g = np.cross(v[q[1]] - v[q[0]], v[q[2]] - v[q[0]]); f = f if g @ n[q[0]] > 0 else [t[::-1] for t in f]
    for mi in ((0, 1) if mirror else (0,)):
        vv, nn, ff, ww = v, n, f, W
        if mi: vv = v * (-1, 1, 1); nn = n * (-1, 1, 1); ff = [t[::-1] for t in f]; ww = [{mir(k): z for k, z in q.items()} for q in W]
        h.p.add(vv, nn, ff, paint(vv, nn, None), list(ww))

class Swimmer:
    """tail: points from the body backwards. up=True beats the tail up and down (whales, seals), otherwise sideways."""
    def __init__(s, nose, head, tail, up=False, jaw=None, fins=(), extra=()):
        r = s.r = Rig(); r.bone('root', (0, 0, 0), (0, 0, .1)); r.bone('body', tail[0], head, 'root'); r.bone('head', head, nose, 'body'); s.n = len(tail) - 1; s.up = up
        if jaw: r.bone('jaw', jaw[0], jaw[1], 'head')
        r.chain(['t%d' % (i + 1) for i in range(s.n)], tail, 'body')
        for n, a, b, p in fins: r.bone(n, a, b, p)
        for n, a, b, p in extra: r.bone(n, a, b, p)
        r.make()
    def wave(s, P, u, amp, lag=.13, body=.18, head=.35, turn=0., lift=0.):
        """One beat per clip. turn bends the whole animal, for tight curves and strikes."""
        def put(b, v, t=0.): P.rot(b, v + lift * (.5 if b != 'head' else -.5), 0, t) if s.up else P.rot(b, 0, 0, v + t)
        put('body', -amp * body * s2(u)); put('head', amp * head * s2(u, 1, .08), -turn * .4)
        for i in range(s.n): put('t%d' % (i + 1), amp * (.35 + .65 * (i + 1) / s.n) * s2(u, 1, -.1 - lag * i), turn * (.5 + .5 * i / s.n))
    def clip(s, n, l, f): bake(s.r, n, l, f)

def spots(pts, r, seed): # small raised growths
    return pts

# ------------------------------------------------------------------ hunters
def grey(top, belly, line=0., wob=.05, f=3.):
    """Countershading with a torn edge."""
    def paint(v, N, c):
        t = ss(-.10, .14, v[:, 2] - line + wob * 2 * (fbm(v, f, 5) - .5)) if np.isscalar(line) else 0
        q = mix(A(belly), A(top), t); return q * (.72 + .5 * fbm(v, f * 2.2, 3))[:, None]
    return paint

def shark():
    """Tidewolf: a lean coastal shark with a hooked back fin and a torn pale flank line."""
    s = Swimmer((0, -1.62, .02), (0, -.92, .02), [(0, -.1, .02), (0, .42, .02), (0, .85, .03), (0, 1.22, .04), (0, 1.62, .06)], jaw=((0, -1.0, -.08), (0, -1.45, -.12)), fins=[('fin.L', (.22, -.62, -.10), (.85, -.25, -.28), 'body')])
    b = Body(s.r, 'being_slick', .022, 5600, .10); b.disp = lambda P: .004 * (fbm(P, 9, 1) - .5)
    b.ball('body', (0, -.35, 0), (.265, .78, .295)).ball('head', (0, -1.12, .03), (.20, .52, .17), (.05, 0, 0)).cone('head', (0, -1.3, .03), (0, -1.60, .045), .115, .05, sq=(1.25, 1, .8)); b.path(['t1', 't1', 't2', 't3', 't4'], [(0, .1, .02), (0, .42, .02), (0, .85, .035), (0, 1.22, .045), (0, 1.55, .06)], [.25, .20, .125, .068, .05], sq=(.9, 1, 1.1))
    b.ball('jaw', (0, -1.18, -.105), (.145, .30, .055), k=.04); b.ball('head', (0, -1.22, -.085), (.12, .24, .022), k=.012, sub=True)
    for i in range(5): b.ball('body', (.225 - .006 * i, -.80 + .055 * i, .01), (.05, .010, .11), (0, 0, .1), k=.012, sub=True)
    P0 = grey((.066, .078, .086), (.42, .42, .39), -.045, .07); paint = lambda v, N, c: mix(P0(v, N, c), A([.03, .034, .038]), .55 * ss(.56, .72, fbm(v * A([1, .5, 1.6]), 5, 8)) * ss(0, .5, N[:, 2])); b.paint = paint
    h = Hard('being_slick'); fw = lambda k: {'fin.L': 1} if k > .15 else {'body': .5, 'fin.L': .5}
    fin(h, [((.17, -.74, -.10), (.17, -.32, -.12)), ((.48, -.55, -.20), (.42, -.26, -.20)), ((.92, -.18, -.33), (.86, -.10, -.32))], .035, fw, paint)
    fin(h, [((0, -.42, .24), (0, .10, .22)), ((0, -.12, .46), (0, .16, .42)), ((0, .14, .66), (0, .24, .62))], .035, lambda k: {'body': 1}, paint, False, ragged=.35, seed=4)
    fin(h, [((0, 1.30, .05), (0, 1.62, .04)), ((0, 1.62, .30), (0, 1.78, .24)), ((0, 2.02, .66), (0, 2.08, .62))], .022, lambda k: {'t4': 1}, paint, False, ragged=.2, seed=2); fin(h, [((0, 1.30, .06), (0, 1.62, .06)), ((0, 1.56, -.12), (0, 1.66, -.06)), ((0, 1.78, -.32), (0, 1.80, -.29))], .02, lambda k: {'t4': 1}, paint, False)
    fin(h, [((.08, .62, -.12), (.07, .86, -.10)), ((.26, .84, -.22), (.23, .95, -.21))], .018, lambda k: {'t2': 1}, paint); fin(h, [((0, .92, .10), (0, 1.12, .09)), ((0, 1.10, .20), (0, 1.17, .19))], .014, lambda k: {'t3': 1}, paint, False)
    t = Hard('being_horn')
    for i in range(9): a = i / 8 * 1.45; x, y = .125 * math.sin(a), -1.08 - .30 * math.cos(a); t.tube('head', [(x, y, -.075), (x * .98, y + .01, -.118)], [.013, .001], TEETH, sides=4); t.tube('jaw', [(x * .92, y + .02, -.112), (x * .9, y + .03, -.075)], [.011, .001], TEETH, sides=4)
    e = Hard('being_eye').ball('head', (.155, -1.30, .075), .024, BLACK, seg=10)
    s.clip('swim_260', 1.0, lambda P, u: (s.wave(P, u, .26), P.rot('fin.L', 0, .05 * s2(u, 1, .2)), P.rot('fin.R', 0, .05 * s2(u, 1, .2)))); s.clip('dash_900', .42, lambda P, u: s.wave(P, u, .36)); s.clip('idle', 2.6, lambda P, u: s.wave(P, u, .13))
    s.clip('attack', .85, lambda P, u: (lambda j, k: (s.wave(P, u * 2 % 1, .3, turn=.35 * s2(u, 2) * bump(.45, .55, .85, 1, u)), P.add('head', -.38 * j), P.rot('jaw', .75 * j), P.move('body', 0, -.25 * k, 0)))(bump(.05, .38, .44, .55, u), bump(.1, .5, .6, 1, u)))
    s.clip('hurt', .4, lambda P, u: s.wave(P, u, .5, turn=.5 * math.sin(pi * u))); s.clip('die', 2.6, lambda P, u: (P.rot('root', 0, 2.7 * float(ss(.1, .8, u))), s.wave(P, u, .2 * (1 - u), turn=.35 * u), P.rot('jaw', .35 * u))); save(s.r, 'shark', [b, h, t, e])

def megalodon():
    """The Drowner: nineteen metres, a blunt armoured head, a jaw that slides forward, a torn fin and the harpoons of those who tried."""
    s = Swimmer((0, -9.0, .1), (0, -5.0, .2), [(0, -.6, .1), (0, 2.6, .1), (0, 5.2, .2), (0, 7.3, .3), (0, 9.4, .4)], jaw=((0, -5.2, -.9), (0, -8.2, -1.2)), fins=[('fin.L', (1.7, -3.4, -.9), (5.4, -1.0, -2.2), 'body')], extra=[('gum', (0, -6.2, -.2), (0, -8.6, -.4), 'head')])
    b = Body(s.r, 'being_hide', .115, 15000, .55); b.ao = .9
    def disp(P): a = fbm(P, .55, 1); return .10 * (a - .5) + .13 * ss(.60, .80, vnoise(P, 1.3, 4)) * ss(.5, 1.3, P[..., 2]) - .10 * (np.abs(vnoise(P * A([1, .28, 1]), 1.05, 9) - .5) < .035) * (P[..., 1] < 2)
    b.disp = disp
    b.ball('body', (0, -2.0, .0), (1.95, 4.4, 2.05)).ball('head', (0, -6.0, .35), (1.72, 2.8, 1.25), (.06, 0, 0)).ball('head', (0, -7.75, .30), (1.30, 1.35, .72)).cone('head', (.95, -6.6, 1.05), (1.25, -5.2, 1.0), .34, .30)
    b.path(['t1', 't1', 't2', 't3', 't4'], [(0, .8, .1), (0, 2.6, .12), (0, 5.2, .25), (0, 7.3, .33), (0, 8.9, .4)], [1.80, 1.45, .86, .46, .36], sq=(.88, 1, 1.12)); b.ball('t3', (.42, 7.4, .33), (.32, 1.2, .12), k=.2)
    b.ball('jaw', (0, -6.2, -1.12), (1.42, 2.15, .42), k=.12).ball('jaw', (0, -5.2, -.95), (1.35, 1.0, .6), k=.4); b.ball('head', (0, -6.9, -.72), (1.15, 1.75, .26), k=.06, sub=True)
    for i in range(6): b.ball('body', (1.62 + .035 * i, -4.35 + .40 * i, .05), (.45, .065, .95 - .05 * i), (0, 0, .12), k=.07, sub=True)
    for i in range(13): y = -5.4 + i * .95; z = 1.55 + .55 * math.exp(-((y + 2.2) / 3) ** 2) - .10 * max(0, y - 1) ** 1.3; b.ball('head' if y < -5 else 'body' if y < .6 else 't1' if y < 2.6 else 't2' if y < 5.2 else 't3', (0, y, z), (.20, .52, .30), (-.35, 0, 0), k=.07)   # a keel of bone plates
    def paint(v, N, c):
        l = v[:, 2] + .25 + 1.3 * (fbm(v, .5, 5) - .5); q = mix(A([.30, .29, .26]), A([.040, .050, .056]), ss(-.55, .35, l)); q = mix(q, A([.11, .12, .115]), .7 * ss(.52, .70, fbm(v * A([1, .35, 1]), 1.1, 12)) * ss(-.2, .4, N[:, 2]))
        q = mix(q, A([.26, .25, .22]), .85 * ss(.64, .72, vnoise(v, 1.9, 4)) * ss(.2, .8, N[:, 2])); sc = np.minimum(np.abs(vnoise(v * A([1, .22, 1]), .9, 21) - .5), np.abs(vnoise(v * A([.4, .6, 1.4]), .8, 33) - .5)); q = mix(q, A([.36, .30, .27]), .75 * ss(.022, .004, sc) * (v[:, 1] < 3)); lip = ss(-.35, -.62, v[:, 2]) * ss(-1.05, -.8, v[:, 2]) * ss(-5.2, -5.9, v[:, 1]); return mix(q, A([.20, .055, .045]), .8 * lip) * (.7 + .55 * fbm(v, 2.6, 3))[:, None]
    b.paint = paint; h = Hard('being_hide'); fw = lambda k: {'fin.L': 1} if k > .15 else {'body': .5, 'fin.L': .5}
    fin(h, [((1.35, -4.2, -.85), (1.35, -1.6, -.95)), ((3.2, -3.1, -1.55), (2.9, -1.2, -1.5)), ((5.0, -1.3, -2.15), (4.4, -.35, -2.0)), ((6.1, .3, -2.5), (5.8, .5, -2.4))], .24, fw, paint, ragged=.14, seed=2, ns=12)
    fin(h, [((0, -3.0, 1.7), (0, .4, 1.45)), ((0, -1.6, 3.1), (0, .55, 2.6)), ((0, -.1, 4.3), (0, .95, 3.9)), ((0, .9, 4.9), (0, 1.2, 4.7))], .22, lambda k: {'body': 1}, paint, False, ragged=.55, seed=9, ns=15)
    fin(h, [((0, 7.7, .4), (0, 9.5, .3)), ((0, 9.1, 2.0), (0, 10.0, 1.6)), ((0, 11.0, 4.0), (0, 11.2, 3.7))], .15, lambda k: {'t4': 1}, paint, False, ragged=.25, seed=5, ns=12); fin(h, [((0, 7.7, .4), (0, 9.5, .5)), ((0, 8.9, -1.2), (0, 9.8, -.7)), ((0, 10.3, -2.9), (0, 10.5, -2.6))], .14, lambda k: {'t4': 1}, paint, False, ragged=.2, seed=6, ns=12)
    fin(h, [((.5, 3.4, -1.0), (.45, 4.6, -.75)), ((1.6, 4.5, -1.6), (1.4, 5.0, -1.45))], .1, lambda k: {'t2': 1}, paint); fin(h, [((0, 5.4, 1.0), (0, 6.3, .85)), ((0, 6.2, 1.6), (0, 6.6, 1.45))], .08, lambda k: {'t3': 1}, paint, False)
    t = Hard('being_horn')
    for row in range(3):
        for i in range(12):
            a = (i + .5 * (row % 2)) / 11.5 * 1.5; k = 1 - .12 * row; x, y = 1.28 * k * math.sin(a), -6.55 - 1.85 * k * math.cos(a); l = (.46 - .12 * row) * (1 - .45 * (a / 1.5) ** 2); w = l * .30
            t.tube('gum', [(x, y, -.52), (x * .99, y + .06, -.52 - l * .55), (x * .94, y + .22, -.52 - l)], [w, w * .7, .008], TEETH, (.7, .66, .55), sides=5, sq=.45, up=(math.cos(a), math.sin(a), 0)); t.tube('jaw', [(x * .93, y + .20, -.96), (x * .92, y + .24, -.96 + l * .5), (x * .88, y + .36, -.96 + l * .85)], [w * .8, w * .55, .008], TEETH, (.7, .66, .55), sides=5, sq=.45, up=(math.cos(a), math.sin(a), 0))
    g = Hard('being_slick'); [g.tube('gum', [(1.24 * math.sin(a), -6.5 - 1.8 * math.cos(a), -.50) for a in np.linspace(-1.5, 1.5, 15)], [.17] * 15, (.17, .035, .03), mirror=False, sides=6)]
    e = Hard('being_eye').ball('head', (1.50, -6.75, .52), .20, (.01, .01, .012), seg=14, fn=lambda v, n: np.where((np.hypot(v[:, 1] + 6.75, v[:, 2] - .52) > .15)[:, None], A([.20, .17, .08]), A(BLACK)))
    m = Hard('p_metal'); r = Hard('p_leather')
    for (x, y, z), d in (((.75, -2.6, 1.75), (.35, .9, 1.5)), ((-1.1, -.6, 1.5), (-.7, .6, 1.4)), ((.55, 2.4, 1.35), (.1, 1.2, .9))):
        bn = 'body' if y < .6 else 't1'; p = V((x, y, z)); d = V(d); m.tube(bn, [p - d * .15, p + d * .55], [.045, .04], (.09, .06, .045), mirror=False, sides=6); r.tube(bn, [p + d * .5, p + d * 1.25], [.065, .055], (.13, .09, .055), mirror=False, sides=6); q = p + d * .6; r.tube(bn, [q, q + V((.1, .7, -.3)), q + V((.05, 1.7, -.45)), q + V((.2, 2.7, -.2))], [.03, .03, .028, .02], (.16, .12, .07), mirror=False, sides=4)
    fins = lambda P, u, a=.05: (P.rot('fin.L', 0, a * s2(u, 1, .2)), P.rot('fin.R', 0, a * s2(u, 1, .2)))
    s.clip('swim_420', 4.0, lambda P, u: (s.wave(P, u, .17, .11, .12, .3), fins(P, u), P.rot('jaw', .05 + .03 * s2(u)))); s.clip('dash_1400', 1.35, lambda P, u: (s.wave(P, u, .25, .11, .14, .3), fins(P, u, .08), P.rot('jaw', .1))); s.clip('idle', 6.0, lambda P, u: (s.wave(P, u, .09, .11, .12, .3), fins(P, u, .03), P.rot('jaw', .04)))
    def bite(P, u): j = curve([(0, dict(a=0., f=0.)), (.42, dict(a=1., f=.2)), (.52, dict(a=1., f=1.)), (.60, dict(a=-.05, f=1.)), (1, dict(a=0., f=0.))], u); a, f = j['a'], j['f']; s.wave(P, u * 2 % 1, .2, .11, .12, .3, turn=.22 * s2(u, 2) * bump(.6, .68, .85, 1, u)); P.add('head', -.34 * a); P.rot('jaw', .82 * a); P.rot('gum', .16 * max(a, 0)); P.move('gum', 0, -.55 * f * max(a, .4), -.18 * f); P.move('body', 0, -1.2 * f, 0); fins(P, u, .1)
    s.clip('attack', 1.9, bite); s.clip('gape', 3.0, lambda P, u: (lambda k: (s.wave(P, u, .12, .11, .12, .3), P.add('head', -.2 * k), P.rot('jaw', .6 * k), P.move('gum', 0, -.25 * k, -.1 * k)))(bump(0, .3, .7, 1, u)))
    s.clip('hurt', .9, lambda P, u: s.wave(P, u, .3, turn=.3 * math.sin(pi * u))); s.clip('die', 6.0, lambda P, u: (P.rot('root', -.15 * u, 2.9 * float(ss(.15, .9, u))), s.wave(P, u, .14 * (1 - u), turn=.2 * u), P.rot('jaw', .5 * u))); save(s.r, 'megalodon', [b, h, t, g, e, m, r])

def eel():
    """Wreck eel: four metres of muscle that lives in the ribs of sunken ships."""
    N = 9; tail = [(0, -.95 + .38 * i, 0) for i in range(N + 1)]; s = Swimmer((0, -1.95, .02), (0, -1.45, .02), tail, jaw=((0, -1.45, -.05), (0, -1.9, -.08)))
    b = Body(s.r, 'being_slick', .020, 5200, .06); b.disp = lambda P: .006 * (fbm(P, 10, 1) - .5); n = ['t%d' % (i + 1) for i in range(N)]
    b.path(['head', 'body'] + n, [(0, -1.5, .02), (0, -1.2, .01), (0, -.95, 0)] + tail[1:], [.12, .15, .155, .15, .145, .14, .13, .115, .095, .07, .045, .012], sq=(.78, 1, 1.15)); b.ball('head', (0, -1.62, .045), (.105, .32, .085)).ball('jaw', (0, -1.63, -.075), (.085, .28, .04), k=.02).ball('head', (.06, -1.70, .10), (.045, .06, .04), k=.03); b.ball('head', (0, -1.70, -.028), (.075, .25, .014), k=.008, sub=True)
    def paint(v, N, c): q = mix(A([.14, .10, .045]), A([.030, .034, .022]), ss(-.1, .05, v[:, 2] + .16 * (fbm(v, 4, 2) - .5))); return mix(q, A([.22, .17, .07]), .8 * ss(.60, .66, vnoise(v * A([1, .8, 1]), 9, 5))) * (.7 + .5 * fbm(v, 10, 3))[:, None]
    b.paint = paint; h = Hard('being_slick')
    for i in range(1, N): y0 = tail[i][1]; hh = .115 - .006 * i; fin(h, [((0, y0 - .02, hh), (0, y0 + .40, hh - .01)), ((0, y0 + .02, hh + .12), (0, y0 + .42, hh + .11))], .008, lambda k, i=i: {'t%d' % (i + 1): 1}, paint, False, 5, 3, .3, i)
    t = Hard('being_horn')
    for i in range(8): y = -1.90 + .06 * i; x = .02 + .055 * math.sqrt(i / 7); t.tube('head', [(x, y, .0), (x, y + .02, -.055 - .02 * (i % 3 == 0))], [.009, .001], TEETH, sides=4); t.tube('jaw', [(x * .9, y + .03, -.05), (x * .9, y + .045, -.0)], [.008, .001], TEETH, sides=4)
    e = Hard('being_eye').ball('head', (.075, -1.74, .115), .022, (.02, .02, .02), seg=10, fn=lambda v, n: np.where((np.hypot(v[:, 1] + 1.74, v[:, 2] - .115) > .011)[:, None], A([.42, .36, .10]), A(BLACK)))
    s.clip('swim_180', 1.3, lambda P, u: s.wave(P, u, .34, .115, .3, .5)); s.clip('dash_700', .5, lambda P, u: s.wave(P, u, .40, .115, .3, .4)); s.clip('idle', 3.4, lambda P, u: (s.wave(P, u, .15, .12, .2, .6), P.rot('jaw', .12 + .1 * s2(u, 2))))
    s.clip('attack', .7, lambda P, u: (lambda j, k: (s.wave(P, u, .3 - .3 * k, .12, turn=.0), P.add('head', -.4 * j), P.rot('jaw', .95 * j), P.move('body', 0, -.55 * k, 0)))(bump(.05, .35, .42, .52, u), bump(.2, .46, .55, 1, u))); s.clip('hurt', .35, lambda P, u: s.wave(P, u, .6)); s.clip('die', 2.2, lambda P, u: (P.rot('root', 0, 2.6 * float(ss(.1, .8, u))), s.wave(P, u, .2, turn=.2 * u), P.rot('jaw', .4 * u))); save(s.r, 'eel', [b, h, t, e])

# ------------------------------------------------------------------ peaceful animals
def seal():
    s = Swimmer((0, -1.05, .10), (0, -.72, .06), [(0, -.1, 0), (0, .28, 0), (0, .58, .0), (0, .92, .0)], True, jaw=((0, -.80, .02), (0, -1.0, .01)), fins=[('fin.L', (.20, -.38, -.10), (.55, -.05, -.22), 'body')])
    b = Body(s.r, 'being_slick', .016, 5000, .08); b.ball('body', (0, -.22, 0), (.27, .55, .25)).ball('body', (0, -.58, .04), (.17, .26, .17)).ball('head', (0, -.86, .09), (.125, .16, .12)).ball('head', (0, -.99, .055), (.08, .085, .065), k=.03).ball('jaw', (0, -.95, .015), (.055, .08, .03), k=.015); b.path(['t1', 't2', 't3'], [(0, .05, 0), (0, .34, 0), (0, .62, 0), (0, .80, 0)], [.24, .17, .09, .06])
    def paint(v, N, c): q = mix(A([.34, .32, .28]), A([.105, .105, .10]), ss(-.12, .1, v[:, 2] + .2 * (fbm(v, 4, 2) - .5))); return mix(q, A([.035, .035, .037]), .75 * ss(.56, .62, vnoise(v, 9, 5)) * ss(-.3, .3, N[:, 2])) * (.8 + .35 * fbm(v, 12, 3))[:, None]
    b.paint = paint; h = Hard('being_slick'); fw = lambda k: {'fin.L': 1} if k > .2 else {'body': .5, 'fin.L': .5}
    fin(h, [((.17, -.48, -.10), (.17, -.22, -.10)), ((.38, -.30, -.17), (.33, -.08, -.17)), ((.58, -.04, -.24), (.50, .04, -.23))], .035, fw, paint); fin(h, [((.02, .72, 0), (.02, .86, 0)), ((.12, .84, 0), (.04, 1.0, 0)), ((.24, 1.08, 0), (.10, 1.14, 0))], .022, lambda k: {'t3': 1}, paint)
    e = Hard('being_eye').ball('head', (.075, -.955, .125), .024, BLACK, seg=10).ball('head', (.0, -1.07, .075), (.022, .014, .016), BLACK, False); w = Hard('being_horn')
    for i in range(5): w.tube('head', [(.045, -1.03, .055 - .01 * i), (.12 + .01 * i, -1.04 + .015 * i, .03 - .018 * i), (.17, -1.0 + .02 * i, -.005 - .02 * i)], [.0022, .0018, .0006], (.5, .47, .4), sides=3)
    fl = lambda P, u, a: (P.rot('fin.L', 0, a * s2(u, 1, .2), 0), P.rot('fin.R', 0, -a * s2(u, 1, .2), 0))
    s.clip('swim_240', 1.1, lambda P, u: (s.wave(P, u, .26), fl(P, u, .5))); s.clip('dash_650', .5, lambda P, u: (s.wave(P, u, .36), fl(P, u, .3))); s.clip('idle', 3.6, lambda P, u: (s.wave(P, u, .08), fl(P, u, .25), P.add('head', 0, 0, .35 * s2(u)))); s.clip('look', 3.0, lambda P, u: (P.rot('root', -1.1, 0, 0), s.wave(P, u, .1), fl(P, u * 2 % 1, .4), P.add('head', .9, 0, .4 * s2(u))))
    s.clip('hurt', .35, lambda P, u: s.wave(P, u, .5)); s.clip('die', 2., lambda P, u: (P.rot('root', 0, 2.8 * float(ss(.1, .8, u))), s.wave(P, u, .15, turn=0))); save(s.r, 'seal', [b, h, e, w])

def ray():
    """Lantern ray: a broad glider of the deep with a row of cold lights along each wing."""
    s = Swimmer((0, -1.05, 0), (0, -.55, 0), [(0, .3, 0), (0, .75, 0), (0, 1.3, .02), (0, 1.95, .03), (0, 2.7, .03)], fins=[('w1.L', (.35, .0, 0), (.95, .1, 0), 'body'), ('w2.L', (.95, .1, 0), (1.5, .25, 0), 'w1.L'), ('w3.L', (1.5, .25, 0), (2.15, .5, 0), 'w2.L')])
    b = Body(s.r, 'being_slick', .024, 4200, .14); b.ball('body', (0, -.1, .0), (.50, .82, .17)).ball('head', (0, -.72, .0), (.36, .38, .12)).cone('head', (.24, -.88, .0), (.21, -1.25, -.07), .06, .03, k=.05).ball('head', (.30, -.72, .06), (.07, .1, .07), k=.05); b.path(['body', 't1', 't2', 't3', 't4'], [(0, .35, 0), (0, .75, .0), (0, 1.3, .02), (0, 1.95, .03), (0, 2.7, .03)], [.12, .06, .035, .022, .006], k=.06)
    def paint(v, N, c): q = mix(A([.40, .40, .37]), A([.030, .042, .060]), ss(-.4, .3, N[:, 2])); return mix(q, A([.10, .14, .17]), .6 * ss(.5, .65, fbm(v, 2.4, 6)) * ss(0, .5, N[:, 2])) * (.75 + .5 * fbm(v, 6, 3))[:, None]
    b.paint = paint; h = Hard('being_slick')
    def ww(k): x = .3 + k * 1.95; return {'body': 1 - min(1, max(0, (x - .3) / .3)), 'w1.L': max(0, 1 - abs(x - .75) / .45), 'w2.L': max(0, 1 - abs(x - 1.25) / .4), 'w3.L': float(ss(1.35, 1.75, x))} if x < 1.9 else {'w3.L': 1}
    fin(h, [((.10, -.98, 0), (.10, .75, 0)), ((.65, -.62, 0), (.55, .62, 0)), ((1.2, -.22, 0), (1.05, .52, 0)), ((1.75, .16, 0), (1.6, .56, 0)), ((2.25, .62, 0), (2.15, .74, 0))], .13, ww, paint, nc=9, ns=14)
    g = Hard('being_lure')
    for i in range(8): k = .16 + i * .105; x = .3 + k * 1.95; y = -.50 + .52 * k + .55 * k * k; g.ball({a: z for a, z in ww(k).items() if z > .05}, (x, y, .075 * (1 - k)), (.026, .034, .018), (.35, .9, 1.), seg=6)
    e = Hard('being_eye').ball('head', (.345, -.76, .095), .03, BLACK, seg=8)
    def flap(P, u, a, l=.12, bias=0.):
        for S, sd in (('.L', 1), ('.R', -1)):
            for i in range(3): P.rot('w%d' % (i + 1) + S, 0, -sd * (a * (.55 + .3 * i) * s2(u, 1, -l * i) + bias), 0)
        P.move('body', 0, 0, -.12 * a * s2(u, 1, -.05)); [P.rot('t%d' % (i + 1), .05 * s2(u, 1, -.1 * i), 0, .05 * s2(u, 1, -.12 * i)) for i in range(4)]
    s.clip('swim_170', 2.6, lambda P, u: flap(P, u, .42)); s.clip('dash_520', .95, lambda P, u: flap(P, u, .6)); s.clip('idle', 4.5, lambda P, u: flap(P, u, .16)); s.clip('hurt', .5, lambda P, u: flap(P, u, .7)); s.clip('attack', .8, lambda P, u: (flap(P, u, .3), [P.rot('t%d' % (i + 1), -.75 * bump(.1, .4, .5, .7, u) + .1, 0, 0) for i in range(4)])); s.clip('die', 3., lambda P, u: (P.rot('root', 0, 2.9 * float(ss(.1, .8, u))), flap(P, u, .1, bias=-.2 * u))); save(s.r, 'ray', [b, h, g, e])

def whale():
    """The old grey: seventeen metres, scarred, barnacled, in no hurry."""
    s = Swimmer((0, -8.2, .1), (0, -4.2, .1), [(0, -.4, 0), (0, 2.4, 0), (0, 4.8, .1), (0, 6.8, .15), (0, 8.6, .2)], True, jaw=((0, -4.4, -.6), (0, -8.0, -.5)), fins=[('fa.L', (1.5, -2.9, -.8), (3.4, -1.6, -1.6), 'body'), ('fb.L', (3.4, -1.6, -1.6), (5.2, .2, -2.0), 'fa.L')])
    b = Body(s.r, 'being_hide', .11, 11000, .5); b.ao = .8
    def disp(P): under = ss(.1, -.5, P[..., 2]) * ss(1.0, -1., P[..., 1]); return .06 * (fbm(P, .8, 1) - .5) + .07 * under * np.cos(P[..., 0] * 13) + .10 * ss(.70, .85, vnoise(P, 2.4, 4)) * ss(-3, -5, P[..., 1])
    b.disp = disp; b.ball('body', (0, -1.6, 0), (1.75, 3.9, 1.70)).ball('head', (0, -5.4, .25), (1.42, 2.7, .95), (.05, 0, 0)).ball('head', (0, -7.2, .28), (.95, 1.2, .5)).ball('jaw', (0, -5.5, -.62), (1.52, 2.7, .82), (-.10, 0, 0), k=.10).ball('body', (0, 1.2, 1.55), (.12, .7, .35), (-.4, 0, 0), k=.3); b.path(['t1', 't1', 't2', 't3', 't4'], [(0, .6, 0), (0, 2.4, .0), (0, 4.8, .1), (0, 6.8, .15), (0, 8.2, .2)], [1.55, 1.25, .78, .40, .24], sq=(.9, 1, 1.05))
    for i in range(7): b.ball('head', (0, -7.6 + .42 * i, .78 + .06 * i), (.12, .13, .10), k=.05)
    def paint(v, N, c): q = mix(A([.42, .41, .38]), A([.075, .085, .092]), ss(-.75, -.1, v[:, 2] + .9 * (fbm(v, .6, 2) - .5))); q = mix(q, A([.20, .21, .21]), .6 * ss(.55, .68, fbm(v, 1.2, 8))); return mix(q, A([.48, .45, .38]), .9 * ss(.70, .76, vnoise(v, 2.4, 4)) * ss(-2.6, -4.6, v[:, 1])) * (.75 + .5 * fbm(v, 3, 3))[:, None]
    b.paint = paint; h = Hard('being_hide'); fw = lambda k: {'fa.L': 1 - float(ss(.4, .6, k)), 'fb.L': float(ss(.4, .6, k))} if k > .1 else {'body': .5, 'fa.L': .5}
    fin(h, [((1.2, -3.4, -.75), (1.2, -2.2, -.8)), ((3.2, -2.2, -1.5), (3.0, -1.1, -1.5)), ((4.6, -.7, -1.9), (4.2, .0, -1.85)), ((5.6, .7, -2.1), (5.4, .9, -2.05))], .20, fw, paint, ragged=.18, seed=3, ns=13); fin(h, [((.05, 7.7, .2), (.05, 9.0, .2)), ((1.4, 8.5, .22), (1.1, 9.4, .22)), ((2.7, 9.6, .25), (2.5, 9.9, .25))], .13, lambda k: {'t4': 1}, paint, ragged=.12, ns=11)
    e = Hard('being_eye').ball('head', (1.36, -4.6, -.08), .11, BLACK, seg=10)
    def fl(P, u, a): [(P.rot('fa' + S, .1 * a * s2(u, 1, .3), sd * a * (.25 + s2(u, 1, .15)) * .6), P.rot('fb' + S, 0, sd * a * s2(u, 1, .0) * .5)) for S, sd in (('.L', 1), ('.R', -1))]
    s.clip('swim_280', 5.0, lambda P, u: (s.wave(P, u, .16, .10, .15, .2), fl(P, u, .35))); s.clip('dash_650', 2.6, lambda P, u: (s.wave(P, u, .24, .10, .15, .2), fl(P, u, .2))); s.clip('idle', 7.0, lambda P, u: (s.wave(P, u, .06, .10, .15, .2), fl(P, u, .25))); s.clip('feed', 6.0, lambda P, u: (lambda k: (s.wave(P, u, .1, .1, .1, .2), fl(P, u, .4), P.add('head', -.12 * k), P.rot('jaw', .42 * k)))(bump(.1, .4, .6, .9, u)))
    s.clip('hurt', 1., lambda P, u: s.wave(P, u, .3)); s.clip('die', 5., lambda P, u: (P.rot('root', 0, 2.8 * float(ss(.1, .8, u))), s.wave(P, u, .05, .1), P.rot('jaw', .2 * u))); save(s.r, 'whale', [b, h, e])

# ------------------------------------------------------------------ the kraken
KP = lambda dark, pale: (lambda v, N, c: mix(mix(A(dark), A(pale), ss(.45, .68, fbm(v, .55, 3))), A([.30, .10, .07]), .55 * ss(.60, .70, vnoise(v, 1.3, 7))) * (.65 + .6 * fbm(v, 1.8, 2))[:, None])
def kraken():
    """Mantle, fins, head and beak. +Y is the tip of the mantle; the arms grow from sockets around the mouth at -Y."""
    r = Rig(); r.bone('root', (0, 0, 0), (0, 0, .3)); r.bone('head', (0, .5, 0), (0, -3.0, 0), 'root'); r.chain(['m1', 'm2', 'm3'], [(0, .5, 0), (0, 5., .2), (0, 9., .3), (0, 14., .2)], 'root'); r.bone('fin.L', (1.6, 8.5, .3), (5.6, 10., .3), 'm3'); r.bone('beak', (0, -2.8, .0), (0, -4.0, .2), 'head'); r.make()
    for i in range(8): pass
    b = Body(r, 'being_slick', .14, 14000, .9); b.ao = 1.; b.disp = lambda P: .16 * (fbm(P, .7, 1) - .5) + .16 * ss(.62, .80, vnoise(P, 1.0, 4)) * ss(-.2, .5, P[..., 2])
    b.ball('m1', (0, 3.6, .1), (2.7, 3.6, 2.5)).ball('m2', (0, 7.2, .3), (2.3, 3.6, 2.1)).cone('m3', (0, 9., .3), (0, 14.2, .1), 1.7, .25); b.ball('head', (0, -.6, 0), (2.05, 2.1, 1.85)).ball('head', (1.5, -.7, .45), (.95, 1.1, 1.0), k=.4).cone('head', (1.4, -.3, 1.3), (2.4, .5, 2.6), .5, .10, k=.4).cone('head', (.6, .3, 1.7), (1.0, 1.4, 2.7), .4, .08, k=.4); b.ball('m1', (0, .5, -1.5), (.9, 1.6, .7), k=.4)
    for i in range(8): a = (i + .5) * pi / 4; b.cone('head', (1.1 * math.cos(a), -1.6, 1.1 * math.sin(a)), (1.7 * math.cos(a), -3.1, 1.7 * math.sin(a)), .95, .80, k=.5, mirror=False)
    b.ball('head', (0, -3.6, 0), (.8, 1.2, .8), k=.3, sub=True); P0 = KP((.085, .022, .020), (.17, .075, .055)); b.paint = lambda v, N, c: mix(P0(v, N, c), A([.33, .24, .19]), .7 * ss(-.2, -.9, N[:, 2]))
    h = Hard('being_slick'); fin(h, [((1.0, 7.4, .3), (.6, 13.2, .2)), ((3.4, 8.7, .35), (2.6, 12.4, .3)), ((5.8, 10.4, .3), (5.0, 11.8, .3))], .3, lambda k: {'fin.L': float(ss(0, .3, k)), 'm3': 1 - float(ss(0, .3, k))} if k < .3 else {'fin.L': 1}, b.paint, ragged=.2, nc=8, ns=10)
    e = Hard('being_kraken_eye').ball('head', (2.02, -.85, .55), (.50, .62, .62), (.6, .4, .05), seg=20, fn=lambda v, n: np.where(((np.abs(v[:, 2] - .55) < .13 + .05 * np.cos((v[:, 1] + .85) * 9)) & (np.abs(v[:, 1] + .85) < .46))[:, None], A(BLACK), A([.75, .50, .07])))
    k = Hard('being_horn'); k.tube('beak', [(0, -2.7, .35), (0, -3.5, .42), (0, -4.1, .0)], [.55, .42, .03], (.05, .035, .03), (.02, .015, .015), mirror=False, sides=10); k.tube('head', [(0, -2.7, -.3), (0, -3.4, -.36), (0, -3.85, -.05)], [.5, .34, .03], (.05, .035, .03), (.02, .015, .015), mirror=False, sides=10)
    def mant(P, u, a, f): sq = s2(u); P.rot('m1', .02 * a * sq); P.rot('m2', .04 * a * s2(u, 1, -.1)); P.rot('m3', .08 * a * s2(u, 1, -.2)); [P.rot('fin' + S, 0, sd * f * s2(u, 1, -.1), 0) for S, sd in (('.L', 1), ('.R', -1))]
    bake(r, 'idle', 5., lambda P, u: (mant(P, u, .6, .35), P.rot('beak', -.06 * (1 + s2(u, 2))))); bake(r, 'swim_300', 2.8, lambda P, u: mant(P, u, 1.2, .6)); bake(r, 'dash_900', 1.3, lambda P, u: mant(P, u, 1.6, .8)); bake(r, 'attack', 1.4, lambda P, u: (mant(P, u, 1, .4), P.rot('beak', -.7 * abs(s2(u, 1.5)))))
    bake(r, 'hurt', .6, lambda P, u: mant(P, u, 3, .9)); bake(r, 'die', 5., lambda P, u: (mant(P, u, 1 - u, .3 * (1 - u)), P.rot('root', .6 * u, .8 * u))); save(r, 'kraken', [b, h, e, k])

def kraken_arm(low=False):
    """One arm, 20 m long, straight up. Bones b0..b15; suckers on the -Y side. The game bends it."""
    N, L = 16, 20.; r = Rig(); r.bone('root', (0, 0, -.01), (0, 0, 0)); r.chain(['b%d' % i for i in range(N)], [(0, 0, L * i / N) for i in range(N + 1)], 'root'); r.make(); paint = KP((.085, .022, .020), (.17, .075, .055)); rad = lambda t: .82 * (1 - t) ** .8 + .035 + .10 * math.exp(-((t - .86) / .05) ** 2)
    R, S = (34, 7) if low else (76, 16); p = Part('being_slick'); vs, ns, ws = [], [], []
    def wt(z):
        x = z / L * N - .5; i = int(max(0, min(N - 1, math.floor(x)))); f = min(1, max(0, x - i)); f = f * f * (3 - 2 * f); j = min(N - 1, i + 1); return {'b%d' % i: 1 - f, 'b%d' % j: f} if j != i and f > 0 else {'b%d' % i: 1}
    for i in range(R + 1):
        t = i / R; z = t * L; q = rad(t)
        for j in range(S): a = 2 * pi * j / S; f = math.cos(a); d = A([math.sin(a), f, 0]); flat = 1 - .24 * max(0, -f) ** 2; o = A([math.sin(a) * q, f * q * flat, z]); o[:2] *= 1 + .10 * (float(fbm(A([o]), 1.2, 2)[0]) - .5) * 2; vs.append(o); ns.append(d + A([0, 0, .04])); ws.append(wt(z))
    f = [(i * S + j, (i + 1) * S + j, (i + 1) * S + (j + 1) % S, i * S + (j + 1) % S) for i in range(R) for j in range(S)]; vs = A(vs); ns = A(ns); q = f[0]; g = np.cross(vs[q[1]] - vs[q[0]], vs[q[2]] - vs[q[0]]); f = f if g @ ns[q[0]] > 0 else [x[::-1] for x in f]
    under = ss(-.35, -.75, ns[:, 1]); p.add(vs, ns, f, mix(paint(vs, ns, None), A([.42, .29, .22]), .85 * under) * (.75 + .25 * ss(-.2, .5, ns[:, 1]))[:, None], ws); parts = [p]
    if not low:
        h = Hard('being_slick'); z = .8
        while z < L * .985:
            q = rad(z / L); sz = q * .30 + .012
            for sd in (1, -1):
                c = V((sd * q * .42, -q * .74, z + sd * q * .22)); n = V((sd * .32, -1, 0)).normalized(); rings = [(1.0, 0.), (1.08, .30), (.80, .42), (.42, .16), (.0, .10)]; v2, n2, f2 = [], [], []; a1 = n.orthogonal().normalized(); a2 = n.cross(a1); m = 8
                for i, (rr, hh) in enumerate(rings):
                    for j in range(m): a = 2 * pi * j / m; d = a1 * math.cos(a) + a2 * math.sin(a); v2.append(list(c + d * sz * rr + n * sz * hh)); n2.append(list(d * (1 if i < 2 else -.6 if i < 4 else 0) + n * (.3 if i < 2 else .8)))
                for i in range(len(rings) - 1): f2 += [(i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j) for j in range(m)]
                x = f2[0]; g = (V(v2[x[1]]) - V(v2[x[0]])).cross(V(v2[x[2]]) - V(v2[x[0]])); f2 = f2 if g.dot(V(n2[x[0]])) > 0 else [k[::-1] for k in f2]; col = A([[.46, .33, .25]] * (2 * m) + [[.55, .42, .32]] * m + [[.16, .05, .045]] * (2 * m)); h.p.add(v2, n2, f2, col, wt(z))
            z += q * .95 + .06
        k = Hard('being_horn')
        for i in range(7): z = L * (.82 + .02 * i); q = rad(z / L); k.tube(wt(z), [(0, -q * .8, z), (0, -q * 2.0, z + .05), (0, -q * 2.6, z - .12)], [q * .3, q * .2, .004], (.07, .05, .04), sides=5, mirror=False)
        parts += [h, k]
    bake(r, 'idle', .2, lambda P, u: None); save(r, 'kraken_arm_low' if low else 'kraken_arm', parts)

SPECIES = dict(shark=shark, megalodon=megalodon, eel=eel, seal=seal, ray=ray, whale=whale, kraken=kraken, kraken_arm=kraken_arm, kraken_arm_low=lambda: kraken_arm(True))
for n, f in SPECIES.items():
    if not ONLY or n in ONLY: clear(); f()
