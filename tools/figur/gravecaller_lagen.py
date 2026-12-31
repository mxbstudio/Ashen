## The Gravecaller aus Max' Bild: schneidet es in Lagen (Gewand, Kapuze, Haende, Kugelstelle), ergaenzt Verdecktes, gibt jeder Lage Tiefe
## und schreibt Netz + Texturen: python tools/figur/gravecaller_lagen.py <netz.bin>, danach lagen_bauen.gd (vom Projektordner aus).
## Einheit: 1 = halbe Koerperhoehe (Hoehe 2), Boden y 0.
import numpy as np, cv2, sys
from scipy import ndimage as nd
from scipy.sparse import coo_matrix
from scipy.sparse.linalg import spsolve
VORLAGE='docs/konzept/ki/gravecaller.webp'
S=2048/1932                                             # Punkte sind an einer 1932 Pixel breiten Ansicht abgelesen
I=cv2.imread(VORLAGE).astype(np.float32); H,W=I.shape[:2]
P=lambda q:(np.array(q,float)*S).astype(np.int32)
def poly(*qs):
    a=np.zeros((H,W),np.uint8)
    for q in qs: cv2.fillPoly(a,[P(q)],1)
    return a
def el(n): return cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(n,n))
maske=poly([(1042,246),(1000,258),(978,285),(976,320),(984,365),(1000,420),(1014,470),(1024,488),(1036,491),(1048,487),(1062,455),(1085,395),(1104,345),(1111,305),(1106,275),(1085,254)])>0
kugel=np.zeros((H,W),np.uint8); cv2.circle(kugel,tuple(P([(1043,787)])[0]),int(79*S),1,-1)
# --- Figur vom Hintergrund trennen: je Zeile einen weichen Verlauf als Hintergrund schaetzen, was abweicht, ist Figur
rough=cv2.dilate(poly([(990,176),(1060,203),(1112,262),(1128,330),(1110,460),(1152,490),(1195,580),(1235,700),(1285,850),(1270,940),(1295,1200),(1240,1180),(1215,1130),(1240,1360),(1235,1640),(1350,1770),(1480,1790),(1500,1812),(1670,1818),(1660,1828),(200,1826),(215,1805),(400,1810),(545,1720),(600,1640),(650,1440),(690,1210),(660,1230),(655,950),(625,880),(640,720),(700,560),(745,470),(795,440),(850,365),(858,300),(900,225)]),np.ones((81,81),np.uint8))>0
yy,xx=np.mgrid[0:H,0:W].astype(np.float32); x=xx/W-.5; y=yy/H
# Hintergrund: je Zeile Median ausserhalb, weich in x
bg=np.zeros_like(I)
sel=~rough
A=np.stack([np.ones_like(x),x,x*x],-1)
for r in range(H):
    q=slice(max(0,r-6),min(H,r+7)); s=sel[q]
    a=A[q][s]; b=I[q][s]
    c,*_=np.linalg.lstsq(a[::7],b[::7],rcond=None); bg[r]=A[r]@c
d=I-bg
dist=np.abs(d).max(-1)
al=(cv2.GaussianBlur(dist,(0,0),1.0)>7)&rough
al=cv2.morphologyEx(al.astype(np.uint8),cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(9,9)))
n,l,st,_=cv2.connectedComponentsWithStats(al); k=1+np.argmax(st[1:,4]); al=(l==k).astype(np.uint8)
inv=1-al; n,l,st,_=cv2.connectedComponentsWithStats(inv)
for i in range(1,n):
    if st[i,4]<2500: al[l==i]=1
# --- Kranz weg (Nadeln werden eigene Geometrie), Rand entfransen
def rund(q):                                           # Umriss aus wenigen Punkten, weich gezogen
    q=np.array(q,float); t=np.arange(len(q)+1); q=np.vstack([q,q[:1]]); u_=np.linspace(0,len(q)-1,len(q)*12)
    from scipy.interpolate import PchipInterpolator as C
    return np.stack([C(t,q[:,0])(u_),C(t,q[:,1])(u_)],-1)
