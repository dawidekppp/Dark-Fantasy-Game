"""Synthesises the sea: two beds for under water, whale song and the voices of the sea animals, megalodon and kraken.
Usage: python3 tools/audio/gen_sea.py assets/audio     (original, no samples; voices come from gen_beasts.py)"""
import sys, os, wave
import numpy as np
ROOT = sys.argv[1]; src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'gen_beasts.py')).read(); sys.argv = ['x', f'{ROOT}/beasts']
exec(src[:src.index('# deer: grunt')])
R = np.random.default_rng(77)
def low(x, f): return sosfilt(butter(3, f, 'low', fs=SR, output='sos'), x)
def hall(x, amount=.6, t=3.5, top=900):
    """The echo of open water: long and dark."""
    m = int(t * SR); ir = R.standard_normal(m) * np.exp(-np.arange(m) / SR * 5 / t); ir = low(ir, top); ir /= np.sqrt((ir ** 2).sum()); n = len(x) + m; f = 1 << (n - 1).bit_length(); w = np.fft.irfft(np.fft.rfft(x, f) * np.fft.rfft(ir, f), f)[:n]; w *= np.abs(x).max() / max(np.abs(w).max(), 1e-6); return np.append(x, np.zeros(m)) * (1 - amount * .5) + w * amount
