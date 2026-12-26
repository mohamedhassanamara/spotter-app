"""Builds the ten rank emblems (unranked + nine tiers) as small meshes: a weight plate that grows into a trophy.

  python tool/body3d/build_emblems.py <out-dir>

Every emblem is original geometry made here from four shapes: a turned plate, a bevelled prism, a cut gem and a ridged blade.
Tags: 0 main metal, 1 dark metal, 2 gem, 3-5 the division studs, 6 second metal. Same file format as the body.
"""
import math, struct, sys
import numpy as np
OUT = sys.argv[1]

class M:
    def __init__(s): s.v, s.n, s.t, s.l, s.a, s.o, s.layer = [], [], [], [], [], [], 0
    def tri(s, p, tag, n=None, ao=(1, 1, 1)):
        p = np.asarray(p, float)
        if n is None:
            f = np.cross(p[1] - p[0], p[2] - p[0]); L = np.linalg.norm(f)
            if L < 1e-9: return
            n = [f / L] * 3
        b = len(s.v); s.v += list(p); s.n += [np.asarray(x, float) for x in n]; s.l += [tag] * 3; s.a += list(ao); s.o += [s.layer] * 3; s.t.append([b, b + 1, b + 2])
    def quad(s, a, b, c, d, tag, n=None, ao=(1, 1, 1, 1)):
        n = n or [None] * 4
        s.tri([a, b, c], tag, None if n[0] is None else [n[0], n[1], n[2]], (ao[0], ao[1], ao[2])); s.tri([a, c, d], tag, None if n[0] is None else [n[0], n[2], n[3]], (ao[0], ao[2], ao[3]))
    def lathe(s, prof, tag, seg=56, c=(0, 0), ao=None):
        """prof: (r, z) from the back rim over the front to the centre."""
        for k in range(len(prof) - 1):
            (r0, z0), (r1, z1) = prof[k], prof[k + 1]; nr, nz = z0 - z1, r0 - r1
            if r0 == r1 == 0: continue
            # outward: the front faces +z when the radius shrinks
            L = math.hypot(nr, nz) or 1; nr, nz = -nr / L, nz / L
            for i in range(seg):
                a, b = 2 * math.pi * i / seg, 2 * math.pi * (i + 1) / seg; P = lambda r, z, q: (c[0] + r * math.cos(q), c[1] + r * math.sin(q), z); N = lambda q: (nr * math.cos(q), nr * math.sin(q), nz)
                o = (1, 1) if ao is None else (ao[k], ao[k + 1])
                s.quad(P(r0, z0, a), P(r0, z0, b), P(r1, z1, b), P(r1, z1, a), tag, [N(a), N(b), N(b), N(a)], (o[0], o[0], o[1], o[1]))
    def prism(s, poly, z0, z1, bev, tag, face=None, rings=1):
        """poly: counter-clockwise, star-shaped round its centre."""
        P = np.asarray(poly, float); n = len(P); c = P.mean(0); ins = []
        for i in range(n):
            a, b, d = P[i - 1], P[i], P[(i + 1) % n]; e1 = (b - a) / np.linalg.norm(b - a); e2 = (d - b) / np.linalg.norm(d - b); n1, n2 = np.array([-e1[1], e1[0]]), np.array([-e2[1], e2[0]])
            m = n1 + n2; m /= max(np.linalg.norm(m), 1e-6); ins.append(b + m * bev / max(m @ n1, 0.35))
        for i in range(n):
            j = (i + 1) % n; a, b, ia, ib = P[i], P[j], ins[i], ins[j]
            s.quad((*a, z0), (*b, z0), (*b, z1 - bev), (*a, z1 - bev), tag); s.quad((*a, z1 - bev), (*b, z1 - bev), (*ib, z1), (*ia, z1), tag); s.tri([(*b, z0), (*a, z0), (*c, z0)], tag)
            f = face if face is not None else tag
            for k in range(rings):
                u, w = k / rings, (k + 1) / rings; A = lambda q, x: (*(q * (1 - x) + c * x), z1)
                if k == rings - 1: s.tri([A(ia, u), A(ib, u), (*c, z1)], f, [(0, 0, 1)] * 3)
                else: s.quad(A(ia, u), A(ib, u), A(ib, w), A(ia, w), f, [(0, 0, 1)] * 4)
    def gem(s, r, h, z, tag, n=8, c=(0, 0), sy=1.0, back=0.5, rot=0.0):
        A = lambda k, off=0: rot + 2 * math.pi * (k + off) / n; P = lambda q, rr, zz: (c[0] + rr * math.cos(q), c[1] + rr * math.sin(q) * sy, zz)
        for k in range(n):
            t0, t1 = P(A(k), r * .5, z + h), P(A(k + 1), r * .5, z + h); g0, g1, gm = P(A(k), r, z + h * .22), P(A(k + 1), r, z + h * .22), P(A(k, .5), r * .80, z + h * .66)
            b0, b1, bm = P(A(k), r, z), P(A(k + 1), r, z), P(A(k, .5), r * 1.0, z + h * .16)
            s.tri([(c[0], c[1], z + h * 1.03), t0, t1], tag); s.tri([t0, gm, t1], tag); s.tri([t0, g0, gm], tag); s.tri([t1, gm, g1], tag); s.tri([g0, bm, gm], tag); s.tri([gm, bm, g1], tag)
            s.tri([g0, b0, bm], tag); s.tri([bm, b1, g1], tag); s.tri([bm, b0, b1], tag); s.tri([b1, b0, (c[0], c[1], z - h * back)], tag)
    def blade(s, a, b, w, h, z, tag, belly=0.36, curve=0.0, seg=6, edge=None):
        """A ridged blade from a to b (2D), widest at [belly], bent by [curve]."""
        a, b = np.array(a, float), np.array(b, float); d = b - a; L = np.linalg.norm(d); d /= L; nn = np.array([-d[1], d[0]]); rows = []
        for i in range(seg + 1):
            u = i / seg; m = a + d * L * u + nn * curve * math.sin(math.pi * u * .5) * u
            wd = w * (math.sin(min(u / belly, 1) * math.pi / 2) * .55 + .45 if u < belly else max(0, 1 - ((u - belly) / (1 - belly)) ** 1.7)); rows.append((m, wd, z + h * (1 - .75 * u ** 2)))
        for i in range(seg):
            (m0, w0, h0), (m1, w1, h1) = rows[i], rows[i + 1]; L0, L1, R0, R1 = m0 + nn * w0, m1 + nn * w1, m0 - nn * w0, m1 - nn * w1; zb = z - h * .35
            s.quad((*m0, h0), (*m1, h1), (*L1, z), (*L0, z), tag); s.quad((*R0, z), (*R1, z), (*m1, h1), (*m0, h0), tag if edge is None else edge)
            s.quad((*L0, z), (*L1, z), (*m1, zb), (*m0, zb), 1); s.quad((*m0, zb), (*m1, zb), (*R1, z), (*R0, z), 1)
    def mirror(s, f): f(1); f(-1)