kopf=poly(rund([(990,181),(1020,188),(1050,207),(1080,230),(1104,253),(1117,276),(1125,300),(1127,322),(1121,360),(1112,395),(1108,420),(1107,443),(1108,543),(1115,575),(1120,590),(1113,612),(1103,607),(1094,590),(1068,579),(1035,592),(1000,605),(970,609),(935,597),(900,584),(879,579),(871,603),(848,570),(832,520),(824,465),(795,439),(794,428),(816,401),(841,366),(862,343),(861,320),(862,291),(879,263),(901,236),(931,209),(960,188)]))
al=np.where(yy<446*S,0,al).astype(np.uint8)|(cv2.erode(kopf,el(71))*(yy>480*S)).astype(np.uint8)
al[(yy>1822*S)]=0
al=cv2.erode(al,el(5))
n,l,st,_=cv2.connectedComponentsWithStats(al); al=(l==1+np.argmax(st[1:,4])).astype(np.uint8)
lum=I.mean(-1)
# --- Lagen
hl=poly([(849,828),(852,818),(862,806),(880,791),(895,780),(912,776),(930,782),(950,791),(961,798),(961,806),(955,810),(940,809),(925,804),(918,806),(925,818),(941,828),(950,838),(965,846),(990,847),(1010,842),(1030,837),(1038,840),(1038,845),(1025,850),(1030,854),(1048,855),(1058,863),(1055,867),(1047,870),(1030,878),(1010,886),(990,886),(960,880),(935,872),(905,860),(880,847),(860,833)])
hr=poly([(1075,873),(1085,862),(1100,864),(1115,855),(1132,838),(1145,818),(1155,806),(1168,802),(1180,806),(1185,815),(1186,838),(1181,860),(1170,878),(1150,892),(1125,896),(1105,892),(1085,883)],[(1046,884),(1060,883),(1085,888),(1105,899),(1100,903),(1085,900),(1060,893),(1045,898)])
kugel=cv2.dilate(kugel,el(15))
# --- Gewand hinter Kugel und Haenden ergaenzen
G=I.copy()
weg=(kugel|cv2.dilate(hl|hr,el(15)))
cx,cy=993*S,699*S                                      # Mitte der gestickten Sonne: fehlende Strahlen von gegenueber
r=np.hypot(xx-cx,yy-cy)
tab=poly([(906,612),(1072,600),(1080,1000),(1062,1300),(938,1030),(918,880),(908,700)])>0
rest=(weg>0)
gut=((weg==0)&tab&(yy>616*S)).astype(np.float32)
for w_ in np.radians([180,90,270,135,225,45,315]):       # Strahlen der Sonne aus einer Richtung holen, in der man sie sieht
    mx=(cx+(xx-cx)*np.cos(w_)-(yy-cy)*np.sin(w_)).astype(np.float32); my=(cy+(xx-cx)*np.sin(w_)+(yy-cy)*np.cos(w_)).astype(np.float32)
    q=rest&tab&(r<100*S)&(cv2.remap(gut,mx,my,cv2.INTER_LINEAR)>.99); G[q]=cv2.remap(I,mx,my,cv2.INTER_LINEAR)[q]; rest=rest&~q
