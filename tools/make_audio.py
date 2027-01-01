"""Sintetizza suoni e musiche provvisori in assets/audio/placeholder.
Uso: python tools/make_audio.py [nome ...]      (serve numpy, scipy, ffmpeg)"""
import subprocess, sys, zlib
from multiprocessing import Pool
from pathlib import Path
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve

SR = 44100
OUT = Path(__file__).resolve().parent.parent / 'assets' / 'audio' / 'placeholder'
rng = np.random.default_rng(1)

# ------------------------------------------------------------------ mattoni
def T(d): return np.arange(int(d * SR)) / SR
def hz(m): return 440.0 * 2 ** ((m - 69) / 12)
def noise(d): return rng.uniform(-1, 1, int(d * SR))
def filt(x, lo=None, hi=None, order=2):
    """lo: taglia sotto; hi: taglia sopra."""
    if lo: x = sosfilt(butter(order, lo, 'high', fs=SR, output='sos'), x)
    if hi: x = sosfilt(butter(order, min(hi, SR * .45), 'low', fs=SR, output='sos'), x)
    return x
def env(d, a=.005, k=6.0):
    """Attacco lineare e decadimento esponenziale, chiuso a zero."""
    t = T(d); e = np.minimum(t / max(a, 1e-4), 1) * np.exp(-k * t / d)
    r = min(len(t), int(.01 * SR)); e[-r:] *= np.linspace(1, 0, r); return e
def adsr(d, a, r):
    t = T(d); return np.clip(t / a, 0, 1) * np.clip((d - t) / r, 0, 1)
def sweep(d, f0, f1, k=5.0):
    t = T(d); f = f1 + (f0 - f1) * np.exp(-k * t / d); return np.sin(2 * np.pi * np.cumsum(f) / SR)
def tone(f, d, ph=0.0): return np.sin(2 * np.pi * f * T(d) + ph)
def saw(f, d, ph=0.0):
    dt = f / SR; p = (ph + f * T(d)) % 1.0; y = 2 * p - 1
    a = p < dt; b = p > 1 - dt
    u = p[a] / dt; y[a] -= u + u - u * u - 1
    u = (p[b] - 1) / dt; y[b] -= u * u + u + u + 1
    return y
def bell(f, d, k=5.0, bright=1.0):
    y = sum(a * tone(f * r, d) * np.exp(-k * q * T(d) / d)
            for r, a, q in [(1, 1, 1), (2.0, .5, 1.5), (2.76, .35 * bright, 2.2), (5.4, .22 * bright, 3.5), (8.93, .1 * bright, 5)])
    return y * np.minimum(T(d) / .002, 1)
def mix(d, *parts):
    """parts: (inizio, segnale, volume)"""
    y = np.zeros(int(d * SR))
    for at, s, g in parts:
        i = int(at * SR); n = min(len(s), len(y) - i)
        if n > 0: y[i:i + n] += s[:n] * g
    return y
def drive(x, g): return np.tanh(x * g) / np.tanh(g)
def space(x, d=1.2, wet=.25, lo=250, hi=7000):
    """Riverbero stereo."""
    if x.ndim == 1: x = np.stack([x, x])
    out = []
    for c in range(2):
        ir = filt(noise(d) * np.exp(-6.5 * T(d) / d), lo, hi); ir /= np.sqrt((ir ** 2).sum())
        dry = np.concatenate([x[c], np.zeros(len(ir) - 1)])
        out.append(dry + wet * fftconvolve(x[c], ir))
    return np.array(out)
def swish(d, f0, f1, width=.6, peak=.4):
    """Fruscio: rumore in una banda che si sposta."""
    n = noise(d); t = T(d) / d; y = np.zeros_like(n); bands = np.geomspace(f0, f1, 7)
    for i, f in enumerate(bands):
        w = np.exp(-((t * 6 - i) / 1.1) ** 2); y += filt(n, f * (1 - width / 2), f * (1 + width / 2)) * w
    return y * np.where(t < peak, t / peak, (1 - t) / (1 - peak)) ** 1.3
def boom(d, f0=150, f1=38): return sweep(d, f0, f1, 9) * env(d, .002, 6)
def crack(d, lo=900, hi=9000): return filt(noise(d), lo, hi) * env(d, .001, 9)
def shimmer(notes, step, d, k=5, bright=1.0):
    L = step * len(notes) + d
    return mix(L, *[(i * step, bell(hz(n), d, k, bright), .5) for i, n in enumerate(notes)])
def chord(notes, d, a=.01, r=.3, hi=4000, det=.006):
    y = sum(saw(hz(n) * (1 + s * det), d, rng.random()) for n in notes for s in (-1, -.4, .3, 1))
    return filt(y, None, hi) * adsr(d, a, r) / len(notes) ** .5 / 2