def layered(f):
    """Parts are drawn in the order they are made (back to front), so big flat faces never cut through one another."""
    def g(s, *a, **k): s.layer += 1; return f(s, *a, **k)
    return g
for _n in ('prism', 'gem', 'blade'): setattr(M, _n, layered(getattr(M, _n)))

def ngon(n, r, rot=0): return [(r * math.cos(rot + 2 * math.pi * i / n), r * math.sin(rot + 2 * math.pi * i / n)) for i in range(n)]
def star(n, r, q, rot=math.pi / 2): return [((r if i % 2 == 0 else q) * math.cos(rot + math.pi * i / n), (r if i % 2 == 0 else q) * math.sin(rot + math.pi * i / n)) for i in range(2 * n)]
def plate(m, r=.72, z=0.0, rim=0, dish=1, lip=.13):
    """The plate everyone knows from the gym: a thick rim, a dished face, a raised hub."""
    m.layer += 1
    m.lathe([(r * .9, z - .13), (r, z - .09), (r, z + .09), (r - .03, z + .13), (r - lip, z + .13), (r - lip - .035, z + .055)], rim)
    m.lathe([(r - lip - .035, z + .055), (r - lip - .15, z + .045), (.30, z + .045), (.25, z + .05)], dish, ao=[.45, 1, 1, .5])
    m.lathe([(r * .9, z - .13), (r * .45, z - .13), (0.0001, z - .13)][::-1], 1)
def hub(m, r=.24, z=.05, tag=0, hole=True):
    m.layer += 1
    m.lathe([(r, z), (r, z + .07), (r - .03, z + .10), (.10, z + .10), (.075, z + .075)], tag)
    if hole: m.lathe([(.075, z + .075), (.07, z), (0.0001, z)], 1, ao=[.5, .2, .1])
def studs(m, r=.655, z=.13):
    for k, x in enumerate((-1, 0, 1)):
        a = -math.pi / 2 + x * .24; m.gem(.058, .07, z - .01, 3 + k, n=6, c=(r * math.cos(a), r * math.sin(a)))

def unranked():
    m = M(); plate(m, dish=0); hub(m); return m
def iron():
    m = M(); plate(m, .78); hub(m)
    for k in range(3):
        a = math.pi / 2 + k * 2 * math.pi / 3; m.layer += 1; m.lathe([(.085, .045), (.075, .07), (.055, .07), (.045, .03), (.0001, .03)], 0, 18, (.42 * math.cos(a), .42 * math.sin(a)), ao=[1, 1, 1, .3, .2])
    studs(m, .715); return m
