# Landschaft aus dem Bild: große Stücke, Riesenstämme, Felsen, Büsche -> kulisse.webp + kulisse_daten.gd
import sys;sys.path.insert(0,'tools/look/bild')
from teile import *
exec(open('tools/look/bild/baeume.py').read().split("cells=[]")[0].split("rng=np",1)[1].join(["rng=np",""]))
SRC=33.1*2;OUT=.75   # Bildpunkte je m im doppelt großen Bild; Maßstab im Atlas
nz=lambda s,seed:cv2.resize(np.random.default_rng(seed).normal(size=(1076//s+2,1920//s+2)).astype(np.float32),(1920,1076),interpolation=cv2.INTER_CUBIC)
def rauh(p,amp=9):   # ausgefranster Rand
    m=poly(p).astype(np.float32);x,y=np.meshgrid(np.arange(1920,dtype=np.float32),np.arange(1076,dtype=np.float32))
    dx=nz(14,1)*amp+nz(5,2)*amp*.45;dy=nz(14,3)*amp+nz(5,4)*amp*.45
    return cv2.remap(m,x+dx,y+dy,cv2.INTER_LINEAR)>.5
def bleed(I,a):
    inv=a<200;_,lab=cv2.distanceTransformWithLabels(inv.astype(np.uint8),cv2.DIST_L2,5,labelType=cv2.DIST_LABEL_PIXEL);yy,xx=np.where(~inv);lut=np.zeros((lab.max()+1,2),int);lut[lab[yy,xx]]=np.stack([yy,xx],1);ii=lut[lab]
    return np.where(inv[...,None],I[ii[...,0],ii[...,1]],I)
S_={}
KANTE={'bank':'u','grabstein':'u','dorn':'u','strauch':'u','links':'l','busch_v':'u'}   # hier schneidet der Bildrand: ausfransen
def stueck(n,m,fuss=None,src=C,big=True):
    if big:
        k,l,st,_=cv2.connectedComponentsWithStats(m.astype(np.uint8));m=l==1+st[1:,4].argmax()
    if n in KANTE:
        yy,xx=np.where(m);f=np.abs(nz(9,7))*7+np.abs(nz(4,8))*4;g=np.arange(1076)[:,None]<yy.max()-f if KANTE[n]=='u' else np.arange(1920)[None]>xx.min()+f
        m=m&g
    ys,xs=np.where(m);y0,y1,x0,x1=max(ys.min()-2,0),min(ys.max()+3,1076),max(xs.min()-2,0),min(xs.max()+3,1920)
    a=cv2.GaussianBlur(cv2.resize(m[y0:y1,x0:x1].astype(np.float32),None,fx=2,fy=2),(0,0),1.3);a=np.clip((a-.38)/.3,0,1)*255
    I=bleed(src[y0*2:y1*2,x0*2:x1*2].astype(np.float32),a)
    v=cv2.resize(np.dstack([I,a]).clip(0,255).astype(np.uint8),None,fx=OUT,fy=OUT,interpolation=cv2.INTER_AREA)
    S_[n]=(v,((fuss or y1)-y0)*2*OUT)   # Fußlinie von oben, in Atlaspunkten
nt=~cv2.dilate(turm.astype(np.uint8),np.ones((5,5),np.uint8)).astype(bool)
stueck('ruine',mid&nt&rauh([(380,30),(722,30),(722,330),(790,430),(800,520),(840,535),(840,640),(790,655),(700,705),(640,690),(560,702),(420,695),(385,600)],5),650)
stueck('altar',mid&rauh([(1130,450),(1130,290),(1180,120),(1345,120),(1400,190),(1470,215),(1490,290),(1440,335),(1385,350),(1440,385),(1450,450),(1390,500),(1330,535),(1240,515),(1220,455)],7),500)
stueck('bank',rauh([(1200,1150),(1195,815),(1290,785),(1380,738),(1410,694),(1520,680),(1660,675),(1730,690),(1790,730),(1815,800),(1850,860),(1845,1150)],8)&(np.arange(1076)[:,None]<1070),1040)
stueck('buckel',rauh([(1600,690),(1600,600),(1740,474),(1755,405),(1800,384),(1850,390),(1872,450),(1880,560),(1860,650),(1800,700),(1690,705)],8),680)
stueck('links',rauh([(-60,1000),(-60,640),(60,650),(130,705),(180,765),(196,850),(180,930),(110,985)],7),960)
stueck('wrack',mid&rauh([(945,492),(935,445),(1040,410),(1120,370),(1140,440),(1010,488)],3),480)
for n in ['busch_l','busch_t','busch_r','busch_m','busch_n','busch_u','busch_q','fels_l','fels_m','fels_r','block','grab','stumpf','pfosten','pfahl_l','grabstein']: stueck(n,T[n])
stueck('busch_v',T['busch_v']&rauh([(870,1040),(870,900),(1190,900),(1188,940),(1172,985),(1180,1040)],7))
stueck('dorn',F['duerr_l'],src=R2);stueck('strauch',F['strauch_r'],src=R2)
# Riesen: Fuß und Äste wie im Bild, Stamm weitergezogen
PX=SRC
def riese(n,lane,w,h,foot,mir,zahl,seed,brk=False):
    global W,H,rng
    rng=np.random.default_rng(seed);W,H=int(9.5*PX),int((h+1)*PX);BOTP=int(.8*PX)
    I=np.zeros((H,W,3),np.float32)+40;Al=np.zeros((H,W),np.float32);ph=rng.uniform(0,6);r0=w/2
    cen=lambda y:.15*np.sin(y*.17+ph)-.15*np.sin(ph);rad=lambda y:r0*(1-.012*y)*(1+.02*np.sin(y*.9+ph))
    for y in np.linspace(8,h-2,zahl)+rng.uniform(-.8,.8,zahl):
        q=A[rng.integers(len(A))];sc=rng.uniform(1.0,1.25);m=rng.random()<.5;side=-q['s'] if m else q['s'];ax=q['a'].shape[1]-q['at'][0] if m else q['at'][0]
        put(I,Al,q['c'],q['a'],W/2+(cen(y)+side*rad(y)*.9)*PX-ax*sc,H-BOTP-y*PX-q['at'][1]*sc,sc,m)
    ys=np.arange(H);hh=(H-BOTP-ys)/PX;xs=(np.arange(W)-W/2)/PX;c=np.array([cen(max(v,0)) for v in hh]);r=np.array([rad(max(v,0)) for v in hh])
    q=(xs[None]-c[:,None])/r[:,None];mx=(lane+.5+.44*np.clip(-q if mir else q,-1,1))*LW;vv=(-hh/(2*r0*LONG[lane]))%1*RI.shape[0]
    T_=cv2.remap(RI,mx.astype(np.float32),np.repeat(vv[:,None],W,1).astype(np.float32),cv2.INTER_LINEAR,borderMode=cv2.BORDER_WRAP)
    if lane==2:T_=T_*1.0
    ro=1+.03*np.sin(hh*1.9+ph)+.015*np.sin(hh*5.7);st=np.clip((ro[:,None]-np.abs(q))*r[:,None]*PX+.5,0,1)*(hh[:,None]>0)
    if brk:st*=np.clip((h-.6*np.abs((q*2.3)%1*2-1)-.4*((q*5.7)%1)-np.abs(q)-hh[:,None])*PX,0,1)
    k=st[...,None];I=I*(1-k)+T_*k;Al=np.maximum(Al,st)
    src,ma,x0,y0,x1,y1,l,rr,fy=foot;sc=2*r0*PX/((rr-l)*2)
    a=cv2.GaussianBlur(cv2.resize(ma[y0:y1,x0:x1].astype(np.float32),None,fx=2,fy=2),(0,0),1.);a=np.clip((a-.3)/.35,0,1);f=min(260,len(a)//2);a[:f]*=np.linspace(0,1,f)[:,None]**1.3
    mm=((l+rr)/2-x0)*2;mm=(x1-x0)*2-mm if mir else mm
    put(I,Al,src[y0*2:y1*2,x0*2:x1*2].astype(np.float32),a,W/2-mm*sc,H-BOTP-(fy-y0)*2*sc,sc,mir)
    xx=np.where(Al.max(0)>.4)[0];x0,x1=max(xx[0]-3,0),xx[-1]+4;I=I[:,x0:x1];Al=Al[:,x0:x1];al=Al*255
    S_[n]=(cv2.resize(np.dstack([bleed(I,al),al]).clip(0,255).astype(np.uint8),None,fx=OUT,fy=OUT,interpolation=cv2.INTER_AREA),(H-BOTP)*OUT)
fa=(R2,F['baum_a'],1440,420,1625,775,1486,1579,758);fb=(R2,F['baum_b'],1670,600,1785,872,1690,1752,860)
riese('riese_a',0,2.9,24,fa,False,4,1);riese('riese_b',1,2.0,24,fb,False,5,2);riese('riese_c',0,2.5,9.5,fa,True,2,5,True)
RI[:,2*LW:3*LW]=cv2.imread(ORT+'rinde.webp')[:,2*LW:3*LW].astype(np.float32)*[.62,.6,.56]
KALT=(C.astype(np.float32)*[.86,.86,.66]).astype(np.uint8)   # der dicke Stamm steht im Bild im lila Dunst
riese('riese_g',2,4.6,22,(KALT,turm,700,100,996,524,716,896,505),False,0,3)
# Packen
order=sorted(S_,key=lambda k:-S_[k][0].shape[0]);AW=2048;x=y=h=0;pos={}
for k in order:
    v=S_[k][0]
    if x+v.shape[1]+4>AW:x=0;y+=h+4;h=0
    pos[k]=(x,y);x+=v.shape[1]+4;h=max(h,v.shape[0])
AH=y+h;AT=np.zeros((AH,AW,4),np.uint8)
for k,(x,y) in pos.items():v=S_[k][0];AT[y:y+v.shape[0],x:x+v.shape[1]]=v
cv2.imwrite('assets/look/tusche/kulisse.webp',AT,[cv2.IMWRITE_WEBP_QUALITY,90])
P1=SRC*OUT
with open('scripts/look/kulisse_daten.gd','w') as f:
    f.write('## Von tools/look/bild/kulisse.py geschrieben – nicht von Hand ändern. Je Stück: Ausschnitt im Atlas (0…1), Breite und Höhe (m), Fuß über der Unterkante (m).\nconst TEILE := {\n')
    for k in order:
        v,fu=S_[k];x,y=pos[k];hh,ww=v.shape[:2];f.write(f'\t"{k}": [Vector4({x/AW:.5f}, {y/AH:.5f}, {ww/AW:.5f}, {hh/AH:.5f}), Vector3({ww/P1:.2f}, {hh/P1:.2f}, {(hh-fu)/P1:.2f})],\n')
    f.write('}\n')