# ------------------------------------------------------------------ effetti: nome -> (segnale, livello dB)
def clash_base(d=.9):
    metal = sum(tone(f, d, rng.random() * 6) * np.exp(-q * T(d)) for f, q in [(523, 9), (811, 11), (1237, 14), (1873, 17), (2741, 22)])
    return mix(d, (0, boom(.55, 190, 36), 1.1), (0, crack(.22), .7), (0, metal, .13), (.01, filt(noise(.5), 80, 700) * env(.5, .002, 7), .8))
def fx_card(kind):
    r = rng.uniform(.92, 1.08)
    if kind == 'draw': return mix(.34, (0, swish(.2, 1800 * r, 6500 * r), 1), (.17, crack(.05, 1500, 7000), .5))
    if kind == 'place': return mix(.32, (0, crack(.05, 700, 6000), .8), (0, sweep(.2, 210 * r, 70, 8) * env(.2, .001, 7), 1.0), (.015, filt(noise(.12), 200, 1800) * env(.12, .001, 7), .7))
SFX = {
 'intro_swoosh': lambda: (space(mix(2.6, (0, swish(1.15, 220, 7500, .9, .62), 1.2), (.1, swish(1.0, 5200, 500, .7, .5), .5), (0, sweep(.8, 55, 260, -2.4) * adsr(.8, .55, .12), .35),
     (.62, boom(1.3, 120, 30), .9), (.66, chord([50, 57, 62, 69], 1.7, .05, 1.5, 2600), .3), (.68, shimmer([81, 86, 88, 93, 98], .07, 1.0, 4), .22)), 2.4, .45, 120), -15),
 'ui_click': lambda: (mix(.1, (0, sweep(.05, 2400, 1300) * env(.05, .001, 6), .8), (0, crack(.015, 3000, 12000), .5)), -23),
 'ui_error': lambda: (filt(mix(.32, (0, saw(150, .11) * adsr(.11, .005, .02), 1), (.15, saw(112, .15) * adsr(.15, .005, .04), 1)), 90, 1800), -23),
 'card_hover': lambda: (mix(.06, (0, tone(2100, .04) * env(.04, .002, 6), 1), (0, crack(.01, 4000, 12000), .3)), -33),
 'card_select': lambda: (mix(.22, (0, sweep(.08, 700, 1250) * env(.08, .002, 4), .7), (.03, bell(1568, .18, 7), .3), (0, crack(.03, 1500, 8000), .4)), -24),
 **{f'card_draw_{i}': lambda: (fx_card('draw'), -22) for i in (1, 2, 3)},
 **{f'card_place_{i}': lambda: (fx_card('place'), -19) for i in (1, 2, 3)},
 'card_flip': lambda: (space(mix(.9, (0, swish(.32, 900, 6000), 1), (.2, crack(.05, 900, 7000), .6), (.2, shimmer([74, 81, 86, 93], .045, .5, 6), .35)), .8, .25), -19),
 'flow': lambda: (space(mix(1.1, (0, swish(.8, 450, 3800, .7, .55), .9), *[(t, bell(f, .4, 7), .35) for t, f in ((.15, 587), (.375, 784), (.6, 1175))]), .7, .25, 200), -22),
 'card_burn': lambda: (space(mix(1.0, (0, swish(.95, 300, 2600, .9, .15), 1), (0, filt(noise(.9), 60, 260) * env(.9, .02, 4), 1.2),
     (.05, filt(np.where(rng.random(int(.8 * SR)) > .9985, 1.0, 0.0) * rng.uniform(.3, 1, int(.8 * SR)), 1200, 9000) * env(.8, .01, 3), 5)), .6, .15), -21),
 'token_spend': lambda: (space(mix(.5, *[(i * .045, bell(f, .3, 7), .5) for i, f in enumerate([2637, 2093, 1760])]), .5, .2, 600), -25),
 'token_recover': lambda: (space(shimmer([74, 77, 81, 86, 89, 93, 98], .055, .5, 6), 1.0, .3, 500), -22),
 'turn_start': lambda: (space(mix(1.7, (0, sum(tone(f, 1.7, i) * np.exp(-q * T(1.7)) for i, (f, q) in enumerate([(73.4, 2), (110.6, 2.6), (164, 3.2), (233, 4), (311, 5), (427, 6.5)])) * np.minimum(T(1.7) / .008, 1), .5),
     (0, crack(.06, 200, 2500), .5), (0, swish(.5, 300, 1800), .4)), 1.8, .35, 80), -18),
 **{f'clash_{i}': lambda: (space(clash_base(), .9, .25, 120), -12) for i in (1, 2, 3)},
 'clash_blue': lambda: (space(mix(1.1, (0, clash_base(), .8), (.02, filt(noise(.9), 500, 3800) * env(.9, .01, 5), .8), (.03, shimmer([93, 88, 96, 91, 100], .035, .45, 7, 1.4), .45)), 1.2, .35, 150), -12),
 'clash_red': lambda: (space(drive(mix(1.2, (0, boom(.9, 170, 30), 1.4), (0, filt(noise(1.1), 60, 1300) * env(1.1, .004, 5), 1.6), (0, crack(.25, 700, 8000), .9)), 2.2), 1.0, .2, 90), -12),
 'clash_green': lambda: (space(mix(1.0, (0, boom(.6, 130, 42), 1.3), *[(a, filt(noise(.09), 350 * r, 2200 * r) * env(.09, .001, 8), 1.6) for a, r in [(0, 1), (.035, 1.4), (.08, .8), (.13, 1.2)]],
     (0, sum(tone(f, .3) * np.exp(-22 * T(.3)) for f in (287, 431, 702)), .5), (.12, swish(.6, 250, 900), .7)), .8, .2, 100), -12),
 'clash_white': lambda: (space(mix(1.7, (0, clash_base(), .7), (.02, chord([74, 78, 81, 86, 90], 1.4, .02, 1.1, 5200), .5), (.02, shimmer([86, 90, 93, 98, 102], .05, .8, 5), .4)), 2.0, .45, 180), -12),
 'clash_draw': lambda: (space(mix(.7, (0, boom(.35, 140, 45), 1), (0, crack(.08, 300, 2500), .7), (.13, boom(.45, 110, 38), 1), (.13, crack(.08, 250, 1800), .6)), .7, .2, 100), -14),
 'void_shield': lambda: (space(mix(1.1, (0, sweep(.7, 260, 640, 3) * adsr(.7, .01, .5), .5), (0, sweep(.7, 391, 958, 3) * adsr(.7, .01, .5), .3), (0, crack(.05, 1500, 9000), .6),
     (.02, sum(tone(f, .9, f) * np.exp(-q * T(.9)) for f, q in [(1864, 6), (2489, 7), (3322, 9), (4699, 12)]), .25)), 1.4, .4, 200), -16),
 'open_hit': lambda: (space(mix(.8, (0, filt(sweep(.28, 2600, 180, 5) + .5 * saw(180, .28), 120, 6000) * env(.28, .002, 4), .8), (.18, boom(.45, 160, 40), 1), (.18, crack(.15, 600, 7000), .6)), .7, .2, 120), -14),
 'attack_medium': lambda: (space(drive(mix(1.0, (0, filt(sweep(.35, 2200, 120, 5) + .5 * saw(130, .35), 100, 6000) * env(.35, .002, 4), .8), (.08, boom(.6, 180, 36), 1.3), (.08, crack(.2, 500, 8000), .8), (.08, filt(noise(.7), 80, 900) * env(.7, .003, 6), .9)), 1.6), 1.0, .28, 100), -12),
 'attack_charge': lambda: (space(mix(1.0, (0, swish(.95, 250, 6000, .8, .93), 1), (0, sweep(.95, 70, 520, -2.5) * adsr(.95, .7, .03), .5), (0, filt(saw(73.4, .95) + saw(74.3, .95), 60, 900) * adsr(.95, .8, .03), .35)), .7, .2, 150), -17),
 'attack_big': lambda: (space(drive(mix(1.9, (0, boom(1.4, 210, 27), 1.7), (0, filt(noise(1.7), 40, 1500) * env(1.7, .003, 5), 1.6), (0, crack(.35, 600, 10000), 1), (0, filt(saw(55, 1.0) + saw(55.6, 1.0) + saw(82.4, 1.0), 50, 1800) * env(1.0, .003, 4), .5), (.3, boom(.7, 120, 32), .8), (.38, crack(.2, 400, 4000), .5)), 2.0), 1.8, .32, 80), -10),
 'attack_cosmic_charge': lambda: (space(mix(2.75, (0, swish(2.7, 120, 7000, .9, .96), .9), (0, sweep(2.7, 36, 330, -3) * adsr(2.7, 2.2, .04), .6),
     (0, chord([38, 45, 50, 57, 62, 65, 69], 2.7, 2.4, .05, 2600), .8), (0, tone(41, 2.7) * (.6 + .4 * np.sin(2 * np.pi * 9 * T(2.7) ** 1.4)) * adsr(2.7, .6, .04), .7),
     *[(1.2 + i * .1, bell(hz(n), .5, 6), .12 + i * .012) for i, n in enumerate([74, 77, 81, 84, 86, 89, 93, 96, 98, 101, 105, 108, 110, 113])]), 1.4, .35, 90), -14),
 'attack_cosmic': lambda: (space(drive(mix(4.6, (0, boom(3.0, 240, 22), 2), (0, filt(noise(4.2), 30, 1100) * env(4.2, .004, 5), 2), (0, crack(.6, 500, 12000), 1.1), (.05, filt(noise(3.6), 2500, 12000) * env(3.6, .02, 5), .4),
     (0, chord([38, 50, 57, 62, 66, 69, 74, 78, 81], 4.2, .02, 3.2, 4200), 1.1), (.45, boom(1.2, 130, 26), 1), (.95, boom(1.0, 110, 26), .7), (.5, shimmer([98, 93, 90, 86, 81, 78, 74, 69], .13, 1.4, 4, 1.3), .45)), 1.7), 3.2, .5, 70), -9),
 'advantage': lambda: (space(shimmer([81, 88, 93], .05, .4, 6, 1.3), .7, .25, 500), -23),
 'supremacy': lambda: (space(mix(2.0, (0, chord([62, 69, 74, 78, 81], 1.8, .06, 1.2, 3800), .8), (0, boom(.8, 100, 34), .7), (.05, shimmer([86, 93, 98], .08, 1.0, 4), .3)), 2.2, .45, 150), -15),
 'vendetta': lambda: (space(drive(mix(1.0, (0, swish(.22, 1500, 9000, .5, .8), 1.4), (.18, sum(tone(f, .7, f) * np.exp(-8 * T(.7)) for f in (1480, 2217, 3140, 4410)), .4),
     (.18, filt(saw(98, .6) + saw(103.8, .6) + saw(138.6, .6), 80, 1600) * env(.6, .005, 5), .5), (.18, boom(.5, 150, 36), .8)), 1.8), 1.0, .3, 120), -13),
 'effect': lambda: (space(mix(.9, (0, swish(.5, 700, 5000), .5), (.02, shimmer([69, 76, 81, 85, 88], .05, .5, 5), .6), (0, sweep(.5, 220, 660, 3) * adsr(.5, .05, .35), .25)), 1.2, .35, 250), -19),
 'summon': lambda: (space(mix(1.3, (0, swish(.75, 200, 3500, .8, .85), 1), (0, sweep(.75, 60, 240, -2.2) * adsr(.75, .4, .05), .5), (.7, boom(.5, 180, 40), 1), (.7, shimmer([74, 81, 86], .04, .5, 5), .4)), 1.4, .35, 120), -15),
 'marker_good': lambda: (space(mix(.7, (0, bell(hz(74), .4, 5, .5), .6), (.09, bell(hz(81), .55, 5, .5), .7), (0, sweep(.15, 90, 60) * env(.15, .002, 5), .5)), .8, .25, 250), -18),
 'marker_bad': lambda: (space(mix(.75, (0, filt(saw(hz(57), .25), 80, 1100) * env(.25, .005, 4), .7), (.11, filt(saw(hz(51), .5) + saw(hz(51) * 1.01, .5), 60, 900) * env(.5, .005, 4), .6), (.11, boom(.4, 90, 36), .6)), .8, .25, 150), -18),
 'pack_charge': lambda: (space(mix(1.0, (0, swish(.95, 260, 7500, .8, .94), 1), (0, sweep(.95, 62, 540, -2.6) * adsr(.95, .75, .03), .55), (0, chord([50, 57, 62, 69], .95, .85, .04, 2600), .5),
     *[(.95 * (1 - (1 - i / 15) ** 1.7), crack(.035, 1200, 8000), .25 + .03 * i) for i in range(15)], *[(a, boom(.2, 110, 45), .7) for a in (0, .36, .62, .79)]), .5, .2, 150), -16),
 'pack_open': lambda: (space(mix(1.6, (0, crack(.16, 1400, 12000), 1), (0, swish(.3, 2500, 9000, .9, .25), 1.1), (0, boom(.7, 190, 36), 1.3), (.03, chord([62, 69, 74, 78, 81], 1.3, .01, 1.0, 5200), .7),
     (.06, shimmer([86, 90, 93, 98, 102, 105], .045, .8, 5), .45)), 1.6, .35, 150), -13),
 'pack_open_rare': lambda: (space(drive(mix(2.6, (0, crack(.2, 1200, 12000), 1), (0, swish(.35, 2500, 9000, .9, .25), 1.1), (0, boom(1.1, 220, 30), 1.7), (.03, chord([50, 57, 62, 66, 69, 74], .5, .01, .3, 4800), .8),
     (.34, chord([55, 62, 67, 71, 74, 79, 83], 2.1, .02, 1.7, 6000), 1.0), (.34, boom(.8, 150, 34), .9), (.1, shimmer([86, 90, 93, 98, 102, 105, 107, 110], .05, 1.3, 4, 1.3), .5)), 1.3), 2.4, .42, 130), -12),
 'crumble_uncommon': lambda: (space(mix(.8, (0, crack(.14, 1800, 12000), .8), (0, boom(.3, 170, 50), .6), *[(a, bell(f, .4, 7, 1.5), .3) for a, f in ((.01, 2093), (.05, 2794), (.09, 2349))]), .7, .25, 400), -18),
 'crumble_rare': lambda: (space(mix(1.2, (0, crack(.22, 1300, 12000), 1), (0, boom(.6, 190, 40), 1.1), (0, swish(.5, 5000, 900, .9, .1), .6),
     *[(i * .035, bell(f, .6, 6, 1.6), .3) for i, f in enumerate((1760, 2637, 2217, 3322, 2960, 3520))]), 1.2, .32, 250), -15),
 'crumble_secret': lambda: (space(drive(mix(1.7, (0, crack(.35, 900, 12000), 1.1), (0, boom(1.2, 230, 28), 1.7), (0, swish(.8, 6000, 500, .9, .1), .8), (.02, chord([50, 57, 62, 65, 69], 1.3, .01, 1.0, 3800), .6),
     *[(i * .04, bell(f, .8, 5, 1.7), .3) for i, f in enumerate((1480, 2217, 2960, 1976, 3322, 2637, 3951, 4435))]), 1.4), 1.9, .4, 150), -13),
 'shards_uncommon': lambda: (space(shimmer([81, 86, 90, 93, 98], .05, .6, 5), 1.0, .3, 350), -18),
 'shards_rare': lambda: (space(mix(1.9, (0, shimmer([74, 78, 81, 86, 90, 93, 98, 102], .055, .9, 4, 1.2), .8), (.4, chord([62, 69, 74, 78, 81], 1.4, .02, 1.1, 5200), .7), (.4, boom(.5, 130, 42), .6)), 1.7, .38, 220), -15),
 'shards_secret': lambda: (space(mix(3.2, (0, shimmer([62, 69, 74, 78, 81, 86, 90, 93, 98, 102, 105, 110], .05, 1.1, 4, 1.3), .8), (.3, chord([58, 65, 70, 74, 77], .4, .03, .2, 4200), .7),
     (.68, chord([50, 57, 62, 66, 69, 74, 78, 81], 2.4, .02, 1.9, 6000), 1.1), (.68, boom(.9, 170, 32), 1.1), (.72, shimmer([98, 102, 105, 110, 105, 110], .11, 1.2, 4), .35)), 2.6, .45, 160), -13),
 'portal_open': lambda: (space(mix(1.3, (0, swish(.8, 180, 5200, .8, .6), 1), (0, sweep(.9, 55, 330, -2.4) * adsr(.9, .35, .3), .6), (.1, filt(saw(73.4, 1.1) + saw(74.6, 1.1) + saw(110.4, 1.1), 60, 1100) * adsr(1.1, .25, .6), .35), (.28, shimmer([74, 81, 86, 93], .06, .7, 5), .35)), 1.3, .38, 120), -16),
 'portal_close': lambda: (space(mix(.9, (0, swish(.45, 4200, 220, .8, .3), .9), (0, sweep(.45, 420, 60, 3) * adsr(.45, .02, .2), .5), (.4, boom(.35, 120, 40), .9)), .9, .3, 120), -20),
 'forge_common': lambda: (space(mix(.9, (0, sum(tone(f, .45, f) * np.exp(-11 * T(.45)) for f in (1480, 2217, 3140)), .3), (0, boom(.3, 180, 52), .9), (.03, shimmer([74, 81, 86], .05, .5, 5), .7)), .8, .28, 250), -17),
 'forge_uncommon': lambda: (space(mix(1.1, (0, sum(tone(f, .6, f) * np.exp(-9 * T(.6)) for f in (1480, 2217, 3140)), .3), (0, boom(.35, 170, 48), .8), (.04, chord([69, 74, 78], .9, .01, .7, 4600), .5), (.06, shimmer([86, 90, 93], .06, .6, 5), .4)), 1.1, .3, 250), -17),
 'forge_rare': lambda: (space(mix(2.1, *[(a, sum(tone(f, .7, f) * np.exp(-8 * T(.7)) for f in (1480, 2217, 3140, 4410)), g) for a, g in ((0, .22), (.16, .32))], (0, boom(.4, 170, 46), .7), (.16, boom(.8, 200, 36), 1.3), (.16, crack(.1, 2000, 12000), .5),
     (.18, chord([50, 57, 62, 66, 69, 74, 78], 1.8, .01, 1.4, 5400), .9), (.24, shimmer([86, 90, 93, 98, 102], .06, 1.0, 4, 1.2), .45)), 1.9, .38, 170), -14),
 'forge_secret': lambda: (space(drive(mix(3.6, *[(a, sum(tone(f, .8, f) * np.exp(-7 * T(.8)) for f in (1480, 2217, 3140, 4410)), g) for a, g in ((0, .18), (.16, .24), (.32, .36))], *[(a, boom(.5, 180, 44), .7) for a in (0, .16)], (.32, boom(1.4, 230, 28), 1.7), (.32, crack(.25, 1200, 12000), .8),
     (.34, chord([46, 53, 58, 62, 65, 70], .6, .01, .3, 4800), .8), (.9, chord([50, 57, 62, 66, 69, 74, 78, 81, 86], 2.6, .02, 2.1, 6200), 1.1), (.9, boom(1.0, 160, 32), 1.0), (.5, shimmer([81, 86, 90, 93, 98, 102, 105, 110, 105, 110], .08, 1.3, 4, 1.3), .5)), 1.3), 2.8, .45, 140), -12),
 'victory': lambda: (space(mix(4.6, *[(a, chord(n, d, .015, min(.25, d / 2), 5200), g) for a, n, d, g in [(0, [62, 69, 74], .22, .8), (.25, [62, 69, 74], .11, .7), (.375, [62, 69, 74], .11, .7),
     (.5, [58, 65, 70, 74], .48, .8), (1.0, [60, 67, 72, 76], .48, .85), (1.5, [50, 57, 62, 66, 69, 74, 78], 2.9, 1.1)]],
     (0, boom(.5), .8), (.5, boom(.5), .7), (1.0, boom(.5), .7), (1.5, boom(1.0, 160, 32), 1.2), (1.5, filt(noise(2.2), 3500, 13000) * env(2.2, .003, 5), .35), (1.6, shimmer([86, 90, 93, 98, 102, 105], .09, 1.0, 4), .35)), 2.4, .4, 150), -14),
 'defeat': lambda: (space(mix(4.4, (0, chord([50, 57, 62, 65], 1.3, .03, .7, 1500), .8), (1.1, chord([46, 53, 58, 62], 1.3, .03, .7, 1200), .8), (2.2, chord([38, 45, 50, 53, 56], 2.1, .05, 1.9, 900), 1),
     (0, boom(1.0, 80, 32), .8), (2.2, boom(1.4, 75, 28), 1), (.1, bell(hz(74), 1.2, 4, .3), .25), (1.2, bell(hz(70), 1.2, 4, .3), .25), (2.3, bell(hz(68), 1.8, 4, .3), .25)), 2.6, .45, 90), -16),
}

