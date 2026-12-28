#!/usr/bin/env python3
"""Draws the app icons as SVG in one HTML page per output, for photo.sh to photograph.

The app's own icon, which shows no rank: a weight plate with two arrows going up, on Spotter's mint. And three sets, one icon per rank
(Iron to Immortal):
  plate     the rank's emblem (the app's own drawing, exported by emblems_test.dart) on a weight plate edged in the rank's metal
  dumbbell  a dumbbell with the rank's crystals for heads, bigger with every rank
  bar       a loaded barbell with one plate for every rank reached: 1 at Iron, 9 at Immortal

Usage: draw.py <work dir with emblem-<tier>.png>
"""
import math
import sys

TIERS = ['iron', 'bronze', 'silver', 'gold', 'platinum', 'diamond', 'champion', 'olympian', 'immortal']

# The colours of rank_badge.dart: the stone, then the metal it is set in ('m' + tier), brightest first.
RAMPS = dict(
    iron='C9CBCD 8F9294 5B5E61 2B2D30', bronze='FFE2C4 D99A62 9A5A2B 4A2510', silver='FFFFFF D3DCE4 8E9CAA 465361',
    gold='FFF7CF FFD25A DB9318 7A4604', platinum='E6FFFD 7FE3E2 2A9AA6 0A4854', diamond='FBF0FF CB9BFF 8145E0 34107E',
    champion='E4FFEF 6CEBA6 1FA463 064A2B', olympian='E6F0FF 7BA6FF 2C5BEB 0B1F80', immortal='FFBEC4 D62C48 6E1628 1E060E',
    miron='9DA0A3 66696C 3C3E41 1D1E20', mbronze='FFD9B0 C98A55 7E4A24 3A1D0C', msilver='FFFFFF C6D0D9 7C8996 36414C',
    mgold='FFF6CE FFCF5C C98312 5E3603', mplatinum='F0FFFE A9E4E6 4A9BA6 123F4A', mdiamond='FFFFFF E0CBFF 9A74DB 3C2278',
    mimmortal='FFE6E0 F08C8C 93283C 2A0810')
RAMPS = {k: [tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for h in v.split()] for k, v in RAMPS.items()}
RAMPS['mchampion'] = RAMPS['molympian'] = RAMPS['mgold']

DEFS = '''<defs>
<linearGradient id="steel" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#F6F9FC"/><stop offset=".5" stop-color="#B9C4D2"/><stop offset="1" stop-color="#76849A"/></linearGradient>
<filter id="sh" x="-30%" y="-30%" width="160%" height="160%"><feDropShadow dx="0" dy="18" stdDeviation="22" flood-color="#00140A" flood-opacity=".42"/></filter>
</defs>'''
_ids = 0


def at(ramp, f):
    """The ramp's colour at [f]: 0 the brightest, 1 the darkest."""
    r, x = RAMPS[ramp], max(0, min(1, f)) * 3
    i = min(int(x), 2)
    return '#%02x%02x%02x' % tuple(round(r[i][k] + (r[i + 1][k] - r[i][k]) * (x - i)) for k in range(3))


def grad(y0, y1, colors, x0=0, x1=0):
    global _ids
    _ids += 1
    stops = ''.join(f'<stop offset="{i / (len(colors) - 1)}" stop-color="{c}"/>' for i, c in enumerate(colors))
    return f'<linearGradient id="g{_ids}" gradientUnits="userSpaceOnUse" x1="{x0}" y1="{y0}" x2="{x1}" y2="{y1}">{stops}</linearGradient>', f'url(#g{_ids})'


def glow(color, y, r, opacity):
    global _ids
    _ids += 1
    return (f'<radialGradient id="q{_ids}"><stop offset="0" stop-color="{color}" stop-opacity="{opacity}"/><stop offset="1" stop-color="{color}" stop-opacity="0"/></radialGradient>'
            f'<circle cx="512" cy="{y}" r="{r}" fill="url(#q{_ids})"/>')


def rect(cx, cy, w, h, r, fill):
    return f'<rect x="{cx - w / 2}" y="{cy - h / 2}" width="{w}" height="{h}" rx="{r}" fill="{fill}"/>'


def shadow(x):
    return f'<g filter="url(#sh)">{x}</g>'


