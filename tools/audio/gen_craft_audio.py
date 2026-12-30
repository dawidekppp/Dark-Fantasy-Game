"""Synthesises work sounds, interface clicks, village murmur and the music tracks (original, no samples).
Usage: python3 tools/audio/gen_craft_audio.py assets/audio"""
import sys, os, wave
import numpy as np
from scipy.signal import butter, sosfilt
SR = 22050; OUT = sys.argv[1]; R = np.random.default_rng(21)
N = lambda s: int(s * SR)
T = lambda s: np.arange(N(s)) / SR


def filt(x, lo=None, hi=None, o=2):
    kind = 'band' if lo and hi else ('high' if lo else 'low')
    return sosfilt(butter(o, [lo, hi] if lo and hi else (lo or hi), kind, fs=SR, output='sos'), x)


def noise(s): return R.standard_normal(N(s))


def put(x, s, at, g=1.):
    i = N(at); e = min(len(x), i + len(s))
    if i < len(x): x[i:e] += s[:e - i] * g


def save(name, x, peak=.7, fade=True):
    x = x / (np.abs(x).max() + 1e-9) * peak
    if fade: x[-90:] *= np.linspace(1, 0, 90)
    with wave.open(f'{OUT}/{name}.wav', 'wb') as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR); f.writeframes((x * 32767).astype('<i2').tobytes())


def ring(parts, s): t = T(s); return sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t * d) for f, a, d in parts)


def loop(x, fade=2.):
    m = N(fade); w = np.linspace(0, 1, m); y = x[:-m].copy(); y[:m] = y[:m] * np.sqrt(w) + x[-m:] * np.sqrt(1 - w); return y


def slow(n, period, lo=0., hi=1.):
    k = max(2, int(n / SR / period)); p = R.random(k); p = np.append(p, p[0]); t = np.linspace(0, k, n, endpoint=False); i = t.astype(int); f = t - i; f = f * f * (3 - 2 * f)
    return lo + (hi - lo) * (p[i] * (1 - f) + p[i + 1] * f)


