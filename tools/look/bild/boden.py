# Boden 48 m, nahtlos: große Stücke des gemalten Bodens (leere Bodenplatte des Bilds), entlang kleinster Fehler vernäht
import cv2,sys,numpy as np
ORT=sys.argv[1].rstrip('/')+'/'
rng=np.random.default_rng(4)
a=cv2.imread(ORT+'g_platte.png').astype(np.float32);k=1.12
hi=cv2.resize(cv2.imread(ORT+'cold_hi.png'),(1920,1076),interpolation=cv2.INTER_AREA)
Q=[[(630,775),(830,705),(960,625),(1100,585),(1240,575),(1275,622),(1400,642),(1440,570),(1560,480),(1650,455),(1640,560),(1480,690),(1380,672),(1225,690),(1212,770),(1245,860),(1215,900),(1050,915),(985,980),(850,1025),(700,1035),(590,985),(605,900),(690,865),(700,800)],[(330,775),(400,735),(470,735),(600,775),(690,830),(600,860),(500,810)]]
M=np.zeros(a.shape[:2],np.uint8)
for q in Q:cv2.fillPoly(M,[(np.array(q)*k).astype(np.int32)],1)
for x0,y0,x1,y1 in [(755,810,890,865),(1115,790,1245,850),(1000,885,1090,940),(1220,655,1300,700),(870,630,935,700),(1000,590,1045,615),(940,955,990,985),(905,768,1085,858)]:M[int(y0*k):int(y1*k),int(x0*k):int(x1*k)]=0
cv2.fillPoly(M,[(np.array([(650,1040),(735,930),(800,900),(835,915),(830,1040)])*k).astype(np.int32)],0)   # Fahrspur: die malt weg.webp
PXM=42.667;sx=PXM/33.1;sy=sx*1.95
x0,x1,y0,y1=350,1860,500,1165
A=cv2.resize(a[y0:y1,x0:x1],None,fx=sx,fy=sy,interpolation=cv2.INTER_CUBIC);m=cv2.resize(M[y0:y1,x0:x1],(A.shape[1],A.shape[0]),interpolation=cv2.INTER_NEAREST)
def fl(x,s):
    f=lambda v:cv2.resize(cv2.GaussianBlur(cv2.resize(v,None,fx=.125,fy=.125,interpolation=cv2.INTER_AREA),(0,0),s/8),(x.shape[1],x.shape[0]))
    w=f(m.astype(np.float32));return f(x*m[...,None])/np.maximum(w,1e-3)[...,None]
# gemaltes Licht heraus: Helligkeit im Großen angleichen, Glutrot zu Laubrot
b=fl(A,110);lum=(b@np.array([.15,.55,.3],np.float32))[...,None];A=A*(74/np.maximum(lum,15))**.85
b=fl(A,70);rot=np.clip((b[...,2:]/np.maximum(b[...,1:2],1)-1.25)/1.3,0,1);A[...,2:]*=1-.30*rot;A[...,1:2]*=1+.02*rot;A[...,:1]*=1+.16*rot
lila=np.clip((A[...,0]+A[...,2])/2-A[...,1]-3,0,30);A[...,1]+=lila*.45;A[...,0]-=lila*.25;A[...,2]-=lila*.1
w_=np.clip((A[...,2]/np.maximum(A[...,1],1)-1.15)/.35,0,1);A[...,1]*=1-.17*w_;A[...,0]*=1+.04*w_
A=A+(A-cv2.GaussianBlur(A,(0,0),1.5))*.5;A=A.clip(0,255)
N=2048;P=176;OV=60;st=P-OV;D=4
n=int(np.ceil(N/st));st=N/n
ok=cv2.erode(m,np.ones((P,P),np.uint8),anchor=(0,0),borderValue=0)
ys,xs=np.where(ok[::3,::3]>0);ys=ys*3;xs=xs*3;ok2=(ys+P<A.shape[0])&(xs+P<A.shape[1]);ys,xs=ys[ok2],xs[ok2]
s=rng.permutation(len(ys))[:1500];ys,xs=ys[s],xs[s]
small=lambda v:cv2.resize(v,(P//D,P//D),interpolation=cv2.INTER_AREA)
C=np.stack([small(A[y:y+P,x:x+P]) for y,x in zip(ys,xs)]);mir=np.zeros(len(ys),bool)
mean=C.mean((1,2));warm=mean[:,2]-mean[:,1]
import numpy.random as r
z=cv2.resize(rng.normal(size=(6,6)).astype(np.float32),(n,n),interpolation=cv2.INTER_CUBIC);z=(z-z.mean())/z.std();wz=np.quantile(warm,np.clip(.40+z*.32,.03,.97))
def naht(e):
    h,w=e.shape;c=e.copy()
    for y in range(1,h):p=np.pad(c[y-1],1,constant_values=1e18);c[y]+=np.minimum(np.minimum(p[:-2],p[1:-1]),p[2:])
    o=np.zeros((h,w),np.float32);x=int(c[-1].argmin())
    for y in range(h-1,-1,-1):
        o[y,x:]=1
        if y:l=max(0,x-1);x=l+int(c[y-1,l:x+2].argmin())
    return o
OUT=np.zeros((N,N,3),np.float32);F=np.zeros((N,N),bool);use=np.zeros(len(ys));ov=OV//D
for i in range(n):
    for j in range(n):
        Y=(np.arange(P)+int(i*st))%N;X=(np.arange(P)+int(j*st))%N;alt=OUT[np.ix_(Y,X)];f=F[np.ix_(Y,X)]
        fs=cv2.resize(f.astype(np.uint8),(P//D,P//D),interpolation=cv2.INTER_NEAREST)>0
        e=((C-small(alt)[None])**2).sum(-1)[:,fs].mean(1) if fs.any() else np.zeros(len(ys))
        e=e*(1+.6*use)+((warm-wz[i,j])**2)*1.2+use*60
        b=np.argpartition(e,4)[:4];q=b[rng.integers(4)];dd=(np.abs(ys-ys[q])<60)&(np.abs(xs-xs[q])<60);use[dd]+=1
        c=A[ys[q]:ys[q]+P,xs[q]:xs[q]+P];c=c[:,::-1] if mir[q] else c
        w=np.ones((P,P),np.float32);d=((alt-c)**2).sum(-1)+1e-3
        if f[P//2,:OV].mean()>.5:w[:,:OV]*=naht(d[:,:OV])
        if f[P//2,-OV:].mean()>.5:w[:,-OV:]*=naht(d[:,::-1][:,:OV])[:,::-1]
        if f[:OV,P//2].mean()>.5:w[:OV]*=naht(d[:OV].T).T
        if f[-OV:,P//2].mean()>.5:w[-OV:]*=naht(d[::-1][:OV].T).T[::-1]
        w=cv2.GaussianBlur(w,(5,5),0);w=np.where(f,w,1)[...,None];OUT[np.ix_(Y,X)]=alt*(1-w)+c*w;F[np.ix_(Y,X)]=True
cv2.imwrite('assets/look/tusche/boden.webp',OUT.clip(0,255).astype(np.uint8),[cv2.IMWRITE_WEBP_QUALITY,86])