def ground(t):
    """The rank's colour with rays from the middle. Drawn past the edges: Android's icons move over it."""
    d, f = grad(0, 1024, [at(t, .74), at(t, .93), at(t, 1)])
    ray = lambda a: f'<path d="M 512 512 L {512 + 1200 * math.cos(a - .09):.0f} {512 + 1200 * math.sin(a - .09):.0f} L {512 + 1200 * math.cos(a + .09):.0f} {512 + 1200 * math.sin(a + .09):.0f} Z"/>'
    rays = ''.join(ray(i * math.pi / 8 + .2) for i in range(16))
    page = 'x="-300" y="-300" width="1624" height="1624"'
    return f'{d}<rect {page} fill="{f}"/><rect {page} fill="#000" opacity=".28"/><g fill="{at(t, .2)}" opacity=".06">{rays}</g>' + glow(at(t, .36), 512, 600, .62)


def plate(t):
    m = 'm' + t
    d, rim = grad(90, 930, [at(m, .03), at(m, .36), at(m, .7), at(m, .45)], 250, 760)
    d2, rubber = grad(140, 900, ['#39414F', '#171B23', '#0B0D12'], 300, 700)
    x, y = 512 + 356 * math.sin(1), 512 - 356 * math.cos(1)
    grips = ''.join(f'<path d="M 512 156 A 356 356 0 0 1 {x:.1f} {y:.1f}" fill="none" stroke="{at(m, .42)}" stroke-opacity=".5" stroke-width="22" stroke-linecap="round" transform="rotate({a - 28.6} 512 512)"/>' for a in (0, 90, 180, 270))
    # The emblem: drawn in a 120 x 130 box, its crystal's middle at 59 (67 under a crown).
    k, s = .93, 1024 / 130
    crowned = TIERS.index(t) >= 6
    top = (522 if crowned else 500) - (67 if crowned else 59) * s * k
    emblem = shadow(f'<image href="emblem-{t}.png" x="{512 - 512 * k:.0f}" y="{top:.0f}" width="{1024 * k:.0f}" height="{1024 * k:.0f}"/>')
    return (d + shadow(f'<circle cx="512" cy="512" r="440" fill="{rim}"/>') + d2 + f'<circle cx="512" cy="512" r="404" fill="{rubber}"/>' + grips
            + '<circle cx="512" cy="512" r="300" fill="#07090D" opacity=".75"/>' + glow(at(t, .36), 512, 330, .55) + emblem)


def side_plate(x, w, h, t):
    k = 'm' + t if TIERS.index(t) < 3 else t
    y, r, s = 512 - h / 2, min(36, w * .3), w * .34
    c = min(r, s)
    d, face = grad(y, y + h, [at(k, .03), at(k, .33), at(k, .68)])
    d2, edge = grad(y, y + h, [at(k, .3), at(k, .62), at(k, .9)])
    return (d + d2 + shadow(rect(x, 512, w, h, r, face))
            + f'<path d="M {x + w / 2 - s} {y} h {s - c} q {c} 0 {c} {r} v {h - 2 * r} q 0 {r} {-c} {r} h {c - s} Z" fill="{edge}"/>'
            + f'<rect x="{x - w * .34}" y="{y + 42}" width="{min(12, w * .14)}" height="{h - 84}" rx="6" fill="#fff" opacity=".7"/>')


def spark(x, y, r):
    n = r * .12
    return f'<path d="M {x} {y - r} Q {x + n} {y - n} {x + r} {y} Q {x + n} {y + n} {x} {y + r} Q {x - n} {y + n} {x - r} {y} Q {x - n} {y - n} {x} {y - r} Z" fill="#fff"/>'


