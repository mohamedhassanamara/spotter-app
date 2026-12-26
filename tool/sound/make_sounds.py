"""Builds the app's three sounds from nothing but maths (so they are ours): python tool/sound/make_sounds.py

A plate is a dull knock (the rubber on the bar), a few ringing tones that do not fit a scale (iron), and a little noise (the slide).
"""
import wave
import numpy as np
SR = 44100
rng = np.random.default_rng(7)
def t(s): return np.arange(int(SR * s)) / SR
def iron(f, length, ring, gain=1.0):
    x = t(length); out = np.zeros_like(x)
    for ratio, g, d in ((1, 1, 1), (1.83, .55, .8), (2.76, .42, .6), (3.91, .25, .45), (5.40, .16, .3)):
        out += g * np.sin(2 * np.pi * f * ratio * x + rng.random() * 6) * np.exp(-x / (ring * d))
    return gain * out / 2.4
def knock(f, length, gain=1.0):
    x = t(length); return gain * np.sin(2 * np.pi * (f * x + 26 * .018 * (1 - np.exp(-x / .018)))) * np.exp(-x / .055)
def scrape(length, gain=1.0):
    n = rng.normal(size=len(t(length))); n = np.convolve(n, np.ones(9) / 9, 'same'); x = t(length)
    return gain * n * np.minimum(x / .02, 1) * np.exp(-np.maximum(x - .03, 0) / .02)
def mix(total, *parts):
    out = np.zeros(int(SR * total))
    for at, p in parts:
        i = int(SR * at); p = p[:len(out) - i]; out[i:i + len(p)] += p
    return out
def save(name, x, peak):
    x = np.tanh(x * 1.2); x = x / np.abs(x).max() * peak
    x[-600:] *= np.linspace(1, 0, 600); x[:40] *= np.linspace(0, 1, 40)
    with wave.open(f'assets/sounds/{name}.wav', 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())
# A set logged: the plate slides home.
save('plate', mix(.42, (0, scrape(.09, .5)), (.055, knock(92, .3, 1.0)), (.055, iron(410, .36, .07, .5))), .55)
# The rest is over: two taps on the bar.
save('ready', mix(.9, (0, iron(620, .5, .16, .8)), (0, knock(140, .2, .5)), (.17, iron(830, .7, .22, .9)), (.17, knock(150, .2, .5))), .6)
# A workout done, a rank up: the bar comes down and rings.
save('done', mix(1.9, (0, knock(62, .5, 1.2)), (0, iron(196, 1.9, .55, .8)), (.012, iron(294, 1.8, .5, .5)), (.09, knock(70, .4, .5)), (.09, iron(392, 1.7, .42, .35))), .7)
