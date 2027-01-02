"""PNGs of tool/website_art.sh -> the website's WebP files. The app's pictures get the clock and battery a phone shows on top."""
import glob, os, shutil, sys
from PIL import Image, ImageDraw, ImageFont

src, public = sys.argv[1], sys.argv[2]


def save(im, name, width, quality=86):
    f = f'{public}/{name}.webp'
    os.makedirs(os.path.dirname(f), exist_ok=True)
    im.resize((width, round(im.height * width / im.width)), Image.LANCZOS).save(f, quality=quality, method=4)


# ---- exercise pictures: moving, and a still for people who turned motion off
for i in ('Barbell_Squat', 'Pullups', 'Bent_Over_Barbell_Row', 'Side_Lateral_Raise', 'Leg_Press', 'Cable_Crossover'):
    os.makedirs(f'{public}/exercises', exist_ok=True)
    shutil.copy(f'assets/library/steps/{i}.webp', f'{public}/exercises/{i}.webp')
    shutil.copy(f'assets/library/small/{i}.webp', f'{public}/exercises/{i}-still.webp')

# ---- art: only what the page shows
WIDTH = {'ranks': 360, 'engine': 320, 'spotters': 360, 'seasons': 480, 'achievements': 200}
BADGES = {'sessions', 'streakDays', 'prs', 'bestExerciseTier', 'totalVolumeKg', 'zone2Hours'}
for f in glob.glob(f'{src}/art/*/*.png'):
    group, name = os.path.basename(os.path.dirname(f)), os.path.basename(f)[:-4]
    if group == 'achievements' and name.split('-')[0] not in BADGES:
        continue
    save(Image.open(f), f'{group}/{name}', WIDTH[group])

# ---- screenshots
SHOTS = {
    'theme-mint': 'theme-mint', 'theme-ocean': 'theme-ocean', 'theme-ember': 'theme-ember', 'theme-volt': 'theme-volt', 'theme-light': 'theme-light',
    'theme-neon': 'theme-neon', 'theme-gold': 'theme-gold', 'theme-midnight': 'theme-midnight', 'home-aurora': 'home-aurora',
    'home-eclipse': 'home-eclipse', 'home-celestial': 'home-celestial', 'home-2': 'ego-home', 'home-3': 'home-tasks', 'ego-rules': 'ego-rules',
    'train': 'train', 'progress': 'body', 'ladder': 'ranks', 'profile': 'profile-hub', 'store': 'store', 'store-themes': 'store-themes',
    'season': 'season', 'card': 'my-card', 'how-to-earn': 'how-to-earn', 'rankup': 'rankup', 'engine': 'engine', 'engine-ladder': 'engine-forms',
    'volume': 'volume', 'lifts': 'lifts', 'history': 'rank-history', 'cardio-plan': 'cardio-plan', 'cardio-live': 'cardio-live', 'cardio-report': 'cardio-report', 'finish': 'finish', 'logger-lighter': 'logger-lighter',
}


def status_bar(im):
    k = im.width / 402
    d = ImageDraw.Draw(im)
    dark = sum(im.getpixel((round(20 * k), round(30 * k)))[:3]) < 384
    ink = (255, 255, 255) if dark else (0, 0, 0)
    font = ImageFont.truetype('assets/fonts/Barlow-SemiBold.ttf', round(18 * k))
    d.text((60 * k, 31 * k), '9:41', font=font, fill=ink, anchor='mm')
    for i in range(4):  # signal
        d.rounded_rectangle([(298 + i * 5) * k, (33 - i * 2.6) * k, (301.4 + i * 5) * k, 37 * k], 1 * k, fill=ink)
    d.rounded_rectangle([326 * k, 25 * k, 350 * k, 37 * k], 4 * k, outline=ink, width=max(1, round(1.2 * k)))
    d.rounded_rectangle([328 * k, 27 * k, 348 * k, 35 * k], 2.4 * k, fill=ink)
    d.rounded_rectangle([351.4 * k, 29 * k, 352.8 * k, 33 * k], 0.7 * k, fill=ink)
    d.rounded_rectangle([140 * k, 13 * k, 262 * k, 49 * k], 18 * k, fill=(0, 0, 0))
    return im


for f in glob.glob(f'{src}/shots/site-*.png'):
    name = os.path.basename(f)[8:-4]
    if name in SHOTS:
        im = Image.open(f).convert('RGB')
        if name == 'logger-lighter':  # tests have no font with an arrow, a phone has: "6 × 100 kg → Platinum 3"
            k, d = im.width / 402, ImageDraw.Draw(im)
            d.rectangle([80.5 * k, 465 * k, 88 * k, 478 * k], fill=im.getpixel((round(300 * k), round(471 * k))))
            d.line([81.5 * k, 471.5 * k, 87.5 * k, 471.5 * k], fill=(139, 143, 152), width=max(1, round(1.1 * k)))
            d.line([84.8 * k, 469 * k, 87.5 * k, 471.5 * k, 84.8 * k, 474 * k], fill=(139, 143, 152), width=max(1, round(1.1 * k)))
        save(status_bar(im), f'shots/{SHOTS[name]}', 640, 82)
    if name == 'cardio-wide':  # on its side: no clock on top, the island on the left
        im = Image.open(f).convert('RGB')
        k = im.height / 402
        ImageDraw.Draw(im).rounded_rectangle([13 * k, 140 * k, 49 * k, 262 * k], 18 * k, fill=(0, 0, 0))
        save(im, 'shots/cardio-wide', 1280, 84)


# ---- pictures taken on simulators with the demo app (tool/demo): the logger, the widgets and the Watch.
# DEVICE=<folder>: <name>.png for the phone, watch-<name>.png for the Watch.
if os.environ.get('DEVICE'):
    for f in glob.glob(f"{os.environ['DEVICE']}/*.png"):
        name = os.path.basename(f)[:-4]
        im = Image.open(f).convert('RGB')
        if name.startswith('watch-'):  # the simulator's "no iPhone" sign and its clock go, 9:41 comes
            k = im.width / 374
            d = ImageDraw.Draw(im)
            d.rectangle([225 * k, 22 * k, im.width, 66 * k], fill=(0, 0, 0))
            d.text((346 * k, 45 * k), '9:41', font=ImageFont.truetype('assets/fonts/Barlow-SemiBold.ttf', round(31 * k)), fill=(255, 255, 255), anchor='rm')
        save(im, f'shots/{name}', 374 if name.startswith('watch-') else 640, 86)
