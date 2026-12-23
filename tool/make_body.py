"""Режет манекен на слои для приложения: тело и по картинке на каждую группу мышц.
Слой мышцы серый и осветлённый: приложение умножает его на цвет, объём сохраняется.
python tool/make_body.py ПАПКА_С_КАРТИНКАМИ"""
import sys
import numpy as np, cv2
from scipy import ndimage as ni
SRC = sys.argv[1]; OUT = 'assets/body/'
GROUPS = ['chest', 'shoulders', 'arms', 'core', 'legs', 'back']  # номер в карте касаний: 1..6
rd = lambda p: cv2.cvtColor(cv2.imdecode(np.fromfile(p, np.uint8), 1), cv2.COLOR_BGR2RGB)
sheet = rd(f'{SRC}/maneken.png')
front, back, color = (sheet[:, i*512:(i+1)*512].copy() for i in range(3))

def body_mask(im):
    f = im.astype(int)
    bg = (f.min(2) > 234) & (f.max(2) - f.min(2) < 10)
    lab, n = ni.label(bg)
    edge = set(np.unique(np.r_[lab[0], lab[-1], lab[:, 0], lab[:, -1]])) - {0}
    m = ~np.isin(lab, list(edge))
    # просветы между ног и рук: крупные светлые пятна клетчатого фона
    for i in range(1, n+1):
        if i not in edge and (lab == i).sum() > 250: m[lab == i] = False
    m = ni.binary_opening(m, iterations=1); lab, n = ni.label(m)
    return lab == 1 + np.argmax(ni.sum(m, lab, range(1, n+1)))

def cut(im, m):
    core = ni.binary_erosion(m, iterations=2)
    idx = ni.distance_transform_edt(~core, return_distances=False, return_indices=True)
    clean = im[idx[0], idx[1]]  # край без белой каймы фона
    a = cv2.GaussianBlur(ni.binary_erosion(m, iterations=1).astype(np.float32), (0, 0), .8)
    return clean, a

def soft(m, s=1.0): return cv2.GaussianBlur(m.astype(np.float32), (0, 0), s)

# цветной манекен совмещаем с серым
mf, mb, mc = body_mask(front), body_mask(back), body_mask(color)
g = lambda im, m: np.where(m, im.max(2), 0).astype(np.float32)
(dx, dy), _ = cv2.phaseCorrelate(g(color, mc), g(front, mf), cv2.createHanningWindow((512, 1024), cv2.CV_32F))
shift = lambda a: ni.shift(a, (dy, dx) + (0,)*(a.ndim-2), order=1)
col = shift(color.astype(np.float32)); print('сдвиг', round(dx, 2), round(dy, 2), 'совпадение', round((shift(mc.astype(float)) > .5)[mf].mean(), 4))
hsv = cv2.cvtColor(np.clip(col, 0, 255).astype(np.uint8), cv2.COLOR_RGB2HSV)
h, s = hsv[..., 0], hsv[..., 1]
yy, xx = np.mgrid[:1024, :512]
org, blue, grn = (h < 22) & (s > 70), (h > 92) & (h < 125) & (s > 60), (h > 30) & (h < 60) & (s > 45)
def poly(*ps):
    m = np.zeros((1024, 512), np.uint8)
    for p in ps: cv2.fillPoly(m, [np.array(p, np.int32)], 1)
    return m > 0
clean = lambda m: ni.binary_fill_holes(ni.binary_closing(ni.binary_opening(m, iterations=1), iterations=3))
cx = 256
F = {'chest': clean(org), 'shoulders': clean(blue)}
rest = clean(grn) & ~F['chest'] & ~F['shoulders']
F['legs'] = rest & (yy > 560)
upper = rest & (yy < 560) & (yy > 165)
# рука отделена от корпуса линией подмышка -> бок
line = np.interp(yy, [165, 262, 300, 430], [96, 96, 92, 100])
F['arms'] = upper & (abs(xx - cx) > line)
F['core'] = upper & ~F['arms'] & (yy > 230)

