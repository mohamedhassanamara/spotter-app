"""Writes assets/three/light.png, the light maps ("matcaps"): what a surface looks like for every direction it can face.

  python tool/body3d/build_light.py <out-dir>

2 x 2 quarters: skin (satin graphite), metal, gem, ember (a muscle lit from inside).
"""
import math, sys
import numpy as np
from PIL import Image
OUT = sys.argv[1]
S = 256; y, x = np.mgrid[0:S, 0:S]; X, Y = (x + .5) / S * 2 - 1, 1 - (y + .5) / S * 2; r2 = X * X + Y * Y; k = np.where(r2 > .998, np.sqrt(.998 / np.maximum(r2, 1e-9)), 1); X, Y = X * k, Y * k; Z = np.sqrt(np.maximum(0, 1 - X * X - Y * Y)); NN = np.stack([X, Y, Z], -1)
def L(v): v = np.array(v, float); return np.clip(NN @ (v / np.linalg.norm(v)), -1, 1)
def soft(v, w, e=.10):
    """A softbox seen in the reflection."""
    v = np.array(v, float); v /= np.linalg.norm(v); c = (2 * Z[..., None] * NN - np.array([0, 0, 1.0])) @ v; return 1 / (1 + np.exp(-(c - math.cos(w)) / e))
hemi = Y * .5 + .5; rim = (1 - Z) ** 3.0
skin = .17 + .17 * hemi + .46 * np.clip(L((-.45, .80, .55)) * .6 + .4, 0, 1) ** 2.4 + .75 * rim * (.20 + .80 * np.clip(L((-.9, .45, 0)), 0, 1)) + .65 * rim * np.clip(L((.95, .25, 0)), 0, 1) + .20 * soft((-.35, .85, .55), .50, .08)
metal = .20 + .22 * hemi ** 1.3 + .42 * np.clip(L((-.4, .7, .6)), 0, 1) + .95 * soft((-.55, .72, .42), .42, .035) + .38 * soft((.75, .15, .55), .30, .03) + .30 * soft((.1, -.85, .35), .34, .05) + .30 * (1 - Z) ** 2.5
gem = .20 + .45 * np.clip(L((-.5, .7, .5)), 0, 1) + 1.0 * soft((-.35, .75, .55), .30, .02) + .55 * soft((.6, -.5, .6), .34, .03) + .45 * (1 - Z) ** 2
ember = .40 + .20 * hemi + .34 * np.clip(L((-.45, .80, .55)) * .6 + .4, 0, 1) ** 1.6 + .16 * soft((-.35, .85, .55), .50, .08) + .22 * rim
at = np.zeros((2 * S, 2 * S)); at[:S, :S], at[:S, S:], at[S:, :S], at[S:, S:] = skin, metal, gem, ember
Image.fromarray((np.clip(at, 0, 1) * 255).round().astype('u1')).convert('RGB').save(f'{OUT}/light.png')
