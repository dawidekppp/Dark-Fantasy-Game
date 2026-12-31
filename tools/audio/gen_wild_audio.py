"""Synthesises the sound of the expedition lands: beds per biome and single sounds with a place (original, no samples).
Usage: python3 tools/audio/gen_wild_audio.py assets/audio"""
import sys, os, wave
import numpy as np
from scipy.signal import butter, sosfilt
SR = 22050; OUT = sys.argv[1]; os.makedirs(OUT + '/spot', exist_ok=True); R = np.random.default_rng(80)
N = lambda s: int(s * SR)
T = lambda s: np.arange(N(s)) / SR
def filt(x, lo=None, hi=None, o=2):
    k = 'band' if lo and hi else ('high' if lo else 'low'); return sosfilt(butter(o, [lo, hi] if lo and hi else (lo or hi), k, fs=SR, output='sos'), x)
def noise(s): return R.standard_normal(s if isinstance(s, (int, np.integer)) else N(s))
def put(x, s, at, g=1.):
    i = N(at); e = min(len(x), i + len(s))
    if i < len(x): x[i:e] += s[:e - i] * g
def slow(n, period, lo=0., hi=1.):
    k = max(2, int(n / SR / period)); p = R.random(k); p = np.append(p, p[0]); t = np.linspace(0, k, n, endpoint=False); i = t.astype(int); f = t - i; f = f * f * (3 - 2 * f); return lo + (hi - lo) * (p[i] * (1 - f) + p[i + 1] * f)
def loop(x, fade=2.): m = N(fade); w = np.linspace(0, 1, m); y = x[:-m].copy(); y[:m] = y[:m] * np.sqrt(w) + x[-m:] * np.sqrt(1 - w); return y
def save(name, x, peak=.7, fade=False):
    x = x / (np.abs(x).max() + 1e-9) * peak
    if fade: x[-200:] *= np.linspace(1, 0, 200)
    with wave.open(f'{OUT}/{name}.wav', 'wb') as f: f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR); f.writeframes((x * 32767).astype('<i2').tobytes())
def sweep(f, amp, d): return np.sin(2 * np.pi * np.cumsum(np.interp(np.linspace(0, 1, N(d)), np.linspace(0, 1, len(f)), f)) / SR) * np.interp(np.linspace(0, 1, N(d)), np.linspace(0, 1, len(amp)), amp)
def hall(x, s=2.2, wet=.5):   # A long outdoor echo.
    ir = noise(s) * np.exp(-T(s) * 3.2 / s * 1.6); ir = filt(ir, 200, 3000); n = len(x) + len(ir); y = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n); y /= np.abs(y).max() + 1e-9; y[:len(x)] = y[:len(x)] * wet + x / (np.abs(x).max() + 1e-9); return y
def howl(n, lo, hi, q=6., period=1.6):   # Wind whistling through a gap: a narrow band that wanders.
    out = np.zeros(n); w = noise(n); step = N(.05); pitch = slow(n, period); y1 = y2 = 0.
    from scipy.signal import lfilter, lfilter_zi
    zi = np.zeros(2)
    for i in range(0, n, step):
        f = lo + (hi - lo) * pitch[i]; r = 1 - np.pi * f / q / SR; a = [1, -2 * r * np.cos(2 * np.pi * f / SR), r * r]; seg, zi = lfilter([1 - r], a, w[i:i + step], zi=zi); out[i:i + step] = seg
    return out
L = 22; n = N(L + 2)
nrm = lambda x: x / np.abs(x).max()
# ---- beds
x = nrm(filt(noise(n), 700, 5200)) * slow(n, 2.1, .12, 1) ** 1.8 + nrm(filt(noise(n), 200, 900)) * slow(n, 2.6, .1, .5)
for i in range(420): put(x, filt(noise(.03), 1800, 6000) * np.exp(-T(.03) * 160), R.random() * L, R.uniform(.02, .12))
save('bed_leaves', loop(x), .55)
x = nrm(filt(noise(n), 3500, 8000)) * .10 * slow(n, 3, .6, 1); t = np.arange(n) / SR
for f, m, g in ((5200, 31, .10), (6100, 47, .07), (4400, 23, .06)): x += np.sin(2 * np.pi * f * t) * (np.sin(2 * np.pi * m * t) > .1) * g * slow(n, 4, .1, 1)
for i in range(16):   # Birds with a round, whooping voice.
    b = R.uniform(520, 1300); d = R.uniform(.16, .34); at = R.random() * L; g = R.uniform(.1, .5)
    for j in range(R.integers(2, 6)): put(x, sweep([b, b * 1.5, b * 1.1], [0, 1, 0], d) + .3 * sweep([b * 2, b * 3, b * 2.2], [0, 1, 0], d), at + j * d * 1.25, g)
