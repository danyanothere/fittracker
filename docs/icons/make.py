# Варианты иконки FitTrack: векторы и общий лист для сравнения.
import math, pathlib
L, W, K = '#B8FF36', '#F4F5F2', '#0A0A0B'
def squircle(n=5, r=512):
    p = []
    for i in range(361):
        t = math.radians(i); c, s = math.cos(t), math.sin(t)
        p.append(f'{512+r*math.copysign(abs(c)**(2/n),c):.1f} {512+r*math.copysign(abs(s)**(2/n),s):.1f}')
    return 'M' + 'L'.join(p) + 'Z'
SQ = squircle()
def pill(cx, cy, w, h, fill, r=None):
    return f'<rect x="{cx-w/2}" y="{cy-h/2}" width="{w}" height="{h}" rx="{r if r is not None else min(w,h)/2}" fill="{fill}"/>'
dark = ('#222428', '#0A0A0B'); lime = ('#CBFF68', '#A9F01F')
def ring(frac, r=250, w=104, color=L):
    a = 2*math.pi*frac - math.pi/2
    return (f'<circle cx="512" cy="512" r="{r}" fill="none" stroke="#303337" stroke-width="{w}"/>'
            f'<path d="M512 {512-r}A{r} {r} 0 {int(frac>.5)} 1 {512+r*math.cos(a):.1f} {512+r*math.sin(a):.1f}" fill="none" stroke="{color}" stroke-width="{w}" stroke-linecap="round"/>')
marks = {
 # семь дней недели складываются в гантель, сегодняшний горит
 '1': ('Неделя', dark, ''.join(pill(512+(i-3)*106, 512, 80, h, L if i == 3 else W)
       for i, h in enumerate([250, 470, 80, 80, 80, 470, 250]))),
 # гантель GPT без рамки и хвостов: гриф растёт вверх
 '2': ('Подъём', dark, '<g transform="rotate(-24 512 512)">' + pill(512, 512, 226, 104, L, 30)
       + pill(320, 512, 112, 450, W) + pill(704, 512, 112, 450, W)
       + pill(192, 512, 92, 262, W) + pill(832, 512, 92, 262, W) + '</g>'),
 # буква F из трёх полос прогресса
 '3': ('Буква F', dark, pill(350, 512, 132, 568, W) + pill(603, 294, 306, 132, L) + pill(560, 500, 220, 132, W)),
 # кольцо готовности и галочка
 '4': ('Готов', dark, ring(.8) + '<path d="M420 520L486 586L612 452" fill="none" stroke="#F4F5F2" stroke-width="72" stroke-linecap="round" stroke-linejoin="round"/>'),
 # гиря одним силуэтом
 '5': ('Гиря', lime, f'<path d="M392 470C330 250 380 226 512 226S694 250 632 470" fill="none" stroke="{K}" stroke-width="84" stroke-linecap="round"/><circle cx="512" cy="604" r="214" fill="{K}"/>'
       f'<path d="M430 610L490 670L604 548" fill="none" stroke="{L}" stroke-width="58" stroke-linecap="round" stroke-linejoin="round"/>'),
 # рост: три блина, каждый выше прошлого
 '6': ('Рост', dark, pill(318, 640, 136, 250, '#6E756F') + pill(512, 560, 136, 410, W) + pill(706, 480, 136, 570, L)),
}
def svg(key, shape=True):
    _, (a, b), body = marks[key]
    bg = f'<path d="{SQ}" fill="url(#g{key})"/>' if shape else f'<rect width="1024" height="1024" fill="url(#g{key})"/>'
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024"><defs><linearGradient id="g{key}" x1="0" y1="0" x2="0" y2="1">'
            f'<stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient></defs>{bg}{body}</svg>')
for k in marks: pathlib.Path(f'icon_{k}.svg').write_text(svg(k), encoding='utf8')
cell = ''.join(f'<div class=c><div class=big>{svg(k)}</div><div class=r><b>{k}. {marks[k][0]}</b><span class=s>{svg(k)}</span><span class="s d">{svg(k)}</span></div></div>' for k in marks)
pathlib.Path('sheet.html').write_text('''<meta charset=utf8><style>
@font-face{font-family:M;src:url(../../assets/fonts/Manrope.ttf);font-weight:200 800}
body{margin:0;background:#E3E6EA;font:600 24px M;color:#171A17;width:1320px}
main{display:grid;grid-template-columns:repeat(3,1fr);gap:44px 48px;padding:52px}
.big svg{width:340px;display:block;margin:auto;filter:drop-shadow(0 14px 22px #0003)}
.r{display:flex;align-items:center;gap:14px;margin-top:20px;justify-content:center}
.s svg{width:48px;display:block}.d{background:#000;padding:8px;border-radius:12px}b{margin-right:8px}</style><main>'''+cell+'</main>', encoding='utf8')
