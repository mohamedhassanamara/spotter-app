"""Builds the 2D anatomy figure, assets/body_map.json.

  python tool/body2d/build_body.py assets/body_map.json      (needs numpy, scipy, pillow, shapely)

The muscle shapes start from react-native-body-highlighter (MIT, (c) 2022 ELABBASSI Hicham; outlines in source_shapes.json). This
script turns those loose pieces into one figure: a continuous body under them, redrawn chest and shoulders with their real heads, thin
even seams, exact symmetry. It then lights the figure like a sculpture: the body and every muscle are inflated into one relief, and
what the lamp at the upper left does to it is saved as a grey picture per view (assets/body_light_front.png, _back.png; mid grey = no
change), which the app lays over the flat colours.
"""
import json, os, sys
import numpy as np
import scipy.sparse as sp
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter
from scipy.sparse.linalg import spsolve
from shapely import affinity
from shapely.geometry import LineString, Polygon
from shapely.ops import unary_union

SRC = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'source_shapes.json')))
MID = {'front': 364.15, 'back': 1083.5}
c = 1  # a corner
STRUCTURE = {'head', 'hair', 'hands', 'feet', 'ankles'}  # redrawn below
NEUTRAL = {'neck', 'knees', 'tibialis'}

UPPER_CHEST = [(1, 324, c), (38, 315), (70, 315, c), (91, 327), (109, 352, c), (80, 347.5), (44, 351), (1, 363, c)]
LOWER_CHEST = [(1, 364.6, c), (44, 352.6), (80, 349.2), (110, 354, c), (112, 373), (100, 402), (73, 426), (40, 434), (14, 428), (1, 414, c)]
BACK_TRAPS = [(1, 236, c), (21, 238, c), (25, 264), (42, 288), (98, 305, c), (78, 326), (56, 366), (30, 436), (1, 490, c)]
DRAWN = {'upper-chest', 'lower-chest', 'trapezius-back'}  # placed exactly; their neighbours make room
# The waist is drawn in a little (how wide, by height): a trained, V-shaped trunk.
WAIST = [(400, 1), (470, .985), (540, .92), (610, .85), (660, .855), (710, .91), (770, .965), (840, 1)]

HEAD = [(0, 97), (26, 100), (46, 114), (55, 138), (55, 164), (59, 167), (60, 180), (55, 197), (50, 203), (46, 225), (33, 245), (14, 256), (0, 258)]
FOOT = {'front': [(60, 1215), (59, 1255), (54, 1288), (51, 1316), (57, 1337), (78, 1342), (104, 1339), (117, 1329), (112, 1311), (98, 1286), (90, 1255), (88, 1215)],
        'back': [(62, 1225), (63, 1280), (58, 1308), (59, 1332), (76, 1342), (98, 1341), (116, 1339), (126, 1331), (116, 1322), (101, 1312), (94, 1284), (94, 1225)]}
# The hand: along it from the wrist, across it (+ = the thumb's side).
PALM = [(-14, 13), (14, 17), (42, 23), (64, 23), (70, 2), (63, -20), (38, -21), (12, -16), (-14, -13)]
FINGERS = [([(56, 16.5), (84, 20), (108, 21)], 6.0), ([(58, 5.5), (90, 7), (117, 7)], 6.2), ([(58, -5.5), (88, -6), (111, -7)], 5.9), ([(54, -15), (76, -18), (95, -20)], 5.2),
           ([(14, 10), (36, 27), (54, 34), (68, 36)], 6.6)]


def spline(pts, n=10):
    P = [np.array(p[:2], float) for p in pts]; C = [len(p) > 2 for p in pts]; N = len(P); out = []
    def tan(i):
        a, b = P[i] - P[i - 1], P[(i + 1) % N] - P[i]; u, v = np.linalg.norm(a), np.linalg.norm(b); return (a / u * v + b / v * u) / (u + v)
    for i in range(N):
        j = (i + 1) % N; p, q = P[i], P[j]; L = np.linalg.norm(q - p) / 3
        a = p + ((q - p) / 3 if C[i] else tan(i) * L); b = q - ((q - p) / 3 if C[j] else tan(j) * L)
        for t in np.linspace(0, 1, n, endpoint=False): out.append((1 - t) ** 3 * p + 3 * (1 - t) ** 2 * t * a + 3 * (1 - t) * t * t * b + t ** 3 * q)
    return Polygon(out)