for i in range(18):
    f = R.uniform(260, 620); at = R.random() * L; g = R.uniform(.08, .25)
    for j in range(R.integers(3, 9)): put(x, np.sin(2 * np.pi * f * T(.05)) * np.exp(-T(.05) * 60), at + j * .09, g)
for i in range(150): f = R.uniform(700, 2000); q = T(.05); put(x, np.sin(2 * np.pi * (f * q + 4000 * q * q)) * np.exp(-q * 70), R.random() * L, R.uniform(.03, .2))
save('bed_jungle', loop(x), .5)
x = nrm(howl(n, 240, 620, 9, 2.2)) * slow(n, 2.7, .1, 1) ** 1.4 + nrm(howl(n, 520, 1150, 14, 1.7)) * .45 * slow(n, 2.1, 0, 1) ** 2 + nrm(filt(noise(n), 40, 220)) * slow(n, 1.9, .25, .8)
save('bed_heights', loop(x), .7)
x = np.zeros(n)
for i in range(5): d = 8.5; q = np.linspace(0, 1, N(d)); put(x, nrm(filt(noise(d), 45, 420)) * np.sin(np.pi * q) ** 1.6 + nrm(filt(noise(d), 900, 4500)) * .16 * np.exp(-((q - .56) / .1) ** 2), i * L / 5, R.uniform(.7, 1))
save('bed_sea', loop(x + nrm(filt(noise(n), 60, 240)) * .2), .7)
x = nrm(filt(noise(n), 1800, 7000)) * .28 * slow(n, 1.3, .1, 1) ** 2 + nrm(howl(n, 110, 260, 7, 2.6)) * slow(n, 3.1, .3, 1)
for f in (43.6, 65.8): x += np.sin(2 * np.pi * f * np.arange(n) / SR + 2 * slow(n, 3)) * slow(n, 3.7, .02, .24)
save('bed_wastes', loop(x), .55)
x = nrm(filt(noise(n), 90, 420)) * .28 * slow(n, 3.4, .3, 1) + nrm(filt(noise(n), 900, 3000)) * .10 * slow(n, 2.7, 0, 1) ** 2
for i in range(9): d = R.uniform(.9, 2.2); f = R.uniform(60, 130); q = T(d); grain = (np.sin(2 * np.pi * np.cumsum(f * (1 + .35 * np.sin(q * R.uniform(3, 7)))) / SR) > .86) * 1.; put(x, filt(grain, 180, 900) * np.sin(np.pi * q / d), R.random() * L, R.uniform(.2, .6))
for i in range(5): b = R.uniform(1500, 2400); put(x, hall(sweep([b, b * .92, b * .7], [0, 1, .5, 0], .8), 1.8, .8), R.random() * (L - 3), R.uniform(.05, .16))
save('bed_hoar', loop(x), .5)
x = nrm(filt(noise(n), 1200, 6500)) * .30 * slow(n, 1.5, .1, 1) ** 1.6
for i in range(5):   # Larks, high up.
    at = R.random() * L; g = R.uniform(.12, .35)
    for j in range(R.integers(14, 34)): b = R.uniform(2600, 4800); put(x, sweep([b, b * R.uniform(.8, 1.25)], [0, 1, 0], .055), at + j * .075, g)
