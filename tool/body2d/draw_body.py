"""Draws the body figure (assets/body_map.json): python3 tool/body2d/draw_body.py [preview.png]

One half of each view is written down here, point by point, and mirrored. A point is (x, y) for a smooth curve or (x, y, 1) for a corner.
Muscles that share a mass (upper and lower chest, front and middle delt) are cut from it along a curve, with a thinner gap than between masses.
Needs shapely; the preview needs Pillow."""
import json, sys
from shapely.geometry import Polygon, LineString
from shapely.affinity import scale, translate
from shapely.ops import unary_union, split

ROUND, THIN, GROW, GAP = 5.0, 4.5, 4.0, 10.0


def curve(pts, closed=True, n=10):
    """Catmull-Rom through the points; corners stay sharp."""
    out, m = [], len(pts)
    for i in range(m if closed else m - 1):
        p0, p1, p2, p3 = (pts[(i + k) % m] if closed else pts[min(max(i + k, 0), m - 1)] for k in (-1, 0, 1, 2))
        a = (0, 0) if len(p1) > 2 else ((p2[0] - p0[0]) / 2, (p2[1] - p0[1]) / 2)
        b = (0, 0) if len(p2) > 2 else ((p3[0] - p1[0]) / 2, (p3[1] - p1[1]) / 2)
        for s in range(n):
            t = s / n
            h1, h2, h3, h4 = 2*t**3 - 3*t**2 + 1, t**3 - 2*t**2 + t, -2*t**3 + 3*t**2, t**3 - t**2
            out.append(tuple(h1*p1[k] + h2*a[k] + h3*p2[k] + h4*b[k] for k in (0, 1)))
    if not closed:
        out.append(pts[-1][:2])
    return out


def shape(*pts):
    p = Polygon(curve(pts)).buffer(0)
    return p.buffer(-ROUND).buffer(ROUND * 1.0) if p.area > 900 else p


def cut(mass, *line):
    """The mass in two along the curve, a thin gap between them: (the part left/above first by centroid x)."""
    k = LineString(curve(line, closed=False)).buffer(THIN, cap_style=2)
    return sorted((g for g in mass.difference(k).geoms if g.area > 400), key=lambda g: g.centroid.x)


def whole(cx, *half):
    r = list(half)
    return shape(*r, *[(2 * cx - p[0], *p[1:]) for p in reversed(r) if abs(p[0] - cx) > 1])


def hand(dx=0):
    palm = shape((992, 1200), (1020, 1187), (1070, 1185), (1105, 1200), (1122, 1240), (1126, 1290), (1100, 1310), (1040, 1312), (1012, 1290), (1000, 1240))
    finger = lambda a, b, r: LineString([a, b]).buffer(r)
    parts = [palm, finger((1024, 1280), (1038, 1366), 10), finger((1052, 1290), (1076, 1390), 11), finger((1080, 1290), (1112, 1390), 11), finger((1108, 1280), (1142, 1364), 10),
             Polygon([(1080, 1190), (1165, 1248), (1166, 1258), (1150, 1262), (1105, 1250)]).buffer(3)]
    return translate(unary_union(parts).buffer(3).buffer(-3), dx)


F, B = 578, 610
front, back = [], []


def add(view, slug, *shapes):
    for s in shapes:
        view.append((slug, 'right', s))


def settle(view, cx):
    """Evens the spacing out: every shape grows a little, then gives way to the ones written before it by the same gap. Then the masses
    are cut into their muscles and everything is mirrored."""
    done, out = [], []
    middle = Polygon([(cx - 900, 0), (cx + GAP / 2, 0), (cx + GAP / 2, 2600), (cx - 900, 2600)])
    for slug, side, s in view:
        g = s.buffer(GROW)
        near = [d.buffer(GAP) for d in done if d.distance(g) < GAP]
        if near:
            g = g.difference(unary_union(near))
        if side == 'right':
            g = g.difference(middle)
        g = g.buffer(-3.5).buffer(3.5)
        done.append(g)
        for name, piece in CUTS[slug](g) if slug in CUTS else [(slug, g)]:
            out.append((name, side, piece))
            if side == 'right':
                out.append((name, 'left', scale(piece, -1, 1, origin=(cx, 0))))
    return out


