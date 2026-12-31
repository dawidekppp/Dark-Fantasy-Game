"""Goods from the sea, one small model per item id. Same rules as item_models.py.
  blender -b --factory-startup --python-exit-code 1 -P tools/blender/sea_items.py -- assets/models/items [only ids...]
"""
import sys, os, zlib; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shop_kit import *
A = sys.argv[sys.argv.index('--') + 1:]; OUT, ONLY = A[0], A[1:]
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'item_models.py')).read()
exec(compile(src[src.index('R = {}'):src.rindex('def main()')], 'item_models', 'exec')); OLD = set(R); C, S = math.cos, math.sin
SIL = c('b8bcc4', 25, True)
@item('kelp')
def _(g):
    for i in range(7): a = i * .5 - 1.5; g.leaf((-.11, .012 + .004 * i, a * .012), (1, .16 - .03 * i, a * .28), .26, .045, c('5c5a20', 35), droop=.35, segs=6, shade=.75 + .06 * i)
    g.lathe([(.016, -.01), (.02, 0), (.016, .012)], TWINE, 10, c=(-.07, .022, 0))
R['sprat'] = lambda g: [(g.push((0, 0, z), rotm('Y', a), .5), fish(.24, .24, .14, c('2f4a5c', 20), c('c4ccd0', 15), c('8a949a', 30))(g), g.pop()) for z, a in ((-.05, .1), (0, -.08), (.05, .15), (.02, 2.9))]
R['redfin'] = fish(.32, .42, .19, c('9a2416', 30), c('d49070', 25), c('6a120c', 45)); R['eel_meat'] = fish(.44, .15, .13, c('3a4030', 20), c('8a8a5c', 20), c('2a2e20', 40))
def _lf(g):
    fish(.24, .36, .2, c('15181f', 25), c('2c323e', 25), c('10131a', 45))(g)
    for i in range(6): g.blob((-.09 + i * .03, .03, .0), .0055, 'glow_blue', 1)
R['lanternfish'] = _lf
def slab(col, skin, w=.1, t=.034):
    def f(g): g.lathe([(w * .94, 0), (w, .008), (w, t - .006), (w * .95, t)], c(skin, 45), 22, squash=(1, .72), jitter=.05); g.lathe([(0, t + .001), (w * .9, t + .001), (w * .92, t - .003)], c(col, 40), 22, squash=(1, .72), jitter=.05); g.blob((w * .1, t, 0), (.014, .006, .012), c('e8dcc8', 40), 1); [g.tube([(w * .75 * C(a) * k, t + .002, w * .5 * S(a) * k) for a in [i * .5 for i in range(13)]], .0014, c('d8c4b0', 50), 3) for k in (.45, .75)]
    return f
R['shark_meat'] = slab('c8a49c', '4a5258')
def _kf(g):
    pts = [(.13 * C(a) * (1 - a / 9), .022 + .012 * a / 5, .10 * S(a) * (1 - a / 9)) for a in [i * .42 for i in range(16)]]; g.tube(pts, [.032 - .0017 * i for i in range(16)], c('5a1c1a', 22), 9)
    for i in range(1, 14): p = P(*pts[i]); d = P(-p.x, .035, -p.z).normalized(); g.blob(p + d * (.03 - .0016 * i), .0085 - .0003 * i, c('d2a894', 30), 1)
    g.push(pts[0], rotm('Z', pi / 2)); g.lathe([(.031, -.004), (.033, .002), (0, .003)], c('e0c8bc', 30), 12); g.pop()
R['kraken_flesh'] = _kf
def _pearl(col, r):
    def f(g): g.lathe([(.05, 0, .8), (.062, .01), (.066, .02), (.05, .015, .7), (0, .008, .6)], c('4a4038', 60), 18, jitter=.06); g.blob((0, .012 + r, 0), r, c(col, 8), 3, 0, grad=.1)
    return f
R['pearl'] = _pearl('ece6da', .024); R['black_pearl'] = _pearl('14201e', .03)
def twig(g, p, d, L, r, k, col):
    q = p + d * L; g.tube([p, p.lerp(q, .5) + P(random.uniform(-1, 1), 0, random.uniform(-1, 1)) * .006, q], [r, r * .9, r * .75], col, 7)
    if k:
        for i in range(2 + (random.random() < .4)): e = (d + P(random.uniform(-1, 1), random.uniform(-.2, .7), random.uniform(-1, 1)) * .85).normalized(); twig(g, q, e, L * .72, r * .74, k - 1, col)
