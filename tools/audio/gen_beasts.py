"""Synthesises animal, monster and combat sounds (original, no samples).
Usage: python3 tools/audio/gen_beasts.py assets/audio/beasts
Voices are a rough pulse train (vocal folds) with noise, shaped by moving formants (throat and mouth)."""
import sys, os, wave
import numpy as np
from scipy.signal import butter, sosfilt, lfilter
SR = 22050; OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True); R = np.random.default_rng(11)

def save(name, x, peak=.85):
    x = np.concatenate([x, np.zeros(200)]); x = x / max(np.abs(x).max(), 1e-6) * peak
    with wave.open(f'{OUT}/{name}.wav', 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())
    print(name, f'{len(x) / SR:.2f}s')

def curve(pts, n):
    """[(position 0..1, value), ...] -> smooth curve."""
    x = np.linspace(0, 1, n); p = np.array(pts, float); y = np.interp(x, p[:, 0], p[:, 1]); k = max(n // 60, 1)
    return np.convolve(np.pad(y, k, mode='edge'), np.ones(2 * k + 1) / (2 * k + 1), 'valid')

def wander(n, rate, amount):
    k = max(int(n / SR * rate), 2) + 1
    return np.interp(np.linspace(0, k - 1, n), np.arange(k), R.standard_normal(k)) * amount

def band(x, lo, hi):
    return sosfilt(butter(2, [lo, min(hi, SR * .49)], 'band', fs=SR, output='sos'), x)

def formant(x, f, bw):
    """Resonator with a moving centre frequency, processed in short blocks."""
    y = np.zeros_like(x); z = np.zeros(2); B = 128; r = np.exp(-np.pi * bw / SR)
    for i in range(0, len(x), B):
        c = 2 * r * np.cos(2 * np.pi * f[min(i, len(f) - 1)] / SR)
        y[i:i + B], z = lfilter([1 - r], [1, -c, r * r], x[i:i + B], zi=z)
    return y

def voice(d, pitch, formants, env, rough=.1, breath=.2, sub=0., growl=0., growl_hz=28, open_=.35):
    n = int(d * SR); f0 = curve(pitch, n) * (1 + wander(n, 9, rough * .35) + wander(n, 60, rough * .5))
    ph = np.cumsum(f0) / SR; saw = ph % 1.0
    src = np.where(saw < open_, np.sin(np.pi * saw / open_) ** 2, 0.) - open_ / 2
    src = np.diff(src, prepend=0) * 6
    if sub: s2 = (ph / 2) % 1.0; src += sub * np.diff(np.where(s2 < open_, np.sin(np.pi * s2 / open_) ** 2, 0.), prepend=0) * 8
    src += breath * R.standard_normal(n) * (.4 + .6 * (saw < open_ * 1.3)) * .5
    if growl: src *= 1 - growl * (.5 + .5 * np.sin(2 * np.pi * np.cumsum(growl_hz * (1 + wander(n, 6, .2))) / SR)) ** 1.5
    out = np.zeros(n)
    for f, bw, g in formants: out += formant(src, curve(f, n) if isinstance(f, list) else np.full(n, f), bw) * g
    return out * curve(env, n)

def join(*parts):
    """(start seconds, sound) pairs mixed together."""
    n = max(int(a * SR) + len(x) for a, x in parts); y = np.zeros(n)
    for a, x in parts: i = int(a * SR); y[i:i + len(x)] += x
    return y

def room(x, amount=.25, t=.5):
    m = int(t * SR); ir = R.standard_normal(m) * np.exp(-np.arange(m) / SR * 7 / t); ir = band(ir, 150, 2600); ir /= np.sqrt((ir ** 2).sum())
    return np.concatenate([x, np.zeros(m)]) + amount * np.append(np.convolve(x, ir), 0.)[:len(x) + m]

UP = [(0, 0), (.08, 1), (.6, .8), (1, 0)]; HIT = [(0, 0), (.03, 1), (.4, .5), (1, 0)]
def deep(k=1.): return [(330 * k, 90, 1.), (720 * k, 130, .7), (1500 * k, 240, .3), (2600 * k, 400, .12)]

# deer: grunt, alarm bark
save('deer_call', room(voice(.9, [(0, 120), (.3, 165), (1, 95)], [(480, 90, 1), (1150, 160, .6), (2300, 300, .25)], UP, .3, .3, .3), .3))
save('deer_warn', room(voice(.28, [(0, 420), (.3, 620), (1, 260)], [(850, 160, 1), (1900, 260, .7)], HIT, .5, .8), .45, .7))
save('deer_hurt', room(voice(.6, [(0, 380), (.3, 540), (1, 300)], [(800, 150, 1), (1700, 240, .7)], UP, .3, .5), .3))
# goat: bleat with a fast tremble
def bleat(d, p): n = int(d * SR); return voice(d, [(0, p), (.2, p * 1.15), (1, p * .85)], [(700, 110, 1), (1500, 170, .8), (2700, 300, .35)], UP, .12, .2) * (1 - .55 * (.5 + .5 * np.sin(2 * np.pi * 13 * np.arange(n) / SR)))
save('goat_call', room(bleat(.95, 280), .35, .8)); save('goat_warn', room(voice(.22, [(0, 330), (1, 190)], [(1400, 300, 1), (2900, 500, .7)], HIT, .5, 1.6), .3)); save('goat_attack', bleat(.5, 210)); save('goat_hurt', room(bleat(.7, 400), .3))
# boar: grunts, squeal
def grunt(d, p, k=1.): return voice(d, [(0, p), (.4, p * 1.2), (1, p * .7)], deep(1.05 * k), HIT, .5, .5, .4, .5, 36)
save('boar_call', join((0, grunt(.22, 88)), (.33, grunt(.16, 96)), (.6, grunt(.3, 80))))
save('boar_warn', join((0, grunt(.5, 110)), (.45, voice(.5, [(0, 300), (.4, 620), (1, 420)], [(900, 160, 1), (2100, 250, .8)], UP, .6, .5))))
save('boar_attack', voice(.55, [(0, 380), (.3, 820), (1, 560)], [(1000, 170, 1), (2300, 260, .9)], UP, .7, .5)); save('boar_hurt', voice(.7, [(0, 700), (.2, 1050), (1, 500)], [(1200, 190, 1), (2600, 280, .9)], UP, .6, .4))
# wolf: yip, growl, bark, howl
save('wolf_call', room(join((0, voice(.16, [(0, 420), (.4, 560), (1, 380)], deep(1.5), HIT, .2, .3)), (.27, voice(.2, [(0, 440), (.4, 600), (1, 360)], deep(1.5), HIT, .2, .3))), .4, .8))
save('wolf_warn', voice(1.9, [(0, 74), (.4, 92), (1, 70)], deep(1.15), [(0, 0), (.15, .8), (.7, 1), (1, 0)], .35, .7, .3, .7, 27))
save('wolf_attack', join((0, voice(.45, [(0, 110), (.3, 190), (1, 100)], deep(1.25), HIT, .5, .8, .4, .6, 40)), (.28, voice(.13, [(0, 260), (1, 140)], deep(1.4), HIT, .3, .5))))
save('wolf_hurt', voice(.5, [(0, 700), (.25, 980), (1, 420)], [(1100, 160, 1), (2400, 260, .5)], UP, .1, .25))
h = join((0, voice(4.2, [(0, 270), (.12, 430), (.3, 520), (.7, 505), (1, 300)], [([(0, 380), (.3, 560), (1, 420)], 90, 1), (1080, 140, .3)], [(0, 0), (.12, .8), (.4, 1), (.8, .8), (1, 0)], .02, .06)), (1.2, .5 * voice(3.4, [(0, 330), (.2, 600), (.6, 640), (1, 380)], [(640, 90, 1), (1200, 140, .25)], [(0, 0), (.2, .8), (.7, .8), (1, 0)], .02, .06)))
save('wolf_howl', room(h, .9, 2.2), .7)
# bear and larger beasts
def roar(d, p, k, r=.5, g=.5): return voice(d, [(0, p * .8), (.15, p * 1.35), (.5, p * 1.2), (1, p * .6)], [([(0, 250 * k), (.2, 620 * k), (1, 330 * k)], 110, 1), ([(0, 800 * k), (.2, 1250 * k), (1, 850 * k)], 180, .7), (2300 * k, 380, .3)], [(0, 0), (.08, .9), (.5, 1), (1, 0)], r, .9, .6, g, 31)
save('bear_call', voice(1.1, [(0, 62), (.4, 78), (1, 54)], deep(.85), UP, .3, .7, .4, .5, 22)); save('bear_warn', room(roar(1.8, 105, .95), .4, 1.2)); save('bear_attack', roar(.8, 125, 1.)); save('bear_hurt', roar(.7, 150, 1.05))
save('hoarback_call', room(voice(2.6, [(0, 34), (.3, 48), (.7, 44), (1, 30)], deep(.55), UP, .15, .3, .5, .2, 15), .6, 1.8)); save('hoarback_warn', room(join((0, roar(2.6, 58, .6, .3, .35)), (.1, .5 * voice(2.2, [(0, 180), (.3, 330), (1, 200)], [(700, 120, 1), (1500, 200, .5)], UP, .25, .4))), .7, 2.2))
save('hoarback_attack', roar(1.2, 66, .65)); save('hoarback_hurt', room(roar(1.4, 80, .7), .4, 1.2))
# fenmaw: croak clicks, wet gurgle, burst
def croak(n, gap, f): return join(*[(i * gap * (1 + .04 * i), voice(.075, [(0, f), (1, f * .7)], deep(.7), HIT, .4, .9)) for i in range(n)])
save('fenmaw_call', room(croak(14, .062, 95), .4, .9)); save('fenmaw_warn', room(join((0, band(R.standard_normal(int(.7 * SR)), 300, 4200) * curve(HIT, int(.7 * SR)) * .5), (.05, croak(20, .034, 120)), (.1, roar(1.1, 85, .75))), .3)); save('fenmaw_attack', join((0, croak(9, .03, 140)), (.05, roar(.6, 95, .8)))); save('fenmaw_hurt', croak(16, .028, 190))
# hollow: wood creaks and a breathed, almost human moan
def creak(d, a, b): return voice(d, [(0, a), (.5, b), (1, a * .8)], [(520, 45, 1), (1340, 70, .8), (2450, 120, .5)], UP, .5, .02, 0, 0, 28, .08)
save('hollow_call', room(join((0, creak(1.1, 14, 34)), (1.25, creak(.6, 26, 11))), .5, 1.2), .6)
save('hollow_warn', room(join((0, creak(.8, 30, 90)), (.15, voice(2.1, [(0, 190), (.3, 410), (.6, 380), (1, 150)], [([(0, 600), (.3, 950), (1, 500)], 60, 1), (1700, 90, .8), (3100, 200, .5)], UP, .45, 1.6, .5, .4, 17)), (.2, .7 * voice(2., [(0, 201), (.3, 437), (.6, 399), (1, 143)], [(820, 60, 1), (1900, 90, .8)], UP, .5, 1., 0, .3, 23))), .8, 2.))
save('hollow_attack', join((0, creak(.35, 60, 160)), (.02, voice(.6, [(0, 260), (.3, 480), (1, 170)], [(900, 80, 1), (1900, 120, .8)], HIT, .5, 1.5, .5, .5, 25)))); save('hollow_hurt', join((0, creak(.5, 120, 40)), (.03, voice(.5, [(0, 420), (1, 210)], [(1000, 80, 1), (2100, 130, .6)], HIT, .6, 1.4))))
# ashback: chitin clicks and hiss
def clicks(n, gap, f): return join(*[(i * gap + R.random() * gap * .4, band(R.standard_normal(500), f * .7, f * 1.6) * np.exp(-np.arange(500) / 45)) for i in range(n)])
def hiss(d, lo, hi): return band(R.standard_normal(int(d * SR)), lo, hi) * curve(UP, int(d * SR)) * .5
save('ashback_call', clicks(12, .055, 1900)); save('ashback_warn', join((0, hiss(1.4, 1500, 7000)), (.05, clicks(28, .042, 1500)), (.1, voice(1.1, [(0, 70), (.4, 120), (1, 60)], deep(1.), UP, .5, .8, 0, .7, 45)))); save('ashback_attack', join((0, clicks(10, .025, 1300)), (.02, hiss(.45, 900, 5000)))); save('ashback_hurt', join((0, hiss(.5, 1800, 8000)), (0, voice(.45, [(0, 900), (.3, 1500), (1, 700)], [(1800, 200, 1), (3300, 300, .7)], UP, .5, .7))))
# crab
save('crab_warn', clicks(9, .08, 2600)); save('crab_attack', clicks(5, .03, 1700)); save('crab_hurt', clicks(8, .025, 3000)); save('crab_call', clicks(4, .12, 2900), .5)
# birds
save('raven_call', room(join(*[(i * .38, voice(.25, [(0, 480), (.3, 620), (1, 400)], [(1150, 170, 1), (1900, 230, .8), (3200, 400, .4)], HIT, .6, .7, .5, .6, 70)) for i in range(3)]), .5, .9))
save('gull_call', room(join(*[(i * .3, voice(.27, [(0, 900), (.3, 1350), (1, 850)], [(1500, 220, 1), (2700, 300, .7), (4200, 500, .3)], UP, .12, .2)) for i in range(4)]), .4, .9))
save('rabbit_hurt', voice(.35, [(0, 1100), (.4, 1500), (1, 1000)], [(1700, 200, 1), (3000, 300, .6)], UP, .2, .3))
# combat and heavy steps
n = int(.32 * SR); save('swing', formant(R.standard_normal(n), curve([(0, 500), (.45, 1900), (1, 700)], n), 500) * curve([(0, 0), (.45, 1), (1, 0)], n), .5)
n = int(.3 * SR); t = np.arange(n) / SR; save('hit', np.sin(2 * np.pi * (95 * t - 90 * t * t)) * np.exp(-t * 22) + band(R.standard_normal(n), 400, 3500) * np.exp(-t * 45) * .7)
n = int(.7 * SR); t = np.arange(n) / SR; save('heavy_step', np.sin(2 * np.pi * (46 * t - 18 * t * t)) * np.exp(-t * 8) + band(R.standard_normal(n), 60, 500) * np.exp(-t * 11) * .6)
save('player_hurt', voice(.36, [(0, 150), (.25, 185), (1, 110)], [(560, 80, 1), (1150, 110, .6), (2500, 200, .25)], HIT, .2, .5))
n = int(.5 * SR); save('butcher', join((0, band(R.standard_normal(n), 900, 5200) * curve([(0, 0), (.2, 1), (.35, .1), (.6, .8), (1, 0)], n)), (.28, band(R.standard_normal(2500), 200, 1800) * np.exp(-np.arange(2500) / 500))))