mir = lambda p: [(2*254.5 - x, y) for x, y in p]
both = lambda p: poly(p, mir(p))
deltoid = [(158,176),(120,178),(80,200),(80,275),(100,266),(120,250),(150,240),(170,222),(196,200),(180,190)]
B = {'shoulders': both(deltoid)}
arm = [(150,240),(158,270),(157,303),(130,350),(120,410),(76,482),(40,470),(48,380),(80,250),(110,236)]
B['arms'] = both(arm) & ~B['shoulders']
B['back'] = poly([(217,138),(190,160),(155,182),(150,240),(156,300),(170,345),(166,412),(343,412),(339,345),(353,300),(359,240),(354,182),(319,160),(292,138),(282,148),(227,148)]) & ~B['shoulders'] & ~B['arms']
B['legs'] = ((yy > 560) & (yy < 925) & (back.max(2) > 118) | ((yy > 585) & (yy < 925))) & (abs(xx - 254.5) < 125)

# женский лист: две серые фигуры и та же картинка в цвете, центры 497 и 1037
girl, girlc = rd(f'{SRC}/maneken girl.png'), rd(f'{SRC}/maneken girl color.png')
def female(x0, line_y, line_x, top, neck, shorts):
    im, co = girl[:, x0:x0+512].copy(), girlc[:, x0:x0+512].copy()
    m = body_mask(im); lum = im.max(2)
    hs = cv2.cvtColor(co, cv2.COLOR_RGB2HSV); h, s = hs[..., 0], hs[..., 1]
    org, blue, grn = [clean(q) for q in ((h < 22) & (s > 70), (h > 92) & (h < 125) & (s > 60), (h > 28) & (h < 65) & (s > 45))]
    # одежда обведена по картинке, точный край даёт яркость
    at = lambda p: poly([(x - x0, y) for x, y in p])
    fit = lambda q: ni.binary_closing(ni.binary_dilation(q, iterations=2) & (lum < 150), iterations=2)
    cloth = fit(at(top) & ~at(neck or [(x0, 0)])); pants = fit(at(shorts))
    arm = abs(xx - 256) > np.interp(yy, line_y, line_x)
    blue &= yy < 300
    out = {'shoulders': blue & ~cloth,
           'arms': m & arm & ~blue & ~cloth & ((yy > 238) & (yy < 440) | grn & (yy > 200) & (yy < 480)),
           'legs': m & ~pants & (yy > 505) & (abs(xx - 256) < 125) & (grn | (yy < 880))}
    return im, m, org, m & ~arm & ~cloth & ~pants & ~blue, cloth, out
im_ff, mff, org, inner, dff, FF = female(242, [235, 262, 290, 313, 330, 430], [80, 80, 77, 72, 86, 100],
    [(452,165),(446,183),(440,215),(428,240),(417,262),(420,290),(427,313),(498,304),(568,313),(575,285),(579,262),(572,240),(557,215),(549,183),(540,165)],
    [(454,160),(454,180),(451,205),(455,222),(475,233),(498,236),(524,233),(541,225),(545,205),(543,180),(543,160)],
    [(418,404),(412,422),(390,513),(440,522),(492,529),(493,510),(501,508),(502,529),(560,523),(605,513),(584,422),(578,404),(540,417),(498,422),(450,416)])
FF['chest'] = (org & ~(abs(xx - 256) > 80) | dff & (yy > 182)) & ~FF['shoulders'] & ~FF['arms']
FF['core'] = inner & (yy > 300) & (yy < 440)
im_fb, mfb, _, inner, dfb, FB = female(781, [235, 262, 282, 312, 330, 430], [79, 76, 75, 69, 86, 100],
    [(984,171),(996,165),(1016,185),(1040,194),(1062,187),(1083,165),(1097,171),(1080,182),(1060,205),(1054,238),(1060,262),(1080,280),(1117,284),(1113,300),(1107,314),(1037,309),(969,314),(962,282),(985,284),(1010,275),(1026,255),(1029,232),(1023,208),(1008,185)],
    None,
    [(962,406),(953,427),(931,513),(980,522),(1036,530),(1037,510),(1043,510),(1044,530),(1100,524),(1147,513),(1126,427),(1118,406),(1037,406)])
FB['back'] = (inner | dfb) & (yy > 138) & (yy < 420) & ~FB['shoulders'] & ~FB['arms']

