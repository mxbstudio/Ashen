from sc import *
from scipy import ndimage as nd
rng=np.random.default_rng(5)
KN=np.array(i['knochen'])[BI[np.arange(n),BW.argmax(1)]]
unit=lambda v:v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-9)
# ---------- Material ----------
def mat(kind):
    m=bpy.data.materials.new(kind); t,p=nodes(m); N=t.nodes.new; L=t.links.new
    co=N('ShaderNodeTexCoord').outputs['Object']
    def noise(s,d=6,r=.6):
        q=N('ShaderNodeTexNoise'); q.inputs['Scale'].default_value=s; q.inputs['Detail'].default_value=d; q.inputs['Roughness'].default_value=r; L(co,q.inputs['Vector']); return q.outputs[0]
    def ramp(a,pts):
        q=N('ShaderNodeValToRGB'); e=q.color_ramp.elements
        while len(e)<len(pts): e.new(.5)
        for k,(x,c) in zip(e,pts): k.position=x; k.color=(*c,1) if len(c)==3 else c
        L(a,q.inputs[0]); return q.outputs[0]
    def mix(f,a,b):
        q=N('ShaderNodeMix'); q.data_type='RGBA'; L(f,q.inputs[0]); L(a,q.inputs[6]); L(b,q.inputs[7]); return q.outputs[2]
    def bump(h,s,d,prev=None):
        q=N('ShaderNodeBump'); q.inputs['Strength'].default_value=s; q.inputs['Distance'].default_value=d; L(h,q.inputs['Height'])
        if prev: L(prev,q.inputs['Normal'])
        return q.outputs[0]
    pt=N('ShaderNodeNewGeometry').outputs['Pointiness']
    g=lambda x:(x,x,x)
    if kind in('iron','mail','rivet'):
        base=ramp(noise(14),[(.3,(.018,.018,.020)),(.55,(.062,.062,.066)),(.78,(.14,.136,.135))])
        rust=ramp(noise(31,8,.7),[(.57,(.0,.0,.0)),(.78,(.8,.8,.8))])
        rc=N('ShaderNodeRGB'); rc.outputs[0].default_value=(.10,.032,.012,1)
        c=mix(rust,base,rc.outputs[0]) if kind!='rivet' else base
        if kind=='iron':
            w=N('ShaderNodeRGB'); w.outputs[0].default_value=(.40,.37,.34,1)
            c=mix(ramp(pt,[(.51,g(0)),(.56,g(.9))]),c,w.outputs[0])
        L(c,p.inputs['Base Color']); p.inputs['Metallic'].default_value=.95 if kind!='mail' else 1
        L(ramp(noise(40),[(.3,g(.3)),(.7,g(.58))]),p.inputs['Roughness'])
        if kind=='iron':
            v=N('ShaderNodeTexVoronoi'); v.feature='SMOOTH_F1'; v.inputs['Scale'].default_value=48; L(co,v.inputs['Vector'])
            L(bump(noise(150),.25,.002,bump(v.outputs[0],.35,.006)),p.inputs['Normal'])
        if kind in('mail','rivet'):
            c2=ramp(noise(14),[(.3,(.05,.048,.047)),(.7,(.24,.225,.21))]); L(c2,p.inputs['Base Color'])
    elif kind in('leather','lace','strap'):
        k={'leather':(.026,.0135,.0085),'lace':(.085,.036,.018),'strap':(.014,.009,.007)}[kind]
        c=ramp(noise(11,8,.65),[(.3,tuple(x*.4 for x in k)),(.55,k),(.8,tuple(x*2.1 for x in k))])
        w=N('ShaderNodeRGB'); w.outputs[0].default_value=(k[0]*5,k[1]*4.6,k[2]*4.2,1)
        L(mix(ramp(pt,[(.51,g(0)),(.57,g(.75))]),c,w.outputs[0]),p.inputs['Base Color'])
        L(ramp(noise(25),[(.3,g(.36)),(.7,g(.62))]),p.inputs['Roughness'])
        v=N('ShaderNodeTexVoronoi'); v.inputs['Scale'].default_value=230; L(co,v.inputs['Vector'])
        L(bump(noise(28,8,.7),.35,.006,bump(v.outputs[0],.3,.0012)),p.inputs['Normal'])
    else: # linen, thread
        k=(.042,.036,.030) if kind=='linen' else (.20,.16,.11)
        L(ramp(noise(9,8,.7),[(.3,tuple(x*.35 for x in k)),(.6,k),(.8,tuple(x*1.5 for x in k))]),p.inputs['Base Color'])
        p.inputs['Roughness'].default_value=.92; p.inputs['Specular IOR Level'].default_value=.15; p.inputs['Sheen Weight'].default_value=.25
        w=N('ShaderNodeTexWave'); w.inputs['Scale'].default_value=160; w.bands_direction='Z'; L(co,w.inputs['Vector'])
        L(bump(noise(60),.3,.004,bump(w.outputs[0],.35,.0008)),p.inputs['Normal'])
    return m
