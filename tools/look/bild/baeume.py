# 12 gemalte Bäume aus den Stämmen und Ästen des Bilds -> assets/look/tusche/baeume.webp + Stammlinien
import sys;sys.path.insert(0,'tools/look/bild')
from teile import *
rng=np.random.default_rng(11)
RI=cv2.imread(ORT+'rinde.webp').astype(np.float32);LW=RI.shape[1]//4;LONG=[3.58,14.67,1.83,3.58];
bl=(RI[...,0]-RI[...,2]>38).astype(np.uint8);bl[:,:LW]=0;bl[:,2*LW:]=0;bl=cv2.dilate(bl,np.ones((13,13),np.uint8));RI=cv2.inpaint(RI.astype(np.uint8),bl,7,cv2.INPAINT_TELEA).astype(np.float32)
RI*=[.60,.56,.52]
PX=84.;CW,CH=6.3,14.9;W,H=int(CW*PX),int(CH*PX);BOT=1.1  # m unter dem Fuß; doppelt so groß gerechnet
def pick(name,x0,y0,x1,y1,ax,ay,s):   # Ast: Ausschnitt, Ansatzpunkt, Seite (+1 rechts)
    m=F[name][y0:y1,x0:x1].astype(np.float32);m=cv2.GaussianBlur(cv2.resize(m,None,fx=2,fy=2),(0,0),1.0)
    return dict(c=R2[y0*2:y1*2,x0*2:x1*2].astype(np.float32),a=np.clip((m-.3)/.35,0,1),at=((ax-x0)*2,(ay-y0)*2),s=s)
def lose(q):   # nur was zusammenhängt
    n,l,st,_=cv2.connectedComponentsWithStats((q['a']>.35).astype(np.uint8));k=1+st[1:,4].argmax();q['a']=q['a']*cv2.dilate((l==k).astype(np.uint8),np.ones((5,5),np.uint8));return q
A=[pick('baum_a',1380,60,1488,300,1487,283,-1),pick('baum_a',1579,120,1682,300,1579,284,1),pick('baum_b',1743,312,1850,418,1743,410,1),pick('baum_l',12,55,190,105,12,80,1),pick('baum_l',22,185,90,275,22,268,1)]
A=[lose(q) for q in A]
FOOT=[('baum_a',1440,560,1620,775,1478,1584),('baum_b',1680,700,1780,872,1701,1752)]
def put(I,Al,c,a,x,y,sc,mir):   # Teil mit Ansatz (0,0 des Teils = at) an x,y
    c0,a0=c,a
    if mir:c0=c0[:,::-1];a0=a0[:,::-1]
    c0=cv2.resize(c0,None,fx=sc,fy=sc,interpolation=cv2.INTER_AREA);a0=cv2.resize(a0,None,fx=sc,fy=sc,interpolation=cv2.INTER_AREA)
    h,w=a0.shape;x=int(x);y=int(y);X0,Y0=max(x,0),max(y,0);X1,Y1=min(x+w,W),min(y+h,H)
    if X1<=X0 or Y1<=Y0:return
    q=a0[Y0-y:Y1-y,X0-x:X1-x][...,None];I[Y0:Y1,X0:X1]=I[Y0:Y1,X0:X1]*(1-q)+c0[Y0-y:Y1-y,X0-x:X1-x]*q;Al[Y0:Y1,X0:X1]=np.maximum(Al[Y0:Y1,X0:X1],q[...,0])