def bar(t):
    """The newest rank's plate is the tallest; the ones before it follow, down to Iron."""
    i = TIERS.index(t)
    n = i + 1
    tall = [560, 620, 680, 730, 770, 800, 825, 845, 865][i]
    wide = [190, 176, 164, 150, 138, 126, 118, 112, 108][i]
    gap = [0, 18, 16, 14, 12, 10, 9, 8, 7][i]
    low = [1, .70, .54, .44, .38, .34, .31, .29, .27][i]
    thin = [1, .86, .76, .70, .66, .62, .60, .58, .56][i]
    step = lambda k: k / (n - 1) if n > 1 else 0
    H = [tall * (1 - (1 - low) * step(k) ** .92) for k in range(n)]
    W = [wide * (1 - (1 - thin) * step(k)) for k in range(n)]
    total = sum(W) + gap * (n - 1)
    if total > 800:
        W = [w * (800 - gap * (n - 1)) / sum(W) for w in W]
        total = 800
    x = first = (1024 - total) / 2 + 22
    # From Diamond on the bar lights up, more with every rank.
    out = glow(at(t, .3), 512, 430 + 55 * (i - 5), .45 + .11 * (i - 5)) if i >= 5 else ''
    out += rect(512, 512, 2200, 84, 0, 'url(#steel)')
    metal = 'mgold' if i in (6, 7) else 'm' + t if i >= 3 else 'msilver'
    d, f = grad(400, 624, [at(metal, .03), at(metal, .35), at(metal, .75)])
    out += d + rect(x - 32, 512, 42, 220, 16, f)
    plates = []
    for k in range(n):
        plates.append(side_plate(x + W[k] / 2, W[k], H[k], TIERS[i - k]))
        x += W[k] + gap
    out += ''.join(reversed(plates))
    for a, b, r in [(first + W[0] * .14, 512 - tall / 2 + 34, 54), (800, 236, 36), (872, 770, 30), (690, 150, 22)][:max(0, i - 4)]:
        out += spark(a, b, r)
    return out


# The app's crystal (rank_badge.dart), in its 120 x 130 box: corners, then the faces with their brightest and darkest tone.
CORNERS = dict(top=(60, 11), ur=(89, 34), lr=(80, 84), bot=(60, 107), ll=(40, 84), ul=(31, 34), t1=(60, 30), t2=(77, 46), t3=(60, 82), t4=(43, 46), mr=(84.6, 58), ml=(35.4, 58))
FACES = [('ul top t1 t4', .02, .30), ('top ur t2 t1', .24, .46), ('ul t4 ml', .30, .42), ('ml t4 t3 ll', .42, .62), ('ur mr t2', .52, .66), ('mr lr t3 t2', .68, .88),
         ('ll t3 bot', .60, .40), ('t3 lr bot', .94, .72), ('t1 t3 t4', .14, .58), ('t1 t2 t3', .32, .72)]


def crystal(t, metal, place):
    points = lambda names, k=1: ' '.join(f'{60 + (CORNERS[n][0] - 60) * k:.2f},{59 + (CORNERS[n][1] - 59) * k:.2f}' for n in names.split())
    outline = 'top ur lr bot ll ul'
    d, f = grad(5, 113, [at(metal, .02), at(metal, .36), at(metal, .7), at(metal, .4)], 30, 85)
    out = (f'<g transform="{place} translate(-60 -59)">{d}<polygon points="{points(outline, 1.17)}" fill="{f}" stroke="{f}" stroke-width="2" stroke-linejoin="round"/>'
           f'<polygon points="{points(outline, 1.045)}" fill="{at(t, .97)}"/>')
    for names, a, b in FACES:
        ys = [CORNERS[n][1] for n in names.split()]
        d, f = grad(min(ys), max(ys), [at(t, a), at(t, b)])
        out += d + f'<polygon points="{points(names)}" fill="{f}" stroke="{f}" stroke-width=".5"/>'
    return out + ('<polygon points="31,34 60,11 66,16 38,66 35.4,58" fill="#fff" opacity=".16"/>'
                  '<polyline points="43,46 60,30 77,46" fill="none" stroke="#fff" stroke-opacity=".6" stroke-width=".9"/></g>')


def dumbbell(t):
    """Crystals for heads. It grows with every rank, and gets another metal disc inside each head at Gold and at Champion."""
    i = TIERS.index(t)
    k, m = .60 + .058 * i, 'm' + t
    discs = 1 + (i >= 3) + (i >= 6)
    d, f = grad(400, 624, [at(m, .03), at(m, .35), at(m, .75)])
    x = 290
    body = rect(512, 512, 460, 96, 20, 'url(#steel)')
    # Heads first, discs over their inner tips.
    for side, turn in ((1, -90), (-1, 90)):
        body += crystal(t, m, f'translate({512 + side * x} 512) rotate({turn}) scale(6.3 3.7)')
    body += d
    for n in range(discs):
        for side in (1, -1):
            body += rect(512 + side * (122 - n * 42), 512, 34, 236 - n * 48, 15, f)
    out = glow(at(t, .3), 512, 430 + 55 * (i - 5), .45 + .11 * (i - 5)) if i >= 5 else ''
    out += f'<g transform="translate(512 512) rotate(-45) scale({k:.3f}) translate(-512 -512)">{shadow(body)}</g>'
    for a, b, r in [(236, 262, 50), (800, 760, 40), (330, 160, 26), (700, 880, 22)][:max(0, i - 4)]:
        out += spark(a, b, r)
    return out