R['red_coral'] = lambda g: (g.blob((0, .01, 0), (.035, .014, .03), c('7a6a5c', 80), 2, .3), twig(g, P(0, .01, 0), P(.1, 1, 0).normalized(), .055, .011, 3, c('a01a1c', 25)))
def _sp(g):
    g.blob((0, .062, 0), (.09, .06, .075), c('b88a3c', 95), 3, .22, 3.5, 4)
    for i in range(46): a = i * 2.4; q = math.sqrt((i + .5) / 46); g.lathe([(.004 + .004 * random.random(), .001), (0, -.004)], c('5a3c14', 95), 6, c=(C(a) * .078 * q, .062 + .06 * math.sqrt(max(1 - q * q, 0)) + .003, S(a) * .064 * q))
R['sea_sponge'] = _sp
R['brimglass'] = lambda g: [g.blob((x, y, z), (r, r * 1.3, r * .8), c('0c0b0e', 5), 1, .5, 2.2, s, cuts=8) for x, y, z, r, s in ((0, .06, 0, .055, 1), (.06, .035, .03, .034, 2), (-.055, .03, .025, .03, 3), (.01, .025, .06, .024, 4))]
def _am(g):
    g.push((0, .058, 0), rotm('Z', 1.42)); g.lathe([(0, -.15, .7), (.012, -.145), (.03, -.11), (.062, -.03), (.066, .03), (.045, .075), (.022, .095), (.02, .13), (.029, .138), (.029, .148), (.02, .15)], c('8a5a40', 80), 20, jitter=.03); g.lathe([(.021, .147), (.023, .162), (0, .166)], c('4a1210', 45), 12)
    for s in (1, -1): g.tube([(s * .021, .125, 0), (s * .055, .12, 0), (s * .058, .085, 0), (s * .047, .068, 0)], .0065, c('8a5a40', 80), 6)
    [g.lathe([(.0665, y), (.068, y + .004), (.0665, y + .008)], c('2a1c18', 70), 20, close=False) for y in (-.01, .012)]; g.pop(); [g.blob((.02 + i * .03, .115 - i * .012, .02), (.012, .006, .01), c('b4aa94', 80), 1) for i in range(3)]
R['amphora'] = _am
def ring(g, r, w, m, y=0., n=26): g.tube([(C(a / n * 2 * pi) * r, y, S(a / n * 2 * pi) * r) for a in range(n + 1)], w, m, 6)
def _as(g):
    g.push((0, .03, 0), rotm('X', .35)); B = c('9a7434', 28, True); g.lathe([(0, 0), (.072, 0), (.075, .003), (.075, .008), (.068, .008), (.066, .005), (0, .005)], B, 32); ring(g, .055, .0022, B, .009); ring(g, .034, .002, B, .010)
    for i in range(6): a = i * pi / 3; g.beam((0, .009, 0), (C(a) * .055, .009, S(a) * .055), .004, B)
    g.beam((-.066, .013, -.02), (.066, .013, .02), .007, c('6a4a20', 35, True)); g.lathe([(.008, .008), (.008, .018), (0, .021)], B, 12); g.push((0, .004, -.085), rotm('X', 0)); ring(g, .013, .003, B); g.pop(); g.pop()
R['brass_astrolabe'] = _as
R['ambergris'] = lambda g: (g.blob((0, .045, 0), (.075, .045, .058), c('7c766a', 65), 3, .28, 2., 7), g.blob((.06, .02, .04), .022, c('8c8678', 65), 2, .3), [g.blob((C(i * 2.4) * .05, .05 + .02 * S(i), S(i * 2.4) * .04), (.012, .008, .01), c('d8d0bc', 60), 1) for i in range(7)])
def _wo(g): g.lathe([(.05, 0, .7), (.062, .01), (.068, .06), (.062, .11), (.034, .135), (.024, .15), (.028, .165), (.022, .166)], c('6a5a44', 45), 22, jitter=.02); g.lathe([(.022, .16), (.024, .18), (0, .183)], c('a88a5c', 90), 10); g.lathe([(.0685, .045), (.0695, .06), (.0685, .075)], c('d8cba8', 90), 22, close=False); g.lathe([(.05, .0005), (.075, .001), (0, .0025)], c('d8c070', 8), 18, jitter=.1)
R['whale_oil'] = _wo
def _pelt(g):
    for i, (w, col) in enumerate(((.26, '585c60'), (.24, '4a4e54'), (.22, '686c70'))): g.box((0, .02 + i * .034, 0), (w, .036, .17 - .012 * i), c(col, 28), rotm('Y', .06 * (i - 1)), bevel=.015)
    for i in range(16): a = i * 2.4; g.lathe([(.008 + .004 * (i % 3), .0005), (0, .0012)], c('24272b', 30), 8, c=(C(a) * .024 * math.sqrt(i), .106, S(a) * .016 * math.sqrt(i)))