cells=[];spines=[];tops=[13.4,13.4,8.2,13.4]
for kind in range(4):
    for v in range(3):
        I=np.zeros((H,W,3),np.float32)+40;Al=np.zeros((H,W),np.float32)
        lane=[1,0,0,1][kind];r0=[.42,.50,.56,.33][kind]*rng.uniform(.93,1.07);top=tops[kind]
        b1,b2,ph=rng.uniform(-.16,.16),rng.uniform(.03,.08),rng.uniform(0,6);lean=rng.uniform(-.25,.25)
        cen=lambda h:lean*(h/13)**1.3+b1*np.sin(h*.33+ph)-b1*np.sin(ph);rad=lambda h:r0*(1-.32*h/13.6)*(1+.035*np.sin(h*1.7+ph))
        mir=v==1 or (v==2 and kind%2==0)
        # Äste hinter dem Stamm
        def zweig(q,h,sc):
            s=q['s'];m=rng.random()<.5;side=s if not m else -s;ax=q['at'][0] if not m else q['a'].shape[1]-q['at'][0]
            x=W/2+(cen(h)+side*rad(h)*.86)*PX;put(I,Al,q['c'],q['a'],x-ax*sc,H-BOT*PX-h*PX-q['at'][1]*sc,sc,m)
        n=[4,5,3,5][kind];hs=np.linspace(5.2 if kind!=2 else 4.6,top-(.9 if kind!=2 else 1.6),n)+rng.uniform(-.4,.4,n);o=rng.permutation(len(A))
        for j,h in enumerate(hs): zweig(A[o[j%len(A)]],h,rng.uniform(.62,.95))
        ys=np.arange(H);hh=(H-BOT*PX-ys)/PX;xs=(np.arange(W)-W/2)/PX
        c=np.array([cen(max(h,0)) for h in hh]);r=np.array([rad(max(h,0)) for h in hh])
        q=(xs[None]-c[:,None])/r[:,None];jag=.35*np.abs((q*2.3)%1*2-1)+.25*((q*5.7)%1)+.5*np.abs(q)
        off=rng.random()
        mx=(lane+.5+.44*np.clip(-q if mir else q,-1,1))*LW;vv=(-hh/(2*r0*LONG[lane])+off)%1*RI.shape[0]
        T_=cv2.remap(RI,mx.astype(np.float32),np.repeat(vv[:,None],W,1).astype(np.float32),cv2.INTER_LINEAR,borderMode=cv2.BORDER_WRAP)
        ro=1+.05*np.sin(hh*3.1+ph)+.03*np.sin(hh*7.7)
        st=np.clip((ro[:,None]-np.abs(q))*r[:,None]*PX+.5,0,1)*(hh[:,None]>-.02)
        st*=np.clip((top-jag-hh[:,None])*PX,0,1)   # abgebrochen
        # Fuß aus dem Bild
        nm,x0,y0,x1,y1,l,rr=FOOT[1 if lane==1 else 0];sc=2*r0*PX/((rr-l)*2)*1.02
        k=st[...,None];I=I*(1-k)+T_*k;Al=np.maximum(Al,st)
        m=F[nm][y0:y1,x0:x1].astype(np.float32);m=cv2.GaussianBlur(cv2.resize(m,None,fx=2,fy=2),(0,0),1.);a=np.clip((m-.3)/.35,0,1);a[:170]*=np.linspace(0,1,170)[:,None]**1.5
        mid=((l+rr)/2-x0)*2;mid=mid if not mir else (x1-x0)*2-mid
        al=Al.copy();put(I,Al,R2[y0*2:y1*2,x0*2:x1*2].astype(np.float32),a,W/2+cen(0)*PX-mid*sc,H-BOT*PX+.22*PX-(y1-y0)*2*sc,sc,mir)
        # Farbe unter den Rand ziehen
        al8=(Al*255).clip(0,255).astype(np.uint8);inv=al8<200
        _,lab=cv2.distanceTransformWithLabels(inv.astype(np.uint8),cv2.DIST_L2,5,labelType=cv2.DIST_LABEL_PIXEL);yy,xx=np.where(~inv);lut=np.zeros((lab.max()+1,2),int);lut[lab[yy,xx]]=np.stack([yy,xx],1);ii=lut[lab];I=np.where(inv[...,None],I[ii[...,0],ii[...,1]],I)
        cells.append(cv2.resize(np.dstack([I,al8]).clip(0,255).astype(np.uint8),(W//2,H//2),interpolation=cv2.INTER_AREA))
        spines+=[(round(float(cen(h)),3),round(float(rad(h)),3)) for h in np.linspace(.8,top,9)]
AT=np.hstack(cells);cv2.imwrite('assets/look/tusche/baeume.webp',AT,[cv2.IMWRITE_WEBP_QUALITY,90])
UP=.8165
full='['+', '.join(['Vector2(0, 1)']*14)+']'
open('scripts/look/baum_umriss_tusche.gd','w').write('## Von tools/look/bild/baeume.py geschrieben – nicht von Hand ändern. Wie baum_umriss.gd, für die gemalten Bäume in V2.\n'
 f'const RECT := Vector4(0, {((CH/2-BOT)*UP):.3f}, {CW}, {CH*UP:.3f})\nconst VIEWS := 3\nconst GRID := Vector2(12, 1)\nconst KINDS := 4\nconst CUT := 0.80\n'
 'const CUTS: Array[Vector2] = ['+', '.join(f'Vector2({spines[i*9][0]}, {spines[i*9][1]})' for i in range(12))+']\n'
 'const STRIPS := ['+', '.join(['0.0']*12)+']\nconst TOPS := '+str(tops)+'\nconst SPINE_N := 9\nconst SPINE: Array[Vector2] = ['+', '.join(f'Vector2({a}, {b})' for a,b in spines)+']\nconst BANDS := ['+', '.join([full]*4)+']\n')