M={}
def mt(k):
    if k not in M: M[k]=mat(k)
    return M[k]
def fast(name,v,f,m):
    me=bpy.data.meshes.new(name); f=np.asarray(f,np.int32); me.vertices.add(len(v)); me.vertices.foreach_set('co',np.asarray(v,np.float32).ravel())
    k=f.shape[1]; me.loops.add(f.size); me.loops.foreach_set('vertex_index',f.ravel()); me.polygons.add(len(f))
    me.polygons.foreach_set('loop_start',np.arange(0,f.size,k,dtype=np.int32)); me.update(calc_edges=True); me.validate(); me.shade_smooth(); me.materials.append(mt(m))
    o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o); return o
def many(name,pv,pf,O,X,Y,Z,m,s=1.):
    """Teil (pv,pf) an viele Stellen setzen; X,Y,Z = Achsen je Stelle."""
    k=len(O); s=np.broadcast_to(np.asarray(s,float),(k,))
    P=O[:,None]+s[:,None,None]*(pv[None,:,0,None]*X[:,None]+pv[None,:,1,None]*Y[:,None]+pv[None,:,2,None]*Z[:,None])
    return fast(name,P.reshape(-1,3),(pf[None]+np.arange(k)[:,None,None]*len(pv)).reshape(-1,pf.shape[1]),m)
def torus(R,r,a=14,b=6,flat=1.):
    A,Bb=np.meshgrid(np.arange(a),np.arange(b),indexing='ij'); x=A*2*np.pi/a; y=Bb*2*np.pi/b
    v=np.stack([(R+r*np.cos(y))*np.cos(x),(R+r*np.cos(y))*np.sin(x),r*flat*np.sin(y)],-1).reshape(-1,3)
    I=lambda p,q:(p%a)*b+(q%b); return v,np.stack([I(A,Bb),I(A+1,Bb),I(A+1,Bb+1),I(A,Bb+1)],-1).reshape(-1,4)
def gridf(a,b,wrap=False):
    A,Bb=np.meshgrid(np.arange(a if wrap else a-1),np.arange(b-1),indexing='ij'); I=lambda p,q:(p%a)*b+q
    return np.stack([I(A,Bb),I(A,Bb+1),I(A+1,Bb+1),I(A+1,Bb)],-1).reshape(-1,4)
def ball(rx,ry,rz,a=10,b=6):
    A,Bb=np.meshgrid(np.linspace(0,2*np.pi,a,endpoint=False),np.linspace(0,np.pi/2,b),indexing='ij')
    return np.stack([rx*np.cos(A)*np.sin(Bb),ry*np.sin(A)*np.sin(Bb),rz*np.cos(Bb)],-1).reshape(-1,3),gridf(a,b,True)[:,::-1]
