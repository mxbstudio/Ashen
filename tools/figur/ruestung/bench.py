from ar import *
sh=sys.argv[1]
WP={'chest':[(0,.20),(.12,.215),(.25,.19),(.42,.235),(.72,.205),(1,.235)],'shoulders':[(0,.16),(.35,.215),(.7,.235),(1,.225)],'bracer':[(0,.185),(.5,.165),(1,.135)],'boots':[(0,.175),(.55,.135),(.75,.15),(1,.20)]}[sh]
HH={'chest':.56,'shoulders':.36,'bracer':.46,'boots':.52}[sh]
NZ=nd.gaussian_filter(rng.random((100,100)),3.2); NZ=(NZ-NZ.mean())/NZ.std()
def flat(q=0,ridge=0,rough=0):
    xs,ys=zip(*WP); fine=np.linspace(0,1,60); wv=nd.gaussian_filter1d(np.interp(fine,xs,ys),3,mode='nearest')
    def f(u,v):
        u,v=np.asarray(u,float),np.asarray(v,float); a=(u-.5)*2; w=np.interp(v,fine,wv); dip=.085*np.exp(-(a/.42)**4)*(1-v)**2 if sh=='chest' else -.03*(1-a*a)*(1-v) if sh=='shoulders' else 0*a
        x=a*w*(1-.10*q); y=HH/2-HH*v-dip; hump=q*.115*np.sqrt(np.clip(1-a*a*.96,0,1))*(.55+.45*np.sin(np.pi*np.clip(v*.9+.05,0,1)))+ridge*.022*np.exp(-(a/.13)**2)+rough*.008*nd.map_coordinates(NZ,[(x+.5)*90,(y+.5)*90],order=1,mode='nearest')
        return np.stack([x,y,hump+.01],-1)
    return Reg(f,.42,HH,False)
def setup():
    M.clear(); s=scene(560,640,28)
    c=bpy.data.cameras.new('c'); c.type='ORTHO'; c.ortho_scale=.66; o=bpy.data.objects.new('c',c); bpy.context.collection.objects.link(o); o.location=(0,0,3); s.camera=o
    area((-1.0,1.1,1.5),(0,0,0),.6,80,(1,.87,.72)); area((1.5,-.5,.5),(0,0,0),.6,48,(1,.36,.1)); area((.2,1.6,.45),(0,0,0),.5,20,(.5,.65,1))
def out(n): shoot(OUT+f'/b_{sh}_{n}.png')
setup(); shell(flat(0,0,.6),'linen',0,.006); out('cloth0')
setup(); lining(flat(0),0,.042); out('cloth1')
for k,(q,r_) in enumerate([(0,0),(.45,0),(1,0)]): setup(); R=flat(q,r_,.8*(1-q)); shell(R,'leather',0,.009); [stitch(R,v,.0095) for v in((.03,.97) if k==2 else ())]; [vst(R,u,.0095) for u in((.035,.965) if k==2 else ())]; out(f'leather{k}')
for k,(q,r_) in enumerate([(0,0),(.3,.1),(.6,.4),(.85,.75),(1,1)]): setup(); R=flat(q,r_,1.6*(1-q)+.15); shell(R,'iron',0,.005); out(f'plate{k}')
setup(); mail(flat(.9),.004); out('mail1')
setup(); lamellar(flat(.9),.004); out('lamellar1')