def bronze():
    m = M(); m.prism(ngon(6, .93, math.pi / 2), -.15, .0, .05, 6); plate(m, .74); m.prism(ngon(6, .30, math.pi / 2), .04, .17, .035, 0)
    hub(m, .17, .16)
    studs(m, .675); return m
def silver():
    m = M()
    for k in range(4): a = math.pi / 4 + k * math.pi / 2; m.blade((.5 * math.cos(a), .5 * math.sin(a)), (1.02 * math.cos(a), 1.02 * math.sin(a)), .17, .11, -.04, 6)
    m.prism(ngon(8, .84, math.pi / 8), -.14, .0, .045, 1); plate(m, .74); m.prism(star(4, .43, .17), .04, .16, .04, 0); hub(m, .13, .15); studs(m, .675); return m
def gold():
    m = M()
    for k in range(8): a = math.pi / 2 + k * math.pi / 4; L = 1.08 if k % 2 == 0 else .95; m.blade((.5 * math.cos(a), .5 * math.sin(a)), (L * math.cos(a), L * math.sin(a)), .15, .12, -.05, 0)
    plate(m, .74); m.prism(star(5, .46, .20), .04, .19, .05, 0); m.gem(.115, .10, .18, 2, n=8); studs(m, .675); return m
def wings(m, n, z, tag, reach=1.0, lift=.25, w=.12, base=.42, edge=None):
    def side(sg):
        for k in range(n):
            u = k / max(n - 1, 1); a = math.radians(62 - 74 * u); L = reach * (1.0 - .30 * u)
            m.blade((sg * base * math.cos(a) * .9, base * math.sin(a) * .9 + .02), (sg * (base * .5 + L * math.cos(a) * 1.0), L * math.sin(a) + lift * (1 - u)), w * (1 - .15 * u), .11, z - .025 * k, tag, curve=sg * .10, edge=edge)
    m.mirror(side)
def platinum():
    m = M(); wings(m, 4, -.05, 6, 1.02, .16); plate(m, .70); m.prism(ngon(6, .36, 0), .04, .17, .05, 0); m.gem(.20, .15, .16, 2, n=6); studs(m, .635); return m
def diamond():
    m = M()
    for k in range(6): a = math.pi / 2 + k * math.pi / 3; m.gem(.13, .12, -.02, 2, n=4, c=(.90 * math.cos(a), .90 * math.sin(a)), rot=a)
    for k in range(6): a = math.pi / 2 + math.pi / 6 + k * math.pi / 3; m.blade((.55 * math.cos(a), .55 * math.sin(a)), (.98 * math.cos(a), .98 * math.sin(a)), .10, .10, -.05, 0)
    plate(m, .72); m.gem(.43, .33, .05, 2, n=8, rot=math.pi / 8); studs(m, .655); return m
def champion():
    m = M()
    def side(sg):
        for k in range(8):
            a = math.radians(-72 + 19.5 * k); c = (.80 * sg * math.cos(a), .80 * math.sin(a)); t = a + math.radians(38)
            m.blade(c, (c[0] + sg * .36 * math.cos(t), c[1] + .36 * math.sin(t)), .085, .08, .0, 0, belly=.45)
            t = a + math.radians(92); m.blade(c, (c[0] + sg * .27 * math.cos(t), c[1] + .27 * math.sin(t)), .07, .07, .03, 6, belly=.45)
    m.mirror(side); plate(m, .70); m.prism(star(6, .46, .24), .04, .18, .045, 0); m.gem(.20, .17, .16, 2, n=6, rot=math.pi / 6); studs(m, .635); return m
def olympian():
    m = M()
    for k in range(12): a = math.pi / 2 + k * math.pi / 6; L = 1.0 if k % 2 else 1.14; m.blade((.55 * math.cos(a), .55 * math.sin(a)), (L * math.cos(a), L * math.sin(a)), .085, .10, -.10, 6)
    wings(m, 5, -.02, 0, 1.08, .24, .105); plate(m, .68, rim=6); m.prism(star(8, .46, .30), .04, .16, .04, 6); m.gem(.27, .23, .14, 2, n=8, rot=math.pi / 8)
    for x, h in ((-.17, .20), (0, .30), (.17, .20)): m.blade((x, .60), (x * 1.5, .66 + h), .07, .10, .10, 6)
    studs(m, .615); return m