# ------------------------------------------------------------------ musica (tutta in re minore, giri circolari: il loop non ha stacchi)
class Song:
    def __init__(self, bpm, bars):
        self.b = 60 / bpm; self.n = int(round(bars * 4 * self.b * SR)); self.bus = {}
    def add(self, bus, beat, s, g=1.0, pan=0.0):
        """Aggiunge una nota; la coda che supera la fine rientra dall'inizio."""
        y = self.bus.setdefault(bus, np.zeros((2, self.n))); i = int(round(beat * self.b * SR)) % self.n
        l, r = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
        while len(s):
            k = min(len(s), self.n - i)
            y[0, i:i + k] += s[:k] * g * l * 1.414; y[1, i:i + k] += s[:k] * g * r * 1.414
            s = s[k:]; i = 0
    def verb(self, bus, d, wet, lo=250, hi=6000):
        y = self.bus[bus]
        for c in range(2):
            ir = filt(noise(d) * np.exp(-6.5 * T(d) / d), lo, hi); ir /= np.sqrt((ir ** 2).sum())
            z = np.zeros(self.n); z[:len(ir)] = ir
            y[c] += wet * np.fft.irfft(np.fft.rfft(y[c]) * np.fft.rfft(z), self.n)
    def echo(self, bus, beats, fb):
        y = self.bus[bus]; src = y.copy(); s = int(beats * self.b * SR)
        for k in range(1, 5): y += np.roll(src[::-1] if k % 2 else src, s * k, axis=1) * fb ** k
    def pump(self, bus, beats, depth):
        g = np.ones(self.n); n = int(.32 * SR); curve = 1 - depth * np.exp(-np.arange(n) / SR * 11)
        for b in beats:
            i = int(round(b * self.b * SR)) % self.n; k = min(n, self.n - i); g[i:i + k] = np.minimum(g[i:i + k], curve[:k])
        self.bus[bus] *= g
    def out(self, **vol):
        y = sum(self.bus[k] * v for k, v in vol.items()); return drive(y / np.abs(y).max(), 1.5)