# ---------- Flächen ----------
class Reg:
    """Fläche P(u,v): u 0..1 rundum (a0..a1 Grad, 0 = vorn), v 0..1 oben nach unten."""
    def __init__(s,f,Lu,Lv,closed): s.f,s.Lu,s.Lv,s.closed=f,Lu,Lv,closed
    def frame(s,u,v,e=2e-3):
        u,v=np.asarray(u,float),np.asarray(v,float); P=s.f(u,v)
        X=unit(s.f(u+e,v)-s.f(u-e,v)); Y=unit(s.f(u,np.clip(v+e,0,1.2))-s.f(u,v-e)); Z=unit(np.cross(Y,X)); Y=np.cross(X,Z)
        return P,X,Y,Z   # X rundum, Y nach unten, Z nach außen
def chest():
    ex=np.array(['arm' in k or 'aermel' in k or 'hand' in k or 'clav' in k for k in KN]); keep=~ex[F].any(1)
    bv=BVHTree.FromPolygons([tuple(x) for x in B(V)],[tuple(int(q) for q in x) for x in F[keep]])
    nt,nh=72,48; H=np.linspace(1.46,.80,nh); T=np.linspace(-np.pi,np.pi,nt,endpoint=False); R=np.full((nt,nh),np.nan); cx=.015
    for a,t in enumerate(T):
        d=Vector((math.sin(t),-math.cos(t),0))
        for b_,h in enumerate(H):
            c=Vector((cx,0,h)); q=bv.ray_cast(c+d*.6,-d,.58)
            if q[0]: R[a,b_]=(q[0]-c).dot(d)
    back=np.abs(T)>2.0; R[back]=np.minimum(np.nan_to_num(R[back],nan=.17),.175)
    R=np.where(np.isnan(R),np.nanmedian(R),R); R=np.minimum(R,.262)
    W=np.concatenate([R]*3,0); W=nd.maximum_filter(W,(5,5)); W=nd.gaussian_filter(W,(3.2,3.5),mode='nearest'); R=W[nt:2*nt]
    cap_=lambda h:np.interp(h,[.80,.90,1.05,1.12,1.30,1.40,1.46],[.232,.218,.186,.188,.212,.205,.19])
    def f(u,v):
        t=(np.asarray(u)-.5)*2*np.pi
        top=1.40+.07*np.sin(np.abs(t)/1.6*np.pi/2).clip(0,1)**2*np.where(np.abs(t)<2.2,1,1); h=top+(.90-top)*v
        x=((t+np.pi)/(2*np.pi)*nt); y=(1.46-h)/.66*(nh-1); r=nd.map_coordinates(R,[x,y.clip(0,nh-1)],order=1,mode='grid-wrap')
        w=cap_(h); dep=np.interp(h,[.80,.90,1.05,1.12,1.30,1.40,1.46],[.205,.195,.176,.182,.205,.19,.17]); el=1/np.sqrt((np.sin(t)/w)**2+(np.cos(t)/dep)**2); r=np.minimum(np.maximum(r,el*.93),el*1.02)+.004
        return np.stack([cx+np.sin(t)*r,-np.cos(t)*r,h],-1)
    return Reg(f,1.32,.55,True)
def limb(a,b,r0,r1,front,a0,a1,dome=0.,sq=1.,ground=False,bul=0.):
    """Kegel von a nach b (y-oben), front = Richtung für Winkel 0. dome = Anteil Kuppel am Anfang."""
    a,b=B(a),B(b); ax=unit(b-a); fr=B(front); fr=unit(fr-ax*(fr@ax)); sd=np.cross(fr,ax); Ln=np.linalg.norm(b-a)
    def f(u,v):
        u,v=np.asarray(u,float),np.asarray(v,float); t=np.radians(a0+(a1-a0)*u); r=r0+(r1-r0)*v+bul*np.sin(np.pi*v.clip(0,1))
        if dome: r=r*np.sqrt(1-((dome-v)/dome).clip(0,.9985)**2)
        P=a+ax*(Ln*v)[...,None]+fr*(np.cos(t)*r*sq)[...,None]+sd*(np.sin(t)*r)[...,None]
        if ground: P[...,2]=np.maximum(P[...,2],.004)
        return P
    return Reg(f,abs(math.radians(a1-a0))*(r0+r1)/2,Ln*(1.15 if dome else 1),abs(a1-a0)>=359)