def save(name, rgb, a, box):
    y0, y1, x0, x1 = box
    out = np.dstack([rgb[..., ::-1], np.clip(a*255, 0, 255)]).astype(np.uint8)[y0:y1, x0:x1]
    out[out[..., 3] == 0] = 0
    out = np.pad(out, ((0, 0), (8, 8), (0, 0)))  # поля, чтобы пальцы не касались края
    cv2.imencode('.webp', out, [cv2.IMWRITE_WEBP_QUALITY, 93])[1].tofile(OUT + name + '.webp')

maps = []
for name, im, m, masks in (('male_front', front, mf, F), ('male_back', back, mb, B),
                           ('female_front', im_ff, mff, FF), ('female_back', im_fb, mfb, FB)):
    girl_ = name.startswith('female')
    box = (12, 1006, 0, 512)  # одна рамка на обе стороны: фигуры стоят вровень
    rgb, a = cut(im, m); save(name, rgb, a, box)
    lum = rgb.max(2).astype(np.float32)
    # обрывки руки внутри корпуса отдаём корпусу
    lab, n = ni.label(masks['arms'] & m)
    for i in range(1, n+1):
        if (lab == i).sum() < 1500:
            masks['arms'] = masks['arms'] & (lab != i)
            if 'core' in masks: masks['core'] = masks['core'] | (lab == i)
    # узкие незакрашенные края берут группу ближайшей мышцы
    lbl = np.zeros((1024, 512), int)
    for k, mk in masks.items(): lbl[mk & m] = GROUPS.index(k) + 1
    dist, (iy, ix) = ni.distance_transform_edt(lbl == 0, return_indices=True)
    grow = (lbl == 0) & m & (dist <= 9) & (((yy > 175) & (yy < 400)) | ((yy > 400) & (yy < 465) & (abs(xx - 254.5) > 110)) | ((yy > 575) & (yy < 890)))
    if girl_:
        grow = (lbl == 0) & m & (dist <= 9) & (((yy > 178) & (yy < 400)) | ((yy >= 400) & (yy < 455) & (abs(xx - 256) > 105)) | ((yy > 530) & (yy < 890)))
        grow &= ~(dff if name == 'female_front' else dfb) | (yy < 325)
    lbl[grow] = lbl[iy, ix][grow]
    masks = {k: lbl == GROUPS.index(k) + 1 for k in masks}
    label = lbl
    for k, mk in masks.items():
        mk = mk & m
        # контраст мышц выше, средняя яркость ближе к белому: цвет выходит чистым
        base = np.percentile(lum[mk], 75); sh = np.clip((lum / base) ** 1.35 * 238, 40, 255)
        if girl_ and k in ('chest', 'back'):  # топ темнее кожи: выравниваем яркость отдельно
            cloth = mk & (dff if name == 'female_front' else dfb); skin = mk & ~cloth
            w = soft(cloth, 1.2); ratio = np.where(True, lum / np.percentile(lum[skin], 75), 0)
            dim = np.clip((lum / np.percentile(lum[cloth], 75)) * 205, 40, 255)
            sh = np.clip(ratio ** 1.35 * 238, 40, 255) * (1 - w) + dim * w
        save(f'{name}_{k}', np.repeat(sh[..., None], 3, 2), soft(mk) * a, box)
    y0, y1, x0, x1 = box
    # карта касаний: клетка 8 пикселей, цифра означает группу
    small = np.pad(label[y0:y1, x0:x1], ((0, 0), (8, 8)))[4::8, 4::8]
    maps.append(f"  '{name}': [\n" + ''.join("    '" + ''.join(map(str, r)) + "',\n" for r in small) + '  ],\n')
    print(name, {k: int(v.sum()) for k, v in masks.items()})
open('lib/widgets/body_map.dart', 'w', encoding='utf8', newline='\n').write(
    '// Создано tool/make_body.py. Какая мышца под пальцем: 0 нет, дальше по порядку групп.\n'
    "const bodyMapGroups = ['', 'Грудь', 'Плечи', 'Руки', 'Кор', 'Ноги', 'Спина'];\n\n"
    'const bodyMaps = {\n' + ''.join(maps) + '};\n')
