import subprocess, sys, os, base64
ROOT='/Users/ibrahim/Documents/contributions/azkar_flutter/store'
CH='/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
FONT='<link href="https://fonts.googleapis.com/css2?family=Cairo:wght@600;800&family=Amiri:wght@700&display=block" rel="stylesheet">'
PAT=("<svg xmlns='http://www.w3.org/2000/svg' width='120' height='120'><g fill='none' stroke='%23ffffff' stroke-opacity='.06' stroke-width='2'>"
     "<rect x='30' y='30' width='60' height='60'/><rect x='30' y='30' width='60' height='60' transform='rotate(45 60 60)'/></g></svg>")
BG=f"background: radial-gradient(120% 80% at 50% 0%, #17876a 0%, #0b5a43 45%, #06392b 100%), url(\"data:image/svg+xml;utf8,{PAT}\"); background-blend-mode: normal;"
def render(html, out, w, h):
    p=f'{ROOT}/src/_r.html'; open(p,'w').write(html)
    subprocess.run([CH,'--headless=new','--disable-gpu','--hide-scrollbars','--virtual-time-budget=6000',f'--screenshot={out}',f'--window-size={w},{h}',f'file://{p}'],capture_output=True)
def shot(name, title, sub, i):
    img=f'file://{ROOT}/raw/{name}.png'
    html=f'''<html dir="rtl"><head><meta charset="utf-8">{FONT}<style>
    body{{margin:0;width:1080px;height:1920px;overflow:hidden;font-family:Cairo,sans-serif;{BG}}}
    .pat{{position:absolute;inset:0;background:url("data:image/svg+xml;utf8,{PAT}");}}
    h1{{position:absolute;top:96px;width:100%;text-align:center;margin:0;color:#fff;font-size:76px;font-weight:800;line-height:1.25;padding:0 60px;box-sizing:border-box}}
    p{{position:absolute;top:255px;width:100%;text-align:center;margin:0;color:#f3d77c;font-size:40px;font-weight:600}}
    .ph{{position:absolute;left:50%;top:370px;transform:translateX(-50%);width:820px;height:1822px;border-radius:72px;background:#0d0f0e;padding:22px;box-sizing:border-box;box-shadow:0 40px 90px rgba(0,0,0,.45),0 0 0 3px rgba(243,215,124,.55)}}
    .ph img{{width:100%;height:100%;border-radius:52px;object-fit:cover;object-position:top;display:block}}
    </style></head><body><div class="pat"></div><h1>{title}</h1><p>{sub}</p><div class="ph"><img src="{img}"></div></body></html>'''
    render(html, f'{ROOT}/play/screenshot-{i}.png', 1080, 1920)
def feature():
    ic=base64.b64encode(open(f'{ROOT}/src/icon1024.png','rb').read()).decode()
    html=f'''<html dir="rtl"><head><meta charset="utf-8">{FONT}<style>
    body{{margin:0;width:1024px;height:500px;overflow:hidden;font-family:Cairo,sans-serif;{BG}}}
    .pat{{position:absolute;inset:0;background:url("data:image/svg+xml;utf8,{PAT}");}}
    .t{{position:absolute;right:90px;top:70px;color:#fff}}
    .t b{{display:block;font-family:Amiri,serif;font-size:150px;line-height:1.1;color:#f3d77c}}
    .t span{{display:block;font-size:34px;font-weight:600;margin-top:10px;opacity:.95}}
    .t i{{display:block;font-style:normal;font-size:24px;margin-top:14px;color:#cfe8dd}}
    img{{position:absolute;left:110px;top:90px;width:320px;height:320px;border-radius:72px;box-shadow:0 24px 60px rgba(0,0,0,.4),0 0 0 3px rgba(243,215,124,.5)}}
    </style></head><body><div class="pat"></div><img src="data:image/png;base64,{ic}">
    <div class="t"><b>رفيق</b><span>أذكار · صلاة · قرآن · محاسبة</span><i>رفيقك اليومي في طريقك إلى الله</i></div></body></html>'''
    render(html, f'{ROOT}/play/feature-graphic.png', 1024, 500)
SHOTS=[('home','رفيقك اليومي','في الذكر والعبادة'),
       ('morning','أذكار الصباح والمساء','من حصن المسلم مع العدّاد والصوت'),
       ('prayer','مواقيت الصلاة والأذان','حسب مدينتك، مع اختيار المؤذن'),
       ('mushaf','وِرد القرآن اليومي','خطة ختمة تناسب وقتك'),
       ('habits','عاداتك اليومية','تابع أذكارك وعباداتك كل يوم'),
       ('muhasaba','محاسبة النفس','راجع يومك بهدوء وبدون قسوة'),
       ('library','حصن المسلم كاملًا','كل الأذكار والأدعية في مكان واحد'),
       ('lockov','ذكر عند فتح الموبايل','أذكارك المختارة تظهر لك بالعدد الذي تحدده')]
if __name__=='__main__':
    which=sys.argv[1:]
    if not which or 'feature' in which: feature()
    for i,(n,t,s) in enumerate(SHOTS,1):
        if (not which or n in which) and os.path.exists(f'{ROOT}/raw/{n}.png'): shot(n,t,s,i)