def kick(): return drive(mix(.32, (0, sweep(.32, 170, 44, 10) * env(.32, .001, 4.5), 1), (0, crack(.012, 2000, 9000), .3)), 1.6)
def snare(): return mix(.3, (0, filt(noise(.26), 900, 9000) * env(.26, .001, 6), .8), (0, sweep(.12, 260, 170) * env(.12, .001, 5), .7))
def hat(d=.05): return filt(noise(d), 7000, 15000) * env(d, .001, 6)
def taiko(): return mix(.8, (0, sweep(.8, 120, 52, 8) * env(.8, .002, 6), 1), (0, filt(noise(.15), 100, 900) * env(.15, .001, 7), .6))
def pad(notes, d, hi):
    y = np.zeros(int(d * SR))
    for n in notes:
        for s in (-1, -.5, .1, .6, 1): y += saw(hz(n) * (1 + s * .0055), d, rng.random())
    return filt(y, 120, hi) * adsr(d, .25, .3) / 10
def pluck(n, d=.3, hi=3200):
    y = saw(hz(n), d) + saw(hz(n) * 1.005, d, .4); e = env(d, .003, 6)
    return (filt(y, 150, hi) * e ** 1.6 + filt(y, 100, hi / 4) * e) / 3
def bass(n, d):
    y = saw(hz(n), d) * .6 + tone(hz(n), d); return drive(filt(y, 30, 700) * adsr(d, .004, .04), 1.8)
