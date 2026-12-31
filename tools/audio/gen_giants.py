"""Voices of the giants, their steps, breaking trees (original, no samples). Uses the toolkit at the top of gen_beasts.py.
Usage: python3 tools/audio/gen_giants.py assets/audio/beasts
Giants speak low, long and with a wide room around them, so that they are told apart from everything else at a kilometre."""
import os
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'gen_beasts.py')).read()
exec(src[:src.index('# deer: grunt, alarm bark')])
exec(next(l for l in src.splitlines() if l.startswith('def roar(')))
R = np.random.default_rng(77)
LONG = [(0, 0), (.18, .8), (.5, 1), (.8, .7), (1, 0)]
def noise(d): return R.standard_normal(int(d * SR))
def tt(d): return np.arange(int(d * SR)) / SR
def rumble(d, lo=28, hi=110, env=LONG): return band(noise(d), lo, hi) * curve(env, int(d * SR)) * 2.2
def bell(d, f, parts=((1, 1, 1.), (2.01, .5, 1.6), (2.98, .28, 2.4), (4.2, .12, 3.5)), attack=.15):
    t = tt(d); w = 1 + .004 * np.sin(2 * np.pi * 4.3 * t); return sum(a * np.sin(2 * np.pi * f * k * t * w) * np.exp(-t * r * 1.1 / d * 3) for k, a, r in parts) * np.clip(t / attack, 0, 1) * np.clip((d - t) / .3, 0, 1)