# ---------- Muster ----------
def shell(R,m,off,th,v0=0,v1=1,flare=0.,keel=0.,nu=None,wob=0.):
    nu=nu or max(24,int(R.Lu/.007)); nv=max(10,int(R.Lv*(v1-v0)/.007)); e=.0035
    if R.closed: us=np.arange(nu)/nu; hu=np.ones(nu)
    else: us=np.r_[0,0,e/R.Lu,np.linspace(e*2/R.Lu,1-e*2/R.Lu,nu),1-e/R.Lu,1,1]; hu=np.r_[0,.6,.92,np.ones(nu),.92,.6,0]
    ev=e/R.Lv; vs=np.r_[v0,v0,v0+ev,np.linspace(v0+2*ev,v1-2*ev,nv),v1-ev,v1,v1]; hv=np.r_[0,.6,.92,np.ones(nv),.92,.6,0]
    U,W=np.meshgrid(us,vs,indexing='ij'); P,X,Y,Z=R.frame(U,W)
    h=off+th*np.minimum.outer(hu,hv)+flare*((W-v0)/(v1-v0))**2
    if keel: h=h+keel*np.exp(-((U-.5)/.045)**2)*np.sin(np.pi*((W-v0)/(v1-v0)).clip(0,1))**.6+keel*.7*np.exp(-((np.abs(U-.5)-.1)/.07)**2)*np.exp(-(((W-v0)/(v1-v0)-.38)/.3)**2)
    if wob: h=h+wob*(nd.gaussian_filter(rng.random(h.shape),(4,3),mode='wrap')-.5)*8
    Q=P+Z*h[...,None]; return fast('shell',Q.reshape(-1,3),gridf(len(us),len(vs),R.closed)[:,::-1],m)
def dots(R,u,v,off,part,m,rot=0.,s=1.):
    P,X,Y,Z=R.frame(u,v); c,q=np.cos(rot),np.sin(rot); return many('dots',*part,P+Z*np.reshape(off,(-1,1)),X*c+Y*q,-X*q+Y*c,Z,m,s)
RIV=ball(.0052,.0052,.0036); ST=ball(.0062,.0013,.0016,8,5); LAC=ball(.0021,.0085,.0028,8,5)
def around(R,step,ins=.012):
    k=max(3,int(R.Lu/step)); return (np.arange(k)+.5)/k if R.closed else np.linspace(ins/R.Lu,1-ins/R.Lu,k)
def stitch(R,v,off,m='thread',step=.0155): u=around(R,step); dots(R,u,np.full(len(u),v),off,ST,m)
def vst(R,u,off,v0=0,v1=1,m='thread'): v=np.arange(v0+.01/R.Lv,v1-.006/R.Lv,.0155/R.Lv); dots(R,np.full(len(v),u),v,off,ST,m,np.pi/2)
def lining(R,off=.0,q=.034):
    nt=max(6,int(R.Lu/q)); nu=nt*9; nv=max(20,int(R.Lv/.008)); us=np.arange(nu)/nu if R.closed else np.linspace(0,1,nu); vs=np.r_[0,np.linspace(0,1,nv),1]
    U,W=np.meshgrid(us,vs,indexing='ij'); P,X,Y,Z=R.frame(U,W); hv=np.r_[0,np.minimum(1,np.minimum(np.linspace(0,1,nv),np.linspace(1,0,nv))*R.Lv/.012+.35),0]
    h=off+(.002+.0125*np.abs(np.sin(np.pi*U*nt))**.55)*hv+.0025*np.sin(W*R.Lv*70+np.floor(U*nt)*2.1)*hv
    fast('lin',(P+Z*h[...,None]).reshape(-1,3),gridf(nu,len(vs),R.closed)[:,::-1],'linen')
    k=np.arange(0 if R.closed else 1,nt)/nt; v=np.arange(.014/R.Lv,1-.01/R.Lv,.0125/R.Lv); U,W=np.meshgrid(k,v); s=ball(.0012,.0042,.0014,6,4); dots(R,U.ravel(),W.ravel(),off+.0026,s,'thread')
