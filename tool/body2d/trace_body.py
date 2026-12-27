"""Traces the body figure (assets/body_map.json) from tool/body2d/body.webp: python3 tool/body2d/trace_body.py [preview.png]

Every region between the black lines of the picture becomes one shape, outlined at sub-pixel precision. PARTS names them by a point inside
each. Needs numpy, scipy, shapely and Pillow."""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
from shapely.affinity import scale
from shapely.geometry import Polygon

HERE = os.path.dirname(os.path.abspath(__file__))
K, OUT = 4, 2.5  # the picture is enlarged K times to trace it; units of the map per pixel of the picture
MIDDLE = 490  # front figure left of this, back figure right of it
FRONT_AXIS = 231.5

PARTS = {
    'front': {
        'head': [(231, 95)],
        'neck': [(256, 162), (207, 164), (231, 173), (204, 194), (258, 194), (270, 192), (192, 192)],
        'trapezius': [(288, 184), (174, 184)],
        'middle-delt': [(106, 218), (356, 220)],
        'front-delt': [(130, 224), (332, 225)],
        'upper-chest': [(176, 214), (287, 214)],
        'lower-chest': [(192, 259), (270, 259)],
        'biceps': [(112, 303), (350, 302)],
        'triceps': [(374, 296), (91, 290), (340, 341), (124, 337)],
        'forearm': [(70, 380), (392, 379), (114, 364), (348, 362), (99, 372), (363, 372), (369, 402), (92, 403), (387, 449), (78, 444), (47, 466), (415, 466)],
        'hands': [(419, 512)],
        'lats': [(143, 296), (319, 298)],
        'abs': [(200, 312), (260, 312), (212, 344), (250, 344), (212, 381), (250, 381), (210, 420), (252, 420)],
        'obliques': [(155, 296), (308, 296), (289, 310), (174, 311), (155, 311), (307, 311), (155, 327), (307, 329), (174, 333), (288, 334), (288, 356), (174, 355),
                     (173, 379), (289, 379), (168, 414), (294, 414), (187, 453), (276, 453)],
        'abductors': [(151, 462), (312, 462), (271, 540), (191, 537)],
        'adductors': [(276, 479), (187, 479), (266, 494), (196, 495), (257, 518), (206, 518), (246, 562), (216, 561)],
        'quadriceps': [(294, 563), (168, 564), (314, 622), (150, 625), (267, 638), (196, 639)],
        'tibialis': [(288, 681), (174, 681)],
        'calves': [(142, 750), (320, 748), (304, 762), (158, 764), (195, 756), (268, 757), (273, 799), (189, 800)],
        'feet': [(290, 904), (173, 903)],
    },
    'back': {
        'head': [(748, 71)],
        'neck': [(723, 132), (774, 132)],
        'trapezius': [(716, 195), (780, 195)],
        'middle-delt': [(627, 213), (866, 210)],
        'rear-delt': [(654, 224), (843, 224)],
        'upper-back': [(684, 246), (812, 246), (833, 266), (663, 266)],
        'lats': [(700, 325), (795, 328)],
        'lower-back': [(726, 401), (771, 400), (798, 384), (698, 384)],
        'obliques': [(814, 402), (682, 402)],
        'triceps': [(639, 298), (858, 298), (612, 297), (884, 298), (610, 368), (887, 368), (632, 351), (864, 350)],
        'forearm': [(904, 356), (592, 356), (882, 402), (614, 403), (905, 406), (591, 406), (573, 426), (924, 428), (930, 470), (566, 470)],
        'hands': [(557, 503), (939, 502)],
        'gluteal': [(685, 431), (812, 432), (704, 490), (792, 490)],
        'abductors': [(661, 546), (835, 547)],
        'adductors': [(731, 541), (765, 541)],
        'hamstring': [(708, 576), (788, 583), (680, 597), (816, 598), (722, 638), (774, 637)],
        'knees': [(692, 668), (804, 668)],
        'calves': [(826, 750), (670, 746), (705, 751), (791, 751), (691, 812), (805, 812)],
        'ankles': [(706, 887), (791, 887)],
    },
}
HEELS = [(691, 812), (805, 812)]  # one region in the picture: green Achilles above, grey foot below


def outlines(f):
    """Marching squares: the closed lines where f crosses 0, as rings of (x, y)."""
    inside = f > 0
    code = inside[:-1, :-1] * 1 + inside[:-1, 1:] * 2 + inside[1:, 1:] * 4 + inside[1:, :-1] * 8
    link = {}
    # Edges: 0 top, 1 right, 2 bottom, 3 left; the inside is kept on the same hand, so holes run the other way round.
    table = {1: [(3, 0)], 2: [(0, 1)], 3: [(3, 1)], 4: [(1, 2)], 5: [(3, 0), (1, 2)], 6: [(0, 2)], 7: [(3, 2)], 8: [(2, 3)], 9: [(2, 0)], 10: [(0, 1), (2, 3)], 11: [(2, 1)], 12: [(1, 3)], 13: [(1, 0)], 14: [(0, 3)]}
    edge = lambda y, x, e: [('h', y, x), ('v', y, x + 1), ('h', y + 1, x), ('v', y, x)][e]
    for y, x in zip(*np.nonzero((code > 0) & (code < 15))):
        for a, b in table[int(code[y, x])]:
            link[edge(y, x, a)] = edge(y, x, b)

    def at(e):
        k, y, x = e
        a, b = f[y, x], (f[y, x + 1] if k == 'h' else f[y + 1, x])
        t = a / (a - b)
        return (x + t, y) if k == 'h' else (x, y + t)

    rings = []
    while link:
        start = e = next(iter(link))
        ring = []
        while e in link:
            ring.append(at(e))
            e = link.pop(e)
        if len(ring) > 20:
            rings.append(np.array(ring))
    return rings