def halves(first, second, *line):
    return lambda g: list(zip((first, second), cut(g, *line)))


def pecs(g):
    line = curve([(560, 582), (640, 588), (720, 606), (830, 628)], closed=False)
    up, gap = Polygon(line + [(830, 400), (560, 400)]), LineString(line).buffer(THIN)
    return [('upper-chest', g.intersection(up).difference(gap)), ('lower-chest', g.difference(up).difference(gap))]


CUTS = {
    'chest': pecs,
    'delt-front': halves('front-delt', 'middle-delt', (826, 460), (858, 525), (874, 585), (876, 660)),
    'delt-back': halves('rear-delt', 'middle-delt', (872, 460), (902, 530), (916, 590), (914, 670)),
    'inner-thigh': halves('adductors', 'adductors', (742, 1240), (694, 1306), (640, 1350), (590, 1366)),
}


# ---- front
front.append(('head', 'common', whole(F, (578, 72), (640, 86), (681, 130), (691, 192), (702, 222), (698, 252), (672, 306), (636, 355), (604, 380), (578, 386))))
front.append(('neck', 'common', whole(F, (578, 402, 1), (606, 402, 1), (580, 478, 1))))
add(front, 'neck', shape((650, 378, 1), (642, 420), (622, 460), (600, 497, 1), (590, 497, 1), (606, 440), (627, 396)))
add(front, 'trapezius', shape((662, 415, 1), (695, 445), (768, 477, 1), (742, 492, 1), (634, 494, 1), (650, 455)))
delt = shape((756, 508, 1), (778, 489), (812, 480), (852, 487), (888, 516), (914, 562), (926, 612), (925, 672, 1), (880, 640), (829, 621, 1), (802, 565), (778, 530))
add(front, 'delt-front', delt)
pec = shape((589, 600), (589, 556), (602, 524), (634, 509), (690, 508), (732, 521), (768, 556), (797, 602), (808, 636), (796, 671), (760, 705), (704, 722), (650, 718), (607, 703), (590, 672))
add(front, 'chest', pec)
add(front, 'biceps', shape((832, 648, 1), (872, 662), (912, 692), (938, 742), (946, 800), (941, 852), (928, 904, 1), (893, 884), (850, 838), (822, 778), (812, 718), (818, 672)))
add(front, 'forearm', shape((957, 848, 1), (988, 888), (1015, 952), (1030, 1030), (1049, 1166, 1), (1031, 1168, 1), (1004, 1088), (964, 988), (942, 918)),
    shape((874, 906, 1), (910, 914), (938, 936), (966, 1014), (1016, 1160, 1), (1004, 1164, 1), (934, 1064), (892, 996), (878, 948)))
front_hand = hand(); add(front, 'hands', front_hand)
add(front, 'abs', shape((590, 706, 1), (640, 730), (688, 744, 1), (689, 834, 1), (648, 811), (590, 797, 1)), shape((590, 815, 1), (640, 825), (685, 852, 1), (685, 903, 1), (590, 903, 1)),
    shape((590, 925, 1), (685, 925, 1), (682, 986, 1), (590, 988, 1)), shape((590, 1010, 1), (680, 1008, 1), (672, 1080), (653, 1150), (625, 1216), (598, 1268, 1), (590, 1268, 1)))
add(front, 'obliques', shape((711, 748, 1), (773, 729, 1), (772, 756, 1), (711, 802, 1)), shape((711, 822, 1), (772, 776, 1), (770, 808, 1), (709, 852, 1)), shape((707, 872, 1), (769, 828, 1), (767, 868, 1), (706, 906, 1)),
    shape((706, 926, 1), (766, 890, 1), (765, 946, 1), (704, 980, 1)), shape((702, 1002, 1), (766, 968, 1), (773, 1064, 1), (735, 1112), (660, 1194, 1), (690, 1100)))
