"""Generate launcher icons (legacy + adaptive) from assets/art/logo.jpg."""
import os
from PIL import Image, ImageFilter, ImageDraw

SRC = 'assets/art/logo.jpg'
OUT = 'android/app/src/main/res'
sq = Image.open(SRC).convert('RGB')
sizes = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}
fg_sizes = {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}
for d, s in sizes.items():
    p = f'{OUT}/mipmap-{d}'
    os.makedirs(p, exist_ok=True)
    sq.resize((s, s), Image.LANCZOS).save(f'{p}/ic_launcher.png')
for d, s in fg_sizes.items():
    p = f'{OUT}/mipmap-{d}'
    sq.filter(ImageFilter.GaussianBlur(40)).resize((s, s), Image.LANCZOS).save(f'{p}/ic_launcher_background.png')
    inner = int(s * 0.58)
    fg = sq.resize((inner, inner), Image.LANCZOS).convert('RGBA')
    m = Image.new('L', (inner, inner), 0)
    f = int(inner * 0.035)
    ImageDraw.Draw(m).rectangle((f, f, inner - f, inner - f), fill=255)
    fg.putalpha(m.filter(ImageFilter.GaussianBlur(f / 2.2)))
    c = Image.new('RGBA', (s, s), (0, 0, 0, 0))
    c.paste(fg, ((s - inner) // 2, (s - inner) // 2), fg)
    c.save(f'{p}/ic_launcher_foreground.png')
os.makedirs(f'{OUT}/mipmap-anydpi-v26', exist_ok=True)
open(f'{OUT}/mipmap-anydpi-v26/ic_launcher.xml', 'w').write('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
''')