def smooth(ring, sigma=3):
    return np.stack([nd.gaussian_filter1d(ring[:, k], sigma, mode='wrap') for k in (0, 1)], 1)


im = Image.open(os.path.join(HERE, 'body.webp')).convert('RGB')
large = np.asarray(im.resize((im.width * K, im.height * K), Image.BICUBIC)).astype(float)
light = nd.gaussian_filter(large.max(2), 1.6)
near = nd.gaussian_filter(nd.maximum_filter(light, size=9 * K), 6)
field = light - np.maximum(26, near * 0.5)
label, _ = nd.label(field > 0)
green = nd.gaussian_filter(large[..., 1] - large[..., 0], 4) - 45


def polygon(mask, f):
    ys, xs = nd.find_objects(mask.astype(int))[0]
    box = (slice(max(ys.start - 3, 0), ys.stop + 3), slice(max(xs.start - 3, 0), xs.stop + 3))
    g = np.where(mask[box] | (label[box] == 0), f[box], -1.0)
    g = np.pad(np.where(mask[box], np.maximum(g, 1e-3), np.minimum(g, -1e-3)), 1, constant_values=-1.0)
    rings = sorted((smooth(r) for r in outlines(g)), key=lambda r: -Polygon(r).area)
    move = lambda r: [((x + box[1].start - 1 + 0.5) / K, (y + box[0].start - 1 + 0.5) / K) for x, y in r]
    return Polygon(move(rings[0]), [move(r) for r in rings[1:] if Polygon(r).area > 60]).buffer(0).simplify(0.07)


views, used = {}, set()
for view, parts in PARTS.items():
    out = views[view] = []
    for slug, points in parts.items():
        for x, y in points:
            i = label[y * K, x * K]
            assert i and i not in used, (view, slug, x, y)
            used.add(i)
            if (x, y) in HEELS:
                tendon = nd.label((label == i) & (green > 0))
                tendon = tendon[0] == tendon[0][y * K, x * K]
                # Above the heel the outline is the region's own; the end follows the green.
                out.append((slug, polygon(tendon, np.where(green < 8, np.minimum(field, green * 2), field))))
                out.append(('feet', polygon((label == i) & ~tendon, field)))
                continue
            g = polygon(label == i, field)
            if slug == 'calves':
                g = g.buffer(1.8).buffer(-1.8)  # closes a stray scratch in the picture
            out.append((slug, g))
            if view == 'front' and slug == 'hands':
                out.append((slug, scale(g, -1, 1, origin=(FRONT_AXIS, 0))))  # the picture cuts the other thumb off
missed = [i for i in range(1, label.max() + 1) if i not in used and (label == i).sum() > 700]
print('regions not named:', [tuple(int(v / K) for v in nd.center_of_mass(label == i))[::-1] for i in missed])


def path(g):
    ring = lambda r: 'M' + 'L'.join(f'{x * OUT:.1f} {y * OUT:.1f}' for x, y in list(r.coords)[:-1]) + 'Z'
    # Holes run against the outline, whatever way shapely keeps them.
    outer, holes = g.exterior, g.interiors
    return ring(outer) + ''.join(ring(h if h.is_ccw != outer.is_ccw else h.reverse()) for h in holes)


def pack(items):
    out = {}
    for slug, g in items:
        for p in getattr(g, 'geoms', [g]):
            if p.area > 12:
                axis = FRONT_AXIS if p.centroid.x < MIDDLE else 748
                side = 'common' if abs(p.centroid.x - axis) < 3 else 'left' if p.centroid.x < axis else 'right'
                out.setdefault(slug, {}).setdefault(side, []).append(path(p))
    return [{'slug': k, **v} for k, v in out.items()]


json.dump({'source': 'Traced for Spotter: tool/body2d/trace_body.py', **{k: pack(v) for k, v in views.items()}}, open(os.path.join(HERE, '../../assets/body_map.json'), 'w'), separators=(',', ':'))

if len(sys.argv) > 1:
    Z = 6
    color = {'middle-delt': '#54BBD3', 'front-delt': '#54BBD3', 'rear-delt': '#54BBD3', 'upper-chest': '#D1D6DF', 'lower-chest': '#D1D6DF', 'trapezius': '#D1D6DF', 'biceps': '#EDAF3D', 'triceps': '#EDAF3D', 'forearm': '#EDAF3D', 'lats': '#596571',
             'lower-back': '#2E64C0', 'gluteal': '#C66B21', 'abductors': '#CB3869', 'adductors': '#873789', 'quadriceps': '#E1731C', 'hamstring': '#BB3129', 'calves': '#50B177'}
    out = Image.new('RGB', (im.width * Z // 2, im.height * Z // 2), (4, 6, 8))
    d = ImageDraw.Draw(out)
    for items in views.values():
        for slug, g in items:
            for p in getattr(g, 'geoms', [g]):
                d.polygon([(x * Z / 2, y * Z / 2) for x, y in p.exterior.coords], fill=color.get(slug, '#303A47'))
                for h in p.interiors:
                    d.polygon([(x * Z / 2, y * Z / 2) for x, y in h.coords], fill=(4, 6, 8))
    out = out.resize((im.width * 3 // 2, im.height * 3 // 2), Image.LANCZOS)
    out.save(sys.argv[1])