def far(x, a=.8, t=3.): return room(x, a, t)
# Elderhorn: a stag's bell slowed until the ground hums, with a second voice a fifth above
save('elderhorn_call', far(join((0, voice(4.6, [(0, 44), (.25, 68), (.6, 62), (1, 38)], [([(0, 210), (.35, 360), (1, 230)], 60, 1), (640, 90, .5), (1300, 160, .16)], LONG, .08, .12, .5)), (.5, .55 * voice(3.8, [(0, 92), (.3, 137), (.7, 124), (1, 80)], [(420, 60, 1), (980, 120, .3)], LONG, .05, .08)), (0, .25 * rumble(4.6)))))
save('elderhorn_warn', far(join((0, .8 * voice(.7, [(0, 60), (1, 38)], deep(.6), HIT, .3, 1.3, .5)), (.9, roar(3.6, 58, .62, .25, .3)), (.9, .35 * rumble(3.6))), .7, 2.6))
save('elderhorn_attack', room(join((0, roar(1.5, 66, .7, .3, .35)), (0, .4 * rumble(1.5))), .5, 1.6)); save('elderhorn_hurt', far(voice(2.2, [(0, 80), (.25, 126), (1, 52)], deep(.7), UP, .25, .4, .4, .2, 18), .6, 2.))
# Fenstrider: a hollow boom like a bittern the size of a church, and beak claps
def boom(p, d=.95): return voice(d, [(0, p * .8), (.3, p), (1, p * .72)], [(150, 28, 1), (300, 50, .5), (700, 90, .08)], [(0, 0), (.12, 1), (.55, .7), (1, 0)], .03, .25)
def clap(k=1.): n = 900; return band(R.standard_normal(n), 500 * k, 2400 * k) * np.exp(-np.arange(n) / 90)
save('fenstrider_call', far(join((0, .5 * boom(88, .4)), (.7, boom(74)), (1.95, boom(72)), (3.2, .9 * boom(70, 1.3))), .9, 2.8))
save('fenstrider_warn', far(join(*[(i * .13, clap(.8 + .02 * i)) for i in range(9)], (1.2, .9 * voice(1.6, [(0, 150), (.3, 230), (1, 110)], [(420, 60, 1), (1100, 120, .5)], UP, .3, .7, .3, .4, 24))), .7, 2.))
save('fenstrider_attack', room(join((0, .8 * voice(.9, [(0, 170), (.3, 280), (1, 140)], [(520, 70, 1), (1300, 140, .6)], HIT, .4, .9)), (.8, 1.2 * clap(.6))), .5, 1.2)); save('fenstrider_hurt', far(voice(1.6, [(0, 200), (.2, 330), (1, 120)], [(600, 70, 1), (1500, 150, .6)], UP, .3, .5), .6, 1.8))
# Cragback: stones grinding, then a breath and a bellow out of a cave
def grind(d, k=1.): g_ = join(*[(R.random() * (d - .3), band(R.standard_normal(1600), 120 * k, 900 * k) * np.exp(-np.arange(1600) / 330) * R.uniform(.4, 1)) for _ in range(int(d * 26))]); return np.pad(g_, (0, max(int(d * SR) - len(g_), 0)))
save('cragback_call', far(join((0, .5 * grind(2.6)), (1.2, voice(3.4, [(0, 30), (.3, 42), (1, 26)], deep(.42), LONG, .2, .5, .6, .3, 11)), (.4, .5 * rumble(4.2))), .7, 2.6))
save('cragback_warn', far(join((0, .4 * grind(1.6)), (.3, roar(4.2, 44, .5, .3, .4)), (.3, .5 * rumble(4.2)), (2.6, .35 * grind(1.6))), .8, 3.))
save('cragback_attack', room(join((0, roar(1.8, 52, .55, .35, .45)), (0, .5 * rumble(1.8))), .5, 1.6)); save('cragback_hurt', far(join((0, roar(1.8, 62, .6)), (.1, .6 * grind(1.4, 1.3))), .5, 1.8))
# Rimefang: a sawing big-cat roar with ice in the breath
def saw_(n, gap, p): return join(*[(i * gap, voice(gap * .85, [(0, p * .8), (.4, p * 1.2), (1, p * .7)], [(330, 80, 1), (820, 140, .6), (2300, 400, .3)], UP, .4, 1., .5, .6, 26) * (1 - i / n * .6)) for i in range(n)])
save('rimefang_call', far(join((0, roar(1.9, 82, .72, .4, .5)), (2.0, saw_(6, .52, 62))), .8, 2.8))
save('rimefang_warn', far(join((0, .6 * voice(1.2, [(0, 48), (1, 66)], deep(.8), [(0, 0), (.6, .7), (1, 1)], .3, .9, .3, .7, 24)), (1.1, roar(2.6, 96, .8, .5, .5)), (1.1, .3 * band(noise(2.4), 2200, 7000) * curve(LONG, int(2.4 * SR)))), .7, 2.4))
save('rimefang_attack', room(roar(1.2, 118, .9, .5, .6), .45, 1.2)); save('rimefang_hurt', room(voice(1.1, [(0, 220), (.2, 360), (1, 130)], [(700, 90, 1), (1800, 200, .7)], UP, .5, .8, .3, .5, 34), .5, 1.4))
# The Pale Shepherd: glass and breath. Beautiful until it is angry
save('shepherd_call', far(join((0, bell(5.5, 392, attack=.9)), (1.3, .6 * bell(4.8, 587.3, attack=1.1)), (2.4, .4 * bell(4.2, 466.2, attack=1.)), (0, .16 * band(noise(6.), 500, 1600) * curve(LONG, int(6. * SR)))), 1., 4.), .6)
save('shepherd_warn', far(join((0, .7 * bell(3.6, 185, attack=.4)), (.2, .7 * bell(3.4, 196, attack=.5)), (.5, 1.1 * voice(2.8, [(0, 70), (.4, 118), (1, 60)], [([(0, 400), (.4, 780), (1, 360)], 60, 1), (1500, 90, .7), (2900, 200, .3)], UP, .5, 1.4, .5, .4, 15))), .9, 3.2))
save('shepherd_attack', far(join((0, voice(1.4, [(0, 150), (.3, 300), (1, 90)], [(800, 70, 1), (1700, 110, .8)], UP, .5, 1.4, .5, .4, 21)), (0, .5 * bell(1.6, 207, attack=.02))), .7, 2.)); save('shepherd_hurt', far(join((0, bell(2.4, 440, attack=.01)), (.02, .8 * bell(2.4, 466, attack=.01)), (.05, .6 * voice(1.2, [(0, 330), (1, 160)], [(900, 70, 1), (1900, 120, .7)], UP, .5, 1.2))), .9, 2.8), .7)
# Cinderwyrm: earth moving, a furnace opening
save('cinderwyrm_call', far(join((0, 1.3 * rumble(5., 24, 85)), (.4, .5 * grind(3.6, .6)), (1., .6 * voice(3.4, [(0, 24), (.4, 33), (1, 21)], deep(.4), LONG, .3, .8, .4, .5, 9))), .6, 2.4))
save('cinderwyrm_warn', far(join((0, rumble(3., 26, 120)), (.2, .8 * band(noise(2.6), 700, 5200) * curve(LONG, int(2.6 * SR)) * .5), (.3, roar(2.4, 50, .5, .6, .7))), .6, 2.))
save('cinderwyrm_attack', far(join((0, 1.4 * rumble(1.8, 30, 160, HIT)), (0, roar(2., 72, .62, .6, .7)), (.05, .6 * band(noise(1.4), 900, 6500) * curve(HIT, int(1.4 * SR))), (.3, .6 * grind(1.5))), .6, 2.)); save('cinderwyrm_hurt', far(join((0, roar(1.5, 90, .7, .7, .7)), (0, .5 * band(noise(1.2), 1200, 7000) * curve(UP, int(1.2 * SR)))), .5, 1.6))
# Thornhide: hiss, rattle of thorns, a crocodile's throat
def rattle(d, k=1.): return join(*[(i * .028 / k, band(R.standard_normal(260), 1800, 5200) * np.exp(-np.arange(260) / 38) * R.uniform(.5, 1)) for i in range(int(d / .028 * k))])
save('thornhide_call', room(voice(1.7, [(0, 40), (.4, 52), (1, 34)], deep(.7), UP, .2, .6, .5, .7, 19), .4, 1.1)); save('thornhide_warn', room(join((0, .6 * band(noise(1.8), 1200, 6500) * curve(UP, int(1.8 * SR))), (.2, .7 * rattle(1.4)), (.3, roar(1.3, 78, .75))), .4, 1.))
save('thornhide_attack', roar(.8, 96, .85, .5, .6)); save('thornhide_hurt', join((0, roar(.6, 130, .95)), (.05, .5 * rattle(.5, 1.4))))
# steps and trees
t = tt(1.5); save('giant_step', room(np.sin(2 * np.pi * (37 * t - 9 * t * t)) * np.exp(-t * 4.2) + .8 * band(noise(1.5), 30, 190) * np.exp(-t * 6) + .22 * band(noise(1.5), 250, 1500) * np.exp(-t * 9) + np.pad(.2 * grind(.9, .8), (0, len(t)))[:len(t)] * np.exp(-t * 3), .35, 1.3))
crk = join(*[(a, band(R.standard_normal(1800), 350, 4200) * np.exp(-np.arange(1800) / R.uniform(80, 300)) * g_) for a, g_ in ((0, .6), (.16, .5), (.3, 1.), (.42, .7), (.9, .5), (1.1, .4))])
save('tree_break', room(join((0, crk), (.35, .5 * voice(1.2, [(0, 26), (.5, 60), (1, 20)], [(520, 60, 1), (1300, 90, .7)], UP, .6, .1, 0, 0, 28, .08)), (.7, .35 * band(noise(1.3), 700, 5200) * curve([(0, 0), (.7, 1), (.85, .5), (1, 0)], int(1.3 * SR))), (1.75, 1.2 * np.sin(2 * np.pi * 52 * tt(.6)) * np.exp(-tt(.6) * 8)), (1.75, .7 * band(noise(.9), 120, 2600) * np.exp(-tt(.9) * 6))), .4, 1.3))