def big(g):
    """The largest piece of a shape."""
    return max(g.geoms, key=lambda k: k.area) if hasattr(g, 'geoms') else g


def soft(g, r): return big(g.buffer(-r).buffer(2 * r).buffer(-r))


def half(view):
    """The right half as (slug, shape), x from the middle of the body."""
    parts = []
    for slug, pts in SRC[view]:
        g = Polygon([(x - MID[view], y) for x, y in pts]).buffer(0)
        if slug in STRUCTURE:
            parts.append((slug, g)); continue
        if g.centroid.x < 0: continue
        if slug == 'chest': continue
        if slug == 'deltoids' and view == 'back': continue
        if slug == 'deltoids':
            x0, y0, x1, y1 = g.bounds
            # The heads meet on a curve that runs from the top of the shoulder to where all three end on the arm.
            w = x1 - x0
            cut = [(x0 + w * a, y0 + (y1 - y0) * b) for a, b in ((.44, -.05), (.62, .20), (.70, .50), (.66, .80), (.60, 1.05))]
            outer = Polygon(cut + [(x1 + 9, y1 + 9), (x1 + 9, y0 - 9)])
            line = LineString(cut).buffer(1.9)
            parts.append(('middle-delt', big(g.intersection(outer).difference(line))))
            parts.append(('front-delt', big(g.difference(outer).difference(line)))); continue
        if slug == 'upper-back': slug = 'lats' if g.bounds[3] - g.bounds[1] > 100 else 'upper-back'
        if slug == 'gluteal': slug = 'abductors' if g.bounds[3] - g.bounds[1] < 70 else 'gluteal'
        if view == 'back' and slug in ('neck', 'trapezius'): continue
        parts.append((slug, g))
    if view == 'back':  # the shoulder's round cap is the same from behind
        parts += [('trapezius-back', spline(BACK_TRAPS))]
        parts += [({'front-delt': 'rear-delt'}.get(k, k), affinity.translate(g, 0, 5)) for k, g in half('front') if k in ('front-delt', 'middle-delt')]
    if view == 'front': parts += [('upper-chest', spline(UPPER_CHEST)), ('lower-chest', spline(LOWER_CHEST))]
    return parts


def hand(muscles):
    """At the end of the forearm, in its direction."""
    arm = np.array(unary_union([g for s, g in muscles if s == 'forearm']).convex_hull.exterior.coords)
    lo, hi = arm[arm[:, 1] > arm[:, 1].max() - 14].mean(0), arm[arm[:, 1] < arm[:, 1].min() + 60].mean(0)
    d = (lo - hi) / np.linalg.norm(lo - hi); d = d * .8 + np.array([0, .2]); d /= np.linalg.norm(d); n = np.array([d[1], -d[0]]); o = lo + d * 16
    at = lambda q: tuple(o + d * q[0] * .96 + n * q[1] * .96)
    palm = spline([at(q) for q in PALM])
    return palm, unary_union([palm] + [LineString([at(q) for q in f]).buffer(w * .96) for f, w in FINGERS]).buffer(2).buffer(-2)


def flow(g, sigma):
    """Smooths an outline by rolling a soft average along it."""
    g = Polygon(big(g).exterior); n = int(g.length / 2); P = np.array([g.exterior.interpolate(i / n, normalized=True).coords[0] for i in range(n)])
    w = np.exp(-.5 * (np.arange(-60, 61) * 2 / sigma) ** 2); w /= w.sum()
    return Polygon(sum(w[k + 60] * np.roll(P, -k, 0) for k in range(-60, 61))).buffer(0)


def num(v): return ('%.1f' % v).rstrip('0').rstrip('.')


def path(g, tol=.25):
    """A smooth closed path: quadratic curves through the middles of the edges, straight into real corners."""
    if g.is_empty: return ''
    if hasattr(g, 'geoms'): return ''.join(path(k, tol) for k in g.geoms if k.geom_type == 'Polygon' and k.area > .6)
    out = ''
    for ring in [g.exterior, *g.interiors]:
        P = np.array(ring.simplify(tol).coords)[:-1]
        if len(P) < 3: continue
        M = (P + np.roll(P, -1, 0)) / 2
        out += f'M{num(M[-1][0])} {num(M[-1][1])}' + ''.join(f'Q{num(p[0])} {num(p[1])} {num(m[0])} {num(m[1])}' for p, m in zip(P, M)) + 'Z'
    return out