def holen(x2,y2): return cv2.remap(I,x2.astype(np.float32),y2.astype(np.float32),cv2.INTER_LINEAR,borderMode=cv2.BORDER_REFLECT)
weich=lambda m,k:cv2.GaussianBlur(m.astype(np.float32),(0,0),k)[...,None]
f=weich(rest,3)
rand=1410*S-yy                                          # Mantel neben dem Skapulier: sein oberes Stueck gespiegelt
F1=holen(xx,rand); F2=holen(1017*S+(xx-993*S)*.60,yy+405*S)*.95    # Skapulier: glattes Stueck weiter unten
tw=weich(tab,3); G=G*(1-f)+(F1*(1-tw)+F2*tw)*f
f=cv2.GaussianBlur((rest&~tab).astype(np.float32)*np.clip((yy/S-800)/50,0,1).astype(np.float32),(0,0),5)[...,None]; G*=1-.85*f   # Manschetten: innen dunkel
# hinter dem Kopf: dunkler Stoff
f=cv2.GaussianBlur(cv2.erode(kopf,el(9)).astype(np.float32),(0,0),6)[...,None]; G=G*(1-f)+np.float32([9,10,11])*f
# --- Tiefe
def bauch(m,k=8):                                      # Seifenhaut ueber der Form: rund, am Rand 0
    s=cv2.resize(m.astype(np.float32),(W//k,H//k),interpolation=cv2.INTER_AREA)>.5
    idx=-np.ones(s.shape,int); idx[s]=np.arange(s.sum()); n=s.sum(); ys,xs=np.nonzero(s)
    ro=[np.arange(n)];co=[np.arange(n)];da=[np.full(n,4.)]
    for dy,dx in((1,0),(-1,0),(0,1),(0,-1)):
        a,b=ys+dy,xs+dx; ok=(a>=0)&(a<s.shape[0])&(b>=0)&(b<s.shape[1]); j=np.where(ok,idx[a.clip(0,s.shape[0]-1),b.clip(0,s.shape[1]-1)],-1); o=j>=0
        ro.append(np.arange(n)[o]);co.append(j[o]);da.append(-np.ones(o.sum()))
    u=spsolve(coo_matrix((np.concatenate(da),(np.concatenate(ro),np.concatenate(co))),(n,n)).tocsc(),np.ones(n)*(k/S/822)**2)
    o=np.zeros(s.shape,np.float32); o[s]=np.sqrt(np.maximum(u,0)*2)
    return cv2.resize(o,(W,H),interpolation=cv2.INTER_CUBIC)
L=cv2.GaussianBlur(np.minimum(lum,90),(0,0),7); fold=(L-cv2.GaussianBlur(L,(0,0),34))/60
LG=G.mean(-1); LGb=cv2.GaussianBlur(np.minimum(LG,90),(0,0),7); foldG=(LGb-cv2.GaussianBlur(LGb,(0,0),34))/60
Y=1820*S; u=lambda px:px/S/822
yh=(Y-yy)/S/822
arm_l=poly([(745,470),(800,505),(838,600),(838,755),(905,770),(930,865),(850,885),(808,870),(785,960),(720,1050),(700,1240),(645,1240),(600,900),(610,700)])&al
arm_r=poly([(1140,470),(1165,480),(1215,600),(1310,850),(1310,1210),(1260,1210),(1240,1000),(1200,900),(1190,905),(1110,890),(1115,790),(1148,765),(1150,600)])&al
wl=cv2.GaussianBlur(arm_l.astype(np.float32),(0,0),26); wr=cv2.GaussianBlur(arm_r.astype(np.float32),(0,0),26); ruhig=1-cv2.GaussianBlur((tab&(yy>560*S)).astype(np.float32),(0,0),14); wl*=ruhig; wr*=ruhig
zb=bauch(al)*.80+.10*wl+.10*wr+foldG*.07*np.clip(al,0,1)
saum=np.clip(1-yh/.5,0,1)**2; zb+=saum*.10*(1-np.clip(np.abs(u(xx)-985/822)/.8,0,1)**2)
zk=.30-.17*np.clip(np.abs(xx/S-1010)/190,0,1)**2.2+fold*.04     # Kapuze: liegende Rundung, nach oben hin nicht steil
dunkel=cv2.GaussianBlur(((lum<14)&(kopf>0)&~maske).astype(np.float32),(0,0),7); zk-=.05*dunkel
zm=bauch(maske.astype(np.uint8)); mk=cv2.GaussianBlur(maske.astype(np.float32),(0,0),3); zk=zk*(1-mk)+mk*(.325+.16*zm)
zh=.41+bauch(hl|hr,4)*.9
def sanft(z,m,s):                                      # nach unten hin nie steiler als s, sonst staucht die Kamera von oben das Bild
    z=np.where(m>0,z,-9.).astype(np.float32); d=s*4/S/822; q=cv2.resize(z[::1],(W//4,H//4),interpolation=cv2.INTER_NEAREST)
    for i in range(q.shape[0]-2,-1,-1): q[i]=np.maximum(q[i],q[i+1]-d)
    q=cv2.resize(q,(W,H),interpolation=cv2.INTER_LINEAR); g=(m>0).astype(np.float32); b=lambda a:cv2.GaussianBlur(a,(0,0),6)
    return b(np.maximum(z,q)*g)/np.maximum(b(g),1e-3)
zb=sanft(zb,al,.6)
# --- Netz je Lage
A=.96                                                   # Atlas-Massstab
V=[];UV=[];W4=[];U2=[];F=[];lay=[]
atlas=np.zeros((2048,2048,4),np.uint8); hoehe=np.zeros((2048,2048),np.float32)
def lage(nr,m,col,zz,pos,step,w):
    ys,xs=np.nonzero(m); y0,x0=max(ys.min()-6,0),max(xs.min()-6,0); y1,x1=min(ys.max()+7,H),min(xs.max()+7,W)
    c=col[y0:y1,x0:x1]; mm=m[y0:y1,x0:x1]
    # Farbe ueber den Rand hinausziehen
    ix=nd.distance_transform_edt(mm==0,return_distances=False,return_indices=True); c=c[ix[0],ix[1]]
    a=cv2.GaussianBlur(mm.astype(np.float32),(0,0),1.2)
    w2,h2=int((x1-x0)*A),int((y1-y0)*A); px,py=pos; print(nr,(px,py),(px+w2,py+h2))
    atlas[py:py+h2,px:px+w2,:3]=np.clip(cv2.resize(c,(w2,h2),interpolation=cv2.INTER_AREA),0,255)
    atlas[py:py+h2,px:px+w2,3]=np.clip(cv2.resize(a,(w2,h2),interpolation=cv2.INTER_AREA)*255,0,255)
    lg=cv2.resize(np.minimum(c.mean(-1),110),(w2,h2),interpolation=cv2.INTER_AREA); hoehe[py:py+h2,px:px+w2]=cv2.GaussianBlur(lg,(0,0),1.0)+.7*cv2.GaussianBlur(lg,(0,0),3)
    st=step*S; gx=np.arange(x0,x1+st,st); gy=np.arange(y0,y1+st,st); md=cv2.dilate(m,el(5)); I2=cv2.integral(md)
    zz=cv2.GaussianBlur(zz.astype(np.float32),(0,0),st*.35)
    vid={}
    def v(i,j):
        if (i,j) in vid: return vid[i,j]
        X,Yp=gx[j],gy[i]; a,b=int(min(Yp,H-1)),int(min(X,W-1))
        V.append(((X/S-985)/822,(Y-Yp)/S/822,zz[a,b])); UV.append(((px+(X-x0)*A)/2048,(py+(Yp-y0)*A)/2048)); t=w(X/S,Yp/S,a,b); W4.append(t[0]); U2.append((nr,t[1])); vid[i,j]=len(V)-1; return vid[i,j]
    for i in range(len(gy)-1):
        for j in range(len(gx)-1):
            a0,a1,b0,b1=[int(np.clip(k,0,lim)) for k,lim in((gy[i],H),(gy[i+1],H),(gx[j],W),(gx[j+1],W))]
            if I2[a1,b1]-I2[a0,b1]-I2[a1,b0]+I2[a0,b0]==0: continue
            a,b,c_,d=v(i,j),v(i,j+1),v(i+1,j+1),v(i+1,j)
            F.extend([(a,b,c_),(a,c_,d)] if (i+j)%2 else [(a,b,d),(b,c_,d)])
sm=lambda a,b,x:np.clip((x-a)/(b-a),0,1)**2*(3-2*np.clip((x-a)/(b-a),0,1))
def wb(x,y,a,b):
    h=(1820-y)/822
    frei=sm(1.35,.25,h)*.8+.0
    rag=max(wl[a,b],wr[a,b])*sm(820,1200,y)
    s=sm(500,820,y)
    return (wl[a,b]*s,wr[a,b]*s,rag,0.),max(frei,rag)
lage(0,al,G,zb,(4,4),13,wb)
lage(1,kopf,I,zk,(1530,4),10,lambda x,y,a,b:((0,0,0,float(maske[a,b])),sm(420,600,y)*.5))
sch=lambda a:(.12+.88*np.clip(a,0,1)**1.2)[...,None]
HL=I*sch((xx/S-846)/34); HR=I*sch(np.minimum((1190-xx/S)/26,1.)+np.clip((800-yy/S)/20,0,0))
lage(2,hl,HL,zh,(1530,480),7,lambda x,y,a,b:((1.,0,0,1.),0.))
lage(3,hr,HR,zh,(1800,480),7,lambda x,y,a,b:((0,1.,0,1.),0.))
# Kranz: 29 Nadeln
atlas[700:716,1530:1660]=(58,92,128,255); hoehe[700:716,1530:1660]=60
for i in range(31):
    a=np.radians(-28+i*236/30); d=np.array([np.cos(a),np.sin(a)]); q=np.array([-d[1],d[0]]); c=np.array([(992-985)/822,(1820-338)/822]); r1=(214+7*np.sin(i*2.4))/822; b=len(V)
    for r,wd,uu in((.12,.0030,1532),(r1,.0007,1656)):
        for s in(-1,1): p=c+d*r+q*s*wd; V.append((p[0],p[1],.14)); UV.append((uu/2048,(704+(s+1)*4)/2048)); W4.append((0,0,0,1.)); U2.append((4,0))
    F.extend([(b,b+1,b+3),(b,b+3,b+2)])
V=np.array(V,np.float32);F=np.array(F,np.int32)
# Normalen
nn=np.zeros_like(V); t=V[F]; fn=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]); fl=fn[:,2]<0; F[fl]=F[fl][:,[0,2,1]]; fn[fl]*=-1
for k in range(3): np.add.at(nn,F[:,k],fn)
nn/=np.linalg.norm(nn,axis=1,keepdims=True)+1e-9
gx=cv2.Sobel(hoehe,cv2.CV_32F,1,0)/8; gy=cv2.Sobel(hoehe,cv2.CV_32F,0,1)/8
N=np.stack([-gx*.11,gy*.11,np.ones_like(gx)],-1); N/=np.linalg.norm(N,axis=-1,keepdims=True)
B=atlas.astype(np.float32)
# Stickerei: warm und heller als die Umgebung → darf mit geraubter Glut gluehen
warm=np.clip((B[...,2]-B[...,0]*1.25-10)/45,0,1)*(atlas[...,3]>0); lg=B[...,:3].mean(-1); st=np.clip((lg-cv2.GaussianBlur(lg,(0,0),9)-4)/26,0,1)*warm; st[:,1525:]=0
nrm=np.stack([(st*255),(N[...,1]*.5+.5)*255,(N[...,0]*.5+.5)*255],-1)   # BGR: B=Stickerei, G=y, R=x
ZIEL='assets/look/gravecaller'; cv2.imwrite(ZIEL+'/gravecaller.png',atlas); cv2.imwrite(ZIEL+'/gravecaller_n.png',np.clip(nrm,0,255).astype(np.uint8))
np.concatenate([np.array([len(V),len(F)],np.float32),V.ravel(),nn.astype(np.float32).ravel(),np.array(UV,np.float32).ravel(),np.array(U2,np.float32).ravel(),np.array(W4,np.float32).ravel(),F.astype(np.float32).ravel()]).tofile(sys.argv[1])
print(len(V),len(F),V.min(0),V.max(0))