def rim(R,v,off,r=.0055,m='strap'):
    nu=max(40,int(R.Lu/.008)); u=np.linspace(0,1,nu,endpoint=not R.closed); P,X,Y,Z=R.frame(u,np.full(nu,v)); a=np.linspace(0,2*np.pi,8,endpoint=False)
    Q=P[:,None]+Z[:,None]*(off+r*np.cos(a))[None,:,None]+Y[:,None]*(r*1.6*np.sin(a))[None,:,None]; I=np.concatenate([Q,Q[:,:1]],1); fast('rim',I.reshape(-1,3),gridf(nu,9,R.closed)[:,::-1],m)
def mail(R,off=.004,Rr=.0088):
    px,py=1.62*Rr,.98*Rr; k=int(R.Lu/px); rows=int(R.Lv/py); u=((np.arange(k)[None]+.5*(np.arange(rows)[:,None]%2)+.25)/k).ravel(); v=np.repeat((np.arange(rows)+.5)/rows,k)
    if not R.closed: g=(u>.0)&(u<1); u,v=u[g],v[g]
    row=np.round(v*rows-.5).astype(int); P,X,Y,Z=R.frame(u,v); t=np.radians(np.where(row%2,30,-30)+rng.normal(0,5,len(u)))[:,None]
    Yt=Y*np.cos(t)+Z*np.sin(t); Zt=np.cross(X,Yt); many('mail',*torus(Rr,.0021,13,6,.75),P+Z*(off+.0035),X,Yt,Zt,'mail'); shell(R,'strap',off-.004,.001)
def lamellar(R,off=.004,w=.030,hh=.066):
    a,b=9,13; x=np.linspace(-1,1,a); y=np.linspace(0,1,b); Xx,Yy=np.meshgrid(x,y,indexing='ij'); wd=np.minimum(1,np.sqrt(np.clip(1-((.16-Yy)/.16).clip(0,1)**2,0.03,1))*.99); wd=np.minimum(wd,np.sqrt(np.clip(1-((Yy-.9)/.1).clip(0,1)**2,.35,1)))
    ed=np.minimum((1-np.abs(Xx))/.22,np.minimum(Yy,1-Yy)/.07).clip(0,1); pv=np.stack([Xx*w*.56*wd,(Yy-.0)*hh,.0032*np.sqrt(ed)+.0035*(1-Xx**2)],-1).reshape(-1,3); pf=gridf(a,b)[:,::-1]
    rh=hh*.70; rows=max(2,round((R.Lv-hh*.25)/rh)); k=max(3,round(R.Lu/(w*.92)))
    for r in range(rows-1,-1,-1):
        u=(np.arange(k)+.5+(0 if R.closed else 0))/k; v=np.full(k,(r+.02)/rows*.97); P,X,Y,Z=R.frame(u,v); s=(R.Lv/rows/rh)
        t=np.radians(7); q=np.radians(5.5); Xt=X*np.cos(q)+Z*np.sin(q); Yt=Y*np.cos(t)+Z*np.sin(t); Zt=unit(np.cross(Yt,Xt)); O=P+Z*(off+.0015)
        jit=1+rng.normal(0,.015,k); many('lam',pv*[1,s,1],pf,O,Xt,Yt,Zt,'iron',jit)
        for dx,dy in((-.28,.80),(.28,.80),(-.28,.52),(.28,.52)): many('lac',*LAC,O+Xt*(dx*w)+Yt*(dy*hh*s)+Zt*.0065,Xt,Yt,Zt,'lace',.85)
        if r==0: many('lac',*ball(.0085,.0021,.0026,8,5),O+Xt*(.5*w)+Yt*(.2*hh)+Zt*.005,Xt,Yt,Zt,'lace')
    rim(R,.008,off+.006,.0065,'leather'); shell(R,'strap',off-.004,.001,0,.97)
