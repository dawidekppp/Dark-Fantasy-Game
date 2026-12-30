"""Synthesises the shop and kitchen sounds. python3 tools/audio/gen_shop_audio.py assets/audio/shop"""
import numpy as np, sys, os, wave
SR = 22050; OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True); rng = np.random.default_rng(3)
t = lambda s: np.arange(int(SR * s)) / SR
def lp(x, f):
    a = np.exp(-2 * np.pi * f / SR); y = np.empty_like(x); s = 0.
    for i, v in enumerate(x): s = a * s + (1 - a) * v; y[i] = s
    return y
nz = lambda s: rng.standard_normal(int(SR * s)); hp = lambda x, f: x - lp(x, f)
def put(b, x, at):
    i = int(at * SR); n = min(len(x), len(b) - i); b[i:i + n] += x[:n]
def save(n, x, g=.7):
    x = x / np.abs(x).max() * g; k = int(.004 * SR); x[-k:] *= np.linspace(1, 0, k)
    with wave.open(f'{OUT}/{n}.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())
ring = lambda fs, d, s: sum(a * np.sin(2 * np.pi * f * t(s)) * np.exp(-t(s) * d * (1 + i * .5)) for i, (f, a) in enumerate(fs))
def knock(f, d, s=.18, n=.5): return ring([(f, 1), (f * 2.3, .4), (f * 3.9, .2)], d, s) + n * lp(nz(s), 1800) * np.exp(-t(s) * d * 1.6)
b = np.zeros(int(.55 * SR))
for i in range(7): put(b, ring([(rng.uniform(3100, 5200), 1), (rng.uniform(6000, 8200), .6)], 26, .25) * rng.uniform(.4, 1), rng.uniform(0, .26))
save('coins', b, .5)
save('chop', knock(210, 38) + .5 * hp(nz(.18), 2500) * np.exp(-t(.18) * 90), .8); save('place', knock(150, 30, .2, .35), .55); save('crate', np.concatenate([knock(120, 20, .16, .9), knock(95, 16, .3, .7)]), .7)
save('pickup', lp(nz(.16), 1500) * np.sin(np.pi * np.clip(t(.16) / .16, 0, 1)) ** 2 + .25 * knock(260, 40, .16, 0), .4)
b = np.zeros(int(.9 * SR)); s = t(.7); put(b, lp(np.sign(np.sin(2 * np.pi * np.cumsum(70 + 45 * np.sin(s * 5) + 12 * rng.standard_normal(len(s)).cumsum() / 60) / SR)), 900) * np.sin(np.pi * s / .7) ** 1.5 * .4, 0); put(b, knock(105, 22, .3, .6), .55); save('door', b, .5)
s = t(.6); save('splash', (lp(nz(.6), 2600) * np.exp(-s * 7) + .6 * sum(np.sin(2 * np.pi * (f + 500 * s) * s) * np.exp(-((s - o) * 26) ** 2) for f, o in ((420, .12), (560, .22), (380, .33)))) * np.minimum(s * 60, 1), .5)
s = t(1.1); save('sizzle', hp(nz(1.1), 2600) * np.exp(-s * 2.6) * (.7 + .3 * np.abs(lp(nz(1.1), 30)) * 9), .4)
save('bell', ring([(1180, 1), (2790, .5), (4620, .3)], 3.6, 1.3), .4); s = t(.35); save('page', hp(lp(nz(.35), 5000), 900) * np.sin(np.pi * s / .35) * (.6 + .4 * np.sin(s * 60)), .35)
b = np.zeros(int(.6 * SR)); [put(b, lp(nz(.09), 1700) * np.exp(-t(.09) * 45), x) for x in (0, .17, .33)]; save('eat', b, .45)