def loop(name, x, over=2., peak=.6):
    k = int(over * SR); f = np.linspace(0, 1, k); y = x[:-k].copy(); y[:k] = y[:k] * np.sqrt(f) + x[-k:] * np.sqrt(1 - f); y = y / np.abs(y).max() * peak
    with wave.open(f'{ROOT}/{name}.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((y * 32767).astype('<i2').tobytes())
def bubble(f, d): t = np.arange(int(d * SR)) / SR; return np.sin(2 * np.pi * (f * t + f * 1.6 * t * t)) * np.exp(-t * 7 / d) * np.minimum(t * 400, 1)
n = 16 * SR; b = low(R.standard_normal(n), 260) * (1 + wander(n, .5, .25)) * 3 + low(R.standard_normal(n), 60) * 5
for i in range(46):
    a = int(R.uniform(0, 15) * SR)
    for q in range(R.integers(1, 6)): x = bubble(R.uniform(320, 900), R.uniform(.04, .12)); o = min(a + int(q * R.uniform(.05, .12) * SR), n - len(x)); b[o:o + len(x)] += x * R.uniform(.03, .16)
c = band(np.where(R.random(n) > .9994, R.standard_normal(n) * 9, 0), 1400, 4200); loop('bed_deep', b + c * .35)
n = 24 * SR; t = np.arange(n) / SR; a = low(R.standard_normal(n), 90) * (1 + wander(n, .3, .4)) * 5
for f, g, s in ((41, .5, .031), (61.5, .3, .047), (82.6, .16, .023)): a += np.sin(2 * np.pi * f * t + 2 * np.sin(2 * np.pi * s * t)) * g * (.5 + .5 * np.sin(2 * np.pi * s * 1.7 * t + f))
for at, d, p in ((4, 3.2, 92), (13, 4.2, 70), (19, 2.4, 120)): x = low(voice(d, [(0, p), (.5, p * .8), (1, p * .6)], deep(.6), UP, .05, .05), 500); o = int(at * SR); a[o:o + len(x)] += x / np.abs(x).max() * .45
loop('bed_abyss', a, 3.)
save('seal_call', room(join((0, voice(.35, [(0, 210), (.3, 300), (1, 190)], deep(1.1), HIT, .5, .5)), (.42, voice(.3, [(0, 220), (.3, 320), (1, 180)], deep(1.1), HIT, .5, .5)), (.8, voice(.45, [(0, 200), (.3, 280), (1, 150)], deep(1.), HIT, .5, .6))), .3)); save('seal_warn', voice(.3, [(0, 260), (1, 160)], deep(1.2), HIT, .6, .9)); save('seal_hurt', voice(.5, [(0, 420), (.3, 600), (1, 260)], deep(1.3), UP, .4, .4))
def rush(d, lo, hi): return band(R.standard_normal(int(d * SR)), lo, hi) * curve(UP, int(d * SR))
def snap(): return join((0, rush(.35, 120, 900) * 2), (.24, band(R.standard_normal(1400), 300, 2400) * np.exp(-np.arange(1400) / 130) * 6))
save('shark_warn', hall(join((0, rush(1.1, 60, 380)), (.2, .5 * voice(1., [(0, 48), (1, 38)], deep(.5), UP, .3, .4))), .4, 1.2)); save('shark_attack', snap()); save('shark_hurt', rush(.6, 90, 700)); save('shark_call', hall(rush(1.4, 50, 240), .5, 1.5))
save('eel_call', voice(1.2, [(0, 60), (1, 44)], deep(.7), UP, .3, 1.2, 0, .6, 19)); save('eel_warn', join((0, voice(1.3, [(0, 74), (.4, 96), (1, 60)], deep(.8), UP, .4, 1.4, 0, .7, 23)), (.1, rush(1.1, 700, 2600) * .6))); save('eel_attack', snap()); save('eel_hurt', voice(.5, [(0, 120), (.3, 170), (1, 80)], deep(.9), UP, .5, 1.))
def song(notes): return hall(join(*[(at, g * voice(d, p, [(([(0, p[0][1] * 1.02), (1, p[-1][1] * 1.02)]), 70, 1.), (520, 120, .35), (1100, 200, .12)], [(0, 0), (.18, 1), (.75, .9), (1, 0)], .012, .03)) for at, d, p, g in notes]), .75, 4.5)
save('whale_call', song([(0, 3.2, [(0, 190), (.4, 260), (1, 150)], 1), (3.6, 2.2, [(0, 150), (.6, 330), (1, 420)], .8), (6.2, 4., [(0, 230), (.3, 210), (1, 95)], 1)]), .8); save('whale_warn', song([(0, 2.4, [(0, 330), (.4, 520), (1, 200)], 1)])); save('whale_hurt', song([(0, 3., [(0, 420), (.3, 480), (1, 120)], 1)]))
save('whale_blow', join((0, rush(1.9, 300, 3800) * curve([(0, 1), (.2, 1), (1, .2)], int(1.9 * SR))), (0, rush(1.2, 90, 400))))
# the megalodon: a groan below hearing, a hull beaten like a drum, teeth
def groan(d, p, k): return voice(d, [(0, p * .8), (.35, p * 1.3), (.7, p), (1, p * .55)], [(95 * k, 40, 1.4), (210 * k, 70, 1), (520 * k, 130, .35), (1300 * k, 300, .08)], [(0, 0), (.2, .8), (.5, 1), (1, 0)], .18, .5, 1., .45, 11)
def thud(d=.9): t = np.arange(int(d * SR)) / SR; return np.sin(2 * np.pi * (46 * t - 9 * t * t)) * np.exp(-t * 5) * 2 + low(R.standard_normal(len(t)), 300) * np.exp(-t * 14) * 3
save('megalodon_call', hall(join((0, groan(4.6, 29, 1.)), (2.2, .5 * groan(3.8, 38, .9)), (.4, .7 * thud(1.4))), .8, 5.5, 500), .95); save('megalodon_warn', hall(join((0, groan(2.8, 44, 1.5)), (.2, .5 * voice(2.4, [(0, 82), (.4, 118), (1, 60)], deep(.6), UP, .5, .8, .6, .7, 17)), (0, thud())), .55, 2.6, 900), .97)
save('megalodon_attack', hall(join((0, rush(.8, 60, 700) * 2), (.25, voice(1.3, [(0, 70), (.2, 120), (1, 48)], deep(.62), HIT, .6, 1., .7, .7, 21)), (.55, thud(.7)), (.58, band(R.standard_normal(4000), 200, 1900) * np.exp(-np.arange(4000) / 420) * 5)), .4, 1.6, 1200), .97); save('megalodon_hurt', hall(groan(1.9, 66, 1.7), .5, 2.))
# the kraken: a choir of hollow pipes sliding against each other, clicks, wet leather
def pipes(d, ps): return sum(voice(d, [(0, p), (.3, p * s), (.7, p * s * .94), (1, p * .7)], [(p * 2.02, 40, 1), (p * 4.1, 80, .5), (640, 120, .25)], [(0, 0), (.25, .8), (.6, 1), (1, 0)], .02, .12, .5) * g for p, s, g in ps)
def ticks(n, gap): return join(*[(i * gap * (1 - .5 * i / n), band(R.standard_normal(900), 240, 1500) * np.exp(-np.arange(900) / 70) * 3) for i in range(n)])
save('kraken_call', hall(join((0, pipes(5.5, [(36, 1.12, 1), (54, 1.2, .7), (57.5, 1.05, .6), (81, .9, .35)])), (4., .25 * ticks(9, .22))), .85, 6., 700), .95); save('kraken_warn', hall(join((0, ticks(16, .16) * .5), (.9, pipes(3.2, [(62, 1.5, 1), (66, 1.42, .8), (124, 1.6, .5)])), (.9, thud(1.3))), .6, 3., 1400), .97)
save('kraken_attack', hall(join((0, rush(.9, 70, 1200) * 1.6), (0, pipes(1.1, [(80, 1.3, .8), (118, 1.5, .5)]))), .4, 1.4, 1500)); save('kraken_hurt', hall(join((0, pipes(2.2, [(140, 1.9, 1), (149, 2.05, .8), (290, 1.7, .4)])), (.2, .3 * ticks(10, .1))), .55, 2.6, 2200))