add(front, 'quadriceps',
    shape((757, 1168, 1), (782, 1240), (789, 1330), (780, 1436), (752, 1544), (721, 1622, 1), (699, 1540), (684, 1440), (689, 1356), (712, 1262)),
    shape((818, 1262, 1), (826, 1350), (822, 1450), (806, 1560), (788, 1634), (764, 1652), (744, 1634, 1), (772, 1552), (798, 1440), (805, 1340)),
    shape((664, 1462, 1), (690, 1552), (702, 1612), (690, 1652), (665, 1668), (645, 1634), (637, 1562), (645, 1505)))
add(front, 'abductors', shape((776, 1140, 1), (800, 1178), (815, 1236), (814, 1290), (800, 1326, 1), (795, 1268), (782, 1206), (764, 1158)))
add(front, 'inner-thigh', shape((746, 1162, 1), (718, 1236), (690, 1330), (668, 1420), (640, 1512), (627, 1520, 1), (612, 1440), (605, 1346), (618, 1288), (672, 1230)))
add(front, 'knees', shape((718, 1650), (766, 1688), (773, 1714), (752, 1772), (722, 1836, 1), (690, 1772), (655, 1714), (662, 1690)))
add(front, 'calves', shape((666, 1752, 1), (694, 1806), (709, 1866), (708, 1950), (691, 2068, 1), (660, 1984), (643, 1892), (650, 1808)),
    shape((790, 1752, 1), (812, 1820), (818, 1900), (806, 1984), (784, 2056, 1), (790, 1960), (792, 1860)))
add(front, 'tibialis', shape((768, 1762, 1), (778, 1850), (775, 1960), (764, 2060), (752, 2180), (763, 2234), (792, 2272), (822, 2306), (814, 2323, 1), (682, 2326, 1), (672, 2308), (682, 2270), (676, 2232), (694, 2120), (718, 1990), (730, 1868)))

# ---- back
back.append(('head', 'common', whole(B, (610, 68), (668, 80), (713, 130), (725, 196), (748, 236), (730, 266), (706, 300), (690, 342, 1), (656, 328), (610, 344))))
add(back, 'neck', shape((636, 344), (660, 346), (668, 390), (690, 426), (730, 449, 1), (628, 449, 1), (627, 380)))
add(back, 'trapezius', shape((621, 500), (642, 474), (684, 461), (760, 462), (824, 475, 1), (772, 505), (742, 545), (716, 640), (680, 712), (632, 788, 1), (621, 784, 1)))
add(back, 'lower-back', shape((628, 806, 1), (658, 870), (698, 950), (729, 1021, 1), (690, 1050), (625, 1096, 1), (621, 1000)))
add(back, 'upper-back', shape((784, 514, 1), (812, 562), (856, 626, 1), (846, 662), (800, 679), (750, 680), (711, 664, 1), (734, 590), (758, 538)))
add(back, 'lats', shape((714, 690, 1), (778, 699), (841, 681, 1), (833, 760), (806, 860), (772, 942), (738, 1003, 1), (698, 920), (650, 796, 1)))
add(back, 'obliques', shape((784, 940, 1), (788, 1056, 1), (748, 1026, 1)))
delt = shape((795, 510, 1), (822, 490), (858, 480), (902, 495), (936, 535), (955, 590), (959, 667, 1), (914, 645), (862, 611), (822, 562))
add(back, 'delt-back', delt)
add(back, 'triceps', shape((868, 641, 1), (908, 656), (946, 686), (970, 736), (986, 834, 1), (950, 788), (908, 738), (858, 722, 1), (858, 680)), shape((851, 736, 1), (902, 746, 1), (914, 790), (918, 902, 1), (880, 850), (856, 792)),
    shape((928, 784, 1), (956, 812), (974, 870), (980, 968, 1), (952, 944), (929, 906, 1)))
add(back, 'forearm', shape((998, 888, 1), (1012, 930), (1026, 1000), (1042, 1080), (1062, 1166, 1), (1048, 1166, 1), (1018, 1080), (994, 990), (986, 930)), shape((1018, 912, 1), (1048, 984), (1070, 1066), (1092, 1166, 1), (1076, 1166, 1), (1054, 1070), (1036, 990)),
    shape((901, 936, 1), (940, 964), (982, 986), (1002, 1044), (1042, 1164, 1), (1026, 1160, 1), (962, 1080), (920, 1002)))