def lames(R,m,cuts,off,th,flare=.006,over=.02):
    for j in range(len(cuts)-2,-1,-1):
        a=cuts[j]-(over/R.Lv if j else 0); shell(R,m,off+.0035*(len(cuts)-2-j)*.6+(0 if j else .003),th,a,cuts[j+1],flare)
def leather(R,cuts,off=.004,z=0):
    lames(R,'leather',cuts,off,.0055,.008)
    for j in range(len(cuts)-1):
        o=off+.0035*(len(cuts)-2-j)*.6+(0 if j else .003); stitch(R,cuts[j+1]-.012/R.Lv,o+.0055+.0068); 
        if j==0: stitch(R,cuts[0]+.012/R.Lv,o+.0058)
        if not R.closed:
            for u in(.011/R.Lu,1-.011/R.Lu): vst(R,u,o+.0055+.003,cuts[j]+(0.02/R.Lv),cuts[j+1])
def plate(R,cuts,off=.004,keel=0.):
    for j in range(len(cuts)-2,-1,-1):
        a=cuts[j]-(.018/R.Lv if j else 0); o=off+.002*(len(cuts)-2-j)+(0 if j else .002); shell(R,'iron',o,.003,a,cuts[j+1],.007,keel if j==0 else 0)
        u=around(R,.055); dots(R,u,np.full(len(u),cuts[j+1]-.010/R.Lv),o+.0095,RIV,'rivet')
    rim(R,.006,off+.007,.0055,'iron')
def sub(R,v0): return Reg(lambda u,v:R.f(u,v0+(1-v0)*np.asarray(v)),R.Lu,R.Lv*(1-v0),R.closed)
def strap(R,v,off,w=.022,buckle=None):
    shell(R,'strap',off,.004,v-w/2/R.Lv,v+w/2/R.Lv); 
    if buckle is not None:
        P,X,Y,Z=R.frame(np.array([buckle]),np.array([v])); many('bk',*torus(.0165 if R.Lu>1 else .0105,.0032 if R.Lu>1 else .0022,20,8),P+Z*(off+.008),X*.95,Y*1.05,Z,'rivet')
def tassets(R,m,k=22,L0=.17):
    """Hängende Streifen am Bund."""
    P,X,Y,Z=R.frame((np.arange(k)+.5)/k,np.full(k,.985)); wd=R.Lu/k*.56
    a,b=np.meshgrid(np.linspace(-1,1,7),np.linspace(0,1,14),indexing='ij')
    for lay in(1,0):
        for j in range(k):
            x,z=unit(X[j]*[1,1,0]),unit(Z[j]*[1,1,0]); L=L0*(1+.10*rng.normal()-(.10 if lay else 0)); sw=rng.normal(0,.05); cx=(.5*wd*1.7 if lay else 0)
            tip=np.where(b>.86,1-((b-.86)/.14)**2*.55,1); h=.0045*np.minimum(1,(1-np.abs(a))*4)-.012*lay+.004
            Q=P[j]+x*((a*wd*.92*tip+cx+sw*b*L)[...,None])+np.array([0,0,-1.])*((b*L-.012)[...,None])+z*((h+.028*b**1.3+.004*np.sin(b*5+j))[...,None])
            fast('ts',Q.reshape(-1,3),gridf(7,14)[:,::-1],m if not lay else 'strap')
            if not lay:
                for q in(.12,.80): many('r',*RIV,(P[j]+x*(sw*q*L)+np.array([0,0,-1.])*(q*L-.012)+z*(.0095+.028*q**1.3))[None],x[None],np.array([[0,0,-1.]]),z[None],'rivet')