def lead(n, d):
    t = T(d); vib = 1 + .004 * np.sin(2 * np.pi * 5.2 * t) * np.clip(t / .3 - .5, 0, 1)
    ph = np.cumsum(hz(n) * vib) / SR
    y = sum(((ph * k + o) % 1.0) * 2 - 1 for k, o in ((1, 0), (1.004, .3), (.996, .6)))
    return filt(y, 200, 3000) * adsr(d, .015, .08) / 3

DM, BB, F, C, GM, A, EB = [50, 57, 62, 65], [46, 53, 58, 62, 65], [53, 57, 60, 65], [48, 55, 60, 64], [43, 55, 58, 62], [45, 57, 61, 64], [51, 55, 58, 63]

def music_duel():
    """120 BPM, 32 battute: intro, ritmo, melodia, respiro e rilancio."""
    s = Song(120, 32); prog = [DM, BB, F, C, DM, BB, GM, A]; kicks = []
    tune = [(0, 74, 1.5), (1.5, 77, .5), (2, 81, 2), (4, 82, 1.5), (5.5, 81, .5), (6, 77, 2), (8, 81, 1.5), (9.5, 79, .5), (10, 77, 1), (11, 72, 1), (12, 76, 3), (15, 72, 1),
            (16, 74, 1.5), (17.5, 77, .5), (18, 81, 2), (20, 86, 2), (22, 84, 1), (23, 82, 1), (24, 82, 1.5), (25.5, 81, .5), (26, 79, 2), (28, 81, 1.5), (29.5, 79, .5), (30, 76, 1), (31, 73, 1)]
    for bar in range(32):
        ch = prog[bar % 8]; b = bar * 4; part = bar // 8; calm = 24 <= bar < 28
        s.add('pad', b, pad([n + 12 for n in ch[1:]], 4 * s.b + .25, 1500 if part == 0 or calm else 2600), .9)
        root = ch[0] - 12 if ch[0] > 45 else ch[0]
        for i in range(16):
            if part > 0 and not calm or i % 4 == 2:
                s.add('bass', b + i / 4, bass(root + (12 if i % 8 == 6 else 0), .115), .55 if i % 4 == 0 else .8)
            n = (ch[1:] * 2)[[0, 2, 1, 2, 0, 1, 2, 1][i % 8]] + (24 if i % 8 >= 4 else 12)
            s.add('arp', b + i / 4, pluck(n, .28, 2000 + 220 * (bar % 8)), .7 if i % 4 == 0 else .5, .5 * np.sin(i * 1.7 + bar))
        for q in range(4):
            if not calm and (part > 0 or q in (0, 2)):
                s.add('drums', b + q, kick(), 1); kicks.append(b + q)
            if part > 0 and not calm:
                if q in (1, 3): s.add('drums', b + q, snare(), .6)
                for h in (.25, .5, .75): s.add('hats', b + q + h, hat(.11 if h == .5 else .04), .5 if h == .5 else .28, .25)
        if bar % 8 == 7 and part != 0 or bar == 27:
            for i in range(8): s.add('drums', b + 2 + i / 4, snare(), .2 + .07 * i)
            s.add('hats', b, swish(4 * s.b, 400, 7000, .8, .96), .5)
        if bar % 8 == 0 or bar == 28: s.add('hats', b, filt(noise(1.8), 3500, 14000) * env(1.8, .002, 5), .6)
        if bar % 4 == 0 and (part == 0 or calm): s.add('drums', b, taiko(), .9)
    for start, g in ((64, .8), (80 + 32, .8)):
        for at, n, d in tune:
            if start == 64 or at >= 0 and start + at < 128: s.add('lead', start + at, lead(n, d * s.b * .95), g if n < 84 else g * .8)
    s.pump('pad', kicks, .65); s.pump('bass', kicks, .5)
    s.echo('arp', .75, .42); s.echo('lead', .75, .3); s.verb('pad', 2.5, .4); s.verb('arp', 2.0, .35); s.verb('lead', 2.2, .4); s.verb('drums', .8, .1, 300)
    return s.out(pad=.55, bass=.42, arp=.42, drums=.62, hats=.22, lead=.38)

