"""Property decorations made of giants. blender -b --factory-startup --python-exit-code 1 -P tools/blender/giant_decor.py -- assets/models/town"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shop_kit import *
OUT = sys.argv[sys.argv.index('--') + 1]
def c(h, r=80, m=False): return f'c_{h}_{r}' + ('_m' if m else '')
T = c('b09a74', 50)
def gate(g):
    for s in (-1, 1):
        g.tube([(s * 2.0, -.4, 0), (s * 2.25, 1.0, .05), (s * 2.1, 2.3, .1), (s * 1.4, 3.3, .1), (s * .4, 3.95, .05), (s * -.5, 4.5, 0)], [.24, .22, .185, .14, .09, .012], T, 14)
        for h, L, u in ((1.3, .9, .5), (2.35, 1.0, .7), (3.2, .8, .85)): x = s * (2.24 if h < 2 else 2.05 if h < 3 else 1.5); g.tube([(x, h, .06), (x + s * L * .6, h + L * .25, .1), (x + s * L, h + L * u + .2, .1)], [.12, .08, .01], T, 10)
        for i in range(7): a = i * .9; g.blob((s * 2.05 + math.cos(a) * .5, .1, math.sin(a) * .5), (.3, .22, .26), c('5c5a54', 95), 3, .3, 2, i + (s + 1) * 5, cuts=7)
        for i in range(8): h = .4 + i * .3; g.blob((s * (2.28 - .02 * i) - s * .16, h, .15), (.07, .16, .1), c(('4c5a2a', '5e6a34')[i % 2], 100), 2, .5, 6, i)
        for h in (.62, .74, .86): g.lathe([(.25, h), (.27, h + .04), (.25, h + .08)], c('8a7550', 95), 14, (s * 2.13, 0, .02), close=False)
    g.lathe([(.16, -.14), (.19, 0), (.16, .14)], c('8a7550', 95), 14, (0, 4.2, .03), close=False)
    g.blob((0, 3.62, .1), (.42, .36, .08), c('5c5a54', 95), 3, .25, 2.2, 7, cuts=12); g.tube([(-.2, 4.12, .06), (-.24, 3.9, .1)], .02, 'iron', 6); g.tube([(.2, 4.12, .06), (.24, 3.9, .1)], .02, 'iron', 6)
def brazier(g):
    for i in range(3): a = i * 2 * pi / 3; g.beam((math.cos(a) * .42, 0, math.sin(a) * .42), (math.cos(a) * .24, .72, math.sin(a) * .24), .05, 'iron')
    g.lathe([(.0, .56), (.2, .6), (.34, .74), (.38, .86), (.35, .86), (.3, .76), (0, .68)], 'iron', 22, close=False)
    for r in range(3):
        for i in range(11 - r * 2): a = i * 2 * pi / (11 - r * 2) + r * .3; q = .33 - r * .1; g.push((math.cos(a) * q, .84 + r * .05, math.sin(a) * q), rotm('Y', -a) @ rotm('Z', -.9 + r * .25)); g.lathe([(.075, 0, .5), (.078, .006), (.04, .022), (0, .026)], c('1c1a1a', 24), 7, squash=(1.3, 1)); g.pop()
    g.blob((0, .84, 0), (.27, .1, .27), 'glow_ember', 3, .35, 4, 3)
for n, f in (('titan_gate', gate), ('wyrm_brazier', brazier)):
    g = Kit(5); f(g); export(f'{OUT}/{n}.glb', {n: (g, (0, 0, 0))})