def flip(g): return affinity.scale(g, -1, 1, origin=(0, 0))


def simple(name, parts):
    """The drawn muscles: few, large and calm. Small neighbours of one muscle become one shape; what isn't ranked is left to the body."""
    by = {}
    for k, g in parts: by.setdefault('biceps' if name == 'front' and k == 'triceps' else k, []).append(g)
    def one(gs, close=16, sigma=6): return flow(soft(big(unary_union([g.buffer(1.5) for g in gs]).buffer(close).buffer(-close)), 3), sigma)
    x = lambda g: g.centroid.x
    y = lambda g: g.centroid.y
    out = []
    for k, gs in by.items():
        if k in NEUTRAL or (name == 'back' and k in ('obliques', 'adductors')): continue
        if k == 'abs': gs = sorted(gs, key=y); out += [(k, gs[0]), (k, one(gs[1:3], 8, 2.5)), (k, gs[3])]
        elif k == 'quadriceps': gs = sorted(gs, key=x); out += [(k, gs[0]), (k, one(gs[1:]))]
        elif k == 'hamstring': gs = sorted(gs, key=x); out += [(k, one(gs[:2])), (k, one(gs[2:]))]
        elif k == 'calves': out += [(k, flow(g, 5)) for g in sorted(gs, key=y)[:2]]
        elif k == 'obliques': out.append((k, one(gs, 22, 16)))
        elif k in DRAWN: out.append((k, gs[0]))
        else: out.append((k, one(gs) if len(gs) > 1 else flow(gs[0], 4)))
    return out


HALF = 0  # both views get the same width, so they are drawn at the same size


def view(name):
    global HALF
    raw = half(name)
    muscles = [(s, g) for s, g in raw if s not in STRUCTURE]
    def waist(g): return Polygon([(x * float(np.interp(y, *zip(*WAIST))), y) for x, y in g.exterior.coords]).buffer(0)
    arm = {'front-delt', 'middle-delt', 'rear-delt', 'biceps', 'triceps', 'forearm'}
    muscles = [(s, big(g) if s in arm else waist(big(g))) for s, g in muscles]
    # One body under everything, limb by limb: each is closed and smoothed on its own, so the arms and legs stay apart.
    def limb(slugs, close, sigma, extra=(), both=False):
        g = [k.buffer(7) for s, k in muscles if s in slugs] + list(extra)
        if both: g += [flip(k) for k in g]
        return flow(unary_union(g).buffer(close).buffer(-close), sigma)
    foot, (palm, fingers) = spline(FOOT[name]), hand(muscles)
    delts = {'front-delt', 'middle-delt', 'rear-delt'}
    trunk = {'upper-chest', 'lower-chest', 'abs', 'obliques', 'neck', 'trapezius', 'trapezius-back', 'lats', 'upper-back', 'lower-back', 'abductors'}
    legs = {'quadriceps', 'adductors', 'hamstring', 'knees', 'tibialis', 'calves'}
    side = [limb(delts | {'triceps', 'biceps'}, 30, 5), limb({'triceps', 'biceps', 'forearm'}, 34, 6, [palm]), palm,
            limb(delts | {'upper-chest', 'trapezius', 'trapezius-back', 'upper-back'}, 40, 6), limb(legs | {'gluteal', 'abductors'}, 40, 8, [foot]), foot, limb({'obliques', 'quadriceps', 'gluteal', 'abductors', 'hamstring'}, 90, 9)]
    head = spline(HEAD + [(-x, y) for x, y in HEAD[-2:0:-1]])
    trunkish = unary_union([limb(trunk, 60, 7, both=True), head, limb({'neck', 'trapezius', 'trapezius-back'}, 40, 5, both=True)] + side + [flip(k) for k in side])
    body = Polygon(big(unary_union([trunkish.buffer(3.5).buffer(-3.5), fingers, flip(fingers)])).exterior)
    # Grow every drawn muscle into the empty space around it, with an even gap to its neighbours and to the edge of the body.
    GAP, GROW = 4.6, 9
    drawn = simple(name, muscles); shapes = [g for _, g in drawn]
    room = body.buffer(-4.2).intersection(Polygon([(GAP / 2, 0), (900, 0), (900, 2000), (GAP / 2, 2000)]))
    for i, g in enumerate(shapes):
        fixed = drawn[i][0] in DRAWN
        near = unary_union([k for j, k in enumerate(shapes) if j != i]).buffer(GAP)
        g = big((g if fixed else g.buffer(GROW)).intersection(room).difference(unary_union([k for j, k in enumerate(shapes) if j != i and drawn[j][0] in DRAWN]).buffer(GAP) if fixed else near))
        k = drawn[i][0]
        # No tails: anything thinner than a finger goes, then the corners are rounded.
        g = big(g.buffer(-6).buffer(6)) if k not in DRAWN else g
        shapes[i] = flow(soft(g, 3.5), {'gluteal': 12, 'obliques': 9, 'abs': 5, 'middle-delt': 6, 'biceps': 8}.get(k, 4))
    muscles = [(s.replace('-back', '') if s == 'trapezius-back' else s, g) for (s, _), g in zip(drawn, shapes)]
    HALF = max(HALF, round(body.bounds[2] + 1, 1))
    res = {'outline': path(body), 'parts': []}
    for slug, g in muscles:
        res['parts'].append({'slug': slug, 'left': [path(flip(g))], 'right': [path(g)]})
    RELIEF[name] = (body, [(slug, k) for slug, g in muscles for k in (g, flip(g))])
    return res


