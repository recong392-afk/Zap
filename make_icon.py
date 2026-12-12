"""Génère l'icône de Zap (éclair) pour toutes les densités Android.
Usage : python3 make_icon.py android/app/src/main/res
Nécessite : pip install pillow numpy
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

RES = sys.argv[1] if len(sys.argv) > 1 else 'res'
N = 1024
BOLT = [(600, 96), (290, 560), (478, 560), (402, 930), (742, 430), (546, 430), (690, 96)]


def gradient(h, w, stops):
    ys = np.linspace(0, 1, h)
    out = np.zeros((h, w, 3), dtype=np.float32)
    for c in range(3):
        out[:, :, c] = np.interp(ys, [s[0] for s in stops], [s[1][c] for s in stops])[:, None]
    return out


def bolt_layer():
    mask = Image.new('L', (N, N), 0)
    ImageDraw.Draw(mask).polygon(BOLT, fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(1.2))
    g = gradient(N, N, [(0.08, (255, 214, 102)), (0.5, (255, 124, 56)), (0.95, (255, 59, 92))])
    bolt = Image.fromarray(np.dstack([g, np.array(mask, dtype=np.float32)]).astype(np.uint8), 'RGBA')
    shine = Image.new('L', (N, N), 0)
    ImageDraw.Draw(shine).polygon([(600, 96), (690, 96), (560, 430), (470, 520)], fill=70)
    shine = shine.filter(ImageFilter.GaussianBlur(10))
    white = Image.new('RGBA', (N, N), (255, 255, 255, 0))
    white.putalpha(Image.fromarray((np.array(shine, dtype=np.float32) * (np.array(mask, dtype=np.float32) / 255)).astype(np.uint8)))
    bolt = Image.alpha_composite(bolt, white)
    glow_mask = mask.filter(ImageFilter.GaussianBlur(38))
    glow = Image.new('RGBA', (N, N), (255, 106, 61, 0))
    glow.putalpha(Image.fromarray((np.array(glow_mask, dtype=np.float32) * 0.85).clip(0, 255).astype(np.uint8)))
    return Image.alpha_composite(glow, bolt), mask


def background(size):
    g = gradient(size, size, [(0.0, (22, 29, 36)), (0.6, (11, 15, 20)), (1.0, (11, 15, 20))])
    yy, xx = np.mgrid[0:size, 0:size]
    d = np.sqrt(((xx - size * 0.5) / (size * 0.62)) ** 2 + ((yy - size * 1.02) / (size * 0.55)) ** 2)
    ember = np.clip(1 - d, 0, 1) ** 1.6
    base = np.array([255, 90, 50], dtype=np.float32)
    g = g * (1 - ember[:, :, None] * 0.55) + base * ember[:, :, None] * 0.55
    return Image.fromarray(g.clip(0, 255).astype(np.uint8), 'RGB').convert('RGBA')


def place(layer, canvas, height_ratio):
    s = canvas * height_ratio / (930 - 96)
    scaled = layer.resize((int(N * s), int(N * s)), Image.LANCZOS)
    bx = (290 + 742) / 2 * s
    by = (96 + 930) / 2 * s
    out = Image.new('RGBA', (canvas, canvas), (0, 0, 0, 0))
    out.paste(scaled, (int(canvas / 2 - bx), int(canvas / 2 - by)), scaled)
    return out


bolt_full, mask = bolt_layer()
white_bolt = Image.merge('RGBA', (Image.new('L', (N, N), 255),) * 3 + (mask,))
DENSITIES = {'mdpi': (48, 108), 'hdpi': (72, 162), 'xhdpi': (96, 216), 'xxhdpi': (144, 324), 'xxxhdpi': (192, 432)}

for name, (legacy, adaptive) in DENSITIES.items():
    folder = os.path.join(RES, 'mipmap-' + name)
    os.makedirs(folder, exist_ok=True)
    place(bolt_full, adaptive, 0.52).save(os.path.join(folder, 'ic_launcher_foreground.png'))
    background(adaptive).save(os.path.join(folder, 'ic_launcher_background.png'))
    place(white_bolt, adaptive, 0.52).save(os.path.join(folder, 'ic_launcher_monochrome.png'))
    bg = background(legacy)
    bg.alpha_composite(place(bolt_full, legacy, 0.72))
    rm = Image.new('L', (legacy, legacy), 0)
    ImageDraw.Draw(rm).rounded_rectangle([0, 0, legacy - 1, legacy - 1], radius=int(legacy * 0.22), fill=255)
    out = Image.new('RGBA', (legacy, legacy), (0, 0, 0, 0))
    out.paste(bg, (0, 0), rm)
    out.save(os.path.join(folder, 'ic_launcher.png'))

anydpi = os.path.join(RES, 'mipmap-anydpi-v26')
os.makedirs(anydpi, exist_ok=True)
with open(os.path.join(anydpi, 'ic_launcher.xml'), 'w', encoding='utf-8') as f:
    f.write('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>
</adaptive-icon>
''')
print('Icône générée dans', RES)