MINT = ['#D9FFE5', '#7CF29C', '#2FBF69']


def main_ground():
    d, f = grad(0, 1024, ['#A9FFC3', '#66E88D', '#2DBB66'])
    page = 'x="-300" y="-300" width="1624" height="1624"'
    ray = lambda a: f'<path d="M 512 512 L {512 + 1200 * math.cos(a - .09):.0f} {512 + 1200 * math.sin(a - .09):.0f} L {512 + 1200 * math.cos(a + .09):.0f} {512 + 1200 * math.sin(a + .09):.0f} Z"/>'
    return f'{d}<rect {page} fill="{f}"/><g fill="#fff" opacity=".10">{"".join(ray(i * math.pi / 8 + .2) for i in range(16))}</g>' + glow('#FFFFFF', 440, 620, .45)


def main_front():
    d, rim = grad(90, 930, ['#6A768A', '#2A3342', '#0C1016', '#303A4A'], 250, 760)
    d2, rubber = grad(140, 900, ['#363F4E', '#181D26', '#0A0D12'], 300, 700)
    d3, dish = grad(200, 824, ['#0B0E14', '#1A202A'])
    out = d + shadow(f'<circle cx="512" cy="512" r="440" fill="{rim}"/>') + d2 + f'<circle cx="512" cy="512" r="412" fill="{rubber}"/>'
    # The grips of a bumper plate, then the dish the arrows sit in.
    x, y = 512 + 356 * math.sin(.75), 512 - 356 * math.cos(.75)
    out += ''.join(f'<path d="M 512 156 A 356 356 0 0 1 {x:.1f} {y:.1f}" fill="none" stroke="#05070A" stroke-opacity=".75" stroke-width="40" stroke-linecap="round" transform="rotate({a - 21.5} 512 512)"/>'
                   for a in (0, 90, 180, 270))
    out += d3 + f'<circle cx="512" cy="512" r="300" fill="{dish}"/><circle cx="512" cy="512" r="300" fill="none" stroke="#7CF29C" stroke-opacity=".35" stroke-width="8"/>' + glow('#7CF29C', 500, 300, .34)
    for top in (334, 510):
        d, f = grad(top - 40, top + 190, MINT)
        arrow = lambda dy, stroke, w, more='': f'<path d="M 362 {top + 142 + dy} L 512 {top + dy} L 662 {top + 142 + dy}" fill="none" stroke="{stroke}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round" {more}/>'
        out += d + shadow(arrow(12, '#0E6B3A', 88) + arrow(0, f, 88)) + arrow(-24, '#fff', 9, 'opacity=".6"')
    return out


SETS = {'plate': (plate, .98), 'dumbbell': (dumbbell, .86), 'bar': (bar, .8)}


def page(path, cells, view, px, cols=5):
    body = ''.join(f'<svg width="{px}" height="{px}" viewBox="{view}">{c}</svg>' for c in cells)
    open(path, 'w').write(f'<meta charset="utf-8"><style>*{{margin:0}}body{{width:{px * cols}px;font-size:0}}svg{{display:inline-block;overflow:hidden}}</style>'
                          f'<svg width="0" height="0" style="position:absolute">{DEFS}</svg>{body}')


if __name__ == '__main__':
    out = sys.argv[1]
    whole = [ground(t) + draw(t) for draw, _ in SETS.values() for t in TIERS] + [main_ground() + main_front()]
    page(f'{out}/whole.html', whole, '0 0 1024 1024', 1024)
    # Android: 108 dp layers of which the middle 72 show, under any mask (the bar, whose plates reach into the corners, a little smaller).
    page(f'{out}/ground.html', [ground(t) for t in TIERS] + [main_ground()], '-256 -256 1536 1536', 432)
    fit = lambda x, k: f'<g transform="translate(512 512) scale({k}) translate(-512 -512)">{x}</g>'
    page(f'{out}/front.html', [fit(draw(t), k) for draw, k in SETS.values() for t in TIERS] + [fit(main_front(), .98)], '-256 -256 1536 1536', 432)
