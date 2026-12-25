"""Bildteile für Ashen V2 aus Max' Vorbild (liegt nicht im Repo, sondern in den Projektdateien: look/begehbar/seite/original.webp): Rinde und Boden, nahtlos weitergezogen.
Erst tools/look/tusche_boden.py (legt fest, wo Moos, Laub und Weg liegen), dann dieses Skript: Es malt die Flächen mit Stücken aus
dem Bild nach (Bild-Quilting, Nähte mit kleinstem Fehler). Überschreibt boden.webp und weg.webp, schreibt rinde.webp
(4 Bahnen zu je 192 px, linke bis rechte Stammkante). Neues Bild: PFLASTERFREI (freier Boden) und STAMM (Kanten) neu eintragen.
Aufruf: python3 tools/look/bild_teile.py boden|weg|rinde BILD"""
import cv2, sys
import numpy as np
rng=np.random.default_rng(7);OUT="assets/look/tusche/";O=cv2.imread(sys.argv[2]).astype(np.float32)
# x links, x rechts der Stämme je Höhe
STAMM=[[(300,1487,1579),(500,1484,1580),(735,1480,1584)],[(20,1681,1719),(400,1691,1733),(790,1704,1750)],[(0,716,897),(200,722,893),(395,726,890)],[(300,1487,1579),(500,1484,1580),(735,1480,1584)]]
PFLASTERFREI=[[(210,692),(370,662),(500,692),(518,715),(470,745),(250,735)],[(500,985),(600,890),(700,850),(800,806),(930,790),(1055,835),(1000,870),(960,900),(900,940),(880,965),(700,1000)],[(560,732),(790,665),(860,630),(1180,600),(1200,650),(1150,700),(1230,720),(1100,768),(1050,790),(905,790),(800,800),(700,790),(650,750)],[(830,545),(935,505),(1120,480),(1235,505),(1460,545),(1210,590),(900,590)]]
DING=[(935,640,990,722),(730,755,805,800),(1090,755,1230,800),(1050,770,1080,840),(890,905,985,935),(950,500,1010,532),(812,912,838,944)]


def schnitt(e):   # Naht mit kleinstem Fehler, senkrecht; gibt Maske rechts der Naht
    h,w=e.shape;c=e.copy()
    for y in range(1,h):
        p=np.pad(c[y-1],1,constant_values=1e9);c[y]+=np.minimum(np.minimum(p[:-2],p[1:-1]),p[2:])
    m=np.zeros((h,w),np.float32);x=int(c[-1].argmin())
    for y in range(h-1,-1,-1):
        m[y,x:]=1
        if y:a=max(0,x-1);x=a+int(c[y-1,a:x+2].argmin())
    return m
def quilt(ziel,quelle,maske,P,OV,n,gew,misch=None):   # ziel = Farbvorgabe (h,w,3) oder None-gleich
    H,W=ziel.shape[:2];st=P-OV;ok=cv2.erode(maske,np.ones((P,P),np.uint8),anchor=(0,0),borderValue=0);ok=ok[:quelle.shape[0]-P,:quelle.shape[1]-P]
    ys,xs=np.where(ok>0);k=rng.permutation(len(ys))[:n];ys,xs=ys[k],xs[k];C=np.stack([quelle[y:y+P,x:x+P] for y,x in zip(ys,xs)]).astype(np.float32)
    kl=lambda q:np.stack([cv2.resize(x,(8,8),interpolation=cv2.INTER_AREA) for x in q]);G=kl(C).reshape(len(C),-1)
    out=np.zeros((H+P,W+P,3),np.float32);z=cv2.copyMakeBorder(ziel,0,P,0,P,cv2.BORDER_REFLECT)
    L=C[:,::2,:OV:2].reshape(len(C),-1);T=C[:,:OV:2,::2].reshape(len(C),-1);L2=(L**2).sum(1);T2=(T**2).sum(1);G2=(G**2).sum(1);nutz=np.zeros(len(C))
    for y in range(0,H,st):
        for x in range(0,W,st):
            g=cv2.resize(z[y:y+P,x:x+P],(8,8),interpolation=cv2.INTER_AREA).ravel();e=gew*(G2-2*G@g+g@g)/64
            if x:q=out[y:y+P:2,x:x+OV:2].ravel();e=e+(L2-2*L@q+q@q)/(P*OV/4)
            if y:q=out[y:y+OV:2,x:x+P:2].ravel();e=e+(T2-2*T@q+q@q)/(P*OV/4)
            e=e*(1+.25*nutz);b=np.argpartition(e,4)[:4];i=b[rng.integers(4)];nutz[i]+=1;c=C[i];m=np.ones((P,P),np.float32);alt=out[y:y+P,x:x+P]
            if x:m[:,:OV]*=schnitt(((alt[:,:OV]-c[:,:OV])**2).sum(-1))
            if y:m[:OV]*=schnitt(((alt[:OV]-c[:OV])**2).sum(-1).T).T
            f=cv2.GaussianBlur(m,(3,3),0) if (x or y) else m;f=np.where((alt.sum(-1)==0),1,f)[...,None];out[y:y+P,x:x+P]=alt*(1-f)+c*f
    return out[:H,:W]

def kachel(ziel,a,m,P,OV,n,gew):   # wie quilt, Ränder passen aneinander
    N=ziel.shape[0];r=quilt(np.pad(ziel,((0,P),(0,P),(0,0)),mode='wrap'),a,m,P,OV,n,gew)
    s=schnitt(((r[:,:P]-r[:,N:N+P])**2).sum(-1))[...,None];r[:,:P]=r[:,N:N+P]*(1-s)+r[:,:P]*s;r=r[:,:N]
    s=schnitt(((r[:P]-r[N:N+P])**2).sum(-1).T).T[...,None];r[:P]=r[N:N+P]*(1-s)+r[:P]*s;return r[:N]


