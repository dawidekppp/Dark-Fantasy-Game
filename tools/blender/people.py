"""Builds every person: one skeleton, many interchangeable parts, and all human animations.
  blender -b --factory-startup -P tools/blender/people.py -- assets/models/people/people.glb
Parts are named Outfit_*, Head_*, Hair_*, Beard_*, Hat_*, Prop_*. src/people/person_look.gd combines them.
Cloth, skin and hair are painted near white and tinted per person by the game.
"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from organic import *
OUT = sys.argv[sys.argv.index('--') + 1]
W1 = (1, 1, 1); LEA = (.048, .025, .013); LEAD = (.026, .016, .010); IRON = (.2, .2, .21); BRASS = (.45, .3, .1); WOOD = (.17, .1, .055)
rig = Rig()
SH, EL, WR, HE = (.172, 0, 1.44), (.335, .012, 1.21), (.474, -.008, 1.012), (.535, -.02, .925)
def skeleton():
    rig.bone('root', (0, 0, 0), (0, 0, .2)); rig.chain(['hips', 'spine', 'chest', 'neck', 'head'], [(0, 0, .97), (0, 0, 1.08), (0, 0, 1.25), (0, .012, 1.49), (0, .005, 1.57), (0, 0, 1.79)], 'root')
    rig.chain(['arm.L', 'forearm.L', 'hand.L'], [SH, EL, WR, HE], 'chest'); rig.chain(['thigh.L', 'shin.L', 'foot.L'], [(.095, 0, .95), (.105, -.012, .52), (.11, .025, .09), (.115, -.13, .03)], 'hips')
    rig.chain(['cloak1', 'cloak2', 'cloak3'], [(0, .13, 1.42), (0, .2, 1.02), (0, .27, .66), (0, .32, .3)], 'chest'); rig.make()

def st(a, b, x): return min(1, max(0, (x - a) / (b - a)))
def ladder(z, L):
    if z >= L[0][0]: return {L[0][1]: 1}
    for (z0, b0), (z1, b1) in zip(L, L[1:]):
        if z > z1: t = st(z1, z0, z); return {b0: t, b1: 1 - t} if b0 != b1 else {b0: 1}
    return {L[-1][1]: 1}
def trunk_w(p):
    """Torso and skirt: follows the spine above the belt and both legs below it."""
    x, y, z = p
    if z > .97: return ladder(z, [(1.52, 'neck'), (1.44, 'chest'), (1.27, 'chest'), (1.14, 'spine'), (.99, 'hips')])
    s = st(-.09, .09, x); f = st(.95, .66, z) * .88; g = st(.6, .3, z) * .55; return {'hips': 1 - f, 'thigh.L': f * s * (1 - g), 'thigh.R': f * (1 - s) * (1 - g), 'shin.L': f * s * g, 'shin.R': f * (1 - s) * g}
folds = lambda a, f=9, sq=.18, seed=0: (lambda P: a * (1 - 2.6 * np.abs(fbm(P * np.array([1, 1, sq]), f, seed, 2) - .5) - .35))
def pleats(P, hem):
    """Skirt folds that open towards the hem."""
    a = np.arctan2(P[..., 0], P[..., 1]); w = a * 11 + 3.2 * fbm(P * np.array([1, 1, .25]), 5, 3, 2); return .021 * np.sin(w) * ss(.98, max(hem, .1) + .1, P[..., 2]) * (.55 + .7 * fbm(P, 3, 9, 1))
def cloth_paint(dirt=.45, hem=None):
    def fn(v, N, c):
        g = 1 - .28 * (fbm(v, 7, 3) - .3); d = dirt * ss(.75, .05, v[:, 2]) * (.4 + .9 * fbm(v, 11, 8)); c = c * g[:, None]; c = c * (1 - d[:, None]) + np.array([.2, .15, .1]) * d[:, None]
        if hem: k = np.exp(-((v[:, 2] - hem) / .014) ** 2) * .5; c = c * (1 - k[:, None])
        return c
    return fn

def trunk(fem=0, fat=0, hem=.55, flare=.22, mat='p_cloth_a', tris=2600, neck=1.5, grow=0, col=W1, top=None):
    b = Body(rig, mat, .0125, tris, .06, col); g = grow; f = fat
    b.ball('chest', (0, .0, 1.33), (.165 - .018 * fem + .03 * f + g, .118 + .02 * f + g, .15)).ball('spine', (0, -.005 - .025 * f, 1.14), (.142 - .018 * fem + .06 * f + g, .108 + .06 * f + g, .14)).ball('hips', (0, .005, .98), (.158 + .016 * fem + .03 * f + g, .12 + .03 * f + g, .11))
    b.cone('chest', (-.145, .004, 1.432), (.145, .004, 1.432), .062 + g, mirror=False).cone('chest', (0, .01, 1.42), (0, .012, neck), .075 + g * .6, .06 + g * .5, mirror=False)
    if fem: b.ball('chest', (.062, -.085, 1.315), (.062, .06, .062), k=.04)
    if hem < .95: b.cone('hips', (0, .005, .98), (0, .01, hem + .04), .13 + g + .03 * f, flare, mirror=False, sq=(1, .82, 1)); 
    if hem < .95: b.ball('hips', (0, .01, hem - .17), (.6, .6, .17), k=.012, sub=True)   # straight hem
    b.wfn = trunk_w; tw = lambda P: folds(.011, 8, .7, 4)(P + np.stack([P[..., 2] * .5, 0 * P[..., 0], P[..., 0] * .5], -1)); b.disp = lambda P: pleats(P, hem) + tw(P); base = cloth_paint(.5, hem + .015 if hem < .95 else None); b.paint = lambda v, N, c: base(v, N, c) * np.clip(1 + 16 * pleats(v, hem) + 14 * tw(v), .45, 1.25)[:, None]; return b
def sleeves(r0=.062, r1=.045, end=1.0, mat='p_cloth_a', col=W1, tris=1500):
    b = Body(rig, mat, .0115, tris, .035, col); w = V(EL).lerp(V(WR), end)
    b.cone('chest', (.09, .003, 1.437), SH, .058, r0, k=.05).cone('arm.L', SH, EL, r0, (r0 + r1) / 2 + .004).cone('forearm.L', EL, w, (r0 + r1) / 2 + .004, r1); b.disp = folds(.011, 13, 1, 7); cp = cloth_paint(.2); b.paint = lambda v, N, c: cp(v, N, c) * np.clip(1 + 18 * b.disp(v), .5, 1.2)[:, None]; b.soft = .3; return b
def bare_arms(tris=1100):
    b = Body(rig, 'p_skin', .0095, tris, .03, W1); b.cone('arm.L', SH, EL, .05, .04).ball('arm.L', V(SH).lerp(V(EL), .45) + V((0, -.012, 0)), (.045, .047, .07)).cone('forearm.L', EL, WR, .041, .028).ball('forearm.L', V(EL).lerp(V(WR), .25), (.043, .044, .07)); b.soft = .3; return b
def hands(mat='p_skin', col=W1, tris=1300, grow=0):
    b = Body(rig, mat, .0052, tris, .012, col); a, h = V(WR), V(HE); d = (h - a).normalized(); up = V((0, -1, 0)); n = d.cross(up).normalized(); f = up  # f: thumb side (forward), n: palm normal
    c = a + d * .048; P = lambda u, v, w: tuple(a + d * u + f * v + n * w); b.cone('hand.L', P(-.02, 0, 0), P(.02, .002, 0), .027 + grow, .025 + grow).cone('hand.L', P(.03, .022, 0), P(.085, .026, .004), .016 + grow, .012 + grow).cone('hand.L', P(.03, -.016, 0), P(.08, -.02, .004), .016 + grow, .012 + grow).cone('hand.L', P(.02, 0, 0), P(.085, .003, 0), .019 + grow, .014 + grow)
    for i, (v, l) in enumerate(((.029, .072), (.0105, .08), (-.007, .074), (-.024, .058))):
        p0 = P(.088, v, .003); p1 = P(.088 + l * .48, v * 1.05, .012); p2 = P(.088 + l * .74, v * 1.05, .032); p3 = P(.088 + l * .78, v * 1.0, .049); b.path('hand.L', [p0, p1, p2, p3], [.0098 + grow, .0088 + grow, .008 + grow, .0068 + grow], k=.006)
    b.path('hand.L', [P(.012, .022, .006), P(.05, .046, .02), P(.08, .048, .032)], [.015 + grow, .011 + grow, .0085 + grow], k=.012); b.soft = .3; b.ao = .03; return b
def legs(r=.078, mat='p_cloth_b', col=W1, tris=1300):
    b = Body(rig, mat, .0125, tris, .04, col); b.ball('hips', (.05, .005, .95), (.1, .1, .08)).cone('thigh.L', (.092, .002, .92), (.105, -.012, .52), r + .008, r - .016).cone('shin.L', (.105, -.012, .52), (.11, .02, .2), r - .014, r - .028); b.disp = folds(.010, 13, .8, 2); b.paint = cloth_paint(.55); b.soft = .3; return b
def boots(top=.40, mat='p_leather', col=LEA, tris=1700):
    b = Body(rig, mat, .0085, tris, .025, col); b.cone('shin.L', (.106, .008, top), (.11, .024, .13), .074, .045).cone('foot.L', (.11, .025, .10), (.111, .032, .045), .043, .036).cone('foot.L', (.111, .02, .055), (.117, -.10, .036), .037, .034, sq=(1, 1, .95)).ball('foot.L', (.119, -.115, .032), (.042, .06, .032)).ball('foot.L', (.11, .02, -.06), (.3, .4, .06), k=.004, sub=True)
    b.cone('shin.L', (.106, .008, top), (.106, .008, top - .03), .079, .079, k=.008); b.disp = folds(.0035, 26, 1.6, 5); b.paint = lambda v, N, c: c * (.75 + .5 * fbm(v, 16, 2))[:, None] * (1 - .55 * ss(.022, .012, v[:, 2]))[:, None]; b.soft = .3; b.ao = .06; return b
def belt(z=1.02, r=(.166, .128), h=.022, col=LEA, buckle=BRASS, drop=False):
    b = Body(rig, 'p_leather', .008, 900, .008, col); b.ball('hips', (0, .003, z), (r[0] + .014, r[1] + .014, .09)).ball('hips', (0, 0, z + h + .1), (.5, .5, .1), k=.004, sub=True).ball('hips', (0, 0, z - h - .1), (.5, .5, .1), k=.004, sub=True); b.wfn = trunk_w
    m = Hard('p_metal'); y = -r[1] - .014; q = trunk_w((0, y, z)); m.box(q, (0, y, z), (.05, .014, .046), buckle); m.box(q, (0, y - .004, z), (.028, .014, .024), (.02, .015, .01)); return [b, m]
def pouch(x=.13, z=.94):
    b = Body(rig, 'p_leather', .009, 420, .012, LEA); s = 1 if x > 0 else -1; b.ball('hips', (x, -.095, z), (.038, .028, .045), mirror=False).ball('hips', (x, -.112, z + .022), (.036, .018, .024), col=LEAD, mirror=False); b.wfn = trunk_w; return b

# ------------------------------------------------------------------ heads
def head(name, fem=0, jaw=1.0, nose=1.0, brow=1.0, cheek=1.0, wide=1.0, age=0.0, long=1.0):
    b = Body(rig, 'p_skin', .0046, 3400, .02, W1); w = wide; j = jaw; Z = lambda z: 1.665 + (z - 1.665) * (long if z < 1.665 else 1)
    b.ball('head', (0, .014, 1.705), (.0745 * w, .093, .084)).ball('head', (0, -.034, Z(1.638)), (.058 * w, .058, .078)).cone('head', (.046 * w * j, -.004, Z(1.607)), (.018 * j, -.071, Z(1.571)), .021, .017 * j).ball('head', (0, -.079, Z(1.569)), (.02 * j, .017, .016))
    b.cone('neck', (0, .014, 1.46), (0, .006, 1.60), .057 - .008 * fem, .05 - .007 * fem, k=.03).cone('chest', (0, .016, 1.44), (.09, .01, 1.445), .055, .045, k=.03)
    b.cone('head', (.045 * w, -.075, 1.688), (.008, -.089, 1.681), .0105 * brow, .0115 * brow, k=.016).ball('head', (0, -.078, 1.715), (.045, .02, .03), k=.03).ball('head', (.04 * w, -.066, Z(1.636)), (.02, .018, .016 * cheek), k=.022)
    b.ball('head', (.031, -.1, 1.665), (.0165, .02, .0125), k=.013, sub=True).ball('head', (.0308, -.0765, 1.6645), (.0145, .0125, .012), k=.004)
    if fem: b.ball('head', (.036, -.045, Z(1.612)), (.024, .03, .026), k=.025)
    b.path('head', [(.014, -.0865, 1.6615), (.031, -.0962, 1.6725), (.0475, -.082, 1.6645)], [.0028, .0042, .003], k=.005).path('head', [(.015, -.0865, 1.6615), (.031, -.0935, 1.6535), (.0465, -.081, 1.661)], [.0024, .003 + .001 * age, .0024], k=.005)
    n = nose; b.cone('head', (0, -.088, 1.681), (0, -.110 - .006 * (n - 1), 1.638), .0072, .0095 * n, k=.011, mirror=False).ball('head', (0, -.113 - .008 * (n - 1), 1.633), (.0095 * n, .010, .0088), k=.008).ball('head', (.0098 * n, -.1, 1.6305), (.0066, .009, .0068), k=.007).ball('head', (.0062 * n, -.106, 1.6245), (.0032, .005, .004), k=.003, sub=True)
    lz = Z(1.597); b.ball('head', (0, -.086, lz), (.028, .014, .018), k=.014).path('head', [(.0, -.0985, lz + .0045), (.009, -.0975, lz + .0052), (.0225, -.088, lz + .0005)], [.0046, .0046, .0026], k=.004).path('head', [(.0, -.0985, lz - .0062), (.010, -.096, lz - .0055), (.0215, -.0875, lz - .0005)], [.0052 + .001 * fem, .005, .0024], k=.004).ball('head', (0, -.104, lz - .0006), (.0225, .0105, .0011), k=.003, sub=True)
    b.ball('head', (.0765 * w, .012, 1.655), (.0075, .0185, .029), (.1, .18, -.25), k=.008).ball('head', (.0835 * w, .008, 1.658), (.005, .011, .018), (.1, .18, -.25), k=.004, sub=True)
    if age: b.disp = lambda P: age * .0011 * np.sin(P[..., 2] * 520 + fbm(P, 30, 2) * 5) * (ss(1.695, 1.71, P[..., 2]) + .6 * ss(1.6, 1.59, P[..., 2])) * ss(-.04, -.07, P[..., 1])
    def paint(v, N, c):
        x, y, z = v[:, 0], v[:, 1], v[:, 2]; ax = np.abs(x); c = c * (.9 + .22 * fbm(v, 45, 1))[:, None]
        lip = np.exp(-((ax / .024) ** 4 + ((z - lz) / .0095) ** 4)) * ss(-.083, -.092, y); c = mix(c, c * np.array([.82, .47, .44]) if fem else c * np.array([.82, .58, .54]), lip * .85)
        red = np.exp(-(((ax - .04) / .02) ** 2 + ((z - 1.632) / .018) ** 2)) * ss(-.03, -.07, y) + .8 * np.exp(-(ax / .014) ** 2 - ((z - 1.634) / .014) ** 2) * ss(-.09, -.105, y) + .7 * ss(.07, .08, ax); c = mix(c, c * np.array([1.0, .72, .66]), np.clip(red, 0, 1) * .6)
        sock = np.exp(-(((ax - .031) / .021) ** 2 + ((z - 1.664) / .014) ** 2)) * ss(-.05, -.07, y); c = mix(c, c * np.array([.66, .52, .5]), sock * (.5 + .3 * age))
        if not fem: c = mix(c, c * np.array([.72, .7, .7]), ss(1.622, 1.6, z) * ss(1.52, 1.56, z) * ss(.0, -.03, y) * .5)
        return c
    b.paint = paint; b.ao = .022; b.soft = .5
    eye = Hard('p_eye')
    def ec(v, n):
        d = np.hypot(v[:, 0] - .0308 * np.sign(v[:, 0].mean()), v[:, 2] - 1.6645) * (v[:, 1] < -.0765) + (v[:, 1] >= -.0765); return np.where((d < .0045)[:, None], (.004, .004, .005), np.where((d < .0078)[:, None], (.035, .028, .016) if not fem else (.03, .04, .042), (.27, .24, .21)))
    eye.ball('head', (.0308, -.0786, 1.6635), .0148, W1, seg=22, rot=(pi / 2, 0, 0), fn=ec)
    br = Body(rig, 'p_hair', .0032, 260, .004, W1); br.path('head', [(.014, -.0985, 1.6835), (.03, -.0975, 1.6895), (.05, -.0805, 1.6855)], [.0032 * (1 - .3 * fem), .0036 * (1 - .35 * fem), .0014]); br.disp = lambda P: .0012 * (vnoise(P, 260) - .5); br.ao = .01
    return assemble(rig, 'Head_' + name, [b, eye, br])

HC = np.array([0, .014, 1.70])
def hairflow(q, n): return np.array([n[0] * .3, .25 if q[1] > -.02 else (.5 if abs(q[0]) > .03 else -.2), -1.])
def scalp(b, grow=.0, line=1.0):
    b.ball('head', (0, .02, 1.708), (.0815 + grow, .098 + grow, .087 + grow)).ball('head', (0, -.095, 1.65), (.066, .07, .066 * line), k=.012, sub=True).ball('head', (0, -.02, 1.55), (.2, .2, .075), k=.02, sub=True); return b
def hair(name, kind):
    b = Body(rig, 'p_hair', .0062, 1500, .02, W1); n = 260; ln = .045
    if kind == 'short': scalp(b); b.ball('head', (.074, .02, 1.672), (.014, .035, .03))
    elif kind == 'long': scalp(b, .004); b.path('head', [(.066, .025, 1.69), (.078, .035, 1.6), (.075, .05, 1.52)], [.024, .026, .016]).path('head', [(.0, .085, 1.69), (0, .098, 1.6), (0, .095, 1.49)], [.05, .05, .034], sq=(1.6, .75, 1), mirror=False); n = 420; ln = .075
    elif kind == 'bun': scalp(b, .001); b.ball('head', (0, .125, 1.735), (.036, .034, .034), k=.012); n = 160; ln = .03
    elif kind == 'braid':
        scalp(b, .002); b.ball('head', (0, .1, 1.64), (.04, .025, .04))
        for i in range(8): b.ball('chest' if i > 3 else 'neck', ((-1) ** i * .008, .118 + .012 * math.sin(i * .5), 1.6 - i * .036), (.022 - i * .001, .019, .026), k=.004, mirror=False)
        n = 220; ln = .035
    elif kind == 'ring': b.ball('head', (0, .022, 1.665), (.083, .098, .045)).ball('head', (0, -.08, 1.68), (.074, .085, .08), k=.012, sub=True).ball('head', (0, .0, 1.6), (.2, .2, .03), k=.012, sub=True).ball('head', (0, 0, 1.755), (.2, .2, .055), k=.02, sub=True); n = 200; ln = .035
    elif kind == 'wild': scalp(b, .01, .95); b.path('head', [(.07, .02, 1.7), (.088, .03, 1.62)], [.03, .024]).ball('head', (0, .085, 1.67), (.075, .05, .08)); n = 520; ln = .085
    b.disp = lambda P: .006 * (fbm(P * np.array([1, 1, .25]), 55, 3, 2) - .5) * 2; b.paint = lambda v, N, c: c * (.6 + .75 * vnoise(v * np.array([1, 1, .15]), 160, 4))[:, None]; b.ao = .04
    b.fur(n, ln, .42, hairflow, lift=.10, mat='p_haircard', bend=.2, where=lambda q, m: np.where(m[:, 2] < -.5, 0, 1.)); return assemble(rig, 'Hair_' + name, [b])
def beard(name, kind):
    b = Body(rig, 'p_hair', .005, 1000, .014, W1); z = 1.597
    b.cone('head', (.056, -.02, 1.625), (.03, -.066, 1.582), .013, .019).cone('head', (.03, -.066, 1.582), (0, -.083, 1.57), .019, .021).path('head', [(.004, -.1015, z + .012), (.02, -.0955, z + .008), (.03, -.082, z - .008)], [.0065, .0065, .006], k=.006); n = 260; ln = .035
    if kind == 'full': b.path('head', [(0, -.08, 1.57), (0, -.087, 1.52), (0, -.078, 1.47)], [.036, .034, .014], sq=(1.25, .8, 1), mirror=False); n = 420; ln = .055
    if kind == 'mous': b = Body(rig, 'p_hair', .0035, 500, .006, W1); b.path('head', [(.003, -.1035, z + .0125), (.022, -.0985, z + .009), (.04, -.084, z - .006), (.047, -.08, z - .028)], [.0068, .0075, .006, .003]); n = 60; ln = .02
    b.disp = lambda P: .004 * (fbm(P * np.array([1, 1, .3]), 70, 5, 2) - .5) * 2; b.paint = lambda v, N, c: c * (.6 + .7 * vnoise(v * np.array([1, 1, .2]), 170, 6))[:, None]; b.ao = .03
    b.fur(n, ln, .4, lambda q, m: np.array([q[0] * 3, -.15, -1.]), lift=.16, mat='p_haircard', bend=.1); return assemble(rig, 'Beard_' + name, [b])

# ------------------------------------------------------------------ headgear
def hood_part(mat='p_cloth_b', up=True):
    b = Body(rig, mat, .0085, 2000, .03, W1)
    if up: b.ball('head', (0, .025, 1.695), (.112, .132, .125)).cone('head', (0, .1, 1.70), (0, .185, 1.60), .07, .02, mirror=False).cone('neck', (0, .02, 1.6), (0, .02, 1.5), .098, .1, mirror=False).ball('head', (0, -.09, 1.655), (.076, .14, .098), k=.02, sub=True).ball('head', (0, .005, 1.67), (.089, .105, .11), k=.01, sub=True)
    else: b.path('neck', [(.085, .0, 1.495), (.075, .085, 1.505), (0, .125, 1.5)], [.034, .042, .05]).path('neck', [(.085, 0, 1.495), (.05, -.075, 1.475), (0, -.095, 1.45)], [.034, .028, .024]).ball('chest', (0, .15, 1.43), (.07, .04, .08))
    b.cone('chest', (0, .01, 1.47), (0, .012, 1.37), .13, .19, mirror=False, sq=(1.12, .82, 1)); b.ball('chest', (0, 0, 1.27), (.6, .6, .1), k=.01, sub=True)
    if not up: b.cone('neck', (0, .0, 1.46), (0, 0, 1.7), .068, .075, sub=True, k=.01, mirror=False)
    b.disp = folds(.007, 14, .9, 6); b.paint = cloth_paint(0); b.ao = .07
    b.wfn = lambda p: ladder(p[2], [(1.64, 'head'), (1.52, 'neck'), (1.44, 'chest')]); return b
def hats():
    assemble(rig, 'Hat_hood', [hood_part()]); assemble(rig, 'Hat_hooddown', [hood_part(up=False)])
    b = Body(rig, 'p_hard', .0085, 1300, .012, (.36, .25, .1)); b.ball('head', (0, .012, 1.765), (.088, .1, .055)).ball('head', (0, .012, 1.735), (.2, .205, .012)).ball('head', (0, .01, 1.69), (.079, .096, .07), sub=True, k=.004); b.disp = lambda P: .004 * np.sin(P[..., 0] * 9) + .0012 * np.sin(np.hypot(P[..., 0], P[..., 1]) * 620); b.paint = lambda v, N, c: c * (.65 + .6 * vnoise(v, 90, 2))[:, None]; assemble(rig, 'Hat_straw', [b])
    b = Body(rig, 'p_cloth_b', .0075, 1200, .02, W1); b.ball('head', (0, .022, 1.708), (.09, .107, .095)).ball('head', (0, .1, 1.66), (.05, .04, .05)).ball('head', (0, -.1, 1.64), (.07, .075, .076), k=.012, sub=True).ball('head', (0, 0, 1.54), (.2, .2, .07), k=.02, sub=True); b.disp = folds(.005, 24, 1, 3); b.ao = .04; b.paint = cloth_paint(0); assemble(rig, 'Hat_scarf', [b])
    b = Body(rig, 'p_cloth_b', .0075, 1000, .02, W1); b.ball('head', (0, .02, 1.75), (.094, .108, .042)).ball('head', (.03, .03, 1.782), (.07, .085, .03), mirror=False).ball('head', (0, 0, 1.66), (.2, .2, .065), k=.01, sub=True); b.disp = folds(.005, 20, 1, 9); b.ao = .04; b.paint = cloth_paint(0); assemble(rig, 'Hat_cap', [b])
    b = Body(rig, 'p_metal', .0065, 1600, .01, IRON); b.ball('head', (0, .015, 1.735), (.094, .112, .085)).cone('head', (0, .015, 1.728), (0, .015, 1.706), .112, .150, mirror=False, k=.012, sq=(1, 1.1, 1)).ball('head', (0, .01, 1.665), (.3, .3, .046), k=.004, sub=True).ball('head', (0, .015, 1.70), (.084, .102, .1), k=.004, sub=True).cone('head', (0, -.09, 1.76), (0, .12, 1.77), .006, mirror=False, k=.004)
    b.paint = lambda v, N, c: c * (.7 + .6 * fbm(v, 30, 1))[:, None]; b.ao = .03
    m = Body(rig, 'p_metal', .008, 1000, .015, (.13, .13, .135)); m.ball('head', (0, .02, 1.665), (.09, .105, .1)).cone('neck', (0, .02, 1.6), (0, .015, 1.47), .085, .12, mirror=False).ball('head', (0, -.1, 1.655), (.056, .075, .085), k=.02, sub=True); m.disp = lambda P: .0016 * np.sin(P[..., 0] * 700) * np.sin(P[..., 2] * 700); m.wfn = lambda p: ladder(p[2], [(1.6, 'head'), (1.52, 'neck'), (1.46, 'chest')]); m.ao = .04; assemble(rig, 'Hat_helm', [b, m])

# ------------------------------------------------------------------ outfits
def apron(z0=.52, top=1.36, r=(.172, .134), mat='p_leather', col=(.07, .038, .019), grow=.0, hem=None):
    b = Body(rig, mat, .011, 1300, .03, col); g = .012 + grow
    b.ball('spine', (0, 0, 1.12), (r[0] + g, r[1] + g, .3)).cone('hips', (0, .0, .98), (0, .01, z0), .135 + g, .205 + g, mirror=False, sq=(1, .84, 1)).ball('hips', (0, 0, z0 - .16), (.6, .6, .16), k=.006, sub=True).ball('chest', (0, 0, top + .2), (.6, .6, .2), k=.006, sub=True).ball('hips', (0, .4, 1.0), (.6, .42, .9), k=.006, sub=True)
    b.ball('chest', (.21, -.05, 1.38), (.12, .3, .25), k=.02, sub=True); b.wfn = trunk_w; b.disp = lambda P: pleats(P, hem or z0) + folds(.006, 8, .2, 3)(P); b.paint = lambda v, N, c: c * (.55 + .85 * fbm(v, 9, 5))[:, None] * np.clip(1 + 14 * pleats(v, hem or z0), .5, 1.2)[:, None]; return b
def straps(col=LEA, r=.013, y=.13): h = Hard('p_leather'); h.tube('chest', [(.09, -y - .012, 1.33), (.105, -.09, 1.44), (.10, .0, 1.497), (.09, .09, 1.44), (.05, y + .005, 1.25)], [r] * 5, col, sides=5, sq=.35, up=(0, -1, .3)); return h
def cloak(mat='p_cloth_b', z1=.26, col=W1, full=1.95, hem=None):
    rows = []; J, I = 13, 30
    for j in range(J + 1):
        t = j / J; z = 1.455 - (1.455 - z1) * t; R = []
        for i in range(I + 1): u = i / I * 2 - 1; a = u * full; f = (math.sin(u * 17) * .5 + math.sin(u * 29 + 1) * .25) * .05 * t; rx = .2 + .16 * t ** .7 + f; ry = .15 + .19 * t ** .8 + f; R.append((-math.sin(a) * rx, math.cos(a) * ry + .02 * t, z + .03 * math.cos(u * 9) * t + .02 * math.cos(a)))
        rows.append(R)
    def w(p): return ladder(p[2], [(1.4, 'chest'), (1.2, 'cloak1'), (.84, 'cloak2'), (.48, 'cloak3')])
    def c(q): k = 1 - .25 * fbm(q, 8, 2); d = ss(.7, .25, q[:, 2]) * (.3 + .6 * fbm(q, 13, 6)); return np.asarray(col) * (k * (.72 + .3 * np.sin(np.arctan2(q[:, 0], q[:, 1]) * 16) * ss(1.3, .5, q[:, 2])))[:, None] * (1 - .5 * d[:, None]) + np.array([.12, .09, .06]) * .5 * d[:, None]
    h = Hard(mat); h.sheet(rows, c, w); h.sheet([r[::-1] for r in rows], lambda q: c(q) * .6, w); return h
def collar(mat='p_cloth_b', furry=False):
    b = Body(rig, mat, .009, 1300, .03, W1 if not furry else (.16, .11, .07)); b.cone('chest', (0, .01, 1.5), (0, .012, 1.40), .10, .185, mirror=False, sq=(1.12, .86, 1)).ball('chest', (0, 0, 1.3), (.6, .6, .1), k=.01, sub=True); b.disp = folds(.006, 13, .8, 8); b.wfn = lambda p: ladder(p[2], [(1.55, 'neck'), (1.47, 'chest')]); b.paint = cloth_paint(0)
    if furry: b.fur(700, .055, .5, lambda q, n: np.array([n[0] * .4, n[1] * .4, -1]), lift=.35, mat='being_card')
    return b
def outfits():
    A = lambda n, *p: assemble(rig, 'Outfit_' + n, [x for q in p for x in (q if isinstance(q, list) else [q])])
    A('tunic', trunk(hem=.62, flare=.215), sleeves(), hands(), legs(), boots(), belt(), pouch())
    A('worker', trunk(hem=.72, flare=.2, fat=.35), sleeves(.066, .055, .35), bare_arms(), hands(), legs(.082), boots(.3), apron(.5, r=(.178, .142), grow=.02, hem=.72), straps(y=.14), belt(1.03, (.186, .158)))
    A('farmer', trunk(hem=.78, flare=.195, fat=.15, col=(.92, .9, .84)), sleeves(.064, .052, .55), bare_arms(), hands(), legs(.088), boots(.24, col=(.09, .06, .04)), straps(LEAD), belt(1.0, (.172, .135), .016, LEAD, IRON))
    A('dress', trunk(1, hem=.09, flare=.275, tris=3400), sleeves(.056, .042), hands(tris=1200), boots(.16, col=LEAD), belt(1.07, (.142, .112), .02))
    A('dress_apron', trunk(1, .3, hem=.12, flare=.27, tris=3200), sleeves(.058, .05, .5), bare_arms(), hands(tris=1200), boots(.16, col=LEAD), apron(.26, 1.2, (.168, .138), 'p_cloth_b', W1, .012, .12), belt(1.08, (.158, .128), .012, LEAD, LEAD))
    A('robe', trunk(hem=.10, flare=.25, fat=.5, tris=3400), sleeves(.068, .075), hands(), boots(.16, col=LEAD), belt(1.06, (.19, .168), .032, (.2, .05, .04), BRASS), collar(furry=True))
    chain = trunk(hem=.6, flare=.215, mat='p_metal', grow=.008, col=(.14, .14, .145)); chain.paint = lambda v, N, c: c * (.6 + .8 * vnoise(v, 40))[:, None]; tab = apron(.66, 1.5, (.176, .138), 'p_cloth_a', W1, .016, .6); tab2 = Body(rig, 'p_metal', .009, 1300, .015, IRON); tab2.ball('arm.L', (.178, .0, 1.455), (.082, .088, .06), (0, .6, 0)).cone('forearm.L', V(EL).lerp(V(WR), .2), V(EL).lerp(V(WR), .92), .062, .050); tab2.paint = lambda v, N, c: c * (.65 + .7 * fbm(v, 22, 2))[:, None]
    A('guard', chain, tab, sleeves(.064, .048, mat='p_cloth_b'), tab2, hands('p_leather', LEAD, 1100, .003), legs(), boots(.44), belt(1.03, (.184, .15), .024))
    A('traveller', trunk(hem=.6, flare=.215), sleeves(), hands(), legs(), boots(.46), belt(), pouch(-.13), cloak(), hood_part(up=False))
    A('shawl', trunk(1, .15, hem=.11, flare=.265, tris=3200), sleeves(.058, .046), hands(tris=1200), boots(.16, col=LEAD), belt(1.07, (.15, .12), .014, LEAD, LEAD), collar())
    # the player: layered travelling clothes, cloak, pack, bedroll, lantern and blade
    vest = Body(rig, 'p_leather', .011, 2200, .04, (.05, .030, .018)); vest.ball('chest', (0, 0, 1.33), (.178, .131, .15)).ball('spine', (0, -.004, 1.15), (.156, .122, .14)).cone('hips', (0, .003, 1.0), (0, .006, .78), .145, .185, mirror=False, sq=(1, .82, 1)).cone('chest', (-.12, .004, 1.44), (.12, .004, 1.44), .06, mirror=False).ball('hips', (0, 0, .62), (.6, .6, .18), k=.008, sub=True).cone('chest', (0, -.02, 1.6), (0, -.09, 1.38), .075, .02, mirror=False, sub=True, k=.012); vest.wfn = trunk_w; vest.disp = lambda P: pleats(P, .62) + folds(.004, 13, .6, 9)(P); vest.paint = lambda v, N, c: c * (.6 + .8 * fbm(v, 12, 5))[:, None] * (1 - .5 * np.exp(-(v[:, 0] / .006) ** 2) * (v[:, 1] < 0))[:, None]
    brac = Body(rig, 'p_leather', .0085, 700, .01, LEA); brac.cone('forearm.L', V(EL).lerp(V(WR), .28), V(EL).lerp(V(WR), .95), .062, .050)
    pk = Body(rig, 'p_leather', .012, 1500, .02, (.07, .041, .023)); C = 'chest'
    pk.ball(C, (0, .235, 1.20), (.15, .085, .19)).ball(C, (0, .235, 1.25), (.155, .09, .13)).ball(C, (0, .31, 1.12), (.095, .045, .085), k=.008).ball(C, (.155, .22, 1.13), (.04, .055, .085), k=.008); pk.disp = folds(.006, 12, 1, 4); pk.paint = lambda v, N, c: c * (.55 + .9 * fbm(v, 11, 3))[:, None]
    roll = Hard('p_cloth_b'); roll.tube(C, [(-.235, .24, 1.435), (-.23, .24, 1.435), (-.1, .24, 1.437), (.1, .24, 1.437), (.23, .24, 1.435), (.235, .24, 1.435)], [.05, .068, .072, .072, .068, .05], (.8, .75, .7), sides=14, mirror=False)
    g = Hard('p_leather'); g.tube(C, [(.13, .24, 1.515), (.13, .318, 1.44), (.13, .3, 1.3), (.12, .33, 1.18)], [.012] * 4, LEAD, sides=5, sq=.4); g.tube(C, [(.115, .17, 1.40), (.12, .06, 1.51), (.125, -.07, 1.47), (.135, -.147, 1.34), (.16, -.12, 1.17), (.185, .08, 1.06)], [.018] * 6, LEA, sides=6, sq=.35)
    Q = trunk_w((.2, 0, .99)); g.tube(Q, [(.215, -.06, .985), (.25, .10, .66), (.275, .22, .43)], [.027, .024, .011], LEAD, sides=7, mirror=False, sq=.5)
    m = Hard('p_metal'); m.tube(Q, [(.215, -.063, .99), (.203, -.118, 1.105)], [.013, .012], (.03, .02, .015), sides=7, mirror=False); m.ball(Q, (.201, -.128, 1.125), .02, BRASS, mirror=False, seg=8); m.box(Q, (.2145, -.066, .997), (.026, .12, .02), IRON, (-.45, 0, 0))
    lan = (-.235, -.055, .865); L = Hard('lantern_glow'); L.box({'hips': 1}, lan, (.06, .06, .095), W1); m.box({'hips': 1}, V(lan) + V((0, 0, .056)), (.088, .088, .018), IRON, taper=.5); m.box({'hips': 1}, V(lan) - V((0, 0, .056)), (.088, .088, .016), IRON); m.tube({'hips': 1}, [V(lan) + V((0, 0, .06)), (-.215, -.05, .99)], [.006] * 2, IRON, sides=5, mirror=False)
    for x in (-1, 1):
        for y in (-1, 1): m.tube({'hips': 1}, [V(lan) + V((x * .036, y * .036, -.05)), V(lan) + V((x * .036, y * .036, .05))], [.0045] * 2, IRON, sides=4, mirror=False)
    A('player', trunk(hem=.62, flare=.2), sleeves(.06, .046), vest, brac, hands(), legs(.08), boots(.47, tris=2200), belt(1.03, (.17, .135), .022), pouch(-.12), pouch(.1), cloak(), pk, roll, g, m, L)

def props():
    """Held in the right hand: built around the fist, blade or shaft pointing forward and up."""
    a, h = V(mx(WR)), V(mx(HE)); c = a + (h - a) * .95; f = V((0, -1, 0)); T = lambda n, *p: assemble(rig, 'Prop_' + n, list(p)); R = 'hand.R'; n = (h - a).normalized().cross(f).normalized(); c = c + n * .022
    P = lambda u, s=0, w=0: tuple(c + f * u + (h - a).normalized() * s + n * w)
    s = Hard('p_metal'); s.tube(R, [P(-.07), P(.075)], [.014, .015], (.035, .022, .015), sides=8, mirror=False); s.ball(R, P(-.088), .021, BRASS, mirror=False, seg=8); s.tube(R, [P(.085, -.085), P(.09, 0), P(.085, .085)], [.009, .013, .009], IRON, sides=6, mirror=False)
    s.tube(R, [P(.095), P(.12), P(.5), P(.68), P(.76)], [.026, .027, .023, .019, .002], (.42, .43, .45), sides=4, sq=.2, mirror=False, up=tuple((h - a).normalized())); T('sword', s)
    s = Hard('p_hard'); s.tube(R, [P(-.95), P(1.1)], [.015, .013], WOOD, sides=7, mirror=False); q = Hard('p_metal'); q.tube(R, [P(1.08), P(1.14), P(1.2), P(1.4)], [.017, .017, .034, .002], IRON, sides=4, sq=.3, mirror=False); T('spear', s, q)
    s = Hard('p_hard'); s.tube(R, [P(-.08), P(.27)], [.014, .013], WOOD, sides=7, mirror=False); q = Hard('p_metal'); q.box(R, P(.27), (.05, .05, .12), IRON); T('hammer', s, q)
    s = Hard('p_hard'); s.tube(R, [P(-.55), P(.95)], [.013, .013], WOOD, sides=7, mirror=False); q = Hard('p_hard')
    for i in range(16): x = (i - 7.5) * .013; q.tube(R, [P(.92, x * .3), P(1.0, x), P(1.22, x * 1.7)], [.009, .011, .004], (.35, .25, .11), sides=4, mirror=False)
    T('broom', s, q)
    s = Hard('p_hard'); s.tube(R, [P(-.5), P(.9)], [.014, .013], WOOD, sides=7, mirror=False); q = Hard('p_metal')
    for x in (-.07, 0, .07): q.tube(R, [P(.88, x * .3), P(.95, x), P(1.2, x * 1.05, -.02)], [.008, .007, .002], IRON, sides=5, mirror=False)
    T('fork', s, q)
    s = Hard('p_hard'); s.tube(R, [P(-.1), P(.32)], [.007, .007], WOOD, sides=6, mirror=False); s.ball(R, P(.35), (.032, .045, .014), WOOD, mirror=False, seg=8); T('ladle', s)
    s = Hard('p_hard'); s.tube(R, [P(-.07), P(.04)], [.012, .013], WOOD, sides=7, mirror=False); q = Hard('p_metal'); q.tube(R, [P(.045, .01), P(.06, .014), P(.17, .014), P(.24, .0)], [.024, .028, .024, .002], (.4, .41, .43), sides=4, sq=.09, mirror=False, up=tuple((h - a).normalized())); T('knife', s, q)
    # basket carried in front with both hands, tied to the chest so it stays level
    b = Body(rig, 'p_hard', .011, 1100, .012, (.27, .17, .08)); b.cone('chest', (0, -.36, 1.0), (0, -.36, 1.14), .13, .165, mirror=False, sq=(1.15, .85, 1)).ball('chest', (0, -.36, 1.4), (.4, .4, .21), k=.006, sub=True).ball('chest', (0, -.36, .8), (.4, .4, .11), k=.02, sub=True).cone('chest', (0, -.36, 1.07), (0, -.36, 1.3), .135, .18, mirror=False, sq=(1.15, .85, 1), k=.004, sub=True); b.disp = lambda P: .004 * np.sin(np.arctan2(P[..., 0], P[..., 1] + .36) * 26 + np.floor(P[..., 2] * 60) * pi); b.paint = lambda v, N, c: c * (.6 + .7 * vnoise(v, 60, 2))[:, None]; b.ao = .05; b.wfn = lambda p: {'chest': 1}
    s = Body(rig, 'p_cloth_b', .012, 500, .03, W1); s.ball('chest', (.04, -.35, 1.15), (.11, .09, .06), mirror=False).ball('chest', (-.05, -.37, 1.14), (.1, .09, .065), mirror=False); s.wfn = b.wfn; s.disp = folds(.01, 14, 1, 3); T('basket', b, s)
    b = Body(rig, 'p_cloth_b', .015, 1100, .05, (.75, .66, .5)); b.ball('chest', (-.14, .1, 1.6), (.13, .26, .12), (.25, 0, .1), mirror=False).ball('chest', (-.14, -.12, 1.55), (.1, .12, .09), mirror=False); b.wfn = lambda p: {'chest': 1}; b.disp = folds(.012, 9, 1, 5); b.paint = cloth_paint(0); T('sack', b)

# ------------------------------------------------------------------ animation
HANG = .47
AX = lambda s: V((-.82 * s, 0, -.57 * s)) if s > 0 else V((-.82, 0, .57))
def arm(P, sd, swing=0., out=.06, elbow=.25, twist=0., hand=(0, 0, 0)):
    S = 'L' if sd > 0 else 'R'; d = V((.57 * sd, 0, -.82)); ax = d.cross(V((0, -1, 0))).normalized()
    P.q['arm.' + S] = Quaternion((1, 0, 0), swing) @ Quaternion((0, 1, 0), sd * (HANG - out)) @ Quaternion(d, twist * sd); P.q['forearm.' + S] = Quaternion(ax, elbow); P.q['hand.' + S] = Euler((hand[0], hand[1] * sd, hand[2] * sd)).to_quaternion()
def reach(P, sd, target, pole=(.5, .5, -.8), turn=None):
    S = 'L' if sd > 0 else 'R'; P.ik('arm.' + S, 'forearm.' + S, 'hand.' + S, target, (pole[0] * sd, pole[1], pole[2]))
    if turn: P.rot('hand.' + S, *turn)
ANK = V((.11, .025, .09)); BALL = V((.115, -.11, .02)); HEEL = V((.11, .06, .0))
def foot(P, sd, y=0., z=0., pitch=0., x=0., yaw=0., pole=(0.12, -1, 0)):
    """Foot on the ground at offset y (negative is forward) lifted by z; positive pitch rises on the toes."""
    S = 'L' if sd > 0 else 'R'; m = lambda v: V((v.x * sd, v.y, v.z)); piv = m(BALL if pitch > 0 else HEEL); q = Euler((pitch, 0, yaw * sd)).to_quaternion(); a = piv + q @ (m(ANK) - piv) + V((x * sd, y, z)); P.ik('thigh.' + S, 'shin.' + S, 'foot.' + S, a, (pole[0] * sd + math.sin(yaw * sd) * .5, pole[1], pole[2]), q)
def gait(P, u, S=.74, d=.6, lift=.06, hz=-.022, bob=.018, lean=.04, sw=.4, el=.3, elk=.25, yaw=.09, off=.45, on=-.3, sway=.018, head=0., carry=None, wide=0.):
    w = 2 * pi; P.move('hips', math.sin(w * (u - d / 2 + .25)) * -sway, 0, hz - bob * math.cos(2 * w * (u - (d / 2 if d > .5 else d / 2 + .25)))); P.rot('hips', lean * .4, math.sin(w * (u - d / 2 + .25)) * .035, math.cos(w * u) * yaw)
    P.rot('spine', lean * .5, 0, -math.cos(w * u) * yaw * .9); P.rot('chest', lean * .3, 0, -math.cos(w * u) * yaw * .9); P.rot('neck', -lean * .4); P.rot('head', -lean * .5 + head + .015 * math.cos(2 * w * u), 0, math.cos(w * u) * yaw * .8)
    for sd in (1, -1):
        v = (u + (0 if sd > 0 else .5)) % 1
        if v < d: k = v / d; y = -S / 2 + S * k; z = 0; p = on * (1 - ss(0, .18, k)) + off * ss(.55, 1, k)
        else: k = (v - d) / (1 - d); e = k * k * (3 - 2 * k); y = S / 2 - S * e; z = lift * math.sin(pi * k) ** .9; p = off + (off * .7) * math.sin(pi * min(k * 1.6, 1)) * (1 - k) + (on - off) * ss(.25, 1, k)
        foot(P, sd, y, z, float(p), x=-wide)
        if carry is None: s = -math.cos(w * (v)); arm(P, sd, -s * sw * -1 - .02, .05 + .05 * sw, el + elk * (.5 + .5 * math.cos(w * v + pi)), .15)
    if carry: carry(P)
def breathe(P, u, n=1, a=1.): b = math.sin(2 * pi * u * n); P.add('chest', -.018 * a * b); P.add('neck', .01 * a * b); return b
def stand(P, dz=-.008, x=0., yaw=0.):
    P.move('hips', x, 0, dz - abs(x) * .12); P.rot('hips', 0, x * 1.6, yaw)
    for sd in (1, -1): foot(P, sd, .015 if sd > 0 else -.03, 0, 0, x=.02, yaw=.14)
def relaxed(P, k=0.): [arm(P, sd, -.03 + k * .02 * sd, .07, .28, .2) for sd in (1, -1)]
def hold(P, z=1.06, y=-.32, w=.17):
    for sd in (1, -1): reach(P, sd, (w * sd, y, z), (.7, .3, -.7), (-.5, 0, 0))

def clips():
    B = lambda n, l, f, sk=(): bake(rig, n, l, f, set(sk) | {'cloak1', 'cloak2', 'cloak3'}); s2 = lambda u, n=1, p=0: math.sin(2 * pi * (u * n + p))
    def idle(P, u): stand(P, -.012, .022 * s2(u)); P.rot('spine', 0, -.03 * s2(u)); breathe(P, u, 2); P.rot('head', .02, .0, .13 * s2(u, 1, .2)); relaxed(P, s2(u, 2))
    def idle2(P, u):
        stand(P, -.012, -.03); P.rot('spine', .02, .05); breathe(P, u, 2); k = curve([(0, dict(h=0., a=0.)), (.25, dict(h=.7)), (.45, dict(h=.7)), (.6, dict(h=-.5)), (.8, dict(h=-.5)), (1, dict(h=0.))], u)['h']; P.rot('head', 0, 0, k); P.rot('neck', 0, 0, k * .3); P.add('chest', 0, 0, k * .15); relaxed(P)
        reach(P, -1, (-.21, -.06, 1.05), (.9, .5, 0), (0, 0, 0))
    B('idle', 5.0, idle); B('idle_look', 6.0, idle2)
    sp = lambda S, d, v: S / (d * v)
    B('walk@140', sp(.74, .6, 1.4), lambda P, u: gait(P, u)); B('walk_f@120', sp(.6, .61, 1.2), lambda P, u: gait(P, u, .6, .61, .045, -.016, .014, .03, .3, .35, .15, .13, sway=.024, wide=.025)); B('walk_old@85', sp(.46, .66, .85), lambda P, u: gait(P, u, .46, .66, .035, -.05, .01, .32, .2, .5, .1, .06, head=-.1))
    B('run@440', sp(.9, .36, 4.4), lambda P, u: gait(P, u, .9, .36, .22, -.055, .035, .2, .75, 1.25, .5, .16, .75, -.15, .01)); B('sprint@740', sp(1.12, .28, 7.4), lambda P, u: gait(P, u, 1.12, .28, .33, -.075, .04, .34, 1.05, 1.45, .5, .2, .95, -.05, .006))
    B('carry_idle', 3.5, lambda P, u: (stand(P, -.015), breathe(P, u, 1), P.add('spine', -.05), hold(P, 1.055 + .003 * s2(u)))); B('carry_walk@120', sp(.6, .61, 1.2), lambda P, u: gait(P, u, .6, .61, .045, -.02, .014, -.04, carry=lambda P: hold(P, 1.055)))
    def shoulder(P, u, mv): 
        if mv: gait(P, u, .6, .61, .045, -.03, .014, .1)
        else: stand(P, -.02); breathe(P, u); arm(P, 1, 0, .06, .3)
        reach(P, -1, V((-.2, -.17, 1.56)), (.8, -.3, -.6))
    B('sack_walk@120', sp(.6, .61, 1.2), lambda P, u: shoulder(P, u, 1)); B('sack_idle', 3, lambda P, u: shoulder(P, u, 0))
    def talk(P, u):
        stand(P, -.012, .02 * s2(u)); breathe(P, u, 2); a = curve([(0, dict(l=0., r=0., n=0.)), (.12, dict(l=1.)), (.3, dict(l=.6, n=.12)), (.42, dict(l=0., r=0., n=0.)), (.55, dict(r=1., n=.1)), (.7, dict(r=.55, n=0.)), (.8, dict(r=1.)), (1, dict(l=0., r=0., n=0.))], u)
        for sd, k in ((1, a['l']), (-1, a['r'])): arm(P, sd, -.03 - .5 * k, .07 + .12 * k, .3 + 1.15 * k, .2 - .8 * k, (-.3 * k, 0, 0))
        P.rot('head', a['n'], .05 * s2(u, 2), .1 * s2(u))
    B('talk', 5, talk)
    def reach_c(P, u): k = float(ss(0, .4, u) * ss(1, .6, u)); stand(P, -.01); P.add('spine', .16 * k); P.add('chest', .08 * k, 0, .15 * k); relaxed(P); q = V((-.22, -.03, .82)).lerp(V((-.14, -.55, 1.18)), k); reach(P, -1, q, (.6, .5, -.6)); P.rot('head', .15 * k)
    B('reach', 1.4, reach_c)
    def pick(P, u):
        k = float(ss(0, .42, u) * ss(1, .6, u)); P.move('hips', 0, .13 * k, -.40 * k - .008); P.rot('hips', .45 * k); P.rot('spine', .4 * k); P.rot('chest', .25 * k); P.rot('head', -.3 * k); foot(P, 1, -.12 * k, 0, 0, yaw=.14); foot(P, -1, .12 * k, 0, .5 * k, yaw=.1); arm(P, 1, -.5 * k, .08, .3 + .9 * k); reach(P, -1, V((-.22, -.03, .82)).lerp(V((-.1, -.42, .12)), k), (.6, .5, 0))
    B('pickup', 1.1, pick)
    B('nod', 1.0, lambda P, u: (stand(P), relaxed(P), P.rot('head', .28 * math.sin(pi * u) ** 2 * (1 if u < .5 else .9)), P.add('chest', .04 * math.sin(pi * u)))); B('refuse', 1.3, lambda P, u: (stand(P), relaxed(P), P.rot('head', .05, 0, .38 * s2(u, 2) * math.sin(pi * u))))
    def wave(P, u): k = float(ss(0, .2, u) * ss(1, .82, u)); stand(P); breathe(P, u); arm(P, 1); q = V((-.22, -.03, .82)).lerp(V((-.36 - .08 * s2(u, 4) * k, -.12, 1.72)), k); reach(P, -1, q, (.9, .3, -.3)); P.rot('head', -.03, 0, 0)
    B('wave', 2.0, wave)
    def think(P, u): stand(P, -.012, -.025); breathe(P, u, 2); reach(P, 1, (-.04, -.16, 1.13), (.8, .2, -.5), (0, 0, 0)); reach(P, -1, V((-.035, -.155, 1.49 + .004 * s2(u, 3))), (.6, -.2, -.9)); P.rot('head', .12, .08 * s2(u), .06)
    B('think', 4, think)
    def sit(P, u):
        P.move('hips', 0, .0, -.47); P.rot('hips', -.06); P.rot('spine', .1); breathe(P, u, 1); P.rot('head', .02, 0, .15 * s2(u))
        for sd in (1, -1): foot(P, sd, -.42, 0, 0, x=.05, yaw=.15, pole=(.15, -1, .6)); reach(P, sd, (.13 * sd, -.32, .62), (.8, .5, -.2))
    B('sit', 4.5, sit)
    def drink(P, u): sit(P, u); k = float(ss(.1, .35, u) * ss(.85, .6, u)); reach(P, -1, V((-.13, -.32, .62)).lerp(V((-.04, -.2, 1.06)), k), (.8, .2, -.6)); P.rot('head', -.25 * k)
    B('sit_drink', 4, drink)
    def tool(P, u, hi, lo, bend, two=False, split=.55):
        k = float(ss(0, split, u) if u < split else 1 - ss(split, split + .16, u)); stand(P, -.05); P.rot('spine', .05 + bend * (1 - k)); P.rot('chest', .05 + bend * (1 - k) - .1 * k, 0, -.25 * k); P.rot('head', .15 - bend * .3 * (1 - k)); foot(P, 1, -.16, 0, 0, yaw=.1); foot(P, -1, .1, 0, 0, yaw=.3); q = V(lo).lerp(V(hi), k); reach(P, -1, q, (.8, .5, -.4), (.5 - 1.2 * k, 0, 0))
        reach(P, 1, q + V((.12, -.12, .0)) if two else (.13, -.42, .98), (.7, .5, -.5))
    B('hammer', 1.15, lambda P, u: tool(P, u, (-.24, -.1, 1.55), (-.13, -.46, 1.02), .16)); B('chop', .8, lambda P, u: tool(P, u, (-.17, -.38, 1.24), (-.13, -.46, 1.0), .08))
    def fork(P, u): k = .5 - .5 * math.cos(2 * pi * u); stand(P, -.08); foot(P, 1, -.22, 0, 0); foot(P, -1, .14, 0, .1, yaw=.3); P.rot('spine', .5 - .25 * k); P.rot('chest', .15, 0, -.25 + .4 * k); P.rot('head', .05); q = V((-.22, -.18, .86 + .2 * k)); reach(P, -1, q, (.8, .7, -.1), (.55 - .7 * k, 0, 0)); reach(P, 1, q + V((.16, -.34, -.2 + .1 * k)), (.8, .4, -.2))
    B('fork', 2.0, fork)
    def sweep(P, u): k = s2(u); stand(P, -.03); P.rot('spine', .22, 0, .12 * k); P.rot('chest', .1, 0, .2 * k); P.rot('head', .2); q = V((-.12 + .08 * k, -.24, 1.12)); reach(P, -1, q, (.8, .5, -.4), (.95, 0, .2 * k)); reach(P, 1, q + V((.06 + .05 * k, -.13, -.25)), (.8, .5, -.4))
    B('sweep', 1.8, sweep)
    def stir(P, u): stand(P, -.02); P.rot('spine', .14); P.rot('head', .3); reach(P, -1, V((-.06 + .07 * math.cos(2 * pi * u), -.42 + .07 * s2(u), 1.12)), (.8, .3, -.3), (.8, 0, 0)); reach(P, 1, (.2, -.36, 1.0), (.7, .5, -.5))
    B('stir', 1.3, stir)
    B('guard', 5, lambda P, u: (stand(P, -.01, .012 * s2(u)), breathe(P, u, 2), P.rot('head', 0, 0, .35 * s2(u)), arm(P, 1, 0, .1, .3), reach(P, -1, (-.33, -.2, 1.12), (.6, .8, -.4), (-1.35, 0, 0))))
    # movement extras and combat (player)
    def air(P, u): P.move('hips', 0, 0, 0); P.rot('hips', .1); P.rot('spine', .12); [arm(P, sd, -.35 + .1 * s2(u) * sd, .75, .7) for sd in (1, -1)]; foot(P, 1, -.22, .32, .3); foot(P, -1, .22, .16, .7); P.rot('head', -.05)
    B('air', 1.0, air)
    def swim(P, u, mv):
        k = .5 - .5 * math.cos(2 * pi * u); P.rot('root', 1.25 if mv else .15); P.move('root', 0, .0, 1.0 if mv else -.02 + .02 * s2(u)); P.rot('spine', -.1); P.rot('head', -.85 if mv else -.1)
        for sd in (1, -1):
            S = 'L' if sd > 0 else 'R'; f = math.sin(4 * pi * u + (0 if sd > 0 else pi)) if mv else math.sin(2 * pi * u + (0 if sd > 0 else pi)); P.rot('thigh.' + S, .28 * f - (0 if mv else .35), 0, 0); P.rot('shin.' + S, .3 + .22 * f + (0 if mv else .4)); P.rot('foot.' + S, .8)
            arm(P, sd, (-2.7 + 1.5 * k) if mv else -.75, (.05 + 1.1 * math.sin(pi * k)) if mv else .55 + .3 * k, (.25 + .9 * k * (1 - k) * 4) if mv else .7)
    B('swim@230', 1.5, lambda P, u: swim(P, u, 1)); B('tread', 1.8, lambda P, u: swim(P, u, 0))
    def swing(P, u, side):
        k = curve([(0, dict(p=0., s=0.)), (.28, dict(p=1.)), (.48, dict(p=-1., s=1.)), (.7, dict(p=-.9, s=1.)), (1, dict(p=0., s=0.))], u); p, s = k['p'], k['s']; P.move('hips', 0, -.14 * s, -.06 - .05 * s); P.rot('hips', .08 * s, 0, -.3 * p * side); P.rot('spine', .08 + .1 * s, 0, -.3 * p * side); P.rot('chest', .03, 0, -.35 * p * side); P.rot('head', -.05, 0, .8 * p * side); foot(P, 1, -.12 - .22 * s, .05 * math.sin(pi * s), 0, yaw=.1); foot(P, -1, .16, 0, .35 * s, yaw=.35)
        f = max(0, 1 - abs(p)); t = V((-.34, -.02, 1.52)).lerp(V((.12, -.42, .98)), .5 - .5 * p) if side > 0 else V((.16, -.3, 1.3)).lerp(V((-.5, -.3, 1.15)), .5 - .5 * p); g = float(ss(0, .15, u) * ss(1, .85, u)); t = V((-.27, -.12, .95)).lerp(t + V((0, -.34 * f, 0)), g); reach(P, -1, t, (.8, .3, -.4), (-1.0 * max(p, 0) + .2, (-.9 * p if side < 0 else .5 * p), 0)); arm(P, 1, .3 * s - .3, .3, .9)
    B('attack1', .72, lambda P, u: swing(P, u, 1)); B('attack2', .72, lambda P, u: swing(P, u, -1))
    def ready(P, u): P.move('hips', 0, 0, -.06 + .006 * s2(u)); P.rot('spine', .1); P.rot('chest', 0, 0, -.2); P.rot('head', -.05, 0, .2); foot(P, 1, -.16, 0, 0, yaw=.1); foot(P, -1, .16, 0, .1, yaw=.4); reach(P, -1, (-.27, -.26, 1.08), (.8, .5, -.4), (-.35, 0, 0)); arm(P, 1, -.25, .22, .95)
    B('ready', 2.4, ready)
    def dodge(P, u):
        a = 2 * pi * float(ss(.08, .85, u)); c = float(ss(0, .15, u) * ss(1, .8, u)); P.move('root', 0, 0, .0); P.rot('hips', .3 * c); P.move('hips', 0, 0, -.42 * c); P.rot('spine', .7 * c); P.rot('chest', .5 * c); P.rot('head', .6 * c)
        for sd in (1, -1): S = 'L' if sd > 0 else 'R'; P.rot('thigh.' + S, -1.9 * c); P.rot('shin.' + S, 2.0 * c); arm(P, sd, -.9 * c, .15, .3 + 1.3 * c)
        P.q['root'] = Quaternion((1, 0, 0), a); r = .42; q = P.q['root'] @ V((0, 0, .5)); P.t['root'] = V((0, 0, .5)) - q + V((0, 0, -.12 * math.sin(a / 2)))
    B('dodge', .62, dodge)
    B('hurt', .45, lambda P, u: (lambda k: (P.move('hips', 0, .1 * k, -.05 * k), P.rot('spine', -.22 * k, 0, .2 * k), P.rot('chest', .25 * k), P.rot('head', .3 * k, 0, -.2 * k), foot(P, 1, 0, 0, 0), foot(P, -1, .12 * k, 0, .2 * k), arm(P, 1, -.7 * k, .2, .3 + k), arm(P, -1, -.5 * k, .25, .3 + .8 * k)))(math.sin(pi * u ** .6)))
    def die(P, u):
        k = curve([(0, dict(d=0., f=0.)), (.35, dict(d=.42, f=.05)), (.8, dict(d=.55, f=1.)), (1, dict(d=.55, f=1.))], u); d, f = k['d'], k['f']; P.rot('root', 1.5 * f); P.move('root', 0, .0, .13 * f); P.move('hips', 0, .1 * d, -.8 * d * (1 - f)); P.rot('spine', .5 * d * (1 - f), 0, .15 * f); P.rot('head', .4 * d, 0, .9 * f)
        for sd in (1, -1): S = 'L' if sd > 0 else 'R'; P.rot('thigh.' + S, -1.7 * d * (1 - f) - .12 * f * sd, sd * -.12 * f); P.rot('shin.' + S, 2.6 * d * (1 - f) + (.35 + .2 * sd) * f); P.rot('foot.' + S, .7 * f); arm(P, sd, -.6 * d - 1.3 * f, .2 + .6 * f, .4 + .8 * f)
    B('die', 1.5, die)
    B('cower', 1.6, lambda P, u: (P.move('hips', 0, .1, -.33 + .008 * s2(u, 3)), P.rot('hips', .35), P.rot('spine', .5), P.rot('chest', .3), P.rot('head', .35, 0, .1 * s2(u)), foot(P, 1, -.12, 0, .3), foot(P, -1, .1, 0, .5), reach(P, 1, P.at('head') + V((.1, -.1, .15)), (.9, -.4, 0)), reach(P, -1, P.at('head') + V((-.1, -.1, .13)), (.9, -.4, 0))))

clear(); skeleton()
outfits()
head('m1'); head('m2', jaw=1.18, nose=1.2, brow=1.3, wide=1.05, cheek=1.2); head('m3', jaw=.92, nose=1.08, brow=1.05, wide=.95, long=1.1, cheek=1.35); head('m4', jaw=1.02, nose=1.25, brow=1.2, age=1, cheek=1.3)
head('f1', 1, .82, .82, .6, wide=.96); head('f2', 1, .9, .95, .7, 1.2, wide=1.0); head('f3', 1, .86, 1.05, .8, 1.3, .97, 1)
for k in ('short', 'long', 'bun', 'braid', 'ring', 'wild'): hair(k, k)
for k in ('short', 'full', 'mous'): beard(k, k)
hats(); props(); clips(); export(OUT)
