"""Every item the player can pick up, cook, shelve or sell. One small model per item id.
  blender -b --factory-startup --python-exit-code 1 -P tools/blender/item_models.py -- assets/models/items [only ids...]
"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shop_kit import *
A = sys.argv[sys.argv.index('--') + 1:]; OUT, ONLY = A[0], A[1:]
R = {}
def item(*names):
    def deco(f):
        for n in names: R[n] = f
        return f
    return deco
def c(h, r=80, m=False): return f'c_{h}_{r}' + ('_m' if m else '')
BRASSY = c('7a6030', 40, True); TWINE = c('8a7550', 95); WOOD = 'planks'; IRON = 'iron'; CLAY = c('6e4a35', 75)

# ---- plants
def mush(g, x, z, h, r, cap, stem, kind, tilt=0.0):
    g.push((x, 0, z), rotm('Z', tilt) @ rotm('Y', random.random() * 6)); g.lathe([(r * .34, 0, .7), (r * .26, h * .5), (r * .3, h)], stem, 9, jitter=.2)
    if kind == 'dome': g.lathe([(r * .3, h * .93, .5), (r, h * .9, .6), (r * 1.02, h), (r * .8, h + r * .45), (r * .4, h + r * .68), (.0, h + r * .74)], cap, 13, jitter=.1)
    elif kind == 'bell': g.lathe([(r * .3, h * .7, .5), (r * .95, h * .6, .8), (r * .9, h * .8), (r * .62, h + r * .6), (r * .3, h + r * 1.05), (0, h + r * 1.2)], cap, 13, jitter=.08)
    elif kind == 'funnel': g.lathe([(r * .3, h * .55, .7), (r * .55, h * .85, .85), (r * 1.05, h * 1.12), (r * 1.1, h * 1.16), (r * .7, h * 1.04, .75), (0, h * .92, .55)], cap, 15, jitter=.35)
    elif kind == 'comb':
        for i in range(34): t = (i + .5) / 34; a = i * 2.4; q = r * .92 * math.sin(pi * (t * .8 + .12)); g.blob((math.cos(a) * q, h * .85 + r * 2.1 * t, math.sin(a) * q), r * .27, cap, 1, .1, shade=.8 + .3 * random.random())
        g.blob((0, h * .85 + r, 0), (r * .78, r * 1.05, r * .78), c('2e2014'), 1)
    g.pop()
def mushrooms(cap, stem, kind, r=.028, h=.05):
    def f(g):
        for x, z, k, t in ((0, 0, 1, .06), (.055, .02, .72, -.25), (-.045, .035, .62, .3), (.01, -.05, .5, -.1)): mush(g, x, z, h * k, r * k, cap, stem, kind, t)
    return f
R['morel'] = mushrooms(c('9a7448', 85), c('c9b48c', 85), 'comb', .024); R['chanterelle'] = mushrooms(c('d69a35', 70), c('d9a94e', 75), 'funnel', .034)
R['greycap'] = mushrooms(c('8d8478', 75), c('c8bfae', 85), 'dome', .036); R['bogcap'] = mushrooms(c('5d6b3a', 30), c('a7a37a', 60), 'dome', .034, .036); R['nightbell'] = mushrooms('glow_blue', c('9fb4c8', 60), 'bell', .024, .07)
def bundle(leafc, flower=None, lw=.018, ll=.05, n=9, stem='4d5a30', spike=False):
    def f(g):
        g.push((0, .022, 0), rotm('Z', pi / 2))
        for i in range(n):
            a = i * 2.4; q = .012 * math.sqrt(i / n) + .003; sp = random.uniform(.03, .1); L = random.uniform(.15, .2); b = P(math.cos(a) * q, -.09, math.sin(a) * q); e = P(math.cos(a) * (q + sp * .5), L - .08, math.sin(a) * (q + sp * .45)); g.tube([b, b.lerp(e, .5), e], [.0022, .002, .0012], c(stem, 85), 4)
            for k in range(7): t = .35 + .62 * k / 7; w = k * 2.4 + i; g.leaf(b.lerp(e, t), (math.cos(w), .7, math.sin(w)), ll * random.uniform(.7, 1.15), lw, leafc, droop=.3, shade=random.uniform(.75, 1.05))
            if flower and i % 3 != 2:
                if spike:
                    for k in range(6): g.blob(e + P(0, -.008 * k, 0), .006, flower, 1)
                else:
                    for k in range(9): w = k * 2.4; g.blob(e + P(math.cos(w), .1, math.sin(w)) * .004 * math.sqrt(k) * 1.6, .0055, flower, 1, shade=random.uniform(.85, 1))
        g.lathe([(.017, -.045), (.02, -.04), (.02, -.028), (.017, -.024)], TWINE, 10); g.pop()
    return f
R['sage'] = bundle(c('7f8f72', 90), None, .02, .055); R['thyme'] = bundle(c('5c6e3c', 85), c('a58fb0'), .009, .018, 12); R['nettle'] = bundle(c('3f6128', 80), None, .032, .055, 7); R['yarrow'] = bundle(c('5f7a45', 85), c('e4dfd0'), .012, .04, 9)
R['frostmint'] = bundle(c('86b5a4', 55), c('d6ecf2'), .024, .04, 8, spike=True); R['sea_fennel'] = bundle(c('6f9a6a', 60), c('cfd27a'), .007, .04, 9); R['flax'] = bundle(c('7b8a52', 85), c('5c7fc0'), .006, .05, 12)
@item('moonpetal')
def _(g):
    for x, z, s in ((0, 0, 1), (.06, .03, .75), (-.05, .04, .6)):
        g.push((x, 0, z), rotm('Z', -x * 4), s); g.tube([(0, 0, 0), (.004, .05, 0), (0, .1, .004)], [.004, .003, .003], c('4e6a4a'), 5)
        for i in range(3): a = i * 2.1; g.leaf((0, .015, 0), (math.cos(a), .5, math.sin(a)), .07, .025, c('4c6b50'), droop=.5)
        for r in range(2):
            for i in range(7): a = i * 2 * pi / 7 + r * .4; g.leaf((0, .1, 0), (math.cos(a), .35 + r * .7, math.sin(a)), .05 - r * .012, .024, 'glow_pale', droop=.15)
        g.blob((0, .106, 0), .008, c('e0c878'), 1); g.pop()
def berries(col, lf='4a5f30', r=.0085, n=26):
    def f(g):
        for i in range(5): a = i * 1.3; g.leaf((0, .008, 0), (math.cos(a), .12, math.sin(a)), .085, .05, c(lf), droop=.1, shade=random.uniform(.7, 1))
        for i in range(n): a = i * 2.4; q = .0125 * math.sqrt(i % 15); y = .02 + (.014 if i >= 15 else 0); g.blob((math.cos(a) * q, y, math.sin(a) * q), r * random.uniform(.85, 1.15), col, 2 if n < 30 else 1, .1, 5, i, random.uniform(.8, 1.05))
    return f
R['blackberry'] = berries(c('241426', 25), r=.0095); R['elderberry'] = berries(c('1c1830', 30), r=.006, n=30); R['cloudberry'] = berries(c('d88a32', 35), '6a7038', .0095); R['gravecurrant'] = berries(c('4a0d18', 15), '3a4038', .007)
def root(prof, mat, top=None, topn=7, sq=(1, 1), wig=.1, lie=True):
    def f(g):
        g.push((0, max(p[0] for p in prof) * .95, 0) if lie else (0, 0, 0), rotm('Z', pi / 2) if lie else None); g.lathe(prof, mat, 13, squash=sq, jitter=wig); y = prof[-1][1]
        if top:
            for i in range(topn): a = i * 2.4; g.leaf((0, y - .004, 0), (math.cos(a) * .35, 1, math.sin(a) * .35), random.uniform(.05, .09), .018, top, droop=.1)
        g.pop()
    return f
def pair(f, off=.05, rot=.5):
    def h(g): f(g); g.push((.01, 0, off), rotm('Y', rot), .88); f(g); g.pop()
    return h
R['carrot'] = pair(root([(.001, -.09), (.007, -.07, .8), (.013, -.03), (.0185, .02), (.02, .045), (.012, .055, .7), (0, .054)], c('c4621f', 70), c('4b6f2c')), .042)
R['turnip'] = root([(.001, -.02), (.006, 0), (.03, .02), (.045, .045), (.046, .062, .8), (.03, .085, .55), (.008, .092, .5), (0, .092)], c('d8c4c8', 60), c('4b6f2c'), lie=False); R['wild_onion'] = pair(root([(.004, -.004), (.02, .008), (.027, .026), (.018, .046), (.005, .062), (0, .063)], c('a8622e', 45), c('6c8a40'), 4, lie=False), .06)
R['wild_garlic'] = pair(root([(.004, -.004), (.018, .006), (.023, .02), (.013, .036), (.004, .055), (0, .056)], c('ddd5c4', 60), c('5c8238'), 4, lie=False, wig=.35), .05)
R['fenroot'] = root([(.002, -.1), (.012, -.07), (.02, -.04, .7), (.016, -.01), (.026, .03, .8), (.018, .06), (.006, .08)], c('5e4a34', 95), c('5a6e40'), 3, wig=.9); 
@item('emberroot')
def _(g):
    for i in range(4): a = (i - 1.5) * .5; g.tube([(-.05, .018, 0), (0, .02 + .006 * i, a * .03), (.05, .016, a * .08), (.09, .01, a * .15)], [.016, .017, .01, .002], c('8e2a14', 55), 8, shade=random.uniform(.8, 1))
    g.blob((-.05, .02, 0), (.024, .02, .024), c('6d2412', 60), 2, .4); g.tube([(-.03, .037, .004), (.02, .036, .0)], .002, 'glow_ember', 4)
@item('cabbage')
def _(g):
    g.blob((0, .085, 0), .08, c('8ea56a', 60), 3, .1, 2.2)
    for r in range(3):
        for i in range(6): a = i * 2 * pi / 6 + r * .5; g.leaf((math.cos(a) * .035, .012 + r * .004, math.sin(a) * .035), (math.cos(a), 1.5 + r * .9, math.sin(a)), .15 - r * .01, .13, c(('5d7a42', '6f8c4e', '86a060')[r], 60), up=(math.cos(a), 0, math.sin(a)), droop=-.15, fold=-.35, segs=4)
@item('apple')
def _(g):
    for x, z in ((0, 0), (.066, .02), (.02, .066)): g.lathe([(.004, .006, .5), (.018, .001, .8), (.032, .018), (.035, .036), (.027, .055), (.012, .06, .8), (0, .053, .5)], c(('8a2f1e', 'a3542a', '8c3a20')[int(x * 30 + z * 20) % 3], 40), 14, (x, 0, z), jitter=.06); g.tube([(x, .053, z), (x + .004, .07, z)], .0016, c('3a2a1a'), 4)
@item('honeycomb')
def _(g):
    g.box((0, .02, 0), (.12, .034, .09), c('c78a28', 35), bevel=.006)
    for i in range(7):
        for j in range(6): g.lathe([(.0072, 0), (.0078, .006), (.0055, .006, .7), (.004, .001, .5)], c('dca23c', 25), 6, (-.05 + i * .0165, .036, -.037 + j * .0145 + (i % 2) * .007), smooth=False)
    g.blob((.05, .008, .04), (.03, .008, .022), c('d08a18', 8), 2)
# ---- meat and fish
def slab(col, fat='d8c0a8', s=1.0, bone=False):
    def f(g):
        g.push(scale=s); g.blob((0, .02, 0), (.082, .022, .055), c(fat, 55), 3, .16, 1.4, 3); g.blob((.002, .025, .001), (.072, .022, .046), c(col, 35), 3, .16, 1.4, 3)
        for i in range(5): g.tube([(-.05 + i * .02, .046 - abs(i - 2) * .002, -.026), (-.045 + i * .022, .0475 - abs(i - 2) * .002, .0), (-.05 + i * .024, .045 - abs(i - 2) * .002, .024)], .0018, c(fat, 50), 4)
        if bone: g.tube([(.05, .026, 0), (.1, .03, 0)], [.011, .009], c('ddd2ba', 55), 8); g.blob((.105, .03, 0), .014, c('ddd2ba', 55), 2)
        g.pop()
    return f
R['venison'] = slab('5e1712'); R['boar_meat'] = slab('8c3a30', 'e2cdb4', 1.12); R['wolf_meat'] = slab('6e221c', 'b8a48c', .95, True); R['bear_meat'] = slab('54130f', 'e6d8bc', 1.35)
def drum(s, col, skin):
    def f(g): g.push((0, .055 * s, 0), rotm('Z', pi / 2 - .12), s); g.lathe([(0, -.1), (.035, -.09), (.056, -.045), (.052, 0), (.03, .05), (.018, .075), (.014, .08)], c(col, 45), 14, jitter=.18); g.lathe([(.009, .07), (.008, .12), (.014, .128), (.013, .142), (0, .148)], c('ddd2ba', 55), 9); g.lathe([(.02, .058), (.035, .04), (.037, .043)], c(skin, 55), 14, close=False); g.pop()
    return f
R['rabbit_meat'] = drum(.72, 'a4574a', 'd8b8a0'); R['beast_haunch'] = drum(3.0, '6a1c16', '4a3a30')
def fish(L, h, w, back, belly, fin):
    def f(g):
        g.push((0, w * L * .55, 0), rotm('X', pi / 2)); n = 13; prof = [.12, .5, .78, .95, 1, .97, .88, .74, .58, .42, .3, .24, .22]
        for m, sg in ((back, 1), (belly, -1)):
            vs, fs, sh = [], [], []; k = 7
            for i in range(n):
                x = -L / 2 + L * .86 * i / (n - 1)
                for j in range(k + 1): a = pi * j / k; vs.append((x, sg * math.sin(a) * prof[i] * h * L * .5, math.cos(a) * prof[i] * w * L * .5 * sg)); sh.append(.85 + .2 * math.sin(a))
                if i:
                    for j in range(k): o = i * (k + 1) + j; fs.append((o, o + 1, o - k, o - k - 1))
            g.add(vs, fs, [[(0, 0)] * 4] * len(fs), m, True, sh)
        for sg in (1, -1): g.leaf((L * .34, 0, 0), (1, sg * .9, 0), L * .2, L * .1, fin, up=(0, 0, 1), droop=0); 
        g.leaf((-L * .02, h * L * .42, 0), (.6, 1, 0), L * .14, L * .1, fin, up=(0, 0, 1), droop=0); g.leaf((-.2 * L, -.1 * h * L, w * L * .5), (1, -.6, .4), L * .13, L * .06, fin, up=(0, 0, 1), droop=0)
        for z in (-1, 1): g.blob((-L * .42, h * L * .1, z * w * L * .27), L * .016, c('101010', 10), 1)
        g.pop()
    return f
R['trout'] = fish(.3, .27, .17, c('5b5a38', 30), c('c0a58c', 25), c('7a5c3c', 50)); R['pike'] = fish(.46, .19, .14, c('4a5630', 30), c('bcb890', 25), c('7a5030', 50)); R['cod'] = fish(.4, .3, .22, c('6c6652', 35), c('d0c8b8', 30), c('5c5646', 50))
@item('mussels')
def _(g):
    for i in range(9):
        a = i * 2.4; q = .02 * math.sqrt(i); g.push((math.cos(a) * q, .012 + (i % 3) * .007, math.sin(a) * q), rotm('Y', a) @ rotm('X', random.uniform(-.5, .5)))
        for sg in (1, -1): g.lathe([(0, 0), (.02, .003), (.016, .009), (0, .0125)], c('1c2030', 20), 10, squash=(1.35, .72), shade=.9) if sg > 0 else g.lathe([(0, -.0105), (.016, -.008), (.02, -.001), (0, .001)], c('1a1c28', 20), 10, squash=(1.35, .72))
        g.pop()
@item('crab_meat')
def _(g):
    for i in range(3): g.blob((i * .035 - .035, .02, (i % 2) * .03), (.03, .018, .02), c('e8cfc0', 45), 2, .25, 3, i); g.blob((i * .035 - .035, .03, (i % 2) * .03), (.022, .012, .014), c('c8664a', 45), 2, .25, 3, i)
# ---- dry goods and dairy
def sack(cloth='b09a70', fill=None, s=1.0):
    def f(g):
        g.push(scale=s); g.lathe([(.05, 0, .6), (.075, .01, .75), (.085, .05), (.08, .09), (.06, .12), (.055, .125)], c(cloth, 95), 14, jitter=.18)
        if fill: g.lathe([(.055, .125), (.066, .14), (.062, .142), (.05, .128)], c(cloth, 95), 14, jitter=.2, close=False); g.blob((0, .122, 0), (.054, .018, .054), c(fill, 90), 3, .1, 6, flat_bottom=0)
        else: g.lathe([(.055, .125), (.022, .14, .7), (.024, .15), (.05, .175), (.045, .18), (.0, .16, .5)], c(cloth, 95), 14, jitter=.3); g.lathe([(.024, .139), (.028, .143), (.024, .148)], TWINE, 12, close=False)
        g.pop()
    return f
R['sack'] = sack(); R['grain'] = sack('9c8456', 'c4a058'); R['flour'] = sack('c0b8a4', 'e4ddcc'); R['salt'] = sack('8c8878', 'e8e6e0', .7); R['pepper'] = sack('5c4030', '2a221c', .5); R['sulphur'] = sack('7a6a48', 'd2b428', .75)
@item('milk')
def _(g): g.lathe([(.045, 0, .7), (.06, .01), (.07, .06), (.062, .11), (.04, .14), (.038, .165), (.046, .175), (.04, .175), (.033, .165)], c('a89478', 35), 18); g.lathe([(.034, .16), (0, .161)], c('ece4d2', 30), 14, close=False); g.tube([(.04, .16, 0), (.085, .15, 0), (.09, .1, 0), (.064, .07, 0)], .008, c('a89478', 35), 8)
@item('water')
def _(g):
    g.lathe([(.09, 0, .7), (.1, .06), (.112, .17), (.112, .175), (.1, .172), (.098, .15)], 'planks', 14, uvs=3, uscale=4, close=False, smooth=False); g.lathe([(.099, .145), (0, .146)], c('24343a', 5), 14, close=False)
    for y, r in ((.03, .097), (.13, .109)): g.lathe([(r, y), (r + .003, y), (r + .004, y + .014), (r, y + .014)], IRON, 14, close=False)
    g.tube([(.112, .165, 0), (.1, .24, 0), (.0, .29, 0), (-.1, .24, 0), (-.112, .165, 0)], .004, IRON, 6)
@item('butter')
def _(g): g.leaf((-.09, .004, 0), (1, 0, 0), .18, .15, c('4d6a35'), droop=0, fold=0); g.box((0, .032, 0), (.1, .05, .065), c('dcc070', 40), bevel=.007)
@item('egg')
def _(g):
    for x, z, a in ((-.03, 0, .3), (.028, -.008, -.4), (.002, .04, 1.2)): g.push((x, .021, z), rotm('Y', a) @ rotm('Z', 1.3)); g.lathe([(0, -.028), (.013, -.024), (.021, -.01), (.022, .002), (.016, .018), (.006, .027), (0, .029)], c(('c09a74', 'd2b494', 'b88c66')[int(a * 3) % 3], 50), 14); g.pop()
R['dough'] = lambda g: (g.blob((0, .045, 0), (.085, .055, .08), c('dcceae', 70), 3, .1, 1.5, flat_bottom=.8), g.blob((0, .004, 0), (.11, .004, .1), c('e8e0d0', 95), 2, .3))
R['pastry'] = lambda g: (g.lathe([(.09, 0), (.095, .008), (.09, .02), (0, .022)], c('e0cc98', 70), 18, jitter=.1), g.tube([(-.1, .042, .02), (.1, .042, .02)], .02, c('d4be8a', 70), 12))
# ---- dishes
def bowl(liquid, bits, body=CLAY, gloss=15, herbs=True):
    def f(g):
        g.lathe([(.03, 0, .6), (.035, .006, .8), (.06, .022), (.082, .058), (.085, .062), (.078, .06), (.074, .048, .8)], body, 20, jitter=.03, close=False); g.lathe([(.075, .05), (0, .0515)], c(liquid, gloss), 20, close=False)
        for i in range(14): a = i * 2.4; q = .0155 * math.sqrt(i + .3); b = bits[i % len(bits)]; g.blob((math.cos(a) * q, .051, math.sin(a) * q), (random.uniform(.008, .013), .0065, random.uniform(.007, .011)), c(b, 45), 1, .3, 3, i, cuts=4)
        if herbs:
            for i in range(8): a = i * 2.1; q = random.uniform(.01, .06); g.leaf((math.cos(a) * q, .055, math.sin(a) * q), (math.sin(a), .1, math.cos(a)), .012, .006, c('4f7a34'), droop=0)
        g.push((.05, .055, -.03), rotm('Y', .7) @ rotm('Z', .55)); g.tube([(0, 0, 0), (.09, 0, 0)], .0045, 'planks', 6); g.pop()
    return f
R['meat_stew'] = bowl('4a2412', ['6b3524', '8a5a30', 'b8642a', '57301e']); R['mushroom_soup'] = bowl('8d785a', ['6a5540', 'b09a78', '4c3a2a']); R['vegetable_soup'] = bowl('a47a30', ['b8602a', 'd2bc88', '6c8a40']); R['fish_chowder'] = bowl('d8ccb0', ['ead9c4', 'c89a6a', 'd8c8a0'], c('4a5258', 50)); R['barley_porridge'] = bowl('c4ac7c', ['d2bc8e', 'b89c68'], herbs=False, gloss=60)
R['moonpetal_broth'] = bowl('9fb8b4', ['dfe8e4', 'c8d8e0'], c('3a4450', 40), 5); R['nightbell_ragout'] = bowl('241c34', ['4a3850', '2c2440', '5a3a34'], c('30303a', 40)); R['pottage'] = bowl('7a6844', ['6a5a38', '8a7850']); 
_nb = R['nightbell_ragout']
def nb(g):
    _nb(g)
    for i in range(5): a = i * 1.9; g.push((math.cos(a) * .035, .05, math.sin(a) * .035)); mush(g, 0, 0, .008, .011, 'glow_blue', c('9fb4c8', 60), 'dome', .3); g.pop()
R['nightbell_ragout'] = nb
def plate(f2, body='5a5650'):
    def f(g): g.lathe([(.05, 0, .6), (.06, .004), (.105, .014), (.108, .018), (.1, .017), (.062, .009, .85), (0, .008, .85)], c(body, 45), 24, jitter=.02); g.push((0, .009, 0)); f2(g); g.pop()
    return f
def garnish(g, x=.05, z=.03):
    for i in range(5): a = i * 1.3; g.leaf((x, .005, z), (math.cos(a), .4, math.sin(a)), .03, .014, c('4a7030'), droop=.2)
def _gf(g): g.push(scale=.6); fish(.3, .27, .17, c('8a5a26', 45), c('b88a48', 45), c('4a3018', 60))(g); g.pop(); garnish(g, .02, .055); [g.tube([(-.05 + i * .02, .031, -.02), (-.043 + i * .02, .033, .012)], .002, c('2a1a10'), 4) for i in range(5)]
R['grilled_fish'] = plate(_gf)
def slices(col, crust, sauce=None):
    def f(g):
        if sauce: g.blob((0, .002, 0), (.07, .003, .05), c(sauce, 10), 3, .4, 2)
        for i in range(5): g.push((-.045 + i * .02, .022, 0), rotm('Z', -.75)); g.lathe([(0, 0), (.032, 0), (.034, .003), (.034, .009), (.031, .012), (0, .012)], c(col, 45), 14, squash=(1, 1.25), jitter=.1); g.lathe([(.0335, .001), (.0355, .004), (.0355, .008), (.0335, .011)], c(crust, 60), 14, squash=(1, 1.25), jitter=.1, close=False); g.pop()
        garnish(g, .06, .035)
    return f
R['roast_meat'] = plate(slices('8a4632', '3a2014', '4a2a14')); R['ember_roast'] = plate(slices('9a3a24', '5a140a', '8a2408'), '2e2a2a')
def _bv(g): slices('70201c', '2c1612', '30081a')(g); [g.blob((.02 * math.cos(i * 1.9) * 2, .008, .045 + .008 * math.sin(i * 1.9)), .007, c('2a1026', 20), 1) for i in range(9)]
R['berry_venison'] = plate(_bv)
def _me(g):
    g.blob((0, .006, 0), (.07, .007, .055), c('e6dcc4', 45), 3, .3, 2.5)
    for x, z in ((-.025, .005), (.03, -.012)): g.blob((x, .013, z), (.017, .01, .017), c('d8901c', 25), 2)
    for i in range(6): a = i * 1.1; g.push((math.cos(a) * .058, .004, math.sin(a) * .045), rotm('Z', 1.2)); mush(g, 0, 0, .014, .012, c('8a6a44'), c('c8b090'), 'dome'); g.pop()
R['mushroom_eggs'] = plate(_me)
@item('bread')
def _(g):
    g.blob((0, .045, 0), (.115, .055, .075), c('9a6430', 65), 3, .05, 2, flat_bottom=.75, grad=.5)
    for i in range(3): g.push((-.05 + i * .05, .094 - abs(i - 1) * .008, 0), rotm('Y', .5)); g.blob((0, 0, 0), (.009, .006, .045), c('d2ac70', 85), 2); g.pop()
def pie(fill, lattice):
    def f(g):
        g.lathe([(.075, 0, .6), (.082, .004), (.1, .04), (.103, .042), (.098, .042)], c('4a4644', 50), 22, close=False); g.lathe([(.098, .036), (.108, .042), (.107, .052), (.095, .054), (.088, .046)], c('b8813c', 65), 22, jitter=.06, close=False)
        if lattice:
            g.lathe([(.092, .044), (0, .047)], c(fill, 18), 20, close=False)
            for i in range(5): w = -.066 + i * .033; q = math.sqrt(.09 ** 2 - w * w); g.box((w, .051, 0), (.014, .005, q * 2), c('c08c48', 65)); g.box((0, .053, w), (q * 2, .005, .014), c('c89850', 65))
        else:
            g.lathe([(.094, .046), (.07, .064), (.03, .074), (0, .075)], c('b8803a', 60), 20, jitter=.05, close=False)
            for i in range(5): a = i * 2 * pi / 5; g.leaf((0, .075, 0), (math.cos(a), -.05, math.sin(a)), .035, .018, c('8a5424', 60), droop=.05)
    return f
R['berry_pie'] = pie('30102a', True); R['meat_pie'] = pie('', False)
@item('honey_cake')
def _(g):
    g.lathe([(.08, 0), (.085, .008), (.085, .045), (.078, .055), (0, .057)], c('7a4a1c', 60), 20, jitter=.03); g.lathe([(.082, .05), (.074, .061), (0, .063)], c('c07a18', 10), 20, jitter=.12, close=False)
    for i in range(9): a = i * 2 * pi / 9; g.blob((math.cos(a) * .055, .064, math.sin(a) * .055), (.01, .006, .006), c('c8a070', 55), 1)
def jar(fillc, lid, body='c_9aa08c_10', label=True, h=1.0):
    def f(g):
        g.lathe([(.034, 0, .6), (.042, .005), (.044, .06 * h), (.036, .078 * h), (.034, .084 * h)], c(fillc, 12), 18); g.lathe([(.04, .08 * h), (.044, .083 * h), (.046, .088 * h), (.03, .1 * h), (0, .102 * h)], c(lid, 90), 18, jitter=.12); g.lathe([(.037, .082 * h), (.041, .084 * h), (.037, .087 * h)], TWINE, 14, close=False)
        if label: g.lathe([(.0445, .02), (.0452, .021), (.0452, .048), (.0445, .049)], c('cbb98e', 95), 18, close=False)
    return f
R['berry_preserves'] = jar('3a0c1e', 'a04a34'); R['salve'] = jar('8a9a5c', 'b8a67c', h=.7)
@item('herbal_tea')
def _(g): g.lathe([(.034, 0, .6), (.038, .004), (.04, .08), (.041, .084), (.035, .084), (.034, .07, .7)], CLAY, 18, close=False); g.lathe([(.0345, .073), (0, .0735)], c('6a7030', 5), 16, close=False); g.tube([(.039, .07, 0), (.066, .064, 0), (.066, .03, 0), (.039, .02, 0)], .0055, CLAY, 7); [g.leaf((.01 * math.cos(i * 2), .076, .01 * math.sin(i * 2)), (math.cos(i * 2), 0, math.sin(i * 2)), .02, .01, c('5a7a40'), droop=0) for i in range(3)]
@item('burnt_food')
def _(g): [g.blob((.03 * math.cos(i * 2.2), .015, .03 * math.sin(i * 2.2)), (.028, .016, .022), c('15110e', 95), 2, .6, 4, i) for i in range(5)]
# ---- raw materials
def sticks(n, L, r, mat, sp=.03, tie=False, bend=.02):
    def f(g):
        for i in range(n):
            row = int((math.sqrt(8 * i + 1) - 1) / 2); k = i - row * (row + 1) // 2; rows = int((math.sqrt(8 * n + 1) - 1) / 2); lay = rows - 1 - row; z = (k - row / 2) * sp; y = r + lay * sp * .82; a = random.uniform(-.06, .06); b = lambda: random.uniform(-bend, bend)
            g.tube([(-L / 2 + b(), y, z - a * L), (-L / 6, y + b() * .5, z + b() * .5), (L / 6, y + b() * .5, z + b() * .5), (L / 2 + b(), y, z + a * L)], [r * .8, r, r * .9, r * .55], mat, 7, uvs=2, shade=random.uniform(.75, 1.05), uscale=.5)
        if tie: rr = sp * 1.9; g.lathe([(rr, -.012), (rr + .006, 0), (rr, .012)], TWINE, 12, close=False) if False else [g.tube([(x, .0, -rr), (x, rr * 1.7, -rr * .3), (x, rr * 1.7, rr * .3), (x, 0, rr)], .005, TWINE, 5) for x in (-L * .2, L * .2)]
    return f
R['branch'] = sticks(6, .6, .013, 'bark_oak', .028, bend=.05); R['driftwood'] = sticks(3, .6, .028, c('a39a8a', 95), .06, bend=.06); R['reed_bundle'] = sticks(15, .8, .007, c('9c8c50', 90), .0165, True, .006)
@item('firewood')
def _(g):
    for i, (y, z) in enumerate(((.045, -.095), (.045, 0), (.045, .095), (.12, -.05), (.12, .045))): 
        g.push((0, y, z), rotm('X', i * 1.3)); L = .36; q = [(math.cos(a) * .052, math.sin(a) * .052) for a in (0, .5, 1.0, 1.57)] + [(-.004, -.004)]; w = random.uniform(-.015, .015)
        for k in range(5): a, b = q[k], q[(k + 1) % 5]; g.plane([(-L / 2 + w, a[1] - .02, a[0] - .02), (L / 2 + w, a[1] - .02, a[0] - .02), (L / 2 + w, b[1] - .02, b[0] - .02), (-L / 2 + w, b[1] - .02, b[0] - .02)][::-1], 'bark_oak' if k < 3 else c('b48a58', 90), 2.0, shade=random.uniform(.8, 1))
        for x, o in ((-L / 2 + w, 1), (L / 2 + w, -1)): g.plane([(x, p[1] - .02, p[0] - .02) for p in q][::o], c('c49c68', 90))
        g.pop()
R['resin'] = lambda g: [g.blob((.03 * math.cos(i * 2.1), .016, .03 * math.sin(i * 2.1)), (.022, .018, .02), c('c07818', 12), 2, .3, 2, i) for i in range(4)]
R['clay'] = lambda g: (g.blob((0, .05, 0), (.11, .06, .09), c('8a7a6c', 55), 3, .25, 2, 1, flat_bottom=.8), g.blob((.08, .02, .06), (.04, .03, .04), c('7c6c60', 55), 2, .3, 2, 2))
@item('seashell')
def _(g):
    p = []; rr = []
    for i in range(46): t = i / 45; a = t * 5.2 * pi; q = .045 * (1 - t) ** 1.2; p.append((math.cos(a) * q, .035 + .09 * t, math.sin(a) * q)); rr.append(.028 * (1 - t) ** 1.1 + .001)
    g.push((0, .03, 0), rotm('Z', 1.35)); g.push((0, -.05, 0)); g.tube(p, rr, c('d8b89a', 25), 9); g.pop(); g.pop()
def ore(rock, vein, metal=True, s=1.0):
    def f(g):
        g.push(scale=s); g.blob((0, .055, 0), (.085, .065, .07), c(rock, 90), 3, .15, 2, 4, flat_bottom=.85, cuts=14); g.blob((.075, .025, .04), (.035, .03, .035), c(rock, 90), 2, .15, 2, 6, cuts=9)
        for i in range(16): a = i * 2.4; e = -.2 + 1.1 * (i / 16); q = math.cos(e); g.blob((math.cos(a) * q * .073, .056 + math.sin(e) * .055, math.sin(a) * q * .06), random.uniform(.007, .015), c(vein, 35, metal), 1, .4, 3, i, cuts=5)
        g.pop()
    return f
R['iron_ore'] = ore('5a4a42', '9a4a28', False); R['copper_ore'] = ore('5e5e54', '3f8a6c', False); R['silver_ore'] = ore('7a7874', 'c8ccd0'); R['bloodstone'] = ore('1e3a2a', '8a1414', False, .6)
R['coal'] = lambda g: [g.blob((.035 * math.cos(i * 2.2), .022 + .02 * (i > 3), .035 * math.sin(i * 2.2)), .028, c('121214', 35), 2, .1, 3, i, cuts=10) for i in range(6)]
def crystal(mat, base, s=1.0):
    def f(g):
        g.push(scale=s); g.blob((0, .015, 0), (.06, .025, .05), c(base, 90), 2, .3, 3)
        for i in range(8): a = i * 2.4; t = .1 + .06 * i ** .5; h = .1 - i * .008; g.push((math.cos(a) * .008 * i ** .7, .02, math.sin(a) * .008 * i ** .7), Quaternion(V((math.sin(a), 0, -math.cos(a))), -t * (i > 0)).to_matrix()); g.lathe([(.012, 0, .6), (.013, h * .75), (0, h)], mat, 6, smooth=False); g.pop()
        g.pop()
    return f
R['quartz'] = crystal(c('d4d0cc', 8), '6a6660'); R['frost_crystal'] = crystal('glow_frost', '9ab0bc', 1.15)
# ---- animal and monster goods
def hiderl(col, inner, s=1.0, fur=False):
    def f(g):
        g.push((0, .06 * s, 0), None, s); vs, fs, sh = [], [], []; n = 44; L = .4
        for i in range(n):
            t = i / (n - 1); a = t * 4.4 * pi; r = .02 + .042 * t
            for x in (-L / 2, 0, L / 2): vs.append((x * (1 + .05 * math.sin(a * 1.3)), math.sin(a) * r, math.cos(a) * r)); sh.append(.75 + .25 * t)
            if i:
                for k in (0, 1): o = i * 3 + k; fs.append((o, o + 1, o - 2, o - 3))
        us = [[(0, 0), (1, 0), (1, 1), (0, 1)]] * len(fs); g.add(vs, fs, us, c(col, 90), True, sh); g.add([V(v) * .985 for v in vs], [f[::-1] for f in fs], us, c(inner, 80), True, sh)
        for x in (-.11, .11): g.push((x, 0, 0), rotm('Z', pi / 2)); g.lathe([(.062, -.006), (.067, 0), (.062, .006)], TWINE, 14, close=False); g.pop()
        g.pop()
    return f
R['hide'] = hiderl('7a5638', 'b89a78', 1.15)
def pelt(col, dark, s=1.0):
    def f(g):
        g.push(scale=s)
        for i in range(3): g.blob((0, .02 + i * .03, 0), (.16 - .008 * i, .02, .11 - .006 * i), c(col, 100), 3, .12, 3, i + 2, .85 + i * .07)
        for i in range(230): a = i * 2.4; q = .145 * math.sqrt(i / 230); x, z = math.cos(a) * q, math.sin(a) * q * .68; g.leaf((x, .096 - q * .12, z), (.8, .55, random.uniform(-.4, .4)), random.uniform(.02, .035), .007, c(col if i % 4 else dark, 100), droop=.4, segs=1, shade=random.uniform(.7, 1.05))
        g.pop()
    return f
R['wolf_pelt'] = pelt('6e6a64', '34302e'); R['fox_pelt'] = pelt('a8501e', 'd8c8b0', .7); R['rabbit_pelt'] = pelt('8a7458', 'b8a68c', .55); R['bear_pelt'] = pelt('3a281c', '1e1610', 1.5); R['ancient_wool'] = pelt('a8a296', 'd8d4ca', 1.25)
@item('bone')
def _(g):
    for a, y in ((.5, .015), (-.6, .035), (1.6, .02)):
        g.push((0, y, 0), rotm('Y', a)); g.tube([(-.075, 0, 0), (0, .002, 0), (.075, 0, 0)], [.009, .0065, .009], c('d8ccb0', 60), 9)
        for x in (-.08, .08):
            for z in (-.008, .008): g.blob((x, 0, z), .0115, c('d8ccb0', 60), 2)
        g.pop()
@item('antler')
def _(g):
    m = c('8a7050', 60); mn = [(0, .02, 0), (.08, .035, .03), (.16, .05, .1), (.2, .06, .19), (.17, .07, .27)]; g.tube(mn, [.017, .014, .012, .009, .002], m, 8); g.blob((0, .02, 0), .021, m, 2, .3, 5)
    for b, e in (((.06, .032, .02), (.13, .06, -.05)), ((.13, .045, .07), (.23, .07, .05)), ((.19, .057, .15), (.27, .08, .19))): e = V(e); b = V(b); g.tube([b, b.lerp(e, .5) + P(0, .01, 0), e], [.011, .008, .0015], m, 7)
@item('feather')
def _(g):
    for i in range(5): a = -.6 + i * .3; g.leaf((0, .004 + i * .002, 0), (math.sin(a), .03, math.cos(a)), .16, .03, c(('5a5650', '7a746a', '3c3a38')[i % 3], 85), droop=0, fold=.15, segs=6); g.tube([(0, .006 + i * .002, 0), (math.sin(a) * .15, .011 + i * .002, math.cos(a) * .15)], .0013, c('c8c0b0'), 4)
R['tallow'] = lambda g: (g.box((0, .03, 0), (.11, .055, .075), c('e2d8ba', 45), bevel=.012), g.box((.012, .072, .004), (.07, .03, .05), c('dcd0ae', 45), rotm('Y', .3), bevel=.01))
def coil(r, t, n, mat, twist=False):
    def f(g):
        p = []; N = 22 * n
        for i in range(N): a = i / 22 * 2 * pi; lay = i // (22 * 3) if n > 3 else 0; q = r + (((i / 22) % 3) - 1) * t * 1.8 if n > 3 else r + math.sin(i * .3) * t; p.append((math.cos(a) * q, t + lay * t * 1.8 + (0 if n > 3 else (i / N) * t * 2 * n * .8), math.sin(a) * q))
        g.tube(p, t, mat, 6, uvs=6)
        for a in (.4, 2.6): g.tube([(math.cos(a) * (r - t * 5), .0, math.sin(a) * (r - t * 5)), (math.cos(a) * r, t * (6 if n > 3 else 5), math.sin(a) * r), (math.cos(a) * (r + t * 5), 0, math.sin(a) * (r + t * 5))], t * .8, mat, 5)
    return f
R['sinew'] = coil(.04, .0035, 3, c('c8b48c', 60)); R['rat_tail'] = coil(.05, .006, 2, c('a8786c', 60)); R['spider_silk'] = coil(.045, .010, 6, c('d8d6d0', 45)); R['rope'] = coil(.11, .013, 9, c('9a8458', 95))
def horn(L, r, curl, col, s=1.0, ridge=0.0, twist=.0):
    def f(g):
        p, rr = [], []; q = V((-L * .35, r, 0)); a = 0
        for i in range(22): t = i / 21; p.append(q.copy()); rr.append(max(r * (1 - t) ** .8 * (1 + ridge * math.sin(i * 2.6)), .001)); a = curl * t; q += P(math.cos(a), twist * .4, math.sin(a)) * L / 21
        g.tube(p, rr, c(col, 40), 10); g.blob(p[0], (r * .5, r * 1.02, r * 1.02), c('4a3a2c', 80), 2, .2)
    return f
R['claw'] = horn(.12, .014, 1.6, '2c2620'); R['tusk'] = horn(.17, .017, 1.8, 'd8caa0'); R['horn'] = horn(.4, .032, 5.0, '6a5a44', ridge=.12, twist=.15)
def gland(col, vein, sac=1.0):
    def f(g): g.blob((0, .035, 0), (.045, .036 * sac, .035), c(col, 12), 3, .3, 1.8, 2, flat_bottom=.9); g.blob((.045, .02, .01), (.02, .018, .018), c(col, 12), 2, .3); g.tube([(-.04, .035, 0), (-.065, .03, .01), (-.08, .012, .02)], [.012, .008, .005], c(vein, 25), 8); [g.tube([(-.04, .035, 0), (0, .071 - .004 * abs(i), i * .009), (.04, .045, i * .012)], .0018, c(vein, 25), 4) for i in (-2, 0, 2)]
    return f
R['venom_gland'] = gland('6a7a1c', '3a1a30'); R['slime_gland'] = gland('4a8a6a', '1e4a40', .8)
def shellp(col, edge, s=1.0, spikes=0, seg=True):
    def f(g):
        g.push(scale=s); g.lathe([(.15, 0, .5), (.152, .01, .7), (.13, .05), (.09, .08), (.04, .095), (0, .098)], c(col, 30), 18, squash=(1, .72), jitter=.1); 
        if seg:
            for i in range(3): r = .06 + i * .035; g.tube([(-.1 + i * .06, .1 - i * .028 - .03 * abs(k) ** 1.5 * .5 - .004, k * .045) for k in (-1.4, -.7, 0, .7, 1.4)], .004, c(edge, 40), 5)
        for i in range(spikes): a = 2 * pi * i / spikes; g.push((math.cos(a) * .145, .012, math.sin(a) * .103), Quaternion(V((math.sin(a), 0, -math.cos(a))), -1.2).to_matrix()); g.lathe([(.014, 0), (.007, .02), (0, .038)], c(edge, 40), 7); g.pop()
        g.pop()
    return f
R['chitin_plate'] = shellp('2c2a20', '5a4a24'); R['crab_shell'] = shellp('7a3a26', 'c08a5a', 1.6, 14, False); 
@item('monster_eye')
def _(g): g.blob((0, .045, 0), .045, c('c8c0a4', 12), 3, .03); g.push((0, .05, .012), rotm('X', 1.0)); g.lathe([(.026, .033), (.022, .038), (.012, .0415), (0, .042)], c('8a7a20', 8), 18, close=False); g.lathe([(.011, .0415), (.008, .0428), (0, .0432)], c('080808', 5), 14, squash=(.4, 1.3), close=False); g.pop(); [g.tube([(.02 * math.cos(i), .02, -.035 + .01 * math.sin(i)), (.03 * math.cos(i * 1.4), .012, -.075), (.04 * math.cos(i * 1.7), .006, -.11)], [.007, .004, .002], c('7a2a24', 25), 5) for i in range(5)]
@item('troll_heart')
def _(g): g.blob((0, .09, 0), (.085, .1, .075), c('55524c', 90), 3, .3, 1.7, 5, flat_bottom=.9, cuts=10); [g.tube([(.02 * i, .16, 0), (.035 * i, .2, .02), (.06 * i, .22, .03)], [.024, .018, .014], c('4a4640', 90), 9) for i in (-1, 1)]; [g.tube([(math.cos(a) * .03, .165, math.sin(a) * .03), (math.cos(a + .3) * .078, .1, math.sin(a + .3) * .068), (math.cos(a + .1) * .06, .035, math.sin(a + .1) * .055)], .003, 'glow_ember', 5) for a in (0, 1.4, 2.7, 4.2, 5.3)]
R['ancient_scale'] = lambda g: (g.lathe([(.13, 0, .5), (.135, .008, .7), (.11, .03), (.06, .044), (0, .048)], c('2e4a48', 18, True), 9, squash=(1, 1.35), jitter=.12), [g.tube([(math.cos(a) * .12, .014, math.sin(a) * .16), (math.cos(a) * .06, .044, math.sin(a) * .08)], .0025, c('6a8a7a', 20, True), 4) for a in [i * .7 for i in range(9)]])
@item('heartwood')
def _(g): g.blob((0, .07, 0), (.12, .075, .08), 'bark_oak', 3, .35, 2, 3, flat_bottom=.9, cuts=8); [g.tube([(math.cos(a) * .02, .14, math.sin(a) * .02), (math.cos(a) * .1, .1, math.sin(a) * .07), (math.cos(a) * .12, .03, math.sin(a) * .08)], [.002, .004, .002], 'glow_moss', 5) for a in (0.2, 1.5, 2.9, 4.1, 5.2)]; g.tube([(0, .13, 0), (.03, .19, .01), (.02, .24, .03)], [.012, .007, .002], 'bark_oak', 6); [g.leaf((.024, .2 + i * .012, .02), (math.cos(i * 2), .4, math.sin(i * 2)), .04, .02, c('5a8a3c')) for i in range(4)]
# ---- artifacts
@item('old_coin')
def _(g):
    for i in range(7): a = i * 2.4; q = .017 * math.sqrt(i); g.push((math.cos(a) * q, .001 + .003 * (6 - i), math.sin(a) * q), rotm('X', random.uniform(-.15, .15))); g.lathe([(.0135, 0), (.0145, .001), (.0145, .002), (.0125, .003), (.012, .0024, .7), (0, .0026, .8)], c('a8843c', 35, True), 16); g.pop()
@item('silver_ring')
def _(g): g.push((0, .003, 0), rotm('X', .25), 1.8); g.tube([(math.cos(i / 24 * 2 * pi) * .012, .003, math.sin(i / 24 * 2 * pi) * .012) for i in range(25)], .0019, c('9a9c98', 30, True), 8, cap=False); g.blob((0, .0045, -.0125), (.0042, .003, .0036), c('5a1020', 5), 2); g.pop()
def figure(col, h, rough=95, head=True, base=True, arms=True):
    def f(g):
        g.push(scale=h); m = c(col, rough)
        if base: g.box((0, .04, 0), (.4, .08, .34), m, bevel=.02)
        g.lathe([(.17, .08, .6), (.18, .1), (.15, .3), (.12, .46), (.145, .6), (.17, .7), (.13, .77), (.055, .8), (.05, .84)], m, 16, squash=(1, .72), jitter=.12)
        for i in range(7): a = i * .9; g.tube([(math.cos(a) * .165, .1, math.sin(a) * .12), (math.cos(a) * .14, .3, math.sin(a) * .1), (math.cos(a + .15) * .11, .46, math.sin(a + .15) * .08)], [.018, .013, .006], m, 5)
        if arms:
            for s in (-1, 1): g.tube([(s * .16, .7, 0), (s * .2, .56, .05), (s * .11, .47, .12), (s * .01, .5, .14)], [.045, .042, .034, .028], m, 8)
        if head: g.blob((0, .9, .01), (.075, .095, .085), m, 3, .1); g.blob((0, .885, .09), (.014, .025, .018), m, 1); g.lathe([(.09, .84), (.105, .9), (.09, .97), (.04, 1.0), (0, 1.0)], m, 14, c=(0, 0, -.018), close=False)
        g.pop()
    return f
R['idol'] = figure('6a6458', .19); R['statue'] = figure('8a8880', .95, head=False)
@item('marble_bust')
def _(g):
    m = c('b8b4aa', 45); g.lathe([(.11, 0), (.115, .02), (.08, .04), (.06, .09), (.07, .12)], m, 16); g.blob((0, .2, 0), (.19, .11, .1), m, 3, .08); g.lathe([(.055, .26), (.05, .34), (.055, .38)], m, 12); g.blob((0, .45, .01), (.075, .1, .085), m, 3, .05); g.blob((0, .445, .095), (.012, .024, .016), m, 1); g.blob((0, .475, -.02), (.088, .092, .095), m, 3, .25, 5); g.blob((0, .43, -.1), (.045, .04, .04), m, 2, .4, 5)
    for s in (-1, 1): g.blob((s * .028, .463, .082), (.014, .007, .006), c('8a867e', 60), 1)
@item('rune_tablet')
def _(g):
    g.push((0, .02, 0), rotm('X', -.05)); g.box((0, 0, 0), (.24, .035, .32), c('5c5a56', 95), bevel=.008); g.blob((.11, 0, -.15), (.05, .022, .05), c('5c5a56', 95), 2, .3, 3, cuts=6)
    for r in range(5):
        for k in range(4): x, z = -.08 + k * .05, -.11 + r * .055; [g.beam((x + random.uniform(-.013, .013), .0185, z - .017), (x + random.uniform(-.013, .013), .0185, z + .017), .004, c('24221f')) for _ in range(2)]; g.beam((x - .012, .0185, z), (x + .012, .0185, z + random.uniform(-.01, .01)), .0035, c('24221f'))
    g.pop()
@item('funeral_mask')
def _(g):
    m = c('8a6a34', 35, True); g.push((0, .02, 0), rotm('X', -pi / 2 + .25)); g.blob((0, .1, 0), (.085, .12, .055), m, 3, .03); g.blob((0, .085, .056), (.013, .035, .018), m, 2); 
    for s in (-1, 1): g.tube([(s * .055, .118, .04), (s * .034, .112, .052), (s * .015, .118, .052)], .0035, c('2a1e10'), 5); g.tube([(s * .06, .14, .036), (s * .035, .15, .048), (s * .012, .142, .052)], .005, m, 5)
    g.tube([(-.022, .045, .048), (0, .043, .053), (.022, .045, .048)], .004, c('3a2814'), 5); [g.beam((math.cos(a) * .09, .1 + math.sin(a) * .125, .01), (math.cos(a) * .13, .1 + math.sin(a) * .175, 0), .012, m, .004) for a in [.35 + i * .27 for i in range(10)]]; g.pop()
@item('old_kings_crown')
def _(g):
    m = c('4a4a50', 25, True); g.lathe([(.088, 0), (.093, .002), (.094, .034), (.09, .036), (.088, .03)], m, 28, close=False)
    for i in range(9): a = 2 * pi * i / 9; d = P(math.cos(a), 0, math.sin(a)); h = .1 if i % 3 == 0 else .065; g.push(d * .092 + P(0, .034, 0), rotm('Y', -a + pi / 2)); g.box((0, h / 2, 0), (.022, h, .004), m, taper=(.1, 1)); g.pop(); g.blob(d * .096 + P(0, .018, 0), .007, c('6a0f1c' if i % 3 == 0 else '1c3a4a', 5), 2)
@item('strongbox')
def _(g):
    g.box((0, .15, 0), (.5, .28, .32), 'planks_dark', bevel=.01); g.box((0, .305, 0), (.52, .05, .34), 'planks_dark', bevel=.015)
    for x in (-.2, 0, .2): g.box((x, .165, 0), (.045, .345, .345), 'iron')
    for y in (.03, .27): g.box((0, y, 0), (.515, .03, .335), 'iron')
    g.box((0, .24, .18), (.1, .12, .03), c('6a3a20', 90), bevel=.01); g.tube([(-.25, .2, -.06), (-.3, .17, -.05), (-.3, .17, .05), (-.25, .2, .06)], .008, 'iron', 6); g.tube([(.25, .2, -.06), (.3, .17, -.05), (.3, .17, .05), (.25, .2, .06)], .008, 'iron', 6)
@item('recipe_page')
def _(g):
    vs, fs = [], []
    for i in range(9):
        for x in (-.05, .05): vs.append((x, .004 + .012 * abs(math.sin(i * .5)) ** 2 + (.012 if i > 7 else 0), -.07 + i * .0175))
        if i: o = i * 2; fs.append((o - 2, o, o + 1, o - 1))
    g.add(vs, fs, [[(0, 0)] * 4] * len(fs), c('c8b484', 95), True); g.add(vs, [f[::-1] for f in fs], [[(0, 0)] * 4] * len(fs), c('c8b484', 95), True); [g.beam((-.038, .0135 if i in (3, 4) else .011, -.05 + i * .013), (random.uniform(.01, .038), .0135 if i in (3, 4) else .011, -.05 + i * .013), .0018, c('3a2a1c')) for i in range(8)]
# ---- tools, trade, medicine
@item('candle')
def _(g):
    for x, z, h in ((0, 0, .15), (.034, .01, .13), (.012, .034, .11), (-.022, .026, .14)): g.lathe([(.013, 0), (.0135, h * .5), (.0125, h), (.008, h + .002), (0, h - .002)], c('d8cba6', 45), 12, (x, 0, z), jitter=.08); g.tube([(x, h, z), (x + .002, h + .012, z)], .0012, c('1a1512'), 4)
    g.lathe([(.043, .05), (.045, .055), (.043, .06)], TWINE, 14, (.006, 0, .017), close=False)
def bottle(glass, wax, r=.032, h=.13):
    def f(g): g.lathe([(r * .85, 0, .6), (r, .006), (r * 1.02, h * .5), (r * .8, h * .66), (r * .34, h * .78), (r * .32, h * .95), (r * .42, h * .96), (r * .4, h)], c(glass, 8), 18); g.lathe([(r * .3, h * .98), (r * .36, h * 1.1), (0, h * 1.12)], c(wax, 60), 12); g.lathe([(r * 1.03, h * .15), (r * 1.05, h * .16), (r * 1.05, h * .42), (r * 1.03, h * .43)], c('cbb98e', 95), 18, close=False)
    return f
R['lantern_oil'] = bottle('8a6a1c', '6a4a2a', .04, .17); R['fever_draught'] = bottle('4a2a4a', '7a1c1c')
@item('knife')
def _(g): g.push((0, .012, 0), rotm('X', pi / 2)); g.box((-.055, 0, 0), (.1, .024, .018), 'planks_dark', bevel=.005); g.box((.0, 0, 0), (.01, .04, .02), c('7a6030', 40, True), bevel=.003); m = c('9a9c9e', 28, True); g.add([(0, -.014, .002), (.12, -.012, .0015), (.165, .012, 0), (0, .014, .002), (0, -.014, -.002), (.12, -.012, -.0015), (.165, .012, 0), (0, .014, -.002)], [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (3, 2, 6, 7)], [[(0, 0)] * 4] * 4, m, False); g.pop()
@item('hatchet')
def _(g): g.push((0, .018, 0), rotm('X', pi / 2)); g.tube([(-.2, -.02, 0), (0, .0, 0), (.17, .0, 0)], [.014, .012, .013], 'planks', 8, uvs=2); m = c('5c5e60', 40, True); g.add([(.12, .02, .014), (.18, .02, .014), (.2, -.11, 0), (.1, -.12, 0), (.12, .02, -.014), (.18, .02, -.014)], [(0, 3, 2, 1), (4, 5, 2, 3), (0, 1, 5, 4), (1, 2, 5), (0, 4, 3)], [[(0, 0)] * 4] * 3 + [[(0, 0)] * 3] * 2, m, False); g.box((.15, .025, 0), (.06, .03, .03), m, bevel=.004); g.pop()
@item('blanket')
def _(g):
    for i in range(4): g.box((0, .02 + i * .034, 0), (.34 - .006 * i, .032, .25), 'cloth_red' if i % 2 else 'cloth_tunic', bevel=.013, uvs=2)
R['bandage'] = lambda g: [(g.push((x, .022 if y == 0 else .06, z), rotm('Y', a) @ rotm('Z', pi / 2)), g.lathe([(.008, -.03, .6), (.022, -.03), (.0225, 0), (.022, .03), (.008, .03, .6)], c('d2c8b0', 95), 16, jitter=.05), g.pop()) for x, y, z, a in ((-.024, 0, 0, .1), (.024, 0, .004, 0), (0, 1, 0, .25))]

# ---- timber, metal, cloth, leather
STEEL = c('9a9c9e', 28, True)
@item('log')
def _(g): g.push((0, .1, 0), rotm('Z', pi / 2)); g.lathe([(.098, -.36), (.1, -.1), (.094, .2), (.096, .36)], c('4a3a2a', 95), 14, jitter=.18); [g.lathe([(.085, y), (.0, y + .001 * s)], c('b98d5a', 85), 14, close=False) if s > 0 else g.lathe([(0, y - .001), (.085, y)], c('b98d5a', 85), 14, close=False) for y, s in ((.361, 1), (-.361, -1))]; g.pop(); g.tube([(.1, .17, .02), (.13, .25, .05)], [.025, .018], c('4a3a2a', 95), 7)
@item('plank')
def _(g): [g.box((random.uniform(-.02, .02), .014 + .029 * (i // 2), -.055 + .11 * (i % 2) + random.uniform(-.006, .006)), (.62, .025, .1), 'planks', rotm('Y', random.uniform(-.03, .03)), 1.2, .002, random.uniform(.9, 1.15)) for i in range(6)]
def ingot(m, n=3):
    def f(g):
        for i in range(n): g.push(((i % 2) * .075 - .037 if i < 2 else 0, 0 if i < 2 else .036, 0), rotm('Y', .06 * i if i < 2 else 1.4)); g.box((0, .018, 0), (.065, .036, .17), m, None, 1, .005, taper=(.78, .9)); g.pop()
    return f
R['iron_ingot'] = ingot(c('6a6c70', 42, True)); R['copper_ingot'] = ingot(c('b0623a', 32, True)); R['silver_ingot'] = ingot(c('c4c8cc', 22, True))
@item('nails')
def _(g):
    g.box((0, .006, 0), (.16, .01, .11), WOOD); [g.box((x, .03, z), sz, WOOD) for x, z, sz in ((-.078, 0, (.01, .055, .11)), (.078, 0, (.01, .055, .11)), (0, .052, (.16, .055, .01)), (0, -.052, (.16, .055, .01)))]
    for i in range(46): a = random.uniform(0, 6.3); p = P(random.uniform(-.055, .055), random.uniform(.02, .055), random.uniform(-.034, .034)); d = P(math.cos(a), random.uniform(-.25, .3), math.sin(a)) * .028; g.beam(p - d, p + d, .0045, c('5a5c60', 45, True)); g.box(p + d, (.009, .004, .009), c('5a5c60', 45, True))
@item('horseshoe')
def _(g):
    for k in range(3): g.push((.012 * k, .008 + .015 * k, -.01 * k), rotm('Y', .5 * k)); g.tube([(math.cos(a) * .062 * (1 if abs(a - pi / 2) > .9 else 1), 0, math.sin(a) * .075 - .01) for a in [-.75 + (pi + 1.5) * i / 16 for i in range(17)]], .0135, c('606266', 45, True), 6, flat=.55); g.pop()
@item('copper_pot')
def _(g): m = c('b0623a', 28, True); g.lathe([(.08, 0, .7), (.115, .012), (.135, .07), (.13, .13), (.138, .15), (.14, .156), (.13, .156), (.12, .13, .7), (.122, .06, .5), (0, .02, .4)], m, 26, jitter=.02); [g.tube([(s * .13, .125, -.03), (s * .175, .13, -.02), (s * .175, .13, .02), (s * .13, .125, .03)], .007, c('7a6030', 40, True), 7) for s in (-1, 1)]
@item('candlestick')
def _(g):
    m = c('c4c8cc', 18, True); g.lathe([(.07, 0), (.072, .008), (.05, .018), (.02, .03), (.014, .05), (.026, .07), (.014, .09), (.012, .16), (.022, .175), (.013, .19), (.035, .21), (.036, .218), (.016, .22)], m, 22)
    for s in (-1, 1): g.tube([(0, .13, 0), (s * .045, .115, 0), (s * .08, .14, 0), (s * .08, .185, 0)], .006, m, 7); g.lathe([(.012, .183), (.026, .195), (.026, .2), (0, .2)], m, 14, (s * .08, 0, 0)); g.lathe([(.01, .2), (.01, .28), (0, .283)], c('d8cba6', 45), 10, (s * .08, 0, 0))
    g.lathe([(.011, .22), (.011, .31), (0, .313)], c('d8cba6', 45), 10)
def blade(L, w, m=STEEL): 
    def f(g, x0=0.0, y=0.0): g.add([(x0, y, -w), (x0 + L * .86, y, -w * .8), (x0 + L, y, 0), (x0 + L * .86, y, w * .8), (x0, y, w), (x0, y + .006, 0), (x0 + L * .9, y + .005, 0), (x0, y - .006, 0), (x0 + L * .9, y - .005, 0)], [(0, 5, 6, 1), (1, 6, 2), (5, 4, 3, 6), (6, 3, 2), (1, 8, 7, 0), (2, 8, 1), (8, 3, 4, 7), (2, 3, 8)], [[(0, 0)] * n for n in (4, 3, 4, 3, 4, 3, 4, 3)], m, False)
    return f
@item('short_sword')
def _(g): blade(.48, .024)(g, 0, .016); g.box((-.004, .016, 0), (.022, .022, .15), c('5a5040', 45, True), bevel=.004); g.push((0, .016, 0), rotm('Z', pi / 2)); g.lathe([(.013, .012), (.015, .06), (.012, .11)], 'leather', 10, uvs=3); g.lathe([(.01, .11), (.022, .122), (.022, .134), (0, .142)], c('5a5040', 45, True), 12); g.pop()
@item('fang_blade')
def _(g):
    blade(.4, .022, c('4c4e54', 35, True))(g, 0, .02); g.push((0, .02, 0), rotm('Z', pi / 2)); g.lathe([(.013, 0), (.016, .05), (.012, .11), (.02, .125), (0, .135)], c('2a1c14', 70), 10); g.pop(); g.box((0, .02, 0), (.02, .024, .08), c('4c4e54', 35, True), bevel=.004)
    for i in range(7): s = 1 if i % 2 else -1; x = .04 + i * .046; g.tube([(x, .02, s * .016), (x + .012, .02, s * .036), (x + .034, .022, s * .05)], [.009, .006, .001], c('d8ccb0', 45), 6)
@item('wooden_bowl')
def _(g):
    for i in range(3): g.push((0, i * .026, 0), rotm('Y', i)); g.lathe([(.035, 0, .7), (.045, .004), (.082, .035), (.096, .062), (.09, .063), (.076, .036, .75), (.04, .01, .6), (0, .008, .55)], 'planks', 22, uvs=2); g.pop()
@item('oak_stool')
def _(g): g.lathe([(.15, .33), (.165, .338), (.165, .362), (.155, .37), (0, .37)], 'planks', 22, uvs=1.5); [g.tube([(math.cos(a) * .165, 0, math.sin(a) * .165), (math.cos(a) * .1, .34, math.sin(a) * .1)], [.016, .021], 'planks_dark', 8) for a in (.4, 2.5, 4.6)]; [g.beam((math.cos(a) * .14, .13, math.sin(a) * .14), (math.cos(a + 2.1) * .14, .13, math.sin(a + 2.1) * .14), .016, 'planks_dark') for a in (.4, 2.5, 4.6)]
def casket(w, m, trim, glow=None):
    def f(g):
        g.box((0, .085, 0), (w, .15, w * .62), m, None, 1.4, .006); g.push((0, .165, 0)); [g.box((0, .012 + .02 * i, 0), (w * (1.02 - .03 * i), .022, w * (.64 - .13 * i)), m, None, 1.4, .006) for i in range(3)]; g.pop()
        for x in (-w * .36, w * .36): g.box((x, .095, 0), (.022, .185, w * .645), trim); g.box((x, .205, 0), (.022, .02, w * .42), trim)
        g.box((0, .15, w * .32), (.04, .05, .012), trim, bevel=.004); g.box((0, .01, 0), (w * 1.03, .02, w * .65), 'planks_dark')
        if glow: [g.tube([(-w * .3 + i * w * .2, .03, w * .313), (-w * .27 + i * w * .2, .08, w * .314), (-w * .32 + i * w * .2, .14, w * .313)], .003, glow, 5) for i in range(4)]
    return f
R['keepsake_chest'] = casket(.34, 'planks', 'iron'); R['heartwood_casket'] = casket(.3, c('5a2c1a', 45), c('7a6030', 35, True), 'glow_moss')
@item('reed_basket')
def _(g):
    m = c('a08a52', 90)
    for i in range(9): r = .085 + .035 * math.sin(i / 8 * 1.7); g.tube([(math.cos(a) * (r + .004 * (-1) ** (k + i)), .01 + i * .017, math.sin(a) * (r + .004 * (-1) ** (k + i))) for k, a in enumerate([2 * pi * j / 20 for j in range(21)])], .0095, m, 5, shade=random.uniform(.8, 1.1), cap=False)
    g.lathe([(0, .004), (.085, .006)], m, 18, close=False); g.tube([(math.cos(pi * i / 12) * .118, .15 + math.sin(pi * i / 12) * .13, 0) for i in range(13)], .009, m, 6)
def folded(m, n=4, w=.3, d=.22, h=.024, trim=None):
    def f(g):
        for i in range(n): g.box((random.uniform(-.004, .004), h * (i + .5), 0), (w - .006 * i, h * .95, d - .004 * i), m, rotm('Y', random.uniform(-.03, .03)), 2, h * .4, random.uniform(.88, 1.08))
        if trim: g.box((0, h * n * .5, 0), (.02, h * n + .006, d + .006), trim)
    return f
LINEN = c('c8bfa8', 95)
@item('linen')
def _(g): g.push((0, .055, 0), rotm('Z', pi / 2)); g.lathe([(.012, -.2, .5), (.052, -.2), (.054, 0), (.052, .2), (.012, .2, .5)], LINEN, 22, jitter=.04); g.pop(); g.box((0, .006, .07), (.39, .006, .1), LINEN)
@item('linen_tunic')
def _(g): folded(LINEN, 3, .28, .24, .022)(g); g.box((0, .07, -.05), (.11, .012, .06), LINEN, None, 1, .005, .75); g.tube([(-.02, .07, .0), (0, .071, .05), (.015, .07, .09)], .0025, TWINE, 4)
@item('silk_shawl')
def _(g): folded(c('a9a7b4', 38), 5, .27, .20, .010)(g); [g.tube([(-.12 + i * .02, .052, .10), (-.12 + i * .02, .030, .118), (-.119 + i * .02, .004, .128)], .0016, c('c9c7d2', 45), 3) for i in range(13)]
@item('fur_cloak')
def _(g): folded('cloth_cloak', 4, .34, .27, .028)(g); [g.blob((-.15 + i * .037, .118, .1 + .008 * (i % 2)), (.03, .024, .036), c('6c6760', 98), 2, .5, 4, i) for i in range(9)]; g.lathe([(.014, 0), (.018, .004), (0, .007)], BRASSY, 12, (0, .135, .06))
@item('hoar_cloak')
def _(g): folded(c('a4aab0', 98), 4, .34, .28, .03)(g); [g.blob((-.15 + (i % 9) * .037, .125 + .012 * (i // 9), .1 - .06 * (i // 9)), (.031, .022, .036), c('d4dade', 98), 2, .55, 4, i) for i in range(18)]; g.blob((0, .152, .08), .013, 'glow_frost', 1)
@item('leather')
def _(g): g.push((0, .06, 0), rotm('Z', pi / 2)); g.lathe([(.03, -.19, .5), (.055, -.19), (.058, 0), (.055, .19), (.03, .19, .5)], 'leather', 18, jitter=.1, uvs=2); g.pop(); [(g.push((x, .06, 0), rotm('Z', pi / 2)), g.lathe([(.058, -.006), (.061, 0), (.058, .006)], TWINE, 16, close=False), g.pop()) for x in (-.1, .1)]; g.box((0, .006, .07), (.36, .007, .09), 'leather', None, 2)
@item('leather_boots')
def _(g):
    for s in (-1, 1): g.push((s * .06, 0, 0), rotm('Y', -s * .12)); g.box((0, .008, .03), (.075, .016, .22), c('2a1c12', 80), bevel=.006); g.blob((0, .042, .085), (.038, .034, .06), 'leather', 2, .05, flat_bottom=.014); g.lathe([(.037, .016), (.04, .05), (.036, .1), (.043, .2), (.046, .25), (.041, .25), (.036, .2, .5)], 'leather', 16, (0, 0, -.025), (.92, 1.12), 2, close=False); g.lathe([(.047, .2), (.05, .21), (.05, .25), (.044, .256)], c('4a3018', 75), 16, (0, 0, -.025), (.92, 1.12), close=False); g.pop()
@item('leather_coat')
def _(g): folded('leather', 4, .34, .27, .027)(g); g.box((0, .118, -.04), (.17, .022, .1), 'leather', None, 2, .008); [g.lathe([(.008, 0), (.009, .004), (0, .006)], BRASSY, 8, (0, .11, .0 + i * .035)) for i in range(4)]; g.box((0, .112, .09), (.35, .008, .03), c('2a1c12', 70))
@item('chitin_mail')
def _(g):
    folded('leather', 2, .34, .3, .025)(g)
    for r in range(4):
        for i in range(5): g.blob((-.13 + i * .065 + (r % 2) * .02, .055 + .014 * r, .11 - r * .065), (.042, .018, .045), c('3c4a44' if (i + r) % 3 else '4c3c44', 22), 2, .06, 2, i + r * 5)
# ---- distilled and brewed
@item('cider')
def _(g): g.lathe([(.05, 0, .7), (.066, .012), (.07, .07), (.055, .125), (.024, .155), (.022, .18), (.028, .184), (.026, .19)], c('7a5a3c', 40), 22, jitter=.02); g.lathe([(.02, .186), (.022, .205), (0, .207)], c('a88a5c', 90), 10); g.tube([(.05, .13, 0), (.085, .14, 0), (.09, .1, 0), (.068, .07, 0)], .008, c('7a5a3c', 40), 7)
def vial(liquid, wax, shape='round', glow=None, label=True):
    """Glass with a visible filling. The liquid is modelled as the lower part of the bottle."""
    def f(g):
        prof = {'round': [(.02, 0), (.034, .006), (.05, .035), (.046, .068), (.026, .09)], 'tall': [(.024, 0), (.028, .005), (.03, .06), (.028, .1), (.016, .115)], 'square': [(.03, 0), (.036, .004), (.038, .05), (.036, .075), (.016, .09)], 'drop': [(.012, 0), (.026, .008), (.034, .03), (.022, .06), (.011, .08)]}[shape]; top = prof[-1]; k = len(prof) - 1; n = 4 if shape == 'square' else 20
        lm = glow or c(liquid, 6); g.push((0, 0, 0), rotm('Y', pi / 4 if n == 4 else 0)); g.lathe([(prof[0][0] * .8, 0, .55), *[(r, y, .75 + .3 * i / k) for i, (r, y) in enumerate(prof[:-1])]], lm, n, smooth=n > 4); g.lathe([prof[-2], top, (.011, top[1] + .008), (.011, top[1] + .03), (.0155, top[1] + .032), (.0155, top[1] + .038)], c('8a9a94', 10), n, smooth=n > 4, close=False); g.pop()
        g.lathe([(.0105, top[1] + .036), (.0125, top[1] + .056), (0, top[1] + .058)], c(wax, 55), 10)
        if label: y = prof[2][1]; r = max(p[0] for p in prof) * 1.02; g.lathe([(r * 1.0, y - .012), (r * 1.01, y + .012)], c('cbb98e', 95), 20, close=False) if n > 4 else g.box((0, y, r * .72), (.034, .03, .002), c('cbb98e', 95))
        g.tube([(.0125, top[1] + .034, 0), (.02, top[1] + .02, .012), (.018, top[1] + .002, .018)], .0012, TWINE, 4)
    return f
R['spirit'] = vial('b8c4c0', '5a4a34', 'tall'); R['healing_potion'] = vial('8a1420', '5a1a14'); R['stamina_potion'] = vial('5f8a2a', '3a4a1c', 'tall'); R['antidote'] = vial('c4b45a', '2a3a2a', 'square'); R['stoneskin_draught'] = vial('5c5e62', '2a2a2c', 'square'); R['ember_draught'] = vial('', '6a1a0c', 'round', 'glow_ember'); R['sleeping_draught'] = vial('3a2a5a', '1c1830', 'drop'); R['night_drops'] = vial('', '14202c', 'drop', 'glow_blue', False)
R['grave_perfume'] = vial('5a1430', '7a6030', 'drop', None, False); R['frost_ink'] = vial('', '1c2a3a', 'square', 'glow_frost'); R['moon_elixir'] = vial('', '8a8c94', 'round', 'glow_pale', False); R['murky_mixture'] = vial('3c3a22', '3a3024', 'tall')
@item('formula_page')
def _(g):
    R['recipe_page'](g); [g.tube([(.012 + math.cos(a) * .014, .0165, .03 + math.sin(a) * .014) for a in [2 * pi * i / 12 for i in range(13)]], .0012, c('5a1410', 90), 4, cap=False)]; g.beam((.012, .0165, .016), (.012, .0165, .044), .0016, c('5a1410', 90))

# ---- added in 0.7.0
def _ff(g):
    for k in range(3): g.push((-.03 + k * .035, .012 + .006 * k, .012 - k * .014), rotm('Y', .35 + k * .12), .34); fish(.3, .27, .17, c('c08a3c', 75), c('d8a858', 75), c('8a5a24', 70))(g); g.pop()
    garnish(g, .06, .04)
R['fried_fish'] = plate(_ff)
def _gv(g):
    for i in range(6): a = i * 1.05; g.push((math.cos(a) * .045, .008, math.sin(a) * .036), rotm('Y', a) @ rotm('Z', .3)); g.lathe([(0, 0), (.02, .001), (.021, .006), (0, .007)], c(('c86a24', 'c8b888', '7a9a44')[i % 3], 50), 12, jitter=.08); [g.box((q, .0075, 0), (.0025, .001, .034), c('2a1a10', 80)) for q in (-.008, .004)]; g.pop()
    [g.blob((.018 * math.cos(i * 2), .02, .016 * math.sin(i * 2)), (.013, .008, .011), c(('b8642a', '8aa04a', 'd8c890')[i % 3], 45), 2, .2, 3, i) for i in range(5)]; garnish(g, 0, .0)
R['grilled_vegetables'] = plate(_gv)
def _sk(g):
    for k in range(3):
        z = -.035 + k * .035; g.beam((-.105, .02, z), (.105, .02, z + .008), .004, 'planks')
        for i in range(6): x = -.07 + i * .027; g.blob((x, .02, z + .003), (.0135, .0125, .0135), c(('6a3420', '7a3e24', 'd8c090')[i % 3], 45), 2, .2, 2.5, i + k * 7, cuts=4)
R['meat_skewers'] = plate(_sk)
def _cb(g):
    bowl('b86a3a', ['d8a078', 'c0522a', 'e4c8a8'], c('3a4450', 40))(g)
    for i in range(3): a = i * 2.2; g.push((math.cos(a) * .04, .06, math.sin(a) * .035), rotm('Y', a)); g.blob((0, 0, 0), (.022, .011, .017), c('b8381c', 35), 2, .12, 2, i); [g.tube([(.015 * s, 0, .008), (.03 * s, .008, .018), (.026 * s, .002, .032)], [.0045, .003, .001], c('a8301a', 35), 5) for s in (-1, 1)]; g.pop()
R['crab_boil'] = _cb
def _cc(g):
    g.lathe([(.028, 0, .6), (.03, .005), (.012, .014), (.012, .04), (.045, .06), (.055, .09), (.05, .09), (.04, .064)], c('5a6a6c', 25), 20, close=False); g.blob((0, .092, 0), (.048, .022, .048), c('f0e4cc', 45), 3, .12, 2, 2)
    [g.blob((.026 * math.cos(i * 2.4) * (i % 3 + 1) / 3, .113 + .003 * (i % 2), .026 * math.sin(i * 2.4) * (i % 3 + 1) / 3), .0075, c('e09a24', 18), 2) for i in range(9)]
R['cloudberry_cream'] = _cc
R['grave_compote'] = jar('20081c', '4a2a3a', h=.85)
def _hf(g):
    g.lathe([(.1, 0, .6), (.12, .006), (.19, .02), (.195, .026), (.18, .025), (.11, .012)], c('5a5650', 45), 26, squash=(1, .72)); g.blob((-.02, .075, 0), (.115, .068, .078), c('6a2c14', 28), 3, .14, 1.6, 4, flat_bottom=.9); g.blob((-.03, .1, .005), (.09, .045, .06), c('a85a1c', 15), 3, .2, 2, 7)
    g.beam((.09, .08, 0), (.18, .1, 0), .018, c('d8ccb0', 60)); [g.blob((.182, .1, s * .012), .014, c('e0d4b8', 60), 2) for s in (-1, 1)]
    for i in range(12): a = i * 2 * pi / 12; g.blob((math.cos(a) * .15, .032, math.sin(a) * .105), .013, c(('8a1c20', 'b8a040', '4a6a30')[i % 3], 30), 2)
    for x, z in ((-.13, .06), (.1, .07), (-.08, -.08)): garnish(g, x, z)
R['haunch_feast'] = _hf
def _fc(g):
    g.lathe([(.035, 0, .6), (.04, .005), (.045, .03), (.05, .05), (.046, .05)], c('38485a', 20), 20, close=False); g.lathe([(.046, .044), (.03, .056), (0, .06)], c('d4e8ee', 12), 20, close=False)
    for i in range(4): g.push((.018 * math.cos(i * 2.1), .053, .018 * math.sin(i * 2.1)), rotm('Z', .4 * math.cos(i)) @ rotm('X', .4 * math.sin(i))); g.lathe([(.005, 0), (.006, .014), (0, .028 + .006 * (i % 2))], 'glow_frost', 6); g.pop()
    g.leaf((0, .056, .02), (.4, .5, 1), .03, .014, c('86b5a4', 55))
R['frost_custard'] = _fc
def _dh(g):
    for q, col in enumerate(('8a8450', '9a8a58', '7a7048')):
        for k in range(12): a = k * 2.4; g.leaf((-.06, .012 + q * .006, -.03 + q * .03), (1, .1 + .18 * math.cos(a), .2 * math.sin(a)), random.uniform(.09, .14), .016, c(col, 95), up=(0, 1, .4 * math.sin(a)), droop=.1, shade=random.uniform(.75, 1.05))
        g.push((-.05, .012 + q * .006, -.03 + q * .03), rotm('Z', pi / 2)); g.lathe([(.009, -.008), (.012, 0), (.009, .008)], TWINE, 9, close=False); g.pop()
R['dried_herbs'] = _dh
def _po(g):
    g.blob((0, .02, 0), (.055, .022, .04), c('d0c4a4', 95), 3, .15, 2, 3, flat_bottom=.7); g.blob((.01, .034, .004), (.026, .012, .022), c('5a6a34', 80), 3, .25, 3, 5)
    for r in (.2, 1.75): g.push((0, .02, 0), rotm('Y', r)); g.box((0, .008, 0), (.112, .03, .009), c('a8946a', 95), None, 1, .003); g.pop()
    g.leaf((.015, .044, 0), (1, .1, .5), .03, .014, c('4f7a34'))
R['poultice'] = _po
def cord(g, r=.05, z=0): g.tube([(math.cos(a / 24 * 2 * pi) * r, .003, z + math.sin(a / 24 * 2 * pi) * r * .8) for a in range(25)], .0018, c('4a3626', 90), 5)
def _bc(g): cord(g, .05, -.03); g.push((0, .01, .035)); g.blob((0, 0, 0), (.017, .009, .026), c('d8ccac', 60), 3, .12, 2, 2); [g.box((0, .008, -.012 + i * .012), (.022, .003, .0025), c('3a2a1c', 90)) for i in range(3)]; g.lathe([(.004, -.004), (.006, 0), (.004, .004)], BRASSY, 8, (0, .002, -.028)); g.pop()
R['bone_charm'] = _bc
def _cn(g):
    cord(g, .065, -.02)
    for i in range(3): a = -.55 + i * .55; g.push((math.sin(a) * .066, .008, -.02 + math.cos(a) * .055), rotm('Y', a), .5); horn(.12, .014, 1.6, '2c2620')(g); g.pop(); g.blob((math.sin(a) * .06, .006, -.02 + math.cos(a) * .05), .006, BRASSY, 1)
R['claw_necklace'] = _cn
def _qu(g):
    for k in range(3):
        g.push((-.01 + k * .012, .004 + k * .003, -.02 + k * .02), rotm('Y', .15 - k * .18)); g.tube([(-.11, 0, 0), (0, .006, 0), (.1, .004, 0)], [.0018, .0022, .0006], c('d8d0bc', 45), 5)
        for i in range(16): x = -.03 + i * .008; [g.leaf((x, .005, 0), (1, .05, s * .9), .03 * (1 - i / 22), .008, c(('6e7076', '8a8c90', '5a5c64')[k], 85), droop=0) for s in (-1, 1)]
        g.pop()
R['quill'] = _qu
R['horn_cup'] = lambda g: (g.lathe([(.022, 0, .6), (.026, .006), (.03, .05), (.038, .1), (.034, .1), (.026, .05, .6)], c('9a7a4c', 25), 18, close=False), g.lathe([(.031, .096), (.0395, .098), (.0395, .104), (.033, .104)], BRASSY, 18, close=False), g.lathe([(.028, .02), (.0305, .022), (.0305, .03), (.029, .032)], c('3a2a1c', 70), 18, close=False))
def _sb(g):
    cord(g, .06); 
    for i in range(18): a = i / 18 * 2 * pi; g.blob((math.cos(a) * .06, .006, math.sin(a) * .048), (.008, .006, .008), c(('e4d8c4', 'c89a8a', 'd8c0a8', '9aa8a8')[i % 4], 25), 2)
R['shell_beads'] = _sb
def _qp(g):
    cord(g, .05, -.03); g.push((0, .01, .03), rotm('X', pi / 2)); g.lathe([(0, -.025), (.011, -.014), (.012, .008), (0, .024)], c('dcdce4', 6), 6); g.pop()
    for z in (-.012, .006): g.push((0, .01, .03 + z), rotm('X', pi / 2)); g.lathe([(.0115, -.002), (.014, 0), (.0115, .002)], BRASSY, 10, close=False); g.pop()
R['quartz_pendant'] = _qp
def _cj(g): g.lathe([(.045, 0, .6), (.05, .006), (.075, .06), (.072, .1), (.04, .145), (.036, .17), (.045, .185), (.038, .183), (.03, .165, .5)], CLAY, 20, jitter=.05, close=False); g.tube([(.04, .16, 0), (.085, .15, 0), (.09, .11, 0), (.072, .085, 0)], .008, CLAY, 7); g.lathe([(.0735, .078), (.076, .08), (.0755, .086), (.074, .088)], c('4a3020', 80), 20, close=False)
R['clay_jug'] = _cj
def _ss(g): g.push((0, .06, 0), rotm('X', -1.25), .9); shellp('7a3a26', 'c08a5a', 1.6, 14, False)(g); g.pop(); g.lathe([(.05, .0), (.045, .02), (0, .03)], IRON, 14, (0, .1, .06))
R['shell_shield'] = _ss
def _bm(g):
    for k in range(3): g.blob((0, .035 + k * .055, 0), (.24 - k * .02, .04, .17 - k * .012), c(('3a2a1e', '46331f', '3e2d1c')[k], 95), 3, .2, 5, k + 2, flat_bottom=.7)
    for i in range(130): a = i * 2.4; r = math.sqrt(i / 130); g.leaf((math.cos(a) * r * .2, .18 - r * .04, math.sin(a) * r * .14), (math.cos(a) * .6, .35, math.sin(a) * .6), .05, .012, c('4e3a26', 95), droop=.5, shade=random.uniform(.7, 1.2))
    g.lathe([(.022, 0), (.026, .008), (0, .014)], BRASSY, 12, (.06, .185, .1))
R['bear_mantle'] = _bm
def _el(g):
    g.lathe([(.06, 0), (.065, .01), (.05, .025), (.03, .03)], c('8a5a34', 35, True), 16); g.blob((0, .095, 0), .042, c('c8c0a4', 10), 3, .03); g.push((0, .1, .03), rotm('X', 1.4)); g.lathe([(.022, 0), (.018, .008), (0, .012)], 'glow_blue', 14); g.pop()
    for i in range(6): a = i * pi / 3 + .52; g.tube([(math.cos(a) * .045, .025, math.sin(a) * .045), (math.cos(a) * .062, .09, math.sin(a) * .062), (math.cos(a) * .035, .16, math.sin(a) * .035)], .0035, c('8a5a34', 35, True), 5)
    g.lathe([(.05, .155), (.052, .162), (.02, .185), (0, .19)], c('8a5a34', 35, True), 16, close=False); g.tube([(math.cos(a / 12 * 2 * pi) * .024, .212 + math.sin(a / 12 * 2 * pi) * .024, 0) for a in range(13)], .003, IRON, 5)
R['eye_lantern'] = _el
SILVER = c('b8bcc4', 25, True)
def _sa(g): cord(g, .07, -.04); g.push((0, .012, .045), rotm('X', .12)); g.lathe([(.035, 0), (.04, .004), (.032, .012), (0, .016)], c('3a5a4a', 15), 8, squash=(1, 1.25)); g.lathe([(.038, .0), (.045, .003), (.04, .009), (.036, .008)], SILVER, 24, squash=(1, 1.25), close=False); [g.blob((math.cos(i * pi / 2) * .042, .006, math.sin(i * pi / 2) * .052), .006, SILVER, 1) for i in range(4)]; g.blob((0, .016, 0), (.006, .004, .008), 'glow_blue', 2); g.pop()
R['scale_amulet'] = _sa
def _hs(g):
    g.lathe([(.05, 0), (.055, .008), (.03, .02), (.025, .03)], SILVER, 18); g.blob((0, .085, 0), (.055, .06, .05), c('6a2a2c', 20), 3, .2, 1.8, 5, cuts=9)
    for i in range(5): a = i * 2 * pi / 5; g.tube([(math.cos(a) * .028, .028, math.sin(a) * .028), (math.cos(a) * .062, .08, math.sin(a) * .058), (math.cos(a) * .02, .145, math.sin(a) * .02)], .004, SILVER, 6)
    g.blob((0, .09, .044), (.014, .02, .01), 'glow_ember', 2)
R['heartstone'] = _hs
# ---- from giants
TINE = c('b8a27c', 45); PALE = c('e6e2d4', 30)
def tine(col, glow=None, s=1.0):
    def f(g):
        g.push(scale=s); g.tube([(-.3, .045, 0), (-.15, .06, .01), (0, .065, .05), (.15, .06, .12), (.27, .05, .23), (.32, .045, .34)], [.045, .04, .034, .026, .016, .002], col, 12); g.blob((-.3, .045, 0), (.03, .05, .05), c('6a5638', 85), 2, .25)
        g.tube([(-.05, .064, .035), (.02, .075, -.06), (.05, .07, -.16)], [.026, .017, .002], col, 9); g.tube([(.14, .06, .11), (.24, .075, .06), (.33, .07, .05)], [.02, .012, .0015], col, 8)
        if glow: [g.tube([(-.24 + i * .1, .095 - i * .004, .0 + i * i * .009), (-.18 + i * .1, .095 - i * .006, .012 + i * i * .012)], .004, glow, 5) for i in range(5)]
        else: [g.blob((-.2 + i * .045, .1 - i * .002, .01 + i * i * .0016), (.02, .008, .014), c(('4a5a28', '5a6a34')[i % 2], 100), 2, .4, 6, i) for i in range(6)]
        g.pop()
    return f
R['shed_tine'] = tine(TINE, None, 1.25); R['pale_tine'] = tine(PALE, 'glow_pale', 1.1)
@item('elder_moss')
def _(g):
    for i in range(5): a = i * 1.3; g.blob((math.cos(a) * .05, .025, math.sin(a) * .04), (.06, .034, .05), c(('3e5226', '4e6430', '5a7038')[i % 3], 100), 3, .5, 6, i, flat_bottom=.9)
    for i in range(110): a = i * 2.4; q = .085 * math.sqrt(i / 110); g.leaf((math.cos(a) * q, .045 - q * .2, math.sin(a) * q * .8), (math.cos(a) * .5, 1, math.sin(a) * .5), random.uniform(.02, .045), .006, c(('6c8440', '4e6430')[i % 2], 95), droop=.35, segs=2, shade=random.uniform(.7, 1.1))
    for i in range(7): a = i * .9; g.blob((math.cos(a) * .05, .075, math.sin(a) * .035), .005, 'glow_moss', 1)
@item('strider_spine')
def _(g):
    for a, y in ((.12, .025), (-.25, .06)): g.push((0, y, 0), rotm('Y', a)); g.tube([(-.36, 0, 0), (-.1, .012, 0), (.18, .008, 0), (.4, 0, 0)], [.022, .019, .012, .001], c('8a9a8c', 35), 9); [g.lathe([(.021 - i * .0025, -.003), (.024 - i * .0025, 0), (.021 - i * .0025, .003)], c('4a5a52', 50), 9, (0, 0, 0)) if False else g.blob((-.3 + i * .11, .004, 0), (.006, .023 - i * .003, .023 - i * .003), c('4a5a52', 50), 1) for i in range(5)]; g.pop()
@item('crag_plate')
def _(g):
    g.blob((0, .05, 0), (.27, .06, .21), c('5c5a54', 95), 3, .3, 2.2, 4, flat_bottom=.9, cuts=12); g.blob((.02, .085, .01), (.18, .04, .13), c('6c6a62', 95), 3, .35, 3, 9, cuts=9)
    for i in range(9): a = i * 2.2; g.blob((math.cos(a) * .15, .09, math.sin(a) * .1), (.045, .012, .035), c(('4c5a2a', '66703a')[i % 2], 100), 2, .5, 7, i)
R['rime_pelt'] = pelt('d6dde2', '8fa0ac', 1.7)
@item('rime_sabre')
def _(g): g.tube([(-.24, .035, -.07), (-.12, .04, .0), (.02, .042, .035), (.16, .036, .02), (.27, .024, -.045), (.3, .02, -.075)], [.034, .036, .031, .022, .009, .001], c('dfe4dc', 18), 14, flat=.7); g.blob((-.24, .035, -.07), (.02, .036, .034), c('9a7a5a', 60), 2, .3); g.tube([(.15, .05, .022), (.22, .042, -.008), (.275, .03, -.05)], [.004, .005, .001], 'glow_frost', 5)
R['giant_haunch'] = lambda g: (g.blob((0, .11, 0), (.23, .105, .16), c('7a241c', 35), 3, .18, 1.6, 6, flat_bottom=.9), g.blob((0, .185, 0), (.19, .035, .13), c('d8c0a0', 40), 3, .25, 2.4, 3), g.beam((.12, .11, 0), (.31, .12, 0), .05, c('d8ccb0', 60)), g.blob((.31, .12, 0), (.03, .045, .045), c('e0d4b8', 60), 2, .2), [g.tube([(-.2, .06 + i * .032, .12 - i * .012), (0, .07 + i * .036, .158 - i * .016), (.17, .06 + i * .032, .11 - i * .01)], .004, c('d8b8a0', 45), 4) for i in range(3)])
@item('wyrm_scale')
def _(g):
    g.lathe([(.15, 0, .4), (.155, .008, .6), (.12, .035), (.06, .055), (0, .06)], c('1c1a1a', 22), 7, squash=(1, 1.3), jitter=.1)
    for i in range(7): a = i * .9; g.tube([(math.cos(a) * .135, .024, math.sin(a) * .17), (math.cos(a + .1) * .08, .052, math.sin(a + .1) * .1)], .0035, 'glow_ember', 4)
@item('wyrm_ember')
def _(g):
    g.blob((0, .07, 0), (.075, .07, .065), c('1a1412', 90), 3, .35, 2, 5, flat_bottom=.9, cuts=12); g.blob((0, .072, 0), (.071, .066, .061), 'glow_ember', 3, .3, 3.1, 8, cuts=7)
def quill_(g, a, y, L): g.push((0, y, 0), rotm('Y', a)); g.tube([(-L, 0, 0), (0, .004, 0), (L, 0, 0)], [.011, .008, .0008], c('4a3a26', 45), 7); [g.tube([(-L + .03 + i * L * .24, .003, 0), (-L + .015 + i * L * .24, .004, s * .018)], [.004, .0006], c('b89a5a', 45), 4) for i in range(7) for s in (-1, 1)]; g.pop()
R['thorn_quill'] = lambda g: [quill_(g, a, .012 + i * .012, .15) for i, a in enumerate((.1, -.35, .5))]
@item('tine_candelabrum')
def _(g):
    g.lathe([(.13, 0), (.135, .012), (.06, .03), (.03, .05), (.028, .08)], IRON, 20, close=False); g.tube([(0, .06, 0), (.01, .16, 0), (-.01, .27, 0), (0, .37, 0)], [.03, .027, .02, .012], TINE, 11); tips = [(0, .37, 0)]
    for i in range(4): s = 1 if i % 2 else -1; h = .15 + i * .04; w = .2 - i * .025; e = (s * w, h + .15, (i - 1.5) * .02); g.tube([(0, h, 0), (s * w * .6, h + .02, e[2] * .5), (s * w * .95, h + .07, e[2]), e], [.02, .016, .012, .009], TINE, 9); tips.append(e)
    for x, y, z in tips: g.lathe([(.012, -.006), (.03, .004), (.03, .01), (0, .01)], IRON, 12, (x, y, z)); g.lathe([(.013, .01), (.013, .085), (0, .09)], c('d8cba6', 45), 9, (x, y, z)); g.blob((x, y + .104, z), (.006, .014, .006), 'glow_ember', 1)
@item('spine_needles')
def _(g): g.box((0, .012, 0), (.13, .02, .085), c('5a3a28', 80), bevel=.007); [g.tube([(-.05, .026, -.03 + i * .012), (.058, .026, -.03 + i * .012)], [.0024, .0004], c('c4d0c4', 25), 5) for i in range(6)]
@item('crag_buckler')
def _(g):
    g.push((0, .2, 0), rotm('X', 1.3)); g.blob((0, 0, 0), (.21, .05, .21), c('5c5a54', 95), 3, .25, 2.4, 7, cuts=14); g.lathe([(.205, -.015), (.225, -.012), (.225, .016), (.205, .02)], IRON, 26, close=False); [g.beam((math.cos(a) * .215, .035, math.sin(a) * .215), (0, .062, 0), .026, IRON) for a in (.5, .5 + 2 * pi / 3, .5 + 4 * pi / 3)]; g.lathe([(.05, .05), (.045, .075), (0, .095)], IRON, 16); g.pop(); g.lathe([(.07, 0), (.06, .02), (0, .03)], IRON, 14, (0, 0, .05))
def _rm(g):
    for k in range(3): g.blob((0, .035 + k * .055, 0), (.25 - k * .02, .04, .18 - k * .012), c(('b8c4cc', 'd0d8de', 'c4ced6')[k], 95), 3, .2, 5, k + 2, flat_bottom=.7)
    for i in range(170): a = i * 2.4; r = math.sqrt(i / 170); g.leaf((math.cos(a) * r * .21, .18 - r * .04, math.sin(a) * r * .15), (math.cos(a) * .6, .35, math.sin(a) * .6), .06, .012, c(('e4eaee', 'a8b8c4')[i % 3 == 0], 95), droop=.5, shade=random.uniform(.8, 1.1))
    g.lathe([(.024, 0), (.028, .008), (0, .016)], c('b8bcc4', 25, True), 12, (.06, .185, .11)); g.blob((.06, .203, .11), .01, 'glow_frost', 2)
R['rime_mantle'] = _rm
@item('rime_blade')
def _(g):
    g.tube([(0, .02, 0), (.14, .022, .012), (.3, .022, .02), (.44, .021, .008), (.55, .02, -.035)], [.03, .031, .026, .017, .001], c('dfe6e2', 14), 12, flat=.35); g.tube([(.04, .034, .003), (.3, .033, .022), (.5, .026, -.012)], [.003, .004, .001], 'glow_frost', 5)
    g.box((-.006, .02, 0), (.024, .028, .13), c('b8bcc4', 25, True), bevel=.006); g.push((0, .02, 0), rotm('Z', pi / 2)); g.lathe([(.014, .008), (.016, .06), (.013, .115)], 'leather', 10, uvs=3); g.lathe([(.01, .115), (.022, .126), (.02, .14), (0, .15)], c('b8bcc4', 25, True), 12); g.pop()
@item('titan_roast')
def _(g):
    g.lathe([(.12, 0, .6), (.14, .006), (.22, .02), (.226, .027), (.21, .026), (.13, .012)], c('4a3a2a', 60), 26, squash=(1, .74)); g.blob((-.01, .085, 0), (.15, .075, .1), c('5a2210', 25), 3, .16, 1.6, 4, flat_bottom=.9); g.blob((-.02, .12, 0), (.115, .05, .075), c('9a4e18', 14), 3, .2, 2, 7)
    [g.box((.1 + i * .022, .07, .01), (.012, .1, .13), c(('b0603a', 'c07a50')[i % 2], 35), rotm('Z', -.35 - i * .12), bevel=.004) for i in range(3)]
    for i in range(12): a = i * 2 * pi / 12; g.blob((math.cos(a) * .18, .036, math.sin(a) * .13), (.02, .015, .015), c(('d07a2a', 'e0d0a0', '5a7a3a')[i % 3], 45), 2, .2, 3, i)
    for x, z in ((-.15, .07), (.12, .09), (-.1, -.1)): garnish(g, x, z)
@item('wyrm_lamp')
def _(g):
    m = c('8a5a34', 35, True); g.lathe([(.08, 0), (.085, .012), (.06, .03), (.04, .04)], m, 18); g.blob((0, .12, 0), (.05, .055, .05), 'glow_ember', 3, .25, 2.2, 5)
    for i in range(6): a = i * pi / 3; g.tube([(math.cos(a) * .055, .035, math.sin(a) * .055), (math.cos(a) * .082, .12, math.sin(a) * .082), (math.cos(a) * .045, .205, math.sin(a) * .045)], .0045, m, 6)
    g.lathe([(.06, .2), (.064, .21), (.025, .24), (.01, .255), (0, .257)], m, 18, close=False); g.tube([(math.cos(a / 14 * 2 * pi) * .035, .285 + math.sin(a / 14 * 2 * pi) * .035, 0) for a in range(15)], .004, IRON, 6)
@item('pale_circlet')
def _(g):
    n = 34; g.tube([(math.cos(i / n * 2 * pi) * .085, .03 + .008 * math.cos(i / n * 2 * pi), math.sin(i / n * 2 * pi) * .1) for i in range(n + 1)], .0065, PALE, 8)
    for i in range(9): a = -pi / 2 + (i - 4) * .3 + pi; h = .075 - abs(i - 4) * .011; g.tube([(math.cos(a + pi / 2) * .085, .032, math.sin(a + pi / 2) * .1), (math.cos(a + pi / 2) * .094, .03 + h * .6, math.sin(a + pi / 2) * .108), (math.cos(a + pi / 2) * .088, .03 + h, math.sin(a + pi / 2) * .102)], [.0055, .004, .0006], PALE, 6)
    g.blob((0, .05, .103), (.009, .013, .007), 'glow_pale', 2)
@item('thorn_comb')
def _(g): g.tube([(-.06, .012, 0), (0, .014, -.012), (.06, .012, 0)], [.008, .011, .008], c('b89a5a', 35), 9); [g.tube([(-.052 + i * .0115, .012, -.004), (-.05 + i * .011, .006, .075)], [.0045, .0008], c('4a3a26', 40), 6) for i in range(10)]
def main():
    import zlib
    for n, f in R.items():
        if ONLY and n not in ONLY: continue
        g = Kit(zlib.crc32(n.encode()) % 9999); f(g); export(f'{OUT}/{n}.glb', {n: (g, (0, 0, 0))})
main()