def weich(x,s):   # Weichzeichner, der an den Rändern umläuft
    p=int(s*3);y=np.pad(x,((p,p),(p,p),(0,0)),mode='wrap');y=cv2.GaussianBlur(y,(0,0),s);return (y if y.ndim==3 else y[...,None])[p:-p,p:-p]


def boden(name,px_m,P,OV):
    alt=cv2.imread(OUT+name).astype(np.float32);N=alt.shape[0];M=np.zeros(O.shape[:2],np.uint8)
    for p in PFLASTERFREI:cv2.fillPoly(M,[np.array(p)],1)
    for x0,y0,x1,y1 in DING:M[y0:y1,x0:x1]=0
    a=O[470:1005,200:1470];m=M[470:1005,200:1470];s=px_m/33;a=cv2.resize(a,None,fx=s,fy=s*1.75,interpolation=cv2.INTER_CUBIC);m=cv2.resize(m,(a.shape[1],a.shape[0]),interpolation=cv2.INTER_NEAREST)   # 33 px je m, Flucht aufgerichtet
    fl=lambda:cv2.GaussianBlur(a*m[...,None],(0,0),45)/np.maximum(cv2.GaussianBlur(m.astype(np.float32),(0,0),45),1e-3)[...,None]
    a=a*(92/np.maximum(fl().mean(-1,keepdims=True),20));b=fl();rot=np.clip((b[...,2:]/np.maximum(b[...,1:2],1)-1.75)/1.2,0,1);a[...,2:]*=1-.38*rot;a[...,:2]*=1+.22*rot   # gemaltes Licht heraus
    ruhig=weich(alt,N/400);ziel=cv2.resize(ruhig,(N//2,N//2),interpolation=cv2.INTER_AREA);r=kachel(ziel,a,m,P,OV,3500,1.6)
    r=np.pad(r,((8,8),(8,8),(0,0)),mode='wrap');r=cv2.resize(r,None,fx=2,fy=2,interpolation=cv2.INTER_CUBIC)[16:-16,16:-16]
    # je Fläche die Farbe der Karte, die Zeichnung aus dem Bild
    d=ruhig[...,2]-ruhig[...,0];k=np.digitize(d,[6]) if name=='boden.webp' else np.zeros(d.shape,int);neu=np.zeros_like(r)
    for c in (1,0):   # Sprenkel weg
        _,l,st,_=cv2.connectedComponentsWithStats((k==c).astype(np.uint8));k[(st[:,4]<N*N/1500)[l]&(k==c)]=1-c
    for c in range(k.max()+1):
        w=(k==c).astype(np.float32)[...,None];neu+=r*np.clip(weich(ruhig*w,N/64)/np.maximum(weich(r*w,N/64),.5),.45,2.1)*w
    e=weich((cv2.morphologyEx(k.astype(np.uint8),cv2.MORPH_GRADIENT,np.ones((3,3),np.uint8))).astype(np.float32)[...,None],1.6);neu*=1-.62*np.clip(e*1.3,0,1)*(weich(np.random.default_rng(2).random((N,N,1),np.float32),N/120)>.5)
    neu=neu+(neu-weich(neu,1.6))*.7;cv2.imwrite(OUT+name,np.clip(neu,0,255).astype(np.uint8),[cv2.IMWRITE_WEBP_QUALITY,84])


def rinde():
    B=[]
    for j,k in enumerate(STAMM):
        k=np.array(k,float);L=int((k[-1,0]-k[0,0])*192/(k[:,2]-k[:,1]).mean());y=np.linspace(k[0,0],k[-1,0]-1,L);l=np.interp(y,k[:,0],k[:,1])+4;r=np.interp(y,k[:,0],k[:,2])-4;t=np.linspace(0,1,192)[::-1 if j==3 else 1]
        a=cv2.remap(O,(l[:,None]*(1-t)+r[:,None]*t).astype(np.float32),np.repeat(y[:,None],192,1).astype(np.float32),cv2.INTER_CUBIC)
        a=a*np.clip(a.mean((0,1))/cv2.blur(a.mean(1,keepdims=True),(1,L//3|1),borderType=cv2.BORDER_REFLECT),.4,2.5)   # Dunst und Glut am Stamm heraus
        ov=L//5;s=cv2.GaussianBlur(schnitt(((a[:ov]-a[L-ov:])**2).sum(-1).T).T,(5,5),0)[...,None];a=np.r_[a[L-ov:]*(1-s)+a[:ov]*s,a[ov:L-ov]]
        a=np.where((a[...,2:]>a[...,1:2]*2.1)&(a[...,2:]>110),cv2.medianBlur(a.clip(0,255).astype(np.uint8),31),a).astype(np.float32);z=np.array([57,55,60.]);g=a.mean((0,1));a=a*(.35*z.mean()/g.mean()+.65*z/g)
        a=cv2.resize(a,(192,1024),interpolation=cv2.INTER_CUBIC);B.append(a+(a-cv2.GaussianBlur(a,(0,0),2))*.6);print('Bahn',j,'Höhe je Breite',round((L-ov)/192,2))
    cv2.imwrite(OUT+'rinde.webp',np.clip(np.hstack(B),0,255).astype(np.uint8),[cv2.IMWRITE_WEBP_QUALITY,90])


{'boden':lambda:boden('boden.webp',42.7,84,28),'weg':lambda:boden('weg.webp',42.7,84,28),'rinde':rinde}[sys.argv[1]]()