# ---- work
s = .7; save('shop/anvil', ring([(1720, 1, 9), (2890, .6, 12), (4410, .4, 16), (610, .5, 24)], s) + filt(noise(s), 1500) * np.exp(-T(s) * 90) * .8, .6)
s = .3; save('shop/hammer', ring([(230, 1, 30), (540, .5, 40), (1150, .25, 60)], s) + filt(noise(s), 400, 3500) * np.exp(-T(s) * 70) * .9, .7)
s = .42; t = T(s); teeth = (np.sin(2 * np.pi * np.cumsum(70 + 55 * np.sin(np.pi * t / s)) / SR) > .2) * 1.
save('shop/saw', filt(noise(s), 500, 4200) * teeth * np.sin(np.pi * t / s) ** .7 + filt(noise(s), 200, 900) * np.sin(np.pi * t / s) * .4, .45)
s = .5; t = T(s); save('shop/scrape', filt(noise(s), 700, 3000) * np.sin(np.pi * t / s) ** 1.2 * (1 + .5 * np.sin(2 * np.pi * 33 * t)), .4)
b = np.zeros(N(.42)); put(b, filt(noise(.16), 300, 1500) * np.sin(np.pi * T(.16) / .16), 0, .35); put(b, ring([(320, 1, 34), (760, .6, 45), (1480, .3, 60)], .2) + filt(noise(.2), 600, 4000) * np.exp(-T(.2) * 80), .17); save('shop/loom', b, .6)
s = .8; t = T(s); save('shop/millstone', filt(noise(s), 70, 480) * (.6 + .4 * np.sin(2 * np.pi * 11 * t)) * np.sin(np.pi * t / s) ** .6 + filt(noise(s), 1200, 3500) * .12 * np.sin(np.pi * t / s), .5)
s = .4; t = T(s); save('shop/mortar', (filt(noise(s), 500, 2600) * (.5 + .5 * np.sin(2 * np.pi * 19 * t)) + .25 * np.sin(2 * np.pi * 940 * t) * np.exp(-t * 20)) * np.sin(np.pi * t / s), .4)
s = .5; save('shop/glass', ring([(2350, 1, 9), (3820, .7, 11), (5600, .35, 15)], s), .35)
b = np.zeros(N(1.4))
for i in range(16): f = R.uniform(180, 520); q = T(.09); put(b, np.sin(2 * np.pi * (f * q + 1900 * q * q)) * np.exp(-q * 28), R.random() * 1.25, R.uniform(.3, 1))
save('shop/bubble', b, .4)
s = .4; t = T(s); save('shop/cloth', filt(noise(s), 300, 2200) * np.sin(np.pi * t / s) ** 1.5 * (.6 + .4 * np.sin(2 * np.pi * 14 * t)), .35)
b = np.zeros(N(1.)); q = T(.7); put(b, ring([(150, 1, 26), (260, .5, 30)], .2), 0, .5); put(b, filt(noise(.7), 300, 2400) * np.sin(np.pi * q / .7) ** 1.4, .12, .8); save('shop/oar', b, .45)
b = np.zeros(N(1.8))
for i, f in enumerate((293.7, 440, 587.3)): put(b, ring([(f, 1, 2.6), (f * 2, .3, 4), (f * 2.76, .12, 7)], 1.4), i * .11)
save('shop/goal', b, .45)
# ---- interface
s = .07; save('ui_click', ring([(620, 1, 75), (1240, .4, 100)], s) + filt(noise(s), 900, 5000) * np.exp(-T(s) * 160) * .5, .3)
s = .22; t = T(s); save('ui_open', filt(noise(s), 500, 4200) * np.sin(np.pi * t / s) ** 1.5, .22)
# ---- people talking in the square: syllables shaped by two moving formants, too soft and mixed to understand
L = 20; x = np.zeros(N(L + 2))
for v in range(7):
    base = R.uniform(95, 210); at = R.random() * 3
    while at < L + 1:
        for k in range(R.integers(3, 11)):
            d = R.uniform(.09, .2); t = T(d); f = base * R.uniform(.88, 1.2)
            glot = filt(np.sign(np.sin(2 * np.pi * (f * t + 8 * np.sin(6 * t)))) + .15 * R.standard_normal(len(t)), None, 2500)
            f1, f2 = R.uniform(300, 750), R.uniform(900, 1900)
            put(x, (filt(glot, f1 * .8, f1 * 1.25) + .5 * filt(glot, f2 * .85, f2 * 1.15)) * np.sin(np.pi * t / d) ** .8, at, R.uniform(.3, 1)); at += d * R.uniform(.9, 1.25)
        at += R.uniform(.6, 3.2)
save('bed_town', filt(loop(x), 120, 1900), .5, False)


# ---- music
def pluck(f, d, bright=.5):   # Karplus-Strong string
    p = max(int(SR / f), 2); y = np.zeros(N(d)); buf = filt(np.append(R.uniform(-1, 1, p), np.zeros(8)), None, min(2000 + 6000 * bright, 10000))[:p]; y[:p] = buf; k = .994 if f < 200 else .989
    for i in range(p, len(y), p):
        prev = y[i - p:i]; seg = k * .5 * (prev + np.roll(prev, 1)); e = min(p, len(y) - i); y[i:i + e] = seg[:e]
    return y * np.minimum(np.arange(len(y))[::-1] / 800, 1)


def bow(f, d, g=1.):
    t = T(d); e = np.minimum(t / (d * .3), 1) * np.minimum((d - t) / (d * .35), 1); vib = .004 * np.sin(2 * np.pi * 4.6 * t) * np.minimum(t / 1.2, 1)
    ph = 2 * np.pi * np.cumsum(f * (1 + vib)) / SR
    return sum(np.sin(ph * h + h) * a for h, a in ((1, 1), (2, .45), (3, .28), (4, .14), (5, .08))) * e * g


