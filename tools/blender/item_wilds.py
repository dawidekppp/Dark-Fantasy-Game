"""Finds, goods and equipment of the expedition lands (0.8.0). Shares the shapes of item_models.py.
  blender -b --factory-startup --python-exit-code 1 -P tools/blender/item_wilds.py -- assets/models/items [only ids...]
"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
_argv = sys.argv; sys.argv = _argv[:_argv.index('--') + 2] + ['none_of_the_old_ones']
import item_models as M
from item_models import *
sys.argv = _argv; ONLY = _argv[_argv.index('--') + 2:]; R = {}
def item(*names):
    def deco(f):
        for n in names: R[n] = f
        return f
    return deco
GOLD = c('c8962e', 24, True); IW = c('3a2620', 50)
@item('ironwood')
def _(g):
    for i, (y, z) in enumerate(((.04, -.05), (.04, .05), (.115, 0))): g.box((0, y, z), (.5, .07, .085), IW, rotm('X', .06 * i), 1.5, .006, .9 + .1 * i); [g.box((s * .251, y, z), (.004, .06, .075), c('6a3a2a', 60)) for s in (-1, 1)]
R['amber'] = lambda g: (g.blob((0, .034, 0), (.045, .034, .036), c('d07a10', 5), 3, .25, 2, 2, flat_bottom=.85), g.blob((.04, .014, .035), (.018, .014, .016), c('b85c08', 5), 2, .3, 2, 5), g.blob((.004, .066, .006), (.009, .004, .005), c('1a0e06', 40), 1), [g.tube([(.004, .067, .006), (.004 + .014 * math.cos(a), .067, .006 + .014 * math.sin(a))], .0012, c('1a0e06', 40), 3) for a in (0.4, 1.4, 2.6, 3.7, 4.7, 5.7)])
R['truffle'] = lambda g: [g.blob((x, r * .85, z), r, c('1e1814', 95), 3, .35, 5, i, .9, flat_bottom=.9) for i, (x, z, r) in enumerate(((0, 0, .04), (.062, .018, .027), (-.045, .038, .022)))] and (g.lathe([(.0, .0755), (.0245, .073), (.026, .070)], c('8a7a64', 85), 14, (-.0, .0, .0), close=False))
@item('snow_lotus')
def _(g):
    g.blob((0, .01, 0), (.05, .014, .045), c('d8e2ea', 80), 2, .3)
    for r in range(4):
        for i in range(9 - r): a = i * 2 * pi / (9 - r) + r * .37; g.leaf((0, .018, 0), (math.cos(a), .15 + r * .5, math.sin(a)), .078 - r * .012, .036 - r * .004, 'glow_pale' if r else c('b8ccd8', 45), droop=.12)
    for i in range(9): a = i * 2.4; g.blob((.006 * math.sqrt(i) * math.cos(a), .042 + .003 * (i % 2), .006 * math.sqrt(i) * math.sin(a)), .0045, c('e0b83a', 60), 1)
@item('ghost_orchid')
def _(g):
    g.tube([(0, 0, 0), (.012, .06, .004), (.004, .12, 0), (.03, .165, .0)], [.004, .003, .003, .002], c('9aa890', 60), 5)
    for k, (x, y, s) in enumerate(((.03, .165, 1), (.006, .115, .8), (.012, .07, .62))):
        g.push((x, y, 0), rotm('Y', k * 1.9), s)
        for i in range(5): a = pi / 2 + i * 2 * pi / 5; g.leaf((0, 0, .004), (math.cos(a), math.sin(a), .35), .045, .015, 'glow_pale', droop=.15)
        for s2 in (-1, 1): g.tube([(0, -.004, .012), (s2 * .012, -.035, .02), (s2 * .022, -.07, .012), (s2 * .012, -.09, .004)], [.005, .004, .002, .0008], 'glow_pale', 5)
        g.pop()
    for i in range(3): a = i * 2.1; g.tube([(0, .004, 0), (math.cos(a) * .03, .006, math.sin(a) * .03), (math.cos(a + .5) * .055, .003, math.sin(a + .5) * .055)], [.004, .003, .001], c('7a8272', 80), 5)
@item('star_iron')
def _(g):
    g.blob((0, .05, 0), (.078, .056, .062), c('2a2e38', 30, True), 3, .3, 3, 7, flat_bottom=.85, cuts=16)
    for i in range(9): a = i * 2.4; y = .03 + .008 * i; q = .07 * math.sqrt(max(.05, 1 - ((y - .05) / .056) ** 2)); g.tube([(math.cos(a - .2) * q, y - .01, math.sin(a - .2) * q * .8), (math.cos(a) * q * 1.03, y + .006, math.sin(a) * q * .84), (math.cos(a + .25) * q, y + .02, math.sin(a + .25) * q * .8)], .0028, 'glow_blue', 4)
R['obsidian'] = lambda g: [g.blob((x, r * .8, z), (r * 1.25, r, r * .9), c('22222c', 6), 2, .35, 1.6, i + 3, cuts=11) for i, (x, z, r) in enumerate(((0, 0, .042), (.062, .028, .024), (-.05, .035, .02)))]
@item('sunthread')
def _(g):
    for i in range(46): a = i * 2.4; q = .008 * math.sqrt(i); e = P(math.cos(a), .55, math.sin(a)); b = P(math.cos(a) * q * .4, .006, math.sin(a) * q * .4); g.tube([b, b + e * .03, b + P(math.cos(a + .5), .28, math.sin(a + .5)) * .062], [.0016, .0018, .003], c('e8941a' if i % 3 else 'f0b83a', 50), 4)
    g.lathe([(.013, .012), (.016, .016), (.013, .02)], TWINE, 10)
@item('fossil')
def _(g):
    g.blob((0, .024, 0), (.1, .026, .085), c('8a8070', 92), 3, .25, 2, 4, flat_bottom=.9, cuts=8); p, rr = [], []
    for i in range(54): t = i / 53; a = t * 5.0 * pi; q = .062 * (1 - t) ** .9; p.append((math.cos(a) * q, .05 + .006 * t, math.sin(a) * q)); rr.append(.0135 * (1 - t) + .002)
    g.tube(p, rr, c('5e4a36', 45), 8); [g.tube([(math.cos(a) * q * .82, .058, math.sin(a) * q * .82), (math.cos(a) * q * 1.18, .054, math.sin(a) * q * 1.18)], .0016, c('c4b094', 70), 4) for a, q in [(i * .32, .062 * (1 - i * .32 / (5 * pi)) ** .9) for i in range(24)]]
R['gold_nugget'] = lambda g: [g.blob((x, r * .7, z), (r * 1.2, r * .8, r), c('d49a24', 22, True), 3, .55, 3, i + 9) for i, (x, z, r) in enumerate(((0, 0, .026), (.036, .012, .013), (-.024, .024, .011), (.008, -.034, .008)))]
@item('royal_seal')
def _(g):
    g.lathe([(.03, 0), (.032, .004), (.03, .012), (.014, .018), (.012, .035), (.017, .05), (.021, .062), (.015, .076), (0, .08)], GOLD, 20); g.tube([(math.cos(i / 20 * 2 * pi) * .014 + .062, .004, math.sin(i / 20 * 2 * pi) * .014) for i in range(21)], .003, GOLD, 8, cap=False); g.box((.062, .007, -.015), (.014, .007, .01), GOLD, bevel=.002)
    g.lathe([(.0, .009), (.026, .008), (.03, .004), (.028, 0)], c('7a1018', 30), 16, (-.058, 0, .02), jitter=.15, close=False); g.lathe([(.017, .009), (.016, .011), (.0, .0105)], c('5a0a10', 35), 14, (-.058, 0, .02), close=False)
@item('redpaw')
def _(g):
    for x, z, y in ((-.045, 0, 0), (.05, .01, .5)):
        g.push((x, .012, z), rotm('Y', y))
        for i in range(5): a = -.9 + i * .45; d = P(math.sin(a), .12, math.cos(a)); L = .072 - .006 * abs(i - 2) ** 1.5; g.tube([d * .008, d * L * .5 + P(0, .006, 0), d * L], [.013, .0145, .005], c('b01c14' if i % 2 else 'c42a18', 25), 9)
        g.blob((0, .004, -.008), (.02, .014, .016), c('8a1410', 30), 2, .1); g.tube([(0, .01, -.014), (.004, .028, -.03)], [.004, .002], c('4a5a24', 70), 5); g.pop()
@item('barrow_torc')
def _(g):
    g.push((0, .016, 0), rotm('X', .12)); pts = [2.0 + (2 * pi - .9) * i / 60 for i in range(61)]
    for k in range(3): g.tube([(math.cos(a) * (.085 + .008 * math.cos(i * .75 + k * 2.09)), .008 * math.sin(i * .75 + k * 2.09), math.sin(a) * (.085 + .008 * math.cos(i * .75 + k * 2.09))) for i, a in enumerate(pts)], .0075, GOLD, 7)
    for a in (pts[0], pts[-1]): g.blob((math.cos(a) * .085, 0, math.sin(a) * .085), .0185, GOLD, 3, .02); g.blob((math.cos(a) * .085, .017, math.sin(a) * .085), .006, c('7a0c14', 8), 2)
    g.pop()
@item('sun_disc')
def _(g):
    g.push((0, .135, 0), rotm('X', pi / 2 - .22)); g.lathe([(0, -.008), (.095, -.008), (.1, 0), (.095, .008), (.07, .006), (.066, .012), (0, .016)], GOLD, 36)
    for i in range(20): a = i * 2 * pi / 20; g.tube([(math.cos(a) * .096, 0, math.sin(a) * .096), (math.cos(a + .06 * (-1) ** i) * .122, 0, math.sin(a + .06 * (-1) ** i) * .122), (math.cos(a) * (.142 if i % 2 else .13), 0, math.sin(a) * (.142 if i % 2 else .13))], [.012, .008, .001], GOLD, 6)
    for s in (-1, 1): g.blob((s * .024, .017, -.014), (.012, .005, .006), c('2a1c08', 40), 2); g.tube([(s * .012, .017, -.032), (s * .026, .019, -.038), (s * .04, .016, -.03)], .004, GOLD, 6); [g.blob((s * .024, .0165, .004 + .015 * k), (.0032, .003, .005), c('2a5a8a', 6), 1) for k in range(3)]
    g.tube([(0, .017, -.02), (0, .025, .006), (0, .018, .014)], [.004, .008, .006], GOLD, 7); g.tube([(-.02, .016, .036), (0, .019, .03), (.02, .016, .036)], .004, c('8a5a14', 30, True), 6); g.pop(); g.box((0, .008, .0), (.12, .016, .07), 'planks_dark', bevel=.004)
@item('abbey_chalice')
def _(g):
    m = c('b8bcc0', 20, True); g.lathe([(.05, 0), (.052, .006), (.03, .014), (.011, .03), (.01, .055), (.019, .066), (.01, .078), (.016, .088), (.042, .11), (.05, .14), (.052, .165), (.048, .165), (.044, .14), (.03, .112, .6), (0, .104, .5)], m, 28, jitter=.03)
    for i in range(8): a = i * pi / 4; g.blob((math.cos(a) * .047, .132, math.sin(a) * .047), (.005, .008, .005), c('2a1a5a' if i % 2 else '6a0c1c', 8), 2); g.lathe([(.0525, .16), (.054, .163), (.0525, .166)], GOLD, 28, close=False)
@item('surveyors_compass')
def _(g):
    b = c('9a7430', 30, True); g.lathe([(.05, 0), (.056, .004), (.056, .022), (.05, .026), (.047, .022), (0, .021)], b, 30); g.lathe([(.046, .0215), (0, .022)], c('d8ccb0', 70), 26, close=False)
    for i in range(16): a = i * pi / 8; g.beam((math.cos(a) * .036, .0225, math.sin(a) * .036), (math.cos(a) * .043, .0225, math.sin(a) * .043), .0016 if i % 4 else .003, c('1a1410'))
    g.push((0, .025, 0), rotm('Y', .7)); g.add([(-.006, 0, 0), (0, .0008, .034), (.006, 0, 0), (0, .0008, -.034)], [(0, 1, 2), (0, 2, 3)], [[(0, 0)] * 3] * 2, c('8a1414', 30), False); g.pop(); g.lathe([(.004, .024), (.003, .029), (0, .03)], b, 10)
    g.push((0, .024, -.054), rotm('X', -1.95)); g.lathe([(0, 0), (.054, 0), (.056, .004), (.05, .008), (0, .009)], b, 28, (0, 0, .054)); g.pop()
def _egg(g):
    for i in range(16): a = i * 2.4; q = .013 * math.sqrt(i); g.blob((math.cos(a) * q, .011 + .005 * (i % 3), math.sin(a) * q * .85), (.017, .010, .014), c('e8bc4a' if i % 3 else 'f0d27a', 45), 2, .3, 3, i)
    for i in range(13): a = i * 2.4; q = .012 * math.sqrt(i); g.push((math.cos(a) * q, .027 + .002 * (i % 3), math.sin(a) * q * .8), rotm('X', .3 * math.sin(i)) @ rotm('Z', .3 * math.cos(i))); g.lathe([(.0115, 0), (.012, .0009), (0, .0014)], c('241c16', 80), 10, jitter=.15); g.pop()
R['truffle_eggs'] = plate(_egg)
@item('sunthread_loaf')
def _(g):
    for k in range(3): g.tube([(-.13 + .26 * i / 18, .038 + .012 * math.sin(i * 1.05 + k * 2.09), .034 * math.cos(i * 1.05 + k * 2.09)) for i in range(19)], [.012 + .017 * math.sin(pi * (i + 1) / 20) for i in range(19)], c('d08a1e', 38), 9)
    [g.blob((random.uniform(-.1, .1), .064 + random.uniform(-.004, .008), random.uniform(-.025, .025)), (.004, .0015, .003), c('f4ecd8', 80), 1) for i in range(26)]
R['redpaw_tart'] = (lambda g: (g.lathe([(.075, 0, .6), (.09, .004), (.104, .03), (.1, .034), (.094, .026), (0, .024)], c('b8813c', 65), 24, jitter=.07), g.lathe([(.093, .027), (0, .03)], c('8a0f0c', 8), 22, close=False), [(g.push((math.cos(a) * .05, .03, math.sin(a) * .05), rotm('Y', -a)), g.tube([(-.022, 0, 0), (0, .006, .004), (.026, .002, 0)], [.008, .01, .003], c('c42a18', 12), 8), g.pop()) for a in [i * pi / 4 for i in range(8)]], g.blob((0, .034, 0), (.014, .008, .014), c('f0e4c8', 40), 2)))
R['jungle_curry'] = bowl('8a2408', ['6b3524', 'c42a18', 'e0a030', '57301e', '4a7030'], c('2e3a3a', 40), 10)
@item('lotus_tea')
def _(g):
    g.lathe([(.026, 0, .7), (.03, .004), (.048, .03), (.054, .058), (.051, .058), (.045, .032, .8)], c('c8d4d8', 14), 24, jitter=.02, close=False); g.lathe([(.05, .05), (0, .0505)], c('b8cc9a', 5), 22, close=False)
    for r in range(2):
        for i in range(6): a = i * pi / 3 + r * .5; g.leaf((0, .051, 0), (math.cos(a), .2 + .6 * r, math.sin(a)), .03 - .008 * r, .013, 'glow_pale', droop=.1)
R['veil_draught'] = vial('dfe6e4', '3a3a44', 'drop'); R['amber_tonic'] = vial('c8780e', '5a3a14', 'square'); R['starlight'] = vial('', '1a2034', 'round', 'glow_blue', False)
@item('amber_pendant')
def _(g):
    g.tube([(math.cos(a) * .055 * (1 + .1 * math.sin(3 * a)), .003, math.sin(a) * .07 - .02) for a in [-1.1 + i / 30 * (2 * pi - .75) for i in range(31)]], .0018, TWINE, 5); g.push((.012, .012, .062)); g.blob((0, 0, 0), (.018, .011, .024), c('d07a10', 5), 3, .1); g.lathe([(.0185, -.002), (.0195, 0), (.0185, .002)], GOLD, 20, squash=(1, 1.3), close=False); g.blob((0, .0095, 0), (.004, .002, .005), c('1a0e06', 40), 1); g.pop()
@item('obsidian_knife')
def _(g):
    g.push((0, .014, 0)); m = c('0a0a0e', 4); g.add([(0, 0, -.017), (.06, 0, -.024), (.12, 0, -.015), (.168, 0, 0), (.12, 0, .017), (.055, 0, .022), (0, 0, .016), (.03, .008, 0), (.11, .006, .001), (.03, -.008, 0), (.11, -.006, .001)], [(0, 1, 8, 7), (1, 2, 8), (2, 3, 8), (3, 4, 8), (4, 5, 7, 8), (5, 6, 7), (6, 0, 7), (0, 9, 10, 1), (1, 10, 2), (2, 10, 3), (3, 10, 4), (4, 10, 9, 5), (5, 9, 6), (6, 9, 0)], [[(0, 0)] * n for n in (4, 3, 3, 3, 4, 3, 3, 4, 3, 3, 3, 4, 3, 3)], m, False)
    g.tube([(-.1, 0, .002), (-.04, .001, -.002), (.012, 0, 0)], [.012, .0135, .013], 'bone', 9); [g.tube([(x, .0145 * math.cos(a), .0145 * math.sin(a)) for a in [2 * pi * i / 10 for i in range(11)]], .0022, TWINE, 4, cap=False) for x in (-.012, -.006, 0, .006, .012)]; g.pop()
@item('gold_ring')
def _(g): g.push((0, .004, 0), rotm('X', .3), 1.9); g.tube([(math.cos(i / 28 * 2 * pi) * .012, .003, math.sin(i / 28 * 2 * pi) * .012) for i in range(29)], .0027, GOLD, 9, cap=False, flat=.7); g.pop()
@item('ironwood_shield')
def _(g):
    g.push((0, .235, 0), rotm('X', pi / 2 - .28)); g.lathe([(0, -.012), (.225, -.02), (.23, -.004), (.2, .012), (.08, .03), (0, .034)], IW, 30); [g.box((x, .012, 0), (.004, .034, 2 * math.sqrt(max(0, .05 - x * x)) * .92), c('241612', 70)) for x in (-.15, -.1, -.05, 0, .05, .1, .15)]
    g.lathe([(.218, -.024), (.238, -.012), (.236, .004), (.214, .012)], c('5c5e60', 40, True), 32, close=False); g.lathe([(.06, .03), (.058, .036), (.045, .052), (.02, .062), (0, .064)], c('6a6c70', 32, True), 20); [g.blob((math.cos(a) * .226, .002, math.sin(a) * .226), .009, c('8a8c90', 30, True), 1) for a in [i * pi / 6 for i in range(12)]]; g.pop()
@item('star_blade')
def _(g):
    blade(.58, .025, c('5a6884', 14, True))(g, 0, .018); g.tube([(.02, .0255, 0), (.2, .0255, .002), (.34, .025, -.002), (.5, .024, 0)], .0022, 'glow_blue', 4); g.box((0, .018, 0), (.02, .022, .17), c('2a2e38', 28, True), bevel=.004); [g.blob((0, .018, s * .088), .013, c('2a2e38', 28, True), 2) for s in (-1, 1)]
    g.push((0, .018, 0), rotm('Z', pi / 2)); g.lathe([(.013, .01), (.0155, .06), (.012, .125)], IW, 10); [g.lathe([(.0155, y), (.0168, y + .004), (.0155, y + .008)], c('8a8c90', 30, True), 12, close=False) for y in (.03, .06, .09)]; g.lathe([(.01, .125), (.021, .138), (.018, .152), (0, .158)], 'glow_blue', 12); g.pop()
@item('star_lantern')
def _(g):
    m = c('b0623a', 30, True); g.lathe([(.055, 0), (.06, .006), (.058, .022), (.05, .028), (0, .028)], m, 20); g.lathe([(.05, .15), (.058, .154), (.045, .172), (.02, .188), (.014, .2), (0, .202)], m, 20)
    [g.tube([(math.cos(a) * .05, .024, math.sin(a) * .05), (math.cos(a) * .057, .09, math.sin(a) * .057), (math.cos(a) * .05, .154, math.sin(a) * .05)], .0035, m, 6) for a in [i * pi / 3 for i in range(6)]]; g.blob((0, .088, 0), (.024, .042, .022), 'glow_blue', 2, .35, 2, 3, cuts=10); g.tube([(math.cos(pi * i / 14) * .04, .19 + math.sin(pi * i / 14) * .055, 0) for i in range(15)], .003, 'iron', 6)
@item('trail_boots')
def _(g):
    M.R['leather_boots'](g)
    for s in (-1, 1): [g.lathe([(.006, 0), (.006, .004), (0, .005)], IW, 6, (s * .062 + dx, 0, -.03 + .03 * k)) for k in range(4) for dx in (-.02, .02)]
@item('sunthread_robe')
def _(g): folded(c('d8921e', 85), 5, .32, .26, .022)(g); g.box((0, .056, 0), (.045, .116, .266), c('8a1c14', 85)); [g.lathe([(.01, 0), (.012, .003), (0, .005)], GOLD, 10, (0, .1145, -.09 + .06 * i)) for i in range(4)]
@item('fossil_plaque')
def _(g):
    g.push((0, .115, 0), rotm('X', pi / 2 - .25)); g.box((0, 0, 0), (.2, .022, .21), 'planks_dark', None, 1.4, .008); g.push((0, .002, -.012), None, .92); R['fossil'](g); g.pop(); g.box((0, .0135, .088), (.07, .005, .018), BRASSY, bevel=.002); g.pop()
@item('royal_box')
def _(g):
    casket(.32, IW, GOLD)(g); g.lathe([(.034, .222), (.036, .228), (.026, .232), (0, .2325)], GOLD, 22, close=False); g.lathe([(.022, .232), (.02, .236), (0, .237)], c('7a1018', 30), 16, close=False)
def main():
    import zlib
    for n, f in R.items():
        if ONLY and n not in ONLY: continue
        g = Kit(zlib.crc32(n.encode()) % 9999); f(g); export(f'{OUT}/{n}.glb', {n: (g, (0, 0, 0))})
if __name__ == '__main__': main()
