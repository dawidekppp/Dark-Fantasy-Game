"""Tools and apparatus that move while somebody works: quern, mortar, athanor, hammer, saw ... Godot coordinates, metres.
  blender -b --factory-startup --python-exit-code 1 -P tools/blender/works_tools.py -- assets/models/works [only names...]
"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shop_kit import *
A = sys.argv[sys.argv.index('--') + 1:]; OUT, ONLY = A[0], A[1:]
M = {}
def c(h, r=80, m=False): return f'c_{h}_{r}' + ('_m' if m else '')
STEEL = c('9a9c9e', 28, True); STONE = c('8a8780', 90); DARK = c('17130f', 95)
def model(f): M[f.__name__] = f; return f
@model
def quern():   # hand mill, the upper stone turns around its middle
    g = Kit(1); g.lathe([(.42, 0), (.4, .5), (.44, .52), (.44, .6), (.36, .61)], 'planks', 20, uvs=1.5); [g.lathe([(.412, y), (.42, y + .02), (.412, y + .04)], 'iron', 20, close=False) for y in (.1, .4)]; g.lathe([(.3, .6), (.31, .7), (0, .7)], STONE, 24, jitter=.02); g.lathe([(.43, .6), (.43, .66), (.4, .66), (.4, .61)], 'planks_dark', 20, close=False)
    [g.blob((math.cos(i * 2.4) * (.33 + .03 * (i % 3)), .615, math.sin(i * 2.4) * (.33 + .03 * (i % 3))), (.035, .014, .035), c('d8ccae', 95), 1, .4, 4, i) for i in range(26)]
    s = Kit(2); s.lathe([(.29, .705), (.3, .72), (.3, .8), (.28, .82), (.07, .815), (.05, .78, .4), (0, .78, .3)], STONE, 26, jitter=.02); s.tube([(.22, .8, 0), (.22, 1.02, 0)], .017, 'planks_dark', 8); s.lathe([(.0, 1.02), (.024, 1.03), (.024, 1.05), (0, 1.06)], 'planks_dark', 10, (.22, 0, 0)); return {'base': (g, (0, 0, 0)), 'stone': (s, (0, .7, 0))}
@model
def mortar(): g = Kit(3); g.lathe([(.06, 0, .7), (.075, .008), (.06, .03), (.085, .06), (.115, .12), (.12, .135), (.108, .137), (.09, .09, .8), (.05, .045, .6), (0, .035, .5)], STONE, 24, jitter=.03); g.tube([(.1, .128, -.02), (.135, .133, 0), (.1, .128, .02)], .012, STONE, 7); return {'mortar': (g, (0, 0, 0))}
@model
def pestle(): g = Kit(4); g.lathe([(0, 0), (.022, .006), (.029, .022), (.022, .05), (.014, .1), (.015, .17), (.02, .19), (0, .2)], STONE, 16); return {'pestle': (g, (0, 0, 0))}
@model
def athanor():   # small brick furnace, flask ring on top at .86, fire door towards +z
    g = Kit(5); n = 12
    for r in range(6):
        for i in range(n):
            a = (i + .5 * (r % 2)) * 2 * pi / n; R = .33 - .012 * r
            if r in (1, 2) and abs(math.sin((a - pi / 2) / 2)) < .2: continue
            g.push((math.cos(a) * R, .07 + r * .118, math.sin(a) * R), rotm('Y', -a + pi / 2)); g.box((0, 0, 0), (.168, .108, .12), c(random.choice(('7a4a38', '6e4434', '845442')), 92), None, 1, .008); g.pop()
    g.lathe([(.29, .0), (.29, .7)], DARK, 16, close=False); g.lathe([(.27, .12), (0, .121)], 'coal', 14, close=False); g.lathe([(.34, .72), (.345, .74), (.33, .78), (.2, .8), (.15, .82), (.15, .79), (.17, .72, .4)], c('6a4030', 90), 22); g.lathe([(.145, .83), (.155, .835), (.155, .85), (.145, .855)], 'iron', 20, close=False)
    [g.tube([(math.cos(a) * .15, .84, math.sin(a) * .15), (math.cos(a) * .2, .79, math.sin(a) * .2)], .009, 'iron', 6) for a in (.5, 2.6, 4.7)]
    for i in range(14): a = i * 2.4; q = .05 * math.sqrt(i); g.box((math.cos(a) * q, .15 + .02 * (i % 3), math.sin(a) * q), (.07, .05, .06), 'embers' if i % 3 else 'coal', rotm('Y', a))
    return {'athanor': (g, (0, 0, 0))}
@model
def flask():   # round glass, origin at the lowest point, liquid is added in the game
    g = Kit(6); g.lathe([(0, 0), (.06, .012), (.12, .06), (.145, .13), (.13, .2), (.08, .255), (.042, .29), (.036, .4), (.045, .415), (.04, .418)], 'shop_glass', 26, close=False); g.lathe([(.038, .3), (.047, .305), (.047, .325), (.038, .33)], c('8a7550', 95), 16, close=False); return {'flask': (g, (0, 0, 0))}
@model
def stirrer(): g = Kit(7); g.tube([(0, .02, 0), (0, .56, 0)], .006, c('b8c8c4', 10), 8); g.blob((0, .02, 0), .012, c('b8c8c4', 10), 1); return {'stirrer': (g, (0, 0, 0))}
@model
def hand_bellows(): g = Kit(8); [g.box((0, s * .045, 0), (.2, .016, .3), 'planks_dark', rotm('X', s * .14), 1.5, .006) for s in (-1, 1)]; g.box((0, 0, .01), (.18, .07, .26), 'leather', None, 2, .02, .9); g.tube([(0, 0, .14), (0, 0, .3)], [.026, .012], 'brass', 10); [g.box((0, s * .066, -.2), (.045, .016, .14), 'planks_dark', rotm('X', s * .14), 1.5, .005) for s in (-1, 1)]; return {'hand_bellows': (g, (0, 0, 0))}
@model
def hammer(): g = Kit(9); g.box((0, .03, 0), (.055, .06, .055), STEEL, bevel=.006); g.box((0, .08, 0), (.05, .06, .05), STEEL, bevel=.006); g.box((0, .118, 0), (.052, .025, .022), STEEL, bevel=.005); g.tube([(0, .075, 0), (.2, .085, 0), (.38, .1, 0)], [.013, .012, .016], 'planks', 9, uvs=2); return {'hammer': (g, (0, 0, 0))}
@model
def saw_blade():   # frame saw, moves up and down in the gate, x across the cut
    g = Kit(10); [g.box((0, y, 0), (.05, .07, .96), 'planks_dark', None, 1, .006) for y in (.0, 1.35)]; [g.box((0, .675, z), (.05, 1.3, .05), 'planks_dark', None, 1, .006) for z in (-.45, .45)]
    for z in (-.12, .0, .12): g.box((0, .675, z), (.09, 1.3, .004), STEEL); [g.add([(.045, .1 + i * .05, z), (.045, .15 + i * .05, z), (.068, .11 + i * .05, z)], [(0, 1, 2), (2, 1, 0)], [[(0, 0)] * 3] * 2, STEEL, False) for i in range(24)]
    return {'saw_blade': (g, (0, 0, 0))}
@model
def plane(): g = Kit(11); g.box((0, .035, 0), (.26, .065, .07), 'planks_dark', None, 1.5, .008); g.box((.02, .08, 0), (.02, .09, .05), STEEL, rotm('Z', .7)); g.tube([(-.09, .06, 0), (-.11, .12, 0), (-.07, .135, 0)], .014, 'planks', 8); return {'plane': (g, (0, 0, 0))}
@model
def scraper(): g = Kit(12); g.box((0, .012, 0), (.34, .05, .005), STEEL); [(g.push((s * .23, .02, 0), rotm('Z', pi / 2)), g.lathe([(0, -.07), (.017, -.06), (.02, 0), (.015, .06), (0, .07)], 'planks', 10), g.pop()) for s in (-1, 1)]; return {'scraper': (g, (0, 0, 0))}
@model
def shuttle(): g = Kit(13); g.add([(-.17, .015, 0), (-.08, .0, .03), (.08, .0, .03), (.17, .015, 0), (.08, .0, -.03), (-.08, .0, -.03), (-.08, .035, .024), (.08, .035, .024), (.08, .035, -.024), (-.08, .035, -.024)], [(0, 1, 6), (1, 2, 7, 6), (2, 3, 7), (3, 4, 8), (4, 5, 9, 8), (5, 0, 9), (0, 6, 9), (7, 3, 8), (0, 5, 1), (1, 5, 4, 2), (2, 4, 3)], [[(0, 0)] * n for n in (3, 4, 3, 3, 4, 3, 3, 3, 3, 4, 3)], 'planks', False); g.push((0, .036, 0), rotm('Z', pi / 2)); g.lathe([(.008, -.06), (.017, -.03), (.017, .03), (.008, .06)], c('c8bfa8', 95), 12); g.pop(); return {'shuttle': (g, (0, 0, 0))}
for n, f in M.items():
    if ONLY and n not in ONLY: continue
    export(f'{OUT}/{n}.glb', f())
