"""Synthesises every sound in the game (original, no samples). Usage: python3 tools/audio/gen_audio.py assets/audio"""
import sys, os, wave
import numpy as np
from scipy.signal import butter, sosfilt
SR = 22050; OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True); R = np.random.default_rng(7)
def filt(x, lo=None, hi=None, o=2):
    if lo and hi: s = butter(o, [lo, hi], 'band', fs=SR, output='sos')
    elif lo: s = butter(o, lo, 'high', fs=SR, output='sos')
    else: s = butter(o, hi, 'low', fs=SR, output='sos')
    return sosfilt(s, x)
def noise(n): return R.standard_normal(n)
def slow(n, period, lo=0., hi=1.):
    k = max(2, int(n / SR / period)); p = R.random(k); p = np.append(p, p[0]); t = np.linspace(0, k, n, endpoint=False); i = t.astype(int); f = t - i; f = f * f * (3 - 2 * f); return lo + (hi - lo) * (p[i] * (1 - f) + p[i + 1] * f)
def loop(x, fade=1.5):
    m = int(fade * SR); w = np.linspace(0, 1, m); y = x[:-m].copy(); y[:m] = y[:m] * np.sqrt(w) + x[-m:] * np.sqrt(1 - w); return y
def save(name, x, peak=.8):
    x = x / (np.abs(x).max() + 1e-9) * peak
    with wave.open(f'{OUT}/{name}.wav', 'wb') as f: f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR); f.writeframes((x * 32767).astype('<i2').tobytes())
def N(s): return int(s * SR)
def tone(f, d, a=.01, r=None, vib=0):
    t = np.arange(N(d)) / SR; e = np.minimum(t / a, 1) * np.exp(-t * (r or 4 / d)); return np.sin(2 * np.pi * f * t + vib * np.sin(2 * np.pi * 5 * t)) * e
def put(x, s, at, g=1.):
    i = int(at * SR); e = min(len(x), i + len(s))
    if i < len(x): x[i:e] += s[:e - i] * g
L = 16
n = N(L + 1.5); w = noise(n)
save('bed_wind', loop(filt(w, 60, 380) * slow(n, 2.3, .25, 1) ** 1.5 + filt(noise(n), 500, 1400) * slow(n, 1.7, 0, .4) ** 2), .75)
x = filt(noise(n), 900, 7000) * .5 + filt(noise(n), 200, 900) * .25
for i in range(900): put(x, filt(noise(400), 1500, 6000) * np.exp(-np.arange(400) / 60), R.random() * L, R.random() * .9)
save('bed_rain', loop(x), .6)
x = np.zeros(n)
for i in range(6):
    d = 5.; t = np.arange(N(d)) / SR; e = np.sin(np.pi * np.clip(t / d, 0, 1)) ** 2 * (1 + .8 * np.exp(-((t - 2.2) / .5) ** 2)); put(x, filt(noise(N(d)), 120, 2600) * e, i * L / 6 + R.random() * .6, R.uniform(.6, 1))
save('bed_shore', loop(x + filt(noise(n), 60, 300) * .25), .75)
x = filt(noise(n), 300, 2400) * slow(n, .5, .6, 1)
for i in range(500): f = R.uniform(350, 1100); put(x, tone(f, .07, .004), R.random() * L, R.random() * .7)
save('bed_river', loop(x), .55)
x = filt(noise(n), 2000, 5000) * .012
for i in range(26):
    at, f, k = R.random() * L, R.uniform(2100, 4600), R.integers(2, 7); g = R.uniform(.12, .8) ** 1.6; st = R.uniform(.09, .2)
    for j in range(k):
        t = np.arange(N(.1)) / SR; s = np.sin(2 * np.pi * (f * t + R.uniform(-3500, 3500) * t * t)) * np.sin(np.pi * t / .1) ** 1.5; put(x, s, at + j * st, g)
save('bed_birds', loop(x), .5)
x = np.zeros(n)
for f, p, g in ((4100, .62, .5), (4650, .83, .35), (3800, 1.21, .4)):
    for i in range(int(L / p) + 1):
        for j in range(4): put(x, tone(f, .035, .006, 60), i * p + j * .045, g * R.uniform(.7, 1))
for i in range(3):
    at = R.random() * (L - 2)
    for d, q in ((0, 1), (.55, .8), (.75, .9), (.95, .7)): t = np.arange(N(.42)) / SR; put(x, np.sin(2 * np.pi * (370 - 40 * t) * t) * np.sin(np.pi * t / .42) ** 1.2, at + d, q * .8)
