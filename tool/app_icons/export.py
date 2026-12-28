#!/usr/bin/env python3
"""Cuts the photographed pages into every icon file the apps and the website use. Needs Pillow. Usage: export.py <work dir>, from the repo's root."""
import glob
import json
import os
import sys

from PIL import Image

from draw import SETS, TIERS

work = sys.argv[1]
NAMES = [f'{s}_{t}' for s in SETS for t in TIERS]
MAIN = 'spotter'  # the app's own icon, drawn after the sets


def cell(sheet, n, px, cols=5):
    x, y = n % cols * px, n // cols * px
    return sheet.crop((x, y, x + px, y + px))


whole, ground, front = (Image.open(f'{work}/{n}.png') for n in ('whole', 'ground', 'front'))
icons = {k: cell(whole, n, 1024).convert('RGB') for n, k in enumerate(NAMES + [MAIN])}
main = icons[MAIN]


def save(img, path, **kw):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, **kw)


# iPhone: the main icon in every size it has, and one picture for each of the others (Xcode makes the sizes).
catalog = 'ios/Runner/Assets.xcassets'
for path in glob.glob(f'{catalog}/AppIcon.appiconset/*.png') + ['ios/SpotterWatchApp/Assets.xcassets/AppIcon.appiconset/icon.png']:
    save(main.resize(Image.open(path).size, Image.LANCZOS), path, optimize=True)
for name in NAMES:
    folder = f'{catalog}/Icon{name.title().replace("_", "")}.appiconset'
    save(icons[name], f'{folder}/icon.png', optimize=True)
    json.dump({'images': [{'filename': 'icon.png', 'idiom': 'universal', 'platform': 'ios', 'size': '1024x1024'}], 'info': {'author': 'xcode', 'version': 1}},
              open(f'{folder}/Contents.json', 'w'), indent=2)


# Android: two layers each. A rank's ground is shared by the sets.
def layers(res, names):
    for n, t in enumerate(TIERS + [MAIN]):
        if any(x.split('_')[-1] == t for x in names):
            save(cell(ground, n, 432).convert('RGB'), f'{res}/drawable-xxxhdpi/icon_ground_{t}.webp', quality=88, method=6)
    for n, name in enumerate(NAMES + [MAIN]):
        if name in names:
            save(cell(front, n, 432), f'{res}/drawable-xxxhdpi/icon_{name}.webp', quality=90, method=6)


def adaptive(path, name):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, 'w').write('<?xml version="1.0" encoding="utf-8"?>\n<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
                          f'  <background android:drawable="@drawable/icon_ground_{name.split("_")[-1]}"/>\n  <foreground android:drawable="@drawable/icon_{name}"/>\n</adaptive-icon>\n')


phone, wear = 'android/app/src/main/res', 'android/wear/src/main/res'
layers(phone, NAMES + [MAIN])
layers(wear, [MAIN])
for res in (phone, wear):
    adaptive(f'{res}/mipmap-anydpi-v26/ic_launcher.xml', MAIN)
    for path in glob.glob(f'{res}/mipmap-*dpi/ic_launcher.png'):
        save(main.resize(Image.open(path).size, Image.LANCZOS), path, optimize=True)
for name in NAMES:
    adaptive(f'{phone}/mipmap-anydpi-v26/ic_{name}.xml', name)

# Inside the app, the website, and the original.
for name, img in icons.items():
    for folder in ('assets/app_icons', 'website/public/icons'):
        save(img.resize((288, 288), Image.LANCZOS), f'{folder}/{name}.webp', quality=88, method=6)
for path in ('website/public/icon.png', 'website/src/app/icon.png', 'branding/app_icon.png'):
    save(main.resize(Image.open(path).size, Image.LANCZOS), path, optimize=True)