def immortal():
    m = M(); wings(m, 6, -.03, 1, 1.22, .34, .125, edge=0)
    for k in range(7): a = math.radians(-90 + (k - 3) * 24); L = 1.05 - .07 * abs(k - 3); m.blade((.5 * math.cos(a), .5 * math.sin(a)), (L * math.cos(a), L * math.sin(a)), .10, .12, -.08, 1, edge=0)
    plate(m, .68, rim=1); m.prism(star(3, .56, .30, -math.pi / 2), .04, .15, .05, 0); m.gem(.33, .32, .12, 2, n=6, rot=math.pi / 6)
    for x, h in ((-.30, .22), (-.15, .34), (0, .50), (.15, .34), (.30, .22)): m.blade((x, .56), (x * 1.55, .62 + h), .07, .11, .10, 0, edge=1)
    return m

def write(name, m):
    V, N, L, A, T, O = np.array(m.v), np.array(m.n), np.array(m.l), np.array(m.a), np.array(m.t), np.array(m.o); N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    g = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); flip = (g * N[T].mean(1)).sum(1) < 0; T[flip] = T[flip][:, ::-1]
    key = np.round(np.hstack([V, N, L[:, None], A[:, None], O[:, None]]), 4); u, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); V, N, L, A, O = V[first], N[first], L[first], A[first], O[first]; T = inv.reshape(-1)[T]
    with open(f'{OUT}/{name}.bin', 'wb') as f:
        f.write(struct.pack('<4sIII', b'S3D1', len(V), len(T), 0)); f.write((V / 1.25 * 16000).round().astype('<i2').tobytes()); f.write((N * 127).round().astype('i1').tobytes())
        f.write((A * 255).round().astype('u1').tobytes()); f.write(L.astype('u1').tobytes()); f.write(np.stack([O, O, O], 1).astype('u1').tobytes()); f.write(b'\0' * (len(V) * 3)); f.write(b'\0' * ((-f.tell()) % 2)); f.write(T.astype('<u2').tobytes())
    print(name, len(V), 'verts', len(T), 'tris')
for i, fn in enumerate((unranked, iron, bronze, silver, gold, platinum, diamond, champion, olympian, immortal)): write(f'emblem_{i}', fn())

# ---- light maps ("matcaps"): what a surface looks like for every direction it can face. 2 x 2: skin, metal, gem, ember ----
from PIL import Image
S = 256; y, x = np.mgrid[0:S, 0:S]; X, Y = (x + .5) / S * 2 - 1, 1 - (y + .5) / S * 2; r2 = X * X + Y * Y; k = np.where(r2 > .998, np.sqrt(.998 / np.maximum(r2, 1e-9)), 1); X, Y = X * k, Y * k; Z = np.sqrt(np.maximum(0, 1 - X * X - Y * Y)); NN = np.stack([X, Y, Z], -1)
def L(v): v = np.array(v, float); return np.clip(NN @ (v / np.linalg.norm(v)), -1, 1)
def refl(): return 2 * Z[..., None] * NN - np.array([0, 0, 1.0])
def soft(v, w, e=.10):
    """A softbox seen in the reflection."""
    v = np.array(v, float); v /= np.linalg.norm(v); c = refl() @ v; return 1 / (1 + np.exp(-(c - math.cos(w)) / e))
hemi = (Y * .5 + .5)
skin = .20 + .22 * hemi + .68 * np.clip(L((-.55, .75, .55)), 0, 1) ** 1.15 + .10 * np.clip(L((.8, .1, .5)), 0, 1) + .42 * (1 - Z) ** 3.2 * (.35 + .65 * hemi) + .10 * soft((-.5, .8, .6), .5, .05)
metal = .20 + .22 * hemi ** 1.3 + .42 * np.clip(L((-.4, .7, .6)), 0, 1) + .95 * soft((-.55, .72, .42), .42, .035) + .38 * soft((.75, .15, .55), .30, .03) + .30 * soft((.1, -.85, .35), .34, .05) + .30 * (1 - Z) ** 2.5 + .26 * soft((-.12, .22, .97), .22, .05)
gem = .20 + .45 * np.clip(L((-.5, .7, .5)), 0, 1) + 1.0 * soft((-.35, .75, .55), .30, .02) + .55 * soft((.6, -.5, .6), .34, .03) + .45 * (1 - Z) ** 2 + .25 * np.clip(L((.4, -.8, .4)), 0, 1)
ember = .55 + .30 * hemi + .30 * np.clip(L((-.5, .7, .5)), 0, 1) + .35 * (1 - Z) ** 2.2
at = np.zeros((2 * S, 2 * S)); at[:S, :S], at[:S, S:], at[S:, :S], at[S:, S:] = skin, metal, gem, ember
Image.fromarray((np.clip(at, 0, 1) * 255).round().astype('u1')).convert('RGB').save(f'{OUT}/light.png')