save('bed_night', loop(x), .4)
t = np.arange(n) / SR; x = filt(noise(n), 40, 160) * slow(n, 3, .3, 1)
for f in (55, 58.3, 82.4): x += np.sin(2 * np.pi * f * t + 2 * slow(n, 4)) * slow(n, 3.3, 0, .35)
for i in range(7): d = R.uniform(.8, 1.8); s = np.arange(N(d)) / SR; f = R.uniform(120, 240); put(x, filt(np.sign(np.sin(2 * np.pi * (f * s + 14 * np.sin(s * 9)))) * np.sin(np.pi * s / d) ** 3, 150, 900), R.random() * L, .25)
save('bed_dark', loop(x), .6)
x = filt(noise(n), 100, 500) * .1
for i in range(70): f = R.uniform(140, 420); s = np.arange(N(.12)) / SR; put(x, np.sin(2 * np.pi * (f * s + 900 * s * s)) * np.exp(-s * 30), R.random() * L, R.random() * .7)
for i in range(26):
    at, f = R.random() * L, R.uniform(95, 190)
    for j in range(R.integers(3, 9)): put(x, filt(np.sign(tone(f, .06, .01, 25)) * np.exp(-np.arange(N(.06)) / 500), 200, 1500), at + j * .065, .35)
save('bed_swamp', loop(x), .5)
def step(name, lo, hi, d, k, grit=0, thump=0):
    m = N(d); e = np.minimum(np.arange(m) / 60, 1) * np.exp(-np.arange(m) / SR * k); x = filt(noise(m), lo, hi) * e
    for i in range(grit): put(x, filt(noise(300), 1200, 7000) * np.exp(-np.arange(300) / 50), R.random() * d * .6, R.random() * .8)
    if thump: x += tone(thump, d, .003, 32) * .5
    save(name, x, .8)
step('step_grass', 500, 4200, .24, 22, 10, 85); step('step_stone', 700, 5200, .16, 48, 6, 130); step('step_snow', 300, 2600, .32, 13, 26, 70); step('step_mud', 120, 1100, .34, 12, 0, 75); step('step_water', 350, 3600, .5, 8, 14)
m = N(6); t = np.arange(m) / SR; x = filt(noise(m), 25, 190) * np.exp(-t * .75) * (1 + slow(m, .3)) + filt(noise(m), 200, 2400) * np.exp(-t * 7) * .6; save('thunder', x * np.minimum(t / .02, 1), .9)
x = np.zeros(N(5))
for i, f in enumerate((146.8, 220, 293.7, 349.2)):
    for h, g in ((1, 1), (2.01, .35), (3.02, .14)): put(x, tone(f * h, 3.6, .02, 1.5), i * .17, g * .5)
save('discover', x, .6)
# slow modal drone with sparse bell notes, 64 s
T = 64; n = N(T + 1.5); t = np.arange(n) / SR; x = np.zeros(n); D = [36.71, 73.42, 110., 146.83]
for s, ch in enumerate(((1, 1.498, 2.0), (.8909, 1.335, 1.782), (.7937, 1.189, 1.5), (.8909, 1.335, 2.0))):
    c = (s + .5) * T / 4; env = np.exp(-((((t - c + T / 2) % T) - T / 2) / 7.2) ** 4)
    for r in ch:
        for k, g in ((1, 1), (2, .5), (3, .2), (4, .1)):
            for det in (-.35, .3): x += np.sin(2 * np.pi * (73.42 * r * k + det) * t + k) * g * env * .1 * (1 + .3 * np.sin(2 * np.pi * .13 * t + r * k))
sc = np.array([293.66, 329.63, 349.23, 440, 466.16, 587.33])
for i in range(17):
    f = R.choice(sc); at = i * T / 17 + R.uniform(0, 1.5)
    for h, g in ((1, 1), (2.0, .3), (2.76, .12)): put(x, tone(f * h, 6, .015, .9), at, g * .085)
x += filt(noise(n), 200, 900) * .012 * slow(n, 5)
e = np.zeros(n)
for d, g in ((.21, .4), (.37, .33), (.53, .27), (.79, .2), (1.13, .14)): e += np.roll(x, N(d)) * g
save('music_hollow', loop(x + e), .75)