R['seal_pelt'] = _pelt
def tooth(g, L, w, t, col='e4dccb', root='8a7c68'):
    n = 10; vs, fs = [], []
    for i in range(n + 1):
        u = i / n; x = L * u; h = w * (1 - u) ** .82 * (1 + .04 * (i % 2)); vs += [(x, 0, h), (x, t * (1 - u) ** .7, 0), (x, 0, -h), (x, -t * (1 - u) ** .7, 0)]
    for i in range(n):
        for j in range(4): a, b = i * 4 + j, i * 4 + (j + 1) % 4; fs.append((a, b, b + 4, a + 4))
    g.add(vs, fs, [[(0, 0)] * 4] * len(fs), c(col, 15), True); g.blob((-L * .09, 0, 0), (L * .16, t * 1.15, w * 1.05), c(root, 70), 2, .15)
def _st(g):
    for x, z, a, k in ((0, 0, .3, 1), (.02, .05, 2.2, .85), (-.04, -.04, -1., .75)): g.push((x, .012, z), rotm('Y', a), k); tooth(g, .055, .022, .008); g.pop()
R['shark_tooth'] = _st
def _mt(g): g.push((-.09, .035, 0), rotm('Z', .1)); tooth(g, .27, .085, .03, 'cfc6b0', '5a4c3c'); g.pop(); g.tube([(-.1, .06, -.05), (-.07, .066, 0), (-.1, .06, .05)], .006, TWINE, 5)
R['megalodon_tooth'] = _mt
R['glow_gland'] = lambda g: (g.blob((0, .032, 0), (.04, .03, .032), 'glow_blue', 3, .1, 2., 3), g.blob((-.01, .025, 0), (.045, .024, .036), c('20283c', 20), 3, .3, 2.5, 5), g.tube([(.03, .03, 0), (.07, .02, .01), (.095, .008, .0)], [.009, .005, .003], c('2a3248', 25), 6))
def _rs(g):
    g.tube([(-.12, .012, 0), (0, .02, .01), (.13, .01, 0)], [.009, .007, .001], c('cbbfa2', 35), 7)
    for i in range(13): x = -.09 + i * .016; [g.tube([(x, .016, s * .005), (x - .012, .018, s * .017)], [.003, .0006], c('e0d6bc', 30), 4) for s in (1, -1)]
    g.blob((-.125, .014, 0), (.02, .014, .016), c('3a4a48', 35), 2, .2)
R['ray_spine'] = _rs
def _ki(g): vial('06060a', '3a1418', 'square')(g); g.lathe([(0, .002), (.05, .0012), (.056, .0002)], c('050508', 6), 20, jitter=.25)
R['kraken_ink'] = _ki
def _kb(g):
    for s, L in ((1, 1.), (-1, .82)):
        g.push((-.06, .09, 0), rotm('Z', s * .28)); g.tube([(-.07, s * .03, 0), (0, s * .055, 0), (.09 * L, s * .05, 0), (.17 * L, s * .005, 0), (.2 * L, -s * .035, 0)], [.06, .058, .043, .02, .002], c('1c120e', 18), 14, flat=.8); g.pop()
    g.tube([(-.12, .09, -.055), (-.13, .09, 0), (-.12, .09, .055)], [.03, .036, .03], c('6a2a24', 30), 9)
R['kraken_beak'] = _kb
def dish(col, bits, plate='6e4a35', rough=35):
    def f(g):
        g.lathe([(.05, 0, .7), (.06, .005), (.1, .032), (.108, .038), (.102, .038), (.07, .018, .8), (0, .014, .8)], c(plate, 55), 26); g.lathe([(0, .031), (.09, .03), (.094, .028)], c(col, rough), 24)
        for i, (m, r) in enumerate(bits): a = i * 2.4; q = .02 * math.sqrt(i); g.blob((C(a) * q, .034 + .003 * (i % 3), S(a) * q), r, m, 2, .2, 3, i)
    return f