# ---------- Teile ----------
SH=lambda s:limb((s*.158,1.545,-.02),(s*.318,1.285,-.030),.100,.112,(s*.80,.42,.45),-112,112,.34,1.0,bul=.004)
ARM=lambda:limb((-.337,1.215,-.035),(-.408,.955,.025),.059,.046,(-.75,0,.65),-180,180)
CALF=lambda s:limb((s*.150+(.02 if s>0 else 0),.40,-.005),(s*.165+(.02 if s>0 else 0),.085,-.012),.080,.060,(0,0,1),-180,180)
FOOT=lambda s:limb((s*.20+(.035 if s>0 else 0),.030,.262),(s*.155+(.02 if s>0 else 0),.050,-.085),.050,.056,(0,1,0),-180,180,.40,.80,True,.003)
def piece(zone,m):
    if zone=='chest':
        R=chest()
        if m!='lining': tassets(R,{'plate':'iron'}.get(m,'leather'))
        if m=='lining': lining(R)
        elif m=='leather': leather(R,[0,.56,.70,.84,1]); strap(R,.60,.020,.024,.53); shell(R,'leather',.0135,.003,.05,.54)
        elif m=='mail': lining(R,-.004); mail(R,.013); rim(R,.004,.016,.008,'leather'); strap(R,.60,.021,.026,.53)
        elif m=='lamellar': lamellar(R,.008); strap(R,.60,.026,.024,.53)
        elif m=='plate': plate(R,[0,.60,.72,.85,1],.020,.020)
    if zone=='shoulders':
        for s in(-1,1):
            R=SH(s)
            if m=='lining': lining(R)
            elif m=='leather': leather(R,[0.06,.50,.74,1])
            elif m=='mail': mail(R,.008)
            elif m=='lamellar': shell(R,'leather',.002,.004,.0,.35); lamellar(sub(R,.24),.008)
            elif m=='plate': plate(R,[.0,.46,.66,.84,1],.006)
    if zone=='bracer':
        R=ARM()
        if m=='lining': lining(R,0,.026)
        elif m=='leather': leather(R,[0,1]); [strap(R,v,.012,.014,.5) for v in(.2,.5,.8)]
        elif m=='mail': mail(R,.006,.0078); [strap(R,v,.012,.014,.5) for v in(.06,.94)]
        elif m=='lamellar': lamellar(R,.006,.026,.058); strap(R,.93,.013,.014,.5)
        elif m=='plate': plate(R,[0,.30,1],.006); strap(R,.75,.012,.014,.5)
    if zone=='boots':
        for s in(-1,1):
            C,O=CALF(s),FOOT(s)
            if m=='lining': lining(C,0,.026); lining(O,-.004,.026); continue
            shell(O,'leather',-.002,.004,.45,1.0,.004); stitch(O,.485,.0045); shell(O,'leather',-.003,.003,.0,.5)
            if m=='leather': leather(C,[0,1]); [strap(C,v,.012,.015,.5) for v in(.56,.72,.88)]
            elif m=='mail': mail(C,.006,.0078); strap(C,.9,.012,.015,.5)
            elif m=='lamellar': lamellar(C,.006,.026,.058); strap(C,.95,.013,.014,.5)
            elif m=='plate': plate(C,[0,.8,1],.006); [shell(O,'iron',.004+.002*q,.0025,a,b_,.004) for q,(a,b_) in enumerate([(0,.24),(.2,.38),(.34,.52)])]
