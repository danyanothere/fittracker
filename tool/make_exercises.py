"""Снимает розовый фон с картинок упражнений. python tool/make_exercises.py ПАПКА_С_КАРТИНКАМИ
Мужские: ex1.png или "ex 1.png", женские: "ex 1 w.png" или ex1w.png."""
import sys, os, numpy as np
from PIL import Image
os.makedirs('assets/exercises', exist_ok=True)
for i in range(1, 9):
    for sex, tail in (('male', ''), ('female', 'w')):
        names = [f'ex{i}{tail}.png', f'ex {i}{" " + tail if tail else ""}.png', f'ex{i} {tail}.png']
        src = next((p for n in names if os.path.exists(p := f'{sys.argv[1]}/{n}')), None)
        if src is None: print('нет картинки', i, sex); continue
        c = np.asarray(Image.open(src).convert('RGB')).astype(float)
        pink = np.minimum(c[..., 0], c[..., 2]) - c[..., 1]
        a = 1 - np.clip((pink - 28) / 180, 0, 1)
        rgb = (c - (1 - a)[..., None] * (253, 2, 253)) / np.maximum(a, .05)[..., None]
        over = np.clip(np.minimum(rgb[..., 0], rgb[..., 2]) - rgb[..., 1] - 2, 0, None)
        rgb[..., 0] -= over; rgb[..., 2] -= over
        im = Image.fromarray(np.dstack([np.clip(rgb, 0, 255), a * 255]).astype('uint8'))
        im = im.crop(Image.fromarray(((a > .5) * 255).astype('uint8')).getbbox())
        im.thumbnail((800, 800), Image.LANCZOS)
        im.save(f'assets/exercises/{sex}_{i}.webp', quality=90); print(i, sex, im.size)