# ---- the light ----
K = 1.25  # pixels per unit
TOP, BOTTOM = 96, 1343


def mask(shapes, w, h, k, ss=3):
    im = Image.new('L', (w * ss, h * ss)); d = ImageDraw.Draw(im)
    for g in shapes: d.polygon([((x + HALF) * k * ss, (y - TOP) * k * ss) for x, y in g.exterior.coords], fill=255)
    return np.asarray(im.resize((w, h), Image.BOX), float) / 255


def inflate(m):
    """A smooth pillow over a shape: the surface of a membrane under pressure (Poisson), rounded off."""
    inside = m > .5; idx = -np.ones(m.shape, int); idx[inside] = np.arange(inside.sum()); n = inside.sum(); Y, X = np.nonzero(inside)
    rows, cols = [], []
    for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
        y, x = np.clip(Y + dy, 0, m.shape[0] - 1), np.clip(X + dx, 0, m.shape[1] - 1); q = idx[y, x]; ok = q >= 0; rows.append(np.nonzero(ok)[0]); cols.append(q[ok])
    r, q = np.concatenate(rows), np.concatenate(cols)
    A = sp.csr_matrix((np.full(len(r), -1.0), (r, q)), (n, n)) + sp.eye(n) * 4
    out = np.zeros(m.shape); out[inside] = np.sqrt(np.maximum(spsolve(A.tocsc(), np.ones(n)), 0)); return out


def relief(name, out):
    body, muscles = RELIEF[name]; w, h = int(round(2 * HALF * K)), int(round((BOTTOM - TOP) * K))
    lo = .5; wl, hl = int(w * lo), int(h * lo)
    big_ = inflate(mask([body], wl, hl, K * lo)) / lo
    big_ = np.asarray(Image.fromarray(big_.astype('f4')).resize((w, h), Image.BICUBIC)) / K
    # every muscle is its own pillow: a hair of space keeps neighbours apart
    seam = mask([k.buffer(-.5) if k.buffer(-.5).geom_type == 'Polygon' else k for _, k in muscles], w, h, K)
    small = inflate(seam) / K
    H = gaussian_filter(big_, 7) * .70 + gaussian_filter(small, 3) * .17
    gy, gx = np.gradient(H, 1 / K); N = np.stack([-gx, -gy, np.full_like(H, .62)], -1); N /= np.linalg.norm(N, axis=-1, keepdims=True)
    def lamp(v): v = np.array(v, float); return N @ (v / np.linalg.norm(v))
    # One big soft lamp at the upper left; no shine.
    v = .17 + .44 * np.clip(lamp((-.40, -.58, .80)) * .66 + .34, 0, 1) ** 1.5 + .05 * np.clip(lamp((.8, .1, .5)), 0, 1)
    Image.fromarray((np.clip(v, 0, 1) * 255).round().astype('u1')).save(out, optimize=True)


RELIEF = {}
front, back = view('front'), view('back')
json.dump({'source': SRC['source'] + ' (muscle outlines), reworked into one figure by tool/body2d/build_body.py', 'halfWidth': HALF, 'front': front, 'back': back},
          open(sys.argv[1], 'w'), separators=(',', ':'))
for v in ('front', 'back'): relief(v, sys.argv[1].replace('body_map.json', f'body_light_{v}.png'))
