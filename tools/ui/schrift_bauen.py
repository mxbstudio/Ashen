## Schrift „Ashen“ aus Max' Musterbild (docs/konzept/ki/ui/schrift_vorlage.jpg), Schritt 2: Buchstaben nachzeichnen (potrace) und als OTF speichern.
## Aufruf: python3 schrift_bauen.py schrift_vorlage.jpg zeichen.json assets/ui/fonts/Ashen.otf  (pip: fonttools potracer opencv-python-headless)
import cv2, numpy as np, json, sys, potrace
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.t2CharStringPen import T2CharStringPen
from fontTools.pens.reverseContourPen import ReverseContourPen
im=cv2.imread(sys.argv[1],0)
d=json.load(open(sys.argv[2]))
UP=4
CAP=700
glyphs={}
def trace(x0,y0,x1,y1):
    crop=im[y0:y1,x0:x1]
    big=cv2.resize(crop,None,fx=UP,fy=UP,interpolation=cv2.INTER_CUBIC)
    bm=potrace.Bitmap(big<=128)
    return bm.trace(turdsize=8,alphamax=1.0,opticurve=True,opttolerance=0.2)
def build(c,info,s,base,sb):
    pad=6
    x0=info['x']-pad; x1=info['x']+info['w']+pad
    # Höhe: ganze Zeile, damit Punkte/Striche mitkommen
    y0=info['top']-pad; y1=info['bot']+pad
    path=trace(x0,y0,x1,y1)
    def T(p):
        px=x0+p.x/UP; py=y0+p.y/UP
        xs.append((px-info['x'])*s+sb)
        return ((px-info['x'])*s+sb, (base-py)*s)
    pen=T2CharStringPen(0,None)
    xs=[]
    rp=ReverseContourPen(pen)
    for curve in path:
        rp.moveTo(T(curve.start_point))
        for seg in curve.segments:
            if seg.is_corner:
                rp.lineTo(T(seg.c)); rp.lineTo(T(seg.end_point))
            else:
                rp.curveTo(T(seg.c1),T(seg.c2),T(seg.end_point))
        rp.closePath()
    adv=round(info['w']*s+2*sb)
    cs=pen.getCharString()
    glyphs[c]=(cs,adv,int(min(xs)) if xs else 0)
# Großbuchstaben: jede auf Versalhöhe
for c in "ABCDEFGHIJKLMNOPQRSTUVWXYZ":
    i=d[c]; h=i['bot']-i['top']
    build(c,i,CAP/h,i['bot'],45)
# Kleinbuchstaben: Oberlänge 70 px -> 720
sL=720/70
for c in "abcdefghijklm": build(c,d[c],sL,1579.5,40)
for c in "nopqrstuvwxyz": build(c,d[c],sL,1676.5,40)
sN=CAP/65
for c in "0123456789": build(c,d[c],sN,1871,40)
for c in ".,:;!?&-_+=/*#": build(c,d[c],sN,1966.5,40)
build("'",d[','],sN,2017,40)
build("·",d['.'],sN,1982.5,40)
names={c:('glyph%d'%ord(c)) for c in glyphs}
order=['.notdef','space']+[names[c] for c in glyphs]
fb=FontBuilder(1000,isTTF=False)
fb.setupGlyphOrder(order)
cmap={ord(c):names[c] for c in glyphs}; cmap[0x2019]=names["'"]; cmap[0x2013]=names['-']; cmap[0x2212]=names['-']; cmap[32]='space'; cmap[160]='space'
fb.setupCharacterMap(cmap)
pen=T2CharStringPen(500,None); cs_notdef=pen.getCharString()
pen=T2CharStringPen(260,None); cs_space=pen.getCharString()
charstrings={'.notdef':cs_notdef,'space':cs_space}
metrics={'.notdef':(500,0),'space':(260,0)}
for c,(cs,adv,l) in glyphs.items():
    charstrings[names[c]]=cs
fb.setupCFF('AshenRunic',{'FullName':'Ashen Runic'},charstrings,{})
for c,(cs,adv,l) in glyphs.items(): metrics[names[c]]=(adv,l)
fb.setupHorizontalMetrics(metrics)
fb.setupHorizontalHeader(ascent=880,descent=-240)
fb.setupNameTable({'familyName':'Ashen Runic','styleName':'Regular'})
fb.setupOS2(sTypoAscender=880,sTypoDescender=-240,usWinAscent=900,usWinDescent=260,sCapHeight=700,sxHeight=473)
fb.setupPost()
fb.save(sys.argv[3])
print('ok',len(glyphs))
