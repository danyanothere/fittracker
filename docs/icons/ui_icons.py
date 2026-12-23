# Набор иконок FitTrack: сетка 24, контур 1.75, круглые концы.
# body: основа, detail: смысловая деталь (в двухцветном стиле она неоновая).
# В приложении стоит заливка (В): её рисует lib/widgets/app_icon.dart.
# Скрипт пишет lib/widgets/app_icon_paths.dart и лист для просмотра.
import pathlib
def rr(x,y,w,h,r): return f'M{x+r} {y}h{w-2*r}a{r} {r} 0 0 1 {r} {r}v{h-2*r}a{r} {r} 0 0 1 -{r} {r}h-{w-2*r}a{r} {r} 0 0 1 -{r} -{r}v-{h-2*r}a{r} {r} 0 0 1 {r} -{r}z'
def ci(x,y,r): return f'M{x-r} {y}a{r} {r} 0 1 0 {2*r} 0a{r} {r} 0 1 0 -{2*r} 0z'
I = {
 'today':   ('Сегодня', [rr(3.5,4.75,17,15.75,4.25),'M8 2.75v3.5','M16 2.75v3.5'], ['M12.9 9.2L9.6 13.3h4.8L11.1 17.4']),
 'catalog': ('Каталог', [rr(5.5,5.75,3.5,12.5,1.75),rr(15,5.75,3.5,12.5,1.75),'M2.5 9.75v4.5','M21.5 9.75v4.5'], ['M9 12h6']),
 'diary':   ('Дневник', [rr(5,3,14.5,18,3.5),'M3.25 8h3.5','M3.25 12h3.5','M3.25 16h3.5'], ['M11 8.5h4.5','M11 12.5h2.5']),
 'progress':('Прогресс', ['M4 20.25h16'], ['M4 15.25L9 10.25L13 13.75L20 6.25','M15.25 6h5v5']),
 'profile': ('Профиль', [ci(12,7.75,4.25)], ['M4.25 20.5c.6-3.9 3.6-6 7.75-6s7.15 2.1 7.75 6']),
 'strength':('Силовая', ['M8.7 10.4C6.9 6.4 7.9 3.5 12 3.5s5.1 2.9 3.3 6.9',ci(12,15,5.75)], ['M9.7 15.1l1.7 1.7l3-3.2']),
 'recovery':('Отдых', ['M20.25 14.4A8.5 8.5 0 1 1 9.6 3.75a6.8 6.8 0 0 0 10.65 10.65z'], ['M15 3.75h4.5L15 8.75h4.5']),
 'match':   ('Матч', [ci(12,12,8.75),'M12 3.25v4.9','M15.7 10.8l4.6-1.5','M14.3 15.1l2.8 4','M9.7 15.1l-2.8 4','M8.3 10.8L3.7 9.3'], ['M12 8.15l3.7 2.65l-1.4 4.3h-4.6l-1.4 -4.3z']),
 'sleep':   ('Сон', ['M3 5.75v13','M3 15.75h18','M21 18.75v-4.5a3.25 3.25 0 0 0 -3.25 -3.25h-6.5v4.75'], [ci(7.1,11.6,1.9)]),
 'energy':  ('Энергия', ['M13.4 2.9L5.2 13.6h5.9L10.6 21.1L18.8 10.4h-5.9z'], []),
 'sore':    ('Боль', ['M4.7 12.5l7.8 -7.8a4.8 4.8 0 0 1 6.8 6.8l-7.8 7.8a4.8 4.8 0 0 1 -6.8 -6.8z'], ['M12 9.8v.01','M14.2 12v.01','M12 14.2v.01','M9.8 12v.01']),
 'time':    ('Время', [ci(12,13.5,7.5),'M9.5 2.75h5','M12 2.75v3.25'], ['M12 9.75v3.9l2.6 1.7']),
 'tired':   ('Устала', [rr(2.5,6.75,16.5,10.5,3.25),'M21.75 10.5v3'], ['M6.5 10.4v3.2']),
 'healing': ('Восстанавливается', ['M20.6 13.1A8.7 8.7 0 1 1 18.3 6','M18.9 2.9v3.7h-3.7'], ['M12 7.75v4.6l3 1.8']),
 'ready':   ('Готова', [ci(12,12,8.75)], ['M8.1 12.3l2.7 2.7l5.2 -5.4']),
 'streak':  ('Серия', ['M12.4 2.9c.5 3.3 6.1 5.4 6.1 11a6.5 6.5 0 0 1 -13 0c0 -2.3 1 -3.9 2.3 -5.2c.2 1.6 .9 2.5 1.9 2.9c-.5 -3.3 .7 -6.6 2.7 -8.7z'], ['M12 20.2a2.6 2.6 0 0 1 -2.6 -2.6c0 -1.6 1.5 -2.1 2.3 -3.6c1.4 .9 2.9 2 2.9 3.6a2.6 2.6 0 0 1 -2.6 2.6']),
}
if __name__ == '__main__':
    root = pathlib.Path(__file__).resolve().parents[2]
    out = ['// Создано docs/icons/ui_icons.py. Контуры правь там, а не здесь.','',"// основа значка и его смысловая деталь, сетка 24",'enum AppIcons {']
    q = lambda ps: '['+', '.join(f"'{p}'" for p in ps)+']'
    items = list(I.items())
    for n,(k,(_,b,d)) in enumerate(items):
        out.append(f"  {k}({q(b)}, {q(d)}){';' if n==len(items)-1 else ','}")
    out += ['','  const AppIcons(this.body, this.detail);','  final List<String> body;','  final List<String> detail;','}','']
    (root/'lib/widgets/app_icon_paths.dart').write_text('\n'.join(out),encoding='utf8')
    st = lambda ps,c,f='none',w=1.75: ''.join(f'<path d="{p}" fill="{f}" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>' for p in ps)
    def draw(k, style, W='#F4F5F2', N='#B8FF36', bg='#141517'):
        _,b,d = I[k]
        if style=='A': g = st(b+d,W)
        elif style=='B': g = st(b,W)+st(d,N) if d else st(b,N)
        else:
            closed=[p for p in b if p.endswith('z')]; op=[p for p in b if not p.endswith('z')]
            g = ''.join(st([p],W,W) for p in closed)+st(op, bg if k=='match' else W)+st(d, bg if closed and k not in('catalog','profile','sleep','recovery') else W, bg if k=='match' else 'none', 1.9)
        return f'<svg viewBox="0 0 24 24">{g}</svg>'
    def nav(style):
        t=''
        for n,k in enumerate(['today','catalog','diary','progress','profile']):
            on = n==0
            t+=f'<div class="t {"on" if on else ""}">{draw(k,style,*( ("#B8FF36","#B8FF36","#0A0A0B") if on else ("#A5ABA8","#A5ABA8","#0A0A0B")))}<span>{I[k][0]}</span><i></i></div>'
        return f'<div class=nav>{t}</div>'
    names={'A':'А. Контур','B':'Б. Контур и неон','C':'В. Заливка'}
    h=''
    for s in 'ABC':
        cells=''.join(f'<div class=c>{draw(k,s)}<span>{I[k][0]}</span></div>' for k in I)
        h+=f'<h2>{names[s]}</h2><div class=g>{cells}</div>{nav(s)}'
    (root/'docs/icons/ui_sheet.html').write_text('''<meta charset=utf8><style>
@font-face{font-family:G;src:url(../../assets/fonts/GolosText.ttf);font-weight:400 900}
body{margin:0;background:#0A0A0B;color:#F4F5F2;font:500 15px G;width:1240px;padding:36px 40px;box-sizing:border-box}
h2{font-size:24px;margin:0 0 16px}.g{display:grid;grid-template-columns:repeat(8,1fr);gap:12px}
.c{background:#141517;border-radius:16px;padding:20px 4px 14px;text-align:center;color:#A5ABA8}.c svg{width:48px;display:block;margin:0 auto 12px}
.nav{display:flex;width:430px;margin:18px auto 40px;border-top:1px solid #303337;padding-top:10px}.t{flex:1;text-align:center;color:#A5ABA8;font-size:12px}
.t svg{width:26px;display:block;margin:0 auto 5px}.t i{display:block;width:4px;height:4px;border-radius:9px;margin:4px auto}.on{color:#B8FF36}.on i{background:#B8FF36}
</style>'''+h,encoding='utf8')