add(back, 'hands', hand(B - F))
add(back, 'gluteal', shape((621, 1112, 1), (652, 1092), (712, 1088), (770, 1110), (812, 1158), (822, 1212), (805, 1274), (765, 1317), (710, 1332), (655, 1318), (621, 1286, 1)))
add(back, 'abductors', shape((672, 1078, 1), (712, 1052), (756, 1050), (796, 1078), (822, 1132), (828, 1176, 1), (806, 1138), (768, 1100), (720, 1080)))
add(back, 'hamstring', shape((832, 1254, 1), (848, 1350), (845, 1450), (820, 1568, 1), (812, 1480), (800, 1390), (796, 1318, 1)), shape((736, 1346, 1), (784, 1326, 1), (794, 1430), (808, 1560), (805, 1704, 1), (776, 1650), (756, 1590), (748, 1480)),
    shape((720, 1350, 1), (734, 1440), (740, 1560), (734, 1640), (704, 1724, 1), (686, 1620), (668, 1520), (675, 1420), (698, 1366)))
add(back, 'adductors', shape((630, 1326, 1), (706, 1346, 1), (676, 1400), (664, 1480), (672, 1580), (690, 1690, 1), (664, 1610), (642, 1500), (630, 1400)))
add(back, 'calves', shape((763, 1654, 1), (802, 1722), (835, 1810), (842, 1890), (816, 2002, 1), (790, 1968), (764, 1932, 1)), shape((745, 1654, 1), (748, 1800), (747, 1932, 1), (712, 2002, 1), (690, 1940), (680, 1862), (700, 1762)),
    shape((764, 1966, 1), (807, 2024, 1), (790, 2130), (754, 2230, 1), (740, 2230, 1), (728, 2130), (714, 2026, 1)))
add(back, 'feet', shape((793, 2168, 1), (796, 2230), (822, 2272), (853, 2306), (844, 2325, 1), (724, 2325, 1), (716, 2300), (722, 2242, 1), (745, 2246), (770, 2222)))


front, back = settle(front, F), settle(back, B)


def path(g):
    pts = list(g.simplify(0.35).exterior.coords)[:-1]
    return 'M' + 'L'.join(f'{x:.1f} {y:.1f}' for x, y in pts) + 'Z'


def view(items):
    out = {}
    for slug, side, g in items:
        for p in getattr(g, 'geoms', [g]):
            if p.area > 60:
                out.setdefault(slug, {}).setdefault(side, []).append(path(p))
    return [{'slug': k, **v} for k, v in out.items()]


json.dump({'source': 'Drawn for Spotter: tool/body2d/draw_body.py', 'front': view(front), 'back': view(back)}, open('assets/body_map.json', 'w'), separators=(',', ':'))

if len(sys.argv) > 1:
    from PIL import Image, ImageDraw
    im = Image.new('RGB', (2560, 2400), (13, 15, 19)); d = ImageDraw.Draw(im)
    demo = {'middle-delt': '#6CCDEA', 'front-delt': '#6CCDEA', 'rear-delt': '#6CCDEA', 'upper-chest': '#CDD1D9', 'lower-chest': '#CDD1D9', 'trapezius': '#CDD1D9', 'lower-back': '#CDD1D9', 'biceps': '#F0C463', 'forearm': '#F0C463',
            'triceps': '#BE8444', 'quadriceps': '#BE8444', 'adductors': '#BE8444', 'hamstring': '#BE8444', 'gluteal': '#BE8444', 'abductors': '#BE8444', 'lats': '#66717F', 'calves': '#5AB584'}
    for items, dx in ((front, 0), (back, 1260)):
        for slug, _, g in items:
            for p in getattr(g, 'geoms', [g]):
                d.polygon([(x + dx, y) for x, y in p.exterior.coords], fill=demo.get(slug, '#475163'))
    im.resize((1280, 1200), Image.LANCZOS).save(sys.argv[1])
