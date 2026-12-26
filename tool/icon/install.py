"""Puts the drawn icon into every size iOS asks for: python tool/icon/install.py <icon.png>"""
import json, sys
from PIL import Image
d = 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
src = Image.open(sys.argv[1]).convert('RGB')
for i in json.load(open(f'{d}/Contents.json'))['images']:
    px = round(float(i['size'].split('x')[0]) * int(i['scale'][0]))
    src.resize((px, px), Image.LANCZOS).save(f"{d}/{i['filename']}")