def room(x, wet=.35):
    e = np.zeros(len(x))
    for d, g in ((.031, .5), (.047, .45), (.083, .4), (.149, .34), (.263, .28), (.431, .2), (.677, .14), (.98, .1)): e += np.roll(x, N(d)) * g
    return x + filt(e, 150, 3200) * wet


def drum(f=62, d=.7): t = T(d); return np.sin(2 * np.pi * (f * t + 26 * (1 - np.exp(-t * 26)) / 26)) * np.exp(-t * 7) + filt(R.standard_normal(len(t)), 80, 900) * np.exp(-t * 34) * .5


def note(n): return 440 * 2 ** ((n - 69) / 12)


def track(name, beats, bpm, chords, scale, density, voice, peak, drone=0., seed=1):
    global R
    R = np.random.default_rng(seed); b = 60 / bpm; total = beats * b; x = np.zeros(N(total)); per = beats // len(chords); wrap = np.zeros(N(total + 8))
    for i, ch in enumerate(chords):
        at = i * per * b
        for k, n in enumerate(ch): put(wrap, bow(note(n), per * b * 1.25, .055 + drone * (k == 0)), at)
        for j in range(per * 2):   # broken chord on the strings
            if j % 8 == 0 or R.random() < density: put(wrap, pluck(note(ch[(j * 2 + j // 4) % len(ch)] + (12 if j % 4 == 3 else 0)), 2.6, .35), max(at + j * b / 2 + R.normal(0, .006), 0), .16)
    pos, n = 0., len(scale) // 2
    while pos < beats - 2:   # a melody that wanders by steps, rests, and comes home at the end of each phrase
        for k in range(R.integers(4, 9)):
            n = int(np.clip(n + R.choice([-2, -1, -1, 1, 1, 2]), 0, len(scale) - 1)); d = R.choice([.5, 1, 1, 1.5, 2])
            if pos < beats - 2: put(wrap, voice(note(scale[n]), d * b), pos * b, .2)
            pos += d
        pos += R.choice([2, 3, 4])
    x += wrap[:len(x)]; x[:len(wrap) - len(x)] += wrap[len(x):]   # tail runs into the beginning, so the loop is seamless
    save(name, room(x), peak, False)


str_v = lambda f, d: pluck(f, max(d * 1.9, 1.6), .8)
bow_v = lambda f, d: bow(f, d * 1.15, .32)
# D dorian by day, slower and lower than a dance; F major in the village; D phrygian in a fight
track('music_day', 96, 66, [(38, 50, 57, 60, 65), (36, 48, 55, 60, 64), (41, 53, 57, 60, 65), (43, 50, 55, 59, 62)] * 2, [62, 64, 65, 67, 69, 71, 72, 74, 76], .45, bow_v, .6, .02, 5)
track('music_village', 96, 84, [(41, 53, 57, 60, 65), (38, 50, 57, 62, 65), (46, 53, 58, 62, 65), (36, 48, 55, 60, 64)] * 2, [65, 67, 69, 70, 72, 74, 77, 79], .7, str_v, .6, 0., 9)
R = np.random.default_rng(4); bpm = 104; b = 60 / bpm; beats = 64; x = np.zeros(N(beats * b)); w = np.zeros(N(beats * b + 6))
for i in range(beats):
    if i % 4 in (0, 3) or R.random() < .3: put(w, drum(58), i * b, .5)
    if i % 2 == 1: put(w, drum(96, .35), (i + .5) * b, .22)
    if i % 8 == 7: [put(w, drum(80, .3), (i + k / 4) * b, .2 + k * .06) for k in range(4)]
for i, r in enumerate((38, 39, 38, 36, 38, 39, 41, 39)):
    for n in (r, r + 7, r + 12, r + 13 if i % 2 else r + 15): put(w, bow(note(n), 8 * b * 1.15, .1), i * 8 * b)
    for j in range(16): put(w, filt(bow(note(r + 12), b * .42, .5), None, 1500), (i * 8 + j / 2) * b, .28 if j % 4 == 0 else .16)
x += w[:len(x)]; x[:len(w) - len(x)] += w[len(x):]; save('music_battle', room(x, .25), .65, False)