save('bed_downs', loop(x), .45)
x = nrm(filt(noise(n), 80, 300)) * .06
for i in range(46): f = R.uniform(900, 2300); put(x, hall(np.sin(2 * np.pi * (f * T(.05) + 5000 * T(.05) ** 2)) * np.exp(-T(.05) * 90), 1.3, .9), R.random() * (L - 1), R.uniform(.1, .7))
save('bed_drips', loop(x), .45)
# ---- one place in the world
def S(name, x, peak=.7): save('spot/' + name, x, peak, True)
b = np.zeros(N(2.2)); [put(b, sweep([395, 388, 360], [0, 1, .8, 0], d), at) for at, d in ((0, .5), (.85, .16), (1.08, .16), (1.32, .75))]; S('owl', hall(b, 2., .45), .6)
b = sweep([1250, 1750, 820], [0, 1, .7, 0], .7) + .4 * filt(noise(.7), 1200, 3800) * np.sin(np.pi * T(.7) / .7); S('screech', hall(b, 2.4, .5), .55)
q = T(1.9); g = (np.sin(2 * np.pi * np.cumsum(55 + 40 * np.sin(q * 2.1) + 16 * np.sin(q * 7)) / SR) > .8) * 1.; S('creak', filt(g, 160, 1100) * np.sin(np.pi * q / 1.9) ** .8, .6)
b = np.zeros(N(.7)); [put(b, filt(noise(.05), 500, 4200) * np.exp(-T(.05) * 110), at, a) for at, a in ((0, 1), (.045, .5), (.16, .28), (.31, .15))]; S('snap', hall(b, .9, .8), .6)
b = np.zeros(N(4.)); [put(b, (np.sin(2 * np.pi * R.uniform(90, 330) * T(.2)) + .8 * filt(noise(.2), 300, 2400)) * np.exp(-T(.2) * 34), R.beta(1.4, 2.6) * 3.6, R.uniform(.15, 1)) for i in range(48)]; S('rockfall', hall(b, 2., .8), .75)
b = np.zeros(N(1.2)); [put(b, np.sin(2 * np.pi * (f * T(.06) + 5500 * T(.06) ** 2)) * np.exp(-T(.06) * 75), at, a) for f, at, a in ((1150, 0, 1), (1500, .11, .4))]; S('drip', hall(b, 1.6, .7), .5)
b = np.zeros(N(2.)); [put(b, sweep([340 + 60 * i, 720 + 70 * i, 420], [0, 1, 0], .2), i * .24, .5 + .1 * i) for i in range(6)]; S('whoop', hall(b, 1.8, .5), .55)
q = T(4.4); f = 52 + 18 * np.sin(np.pi * q / 4.4); v = np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) + .5 * np.sin(4 * np.pi * np.cumsum(f) / SR); S('groan', hall(filt(v, 50, 340) * np.sin(np.pi * q / 4.4) ** 1.6, 3.4, .5), .7)
q = T(3.6); S('ice_crack', hall(sum(np.sin(2 * np.pi * (f0 * q + 700 * np.exp(-q * 14) / 14)) * np.exp(-q * k) for f0, k in ((310, 5), (520, 7), (190, 4))) + filt(noise(3.6), 1500, 7000) * np.exp(-q * 40), 3., .6), .7)
b = np.zeros(N(2.)); [put(b, sweep([2900, 2500], [0, 1, 0], .5), at, 1) for at in (0, .55)]; S('hawk', hall(b + 0 * b, 1.8, .4), .45)
b = np.zeros(N(1.6)); [put(b, filt(noise(.09), 700, 5000) * np.sin(np.pi * T(.09) / .09), i * .085, 1 - i * .05) for i in range(15)]; S('wings', b, .5)
x = noise(n); S('steam', loop(nrm(filt(x, 1400, 7500)) * slow(n, .8, .35, 1) + nrm(filt(noise(n), 60, 260)) * slow(n, .5, .2, .7)), .5)
t = np.arange(n) / SR; S('hum', loop(sum(np.sin(2 * np.pi * f * t + slow(n, 2) * 3) * slow(n, 2.5, .15, 1) * a for f, a in ((174.6, .5), (261.6, .5), (349.2, .35), (523.3, .18), (784.9, .07)))), .4)
S('hollow_wind', loop(nrm(howl(n, 90, 210, 10, 2.4)) * slow(n, 2.4, .25, 1) + nrm(filt(noise(n), 40, 180)) * .4), .6)
x = nrm(filt(noise(n), 250, 3800)) * slow(n, .4, .75, 1) + nrm(filt(noise(n), 60, 280)) * .5
for i in range(700): f = R.uniform(300, 1500); put(x, np.sin(2 * np.pi * f * T(.05)) * np.exp(-T(.05) * 60), R.random() * L, R.uniform(.03, .28))
S('stream', loop(x), .55)
