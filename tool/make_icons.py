"""Draws Andy's app icon and splash mark, and writes every size the
platforms need. Run from the repository root: python3 tool/make_icons.py"""
import json
import math
import os

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = 2048  # master size, scaled down at the end for clean edges

AMBER, EMBER, ROSE = (242, 165, 65), (228, 87, 46), (184, 51, 106)
CREAM = (250, 246, 241)


def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def gradient(size):
    """Diagonal amber -> ember -> rose, like the worth card."""
    img = Image.new('RGB', (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            t = (x + y) / (2 * (size - 1))
            px[x, y] = lerp(AMBER, EMBER, t / 0.55) if t < 0.55 else lerp(EMBER, ROSE, (t - 0.55) / 0.45)
    return img


def mark(size, scale=1.0, color=(255, 255, 255, 255)):
    """The A with a spark, on transparent, centred. scale = share of the
    canvas the A's height takes."""
    img = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    h = size * scale
    cx, cy = size / 2, size / 2 + h * 0.04
    top = (cx, cy - h / 2)
    left = (cx - h * 0.40, cy + h / 2)
    right = (cx + h * 0.40, cy + h / 2)
    w = h * 0.17  # stroke width

    def stroke(a, b):
        d.line([a, b], fill=color, width=round(w))
        for p in (a, b):
            d.ellipse([p[0] - w / 2, p[1] - w / 2, p[0] + w / 2, p[1] + w / 2], fill=color)

    stroke(top, left)
    stroke(top, right)
    # Crossbar a little below the middle.
    t = 0.62
    a = (top[0] + (left[0] - top[0]) * t, top[1] + (left[1] - top[1]) * t)
    b = (top[0] + (right[0] - top[0]) * t, top[1] + (right[1] - top[1]) * t)
    d.line([a, b], fill=color, width=round(w * 0.8))
    # Spark: a four-point star up and to the right of the apex.
    sx, sy, r = cx + h * 0.40, cy - h * 0.40, h * 0.15
    pts = []
    for i in range(8):
        ang = math.pi / 4 * i - math.pi / 2
        rad = r if i % 2 == 0 else r * 0.28
        pts.append((sx + rad * math.cos(ang), sy + rad * math.sin(ang)))
    d.polygon(pts, fill=color)
    return img


def full_icon(size, rounded=False):
    """Gradient tile with the mark. rounded=True gives a transparent-corner
    rounded square for legacy Android launchers."""
    base = gradient(256).resize((S, S), Image.BICUBIC).convert('RGBA')
    m = mark(S, 0.56)
    shadow = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    shadow.paste((90, 20, 40, 90), mask=m.split()[3])
    shadow = shadow.filter(ImageFilter.GaussianBlur(S * 0.012))
    base.alpha_composite(shadow, (0, round(S * 0.012)))
    base.alpha_composite(m)
    if rounded:
        mask = Image.new('L', (S, S), 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, S - 1, S - 1], radius=S * 0.22, fill=255)
        base.putalpha(mask)
    return base.resize((size, size), Image.LANCZOS)


def save(img, *parts):
    path = os.path.join(ROOT, *parts)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)


res = ['android', 'app', 'src', 'main', 'res']
densities = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}

# Android: legacy icons, adaptive foreground and monochrome, splash mark.
for name, f in densities.items():
    save(full_icon(round(48 * f), rounded=True), *res, f'mipmap-{name}', 'ic_launcher.png')
    fg = mark(round(108 * f) * 4, 0.40).resize((round(108 * f),) * 2, Image.LANCZOS)
    save(fg, *res, f'mipmap-{name}', 'ic_launcher_foreground.png')
    save(fg, *res, f'mipmap-{name}', 'ic_launcher_monochrome.png')
    splash = mark(round(160 * f) * 4, 0.55, color=EMBER + (255,)).resize((round(160 * f),) * 2, Image.LANCZOS)
    save(splash, *res, f'drawable-{name}', 'splash_mark.png')

# iOS: every slot in the asset catalogue, square and opaque.
iconset = os.path.join(ROOT, 'ios', 'Runner', 'Assets.xcassets', 'AppIcon.appiconset')
for item in json.load(open(os.path.join(iconset, 'Contents.json')))['images']:
    px = round(float(item['size'].split('x')[0]) * int(item['scale'][0]))
    save(full_icon(px).convert('RGB'), iconset, item['filename'])

# Web preview and store assets.
save(full_icon(192, rounded=True), 'web', 'icons', 'Icon-192.png')
save(full_icon(512, rounded=True), 'web', 'icons', 'Icon-512.png')
save(full_icon(192).convert('RGB'), 'web', 'icons', 'Icon-maskable-192.png')
save(full_icon(512).convert('RGB'), 'web', 'icons', 'Icon-maskable-512.png')
save(full_icon(64, rounded=True), 'web', 'favicon.png')
save(full_icon(512).convert('RGB'), 'store', 'icon-512.png')

# Play Store feature graphic, 1024 x 500.
fg = gradient(128).resize((1024, 1024), Image.BICUBIC).crop((0, 262, 1024, 762)).convert('RGBA')
m = mark(1400, 0.56).resize((420, 420), Image.LANCZOS)
fg.alpha_composite(m, (60, 40))
save(fg.convert('RGB'), 'store', 'feature-graphic-base.png')
print('icons written')