R['kelp_broth'] = dish('4a4a1c', [(c('5c6a24', 35), (.018, .004, .007))] * 7 + [(c('d8c8a8', 40), .008)] * 4, rough=10)
R['kraken_feast'] = dish('08070b', [(c('e2cfc4', 25), (.014, .011, .014))] * 8 + [(c('b8402c', 40), .008)] * 4 + [(c('5c7a34', 60), .006)] * 4, 'b8b4a8', 8)
def _pie(g):
    g.lathe([(.075, 0, .7), (.085, .004), (.1, .045), (.095, .046), (.08, .03)], c('5a4032', 55), 26); g.lathe([(.098, .042), (.1, .052), (.085, .064), (.04, .072), (0, .074)], c('b8803c', 45), 26, jitter=.04)
    for i in range(3): g.push((0, .07, 0), rotm('Y', i * 2.1)); g.tube([(.02, .0, 0), (.04, .004, .012), (.06, -.002, 0)], [.008, .007, .003], c('8a5a28', 45), 6); g.pop()
R['eel_pie'] = _pie
def _ss(g): g.lathe([(0, 0), (.11, 0), (.115, .006), (.112, .012), (0, .012)], 'planks', 26, uvs=2); g.push((0, .012, 0), None, .85); slab('8a4a2c', '3a2014', .1, .03)(g); g.pop(); [g.blob((C(i * 2.4) * .015 * math.sqrt(i), .044, S(i * 2.4) * .011 * math.sqrt(i)), .0028, c('141010', 60), 1) for i in range(20)]; g.leaf((.05, .03, .06), (.5, .3, .6), .06, .015, c('5c7a44', 60))
R['shark_steak'] = _ss
def _pl(g):
    g.box((0, .01, 0), (.3, .02, .19), 'planks', None, 1.2, .005)
    for x, z, a in ((-.06, -.03, .2), (-.03, .04, -.15)): g.push((x, .018, z), rotm('Y', a), .62); fish(.28, .42, .19, c('a83a1c', 35), c('d49a70', 30), c('6a1a0c', 45))(g); g.pop()
    for i in range(7): g.push((.075 + .035 * (i % 3), .024 + .008 * (i // 4), -.05 + .035 * (i // 2)), rotm('Y', i)); g.blob((0, .005, 0), (.02, .008, .012), c('14141c', 15), 2, .05); g.blob((0, .011, 0), (.013, .005, .008), c('d88a3c', 35), 1); g.pop()
    for i in range(5): g.leaf((-.13 + i * .02, .021, .07), (1, .1, -.5 + .2 * i), .08, .018, c('5c6a24', 35))
R['sea_platter'] = _pl
R['gill_draught'] = vial('2a8a8c', '1c3a4a', 'drop'); R['tide_perfume'] = vial('9ab8b0', '2a4a50', 'drop'); R['abyss_ink'] = vial('08080e', '14141c', 'tall')
def _pn(g):
    for i in range(27): a = i / 27 * 2 * pi; r = .0055 + .0055 * max(0, S(a)) ** 3; g.blob((C(a) * .07, .008 + (r - .0055), S(a) * .07 * (1.12 if S(a) > 0 else .9)), r, c('ece6da', 8), 2, 0, grad=.1)
    g.lathe([(0, 0), (.012, .001), (.012, .004), (0, .006)], SIL, 12, c=(0, .004, -.064))
R['pearl_necklace'] = _pn
def _cc(g):
    g.push((0, .012, 0), rotm('X', -.05)); g.tube([(-.07, 0, 0), (-.045, .002, -.03), (0, .003, -.04), (.045, .002, -.03), (.07, 0, 0)], [.007, .011, .013, .011, .007], c('a01a1c', 22), 9)
    for i in range(12): x = -.062 + i * .0113; g.tube([(x, 0, -.028 * (1 - (x / .07) ** 2)), (x * .96, 0, .05)], [.0042, .0018], c('a8262a', 22), 5)
    g.blob((0, .014, -.04), .007, c('ece6da', 8), 2, 0); g.pop()
R['coral_comb'] = _cc
def _tl(g):
    CO = c('8a5a34', 35, True); g.lathe([(.045, 0), (.05, .008), (.044, .02), (.036, .024)], CO, 16); g.lathe([(.034, .024), (.043, .05), (.043, .1), (.034, .126)], c('101014', 6), 8, smooth=False); g.blob((0, .075, 0), (.044, .02, .044), 'glow_blue', 2, 0)
    for i in range(4): a = i * pi / 2; g.tube([(C(a) * .042, .02, S(a) * .042), (C(a) * .052, .075, S(a) * .052), (C(a) * .036, .13, S(a) * .036)], .004, CO, 6)
    g.lathe([(.04, .124), (.04, .134), (.018, .152), (0, .155)], CO, 16); g.push((0, .172, 0), rotm('X', pi / 2)); ring(g, .02, .003, CO); g.pop()
R['tide_lamp'] = _tl
def _dh(g):
    H = c('4c4238', 40); g.lathe([(.085, 0), (.092, .01), (.08, .06), (.088, .11), (.07, .165), (.03, .19), (0, .194)], H, 22, jitter=.03); g.push((0, .108, .078), rotm('X', pi / 2 - .1)); g.lathe([(.034, 0), (.036, .01), (.028, .012)], c('8a5a34', 35, True), 18, close=False); g.lathe([(0, .008), (.03, .007)], c('24343a', 5), 16); g.pop()
    g.tube([(.05, .06, .06), (.11, .05, .06), (.13, .09, .0), (.1, .14, -.05)], .009, 'leather', 8); g.blob((-.02, .05, -.1), (.055, .045, .035), c('6a5a44', 45), 2, .1)
R['divers_hood'] = _dh
def _sf(g):
    for z, a in ((-.06, .12), (.06, -.12)):
        g.push((0, .014, z), rotm('Y', a)); g.add([(-.09, 0, -.03), (-.09, 0, .03), (.13, .008, .062), (.15, .012, 0), (.13, .008, -.062), (-.09, -.006, -.03), (-.09, -.006, .03), (.13, .002, .062), (.15, .006, 0), (.13, .002, -.062)], [(0, 1, 2, 3), (0, 3, 4), (8, 7, 6, 5), (9, 8, 5)], [[(0, 0)] * 4, [(0, 0)] * 3, [(0, 0)] * 4, [(0, 0)] * 3], c('4a5258', 40)); [g.tube([(-.09, .004, s * .02), (.135, .012, s * .045)], [.006, .003], c('d8ccb0', 45), 6) for s in (-1, 0, 1)]; g.tube([(-.05, .0, -.036), (-.055, .04, -.02), (-.055, .046, 0), (-.055, .04, .02), (-.05, .0, .036)], .006, 'leather', 6); g.pop()
R['swim_fins'] = _sf
def _lb(g):
    g.push((.02, .03, 0)); tooth(g, .44, .062, .02, 'd8d0bc', '4c4e54'); g.pop(); g.push((.0, .03, 0), rotm('Z', pi / 2)); g.lathe([(.02, 0), (.017, .05), (.02, .1), (.017, .16), (.026, .175), (.02, .195), (0, .2)], 'leather', 12, uvs=3); g.lathe([(.034, -.03), (.036, -.01), (.026, .004)], c('4c4e54', 35, True), 14, squash=(.7, 1.9)); g.pop()
    for i in range(4): g.tube([(-.03 - i * .035, .049, -.012), (-.038 - i * .035, .051, .0), (-.03 - i * .035, .049, .012)], .0025, SIL, 4)
R['leviathan_blade'] = _lb
def _bm2(g):
    g.push((0, .1, 0), rotm('X', 1.25)); g.lathe([(0, .004), (.074, .004), (.078, 0)], c('060608', 2), 30); g.lathe([(.074, -.006), (.088, -.004), (.092, .004), (.084, .012), (.076, .008)], SIL, 30, close=False)
    for i in range(10): a = i * pi / 5; g.blob((C(a) * .088, .008, S(a) * .088), .008, SIL, 1)
    g.pop(); g.beam((0, .0, -.05), (0, .1, -.02), .012, SIL)
R['black_mirror'] = _bm2
def _bc(g):
    g.lathe([(.082, 0), (.086, .006), (.084, .03), (.08, .03), (.08, .004)], SIL, 30, close=False)
    for i in range(9): a = i * 2 * pi / 9; k = 1.5 if i == 2 else 1; g.tube([(C(a) * .084, .02, S(a) * .084), (C(a) * .092, .02 + .04 * k, S(a) * .092), (C(a) * .078, .02 + .085 * k, S(a) * .078)], [.013, .009, .001], c('1c120e', 15), 8)
    a = 4 * pi / 9; g.blob((C(a) * .094, .028, S(a) * .094), .014, c('14201e', 6), 3, 0); ring(g, .084, .003, SIL, .03)
R['beak_crown'] = _bc
for n, f in R.items():
    if n in OLD or ONLY and n not in ONLY: continue
    g = Kit(zlib.crc32(n.encode()) % 9999); f(g); export(f'{OUT}/{n}.glb', {n: (g, (0, 0, 0))})
