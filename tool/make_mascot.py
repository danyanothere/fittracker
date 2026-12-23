"""Снимает с маскота розовый фон. python tool/make_mascot.py ПАПКА_С_КАРТИНКАМИ"""
import sys, numpy as np
from PIL import Image
P = {'hello': 'hi', 'strong': 'sila', 'rest': 'chill', 'record': 'new record', 'match': 'match', 'offline': 'no internet',
     'login': 'login'}
for k, f in P.items():
    c = np.asarray(Image.open(f'{sys.argv[1]}/mascot {f}.png').convert('RGB')).astype(float)
    pink = np.minimum(c[..., 0], c[..., 2]) - c[..., 1]
    a = 1 - np.clip((pink - 28) / 180, 0, 1)
    rgb = (c - (1 - a)[..., None] * (253, 2, 253)) / np.maximum(a, .05)[..., None]
    # розовый отсвет на краях
    over = np.clip(np.minimum(rgb[..., 0], rgb[..., 2]) - rgb[..., 1] - 6, 0, None)
    rgb[..., 0] -= over; rgb[..., 2] -= over
    im = Image.fromarray(np.dstack([np.clip(rgb, 0, 255), a * 255]).astype('uint8'))
    im = im.crop(Image.fromarray(((a > .5) * 255).astype('uint8')).getbbox())
    if k == 'login':  # лицо для маленького круглого портрета
        h = im.height
        face = im.crop([round(h * v) for v in (.055, -.012, .485, .418)])
        face.resize((256, 256), Image.LANCZOS).save('assets/mascot/face.webp', quality=92)
    im.thumbnail((900, 900) if k == 'login' else (640, 640), Image.LANCZOS)
    if k not in ('rest', 'offline'):  # по пояс: низ растворяется, а не обрублен
        d = np.asarray(im).astype(float); n = d.shape[0]
        d[..., 3] *= np.clip((n - np.arange(n)) / (190 if k == 'login' else 50), 0, 1)[:, None]; im = Image.fromarray(d.astype('uint8'))
    im.save(f'assets/mascot/{k}.webp', quality=92); print(k, im.size)