def music_danger():
    """120 BPM, 16 battute: stessa tonalita', ostinato serrato e semitono mi bemolle-re."""
    s = Song(120, 16); prog = [DM, DM, EB, DM, DM, GM, EB, A]; kicks = []
    for bar in range(16):
        ch = prog[bar % 8]; b = bar * 4; hot = bar >= 8; root = ch[0] - 12 if ch[0] > 45 else ch[0]
        s.add('pad', b, pad([n + 12 for n in ch[1:]] + ([ch[1] + 24] if hot else []), 4 * s.b + .25, 2300) * (.72 + .28 * np.sign(tone(8, 4 * s.b + .25))), .8)
        for i in range(16):
            s.add('bass', b + i / 4, bass(root + (1 if i in (7, 15) and ch is DM else 0), .1), .85 if i % 4 == 0 else .6)
            s.add('arp', b + i / 4, pluck((ch[1:] * 2)[i % 3] + (24 if (i // 3) % 2 else 12), .2, 2600 + 120 * bar), .75 if i % 3 == 0 else .4, .6 if i % 2 else -.6)
            if i % 2: s.add('hats', b + i / 4, hat(.05), .45)
        for q in range(4):
            s.add('drums', b + q, kick(), 1); kicks.append(b + q)
            if q in (1, 3): s.add('drums', b + q, snare(), .6)
        for at in (0, .75, 1.5, 2.5, 3.25) if hot else (0, 1.5, 3): s.add('drums', b + at, taiko(), .75)
        if bar % 4 == 3: s.add('hats', b, swish(4 * s.b, 400, 8000, .8, .97), .7)
        if bar % 8 == 0: s.add('hats', b, filt(noise(1.8), 3500, 14000) * env(1.8, .002, 5), .7)
        if hot:
            for at, n in ((0, 86), (1.5, 87), (3, 86)): s.add('lead', b + at, lead(n - (1 if ch is A else 0), .5), .6)
    s.pump('pad', kicks, .5); s.pump('bass', kicks, .45)
    s.echo('arp', .75, .3); s.verb('pad', 1.8, .3); s.verb('arp', 1.2, .25); s.verb('lead', 2.2, .5); s.verb('drums', .9, .14, 200)
    return s.out(pad=.5, bass=.45, arp=.38, drums=.66, hats=.24, lead=.26)

def music_menu():
    """60 BPM, 16 battute: tappeto cosmico, campane rade, vento."""
    s = Song(60, 16); prog = [[50, 57, 62, 64, 65, 69], [46, 53, 58, 62, 65, 69], [43, 55, 58, 62, 65, 69], [45, 52, 57, 60, 64, 67]]; scale = [74, 77, 79, 81, 84, 86, 89, 93]
    for k in range(8):
        ch = prog[k % 4]; b = k * 8; d = 10.5; t = T(d)
        for j, n in enumerate(ch):
            y = sum(saw(hz(n) * (1 + q * .004), d, rng.random()) for q in (-1, 0, 1)) / 3
            slow = .5 + .5 * np.sin(2 * np.pi * t / 7 + j)
            s.add('pad', b, (filt(y, 90, 500) + filt(y, 200, 1900) * slow * .5) * adsr(d, 2.6, 2.6), .5, (j - 2.5) / 3.5)
        s.add('sub', b, tone(hz(ch[0] - 12), d) * adsr(d, 1.5, 2.5), .7)
        s.add('air', b, swish(8, 300 + 80 * (k % 3), 1500, 1.0, .5), .5, .6 * (-1) ** k)
        for i in range(5):
            s.add('bells', b + [0, 1.5, 3, 4.5, 6.5][i] + (k % 2) * .25, bell(hz(scale[(k * 3 + i * 5) % 8]), 3.0, 5, .35), rng.uniform(.25, .5), rng.uniform(-.7, .7))
        if k >= 4:
            for at, n, l in [(0, [81, 81, 82, 79][k % 4], 4), (4, [77, 74, 77, 76][k % 4], 4)]:
                l = l * .97; s.add('voice', b + at, filt(tone(hz(n), l) + .3 * saw(hz(n), l), 200, 1300) * adsr(l, .7, 1.0), .3)
    s.echo('bells', 1.5, .5); s.verb('bells', 5, .8, 400); s.verb('pad', 4, .5); s.verb('voice', 4, .8)
    return s.out(pad=.6, sub=.28, bells=.3, air=.35, voice=.4) * .9
MUSIC = {'music_menu': (music_menu, -21), 'music_duel': (music_duel, -17), 'music_danger': (music_danger, -16)}

# ------------------------------------------------------------------ scrittura
def loud(y):
    """RMS in dB: dei 60 ms piu' forti per gli effetti brevi."""
    p = np.convolve((y ** 2).mean(0), np.ones(2646) / 2646, 'same'); return 10 * np.log10(p.max() + 1e-12)
def save(name):
    global rng
    rng = np.random.default_rng(zlib.crc32(name.encode()))
    is_music = name in MUSIC
    fn, db = MUSIC[name] if is_music else (SFX[name], None)
    if is_music:
        y = fn(); y = y * 10 ** ((db - 10 * np.log10((y ** 2).mean())) / 20)
    else:
        y, db = fn()
        if y.ndim == 1: y = np.stack([y, y])
        y = y * 10 ** ((db - loud(y)) / 20)
        keep = np.nonzero(np.abs(y).max(0) > 4e-4)[0]; y = y[:, :keep[-1] + 1]
        r = min(y.shape[1], int(.02 * SR)); y[:, -r:] *= np.linspace(1, 0, r)
    peak = np.abs(y).max()
    if peak > .89: y = np.tanh(y / .89 * 1.0) * .89 if not is_music else y * .89 / peak
    f = OUT / ('music' if is_music else 'sfx') / (name + '.ogg'); f.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', '-', '-c:a', 'libvorbis', '-q:a', '6' if is_music else '5', str(f)],
                   input=y.T.astype('<f4').tobytes(), check=True)
    return f'{name:16s} {y.shape[1] / SR:6.2f}s  picco {20 * np.log10(np.abs(y).max()):6.1f} dB'

if __name__ == '__main__':
    names = sys.argv[1:] or list(MUSIC) + list(SFX)
    with Pool(8) as p:
        for line in p.imap(save, names, chunksize=1): print(line)
