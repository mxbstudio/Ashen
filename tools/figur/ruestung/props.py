from ar import *
def setup(w,h,sc,e=1.):
    M.clear(); s=scene(w,h,48); c=bpy.data.cameras.new('c'); c.type='ORTHO'; c.ortho_scale=sc; o=bpy.data.objects.new('c',c); bpy.context.collection.objects.link(o); o.location=(0,0,3); s.camera=o
    area((-1.0,1.1,1.5),(0,0,0),.6,34*e,(1,.87,.72)); area((1.5,-.5,.5),(0,0,0),.6,26*e,(1,.36,.1)); area((.2,1.6,.45),(0,0,0),.5,8*e,(.5,.65,1))
I=lambda:(np.array([[1.,0,0]]),np.array([[0,1.,0]]),np.array([[0,0,1.]]))
Z0=np.zeros((1,3))
def rot(t): t=np.radians(t); return np.array([[1.,0,0]]),np.array([[0,np.cos(t),np.sin(t)]]),np.array([[0,-np.sin(t),np.cos(t)]])
for n_,t in(('a',28),('b',-28)):
    setup(160,160,.0235); v,f=torus(.0088,.0021,48,14,.75); many('r',v,f,Z0,*rot(t),'mail'); many('rv',*ball(.0021,.0021,.0017,14,8),np.array([[.0088,0,.0012]]),*rot(t),'rivet'); shoot(OUT+f'/p_ring{n_}.png')
setup(160,160,.0235); v,f=torus(.0092,.0021,48,14,.75); a=np.degrees(np.arctan2(v[:,1],v[:,0])); ok=~((np.abs(a)<24)[f]).any(1); v=v.copy(); v[:,2]+=np.where(a>0,1,-1)*.0016*(1-np.abs(a)/180); many('r',v,f[ok],Z0,*rot(10),'mail'); shoot(OUT+'/p_ringo.png')
# Lamelle
setup(200,400,.082,2.4)
a,b=33,65; x=np.linspace(-1,1,a); y=np.linspace(0,1,b); Xx,Yy=np.meshgrid(x,y,indexing='ij'); wd=np.sqrt(np.clip(1-((Yy-.86)/.14).clip(0,1)**2,.12,1)); ed=np.minimum((1-np.abs(Xx))/.14,np.minimum(Yy,1-Yy)/.045).clip(0,1)
hol=np.zeros_like(Xx)
pv=np.stack([Xx*.0165*wd,(Yy-.5)*.074,.0028*np.sqrt(ed)+.004*(1-Xx**2)],-1).reshape(-1,3); many('l',pv,gridf(a,b),Z0,*I(),'iron')
for dx in(-.0075,.0075):
    for dy in(-.026,-.013,.013,.026): many('h',*ball(.0021,.0021,.0004,16,6),np.array([[dx,dy,.0066]]),*I(),'strap')
shoot(OUT+'/p_lam.png')
# Hammer
setup(500,500,.34,2.)
def boxm(c,h,m,bev=.006):
    bpy.ops.mesh.primitive_cube_add(size=1); o=bpy.context.object; o.scale=[2*q for q in h]; o.location=c; bpy.ops.object.transform_apply(location=False,scale=True); k=o.modifiers.new('b','BEVEL'); k.width=bev; k.segments=4; o.data.materials.append(mt(m)); o.data.shade_smooth(); return o
boxm((0,.09,.03),(.062,.027,.027),'iron',.007); boxm((-.066,.09,.03),(.012,.032,.032),'iron',.008); bpy.ops.mesh.primitive_cylinder_add(radius=.0125,depth=.27,location=(0,-.045,.03),rotation=(math.pi/2,0,0),vertices=40); bpy.context.object.data.materials.append(mt('leather')); bpy.context.object.data.shade_smooth()
shoot(OUT+'/p_hammer.png')
# Werkbank: Bohlen
setup(1000,1100,1.32,1.1); bpy.context.scene.render.film_transparent=False
m=bpy.data.materials.new('w'); t,p=nodes(m); N=t.nodes.new; L=t.links.new
co=N('ShaderNodeTexCoord').outputs['Object']; mp=N('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(26,2.2,6); L(co,mp.inputs[0]); q=N('ShaderNodeTexNoise'); q.inputs['Scale'].default_value=1.6; q.inputs['Detail'].default_value=12; q.inputs['Roughness'].default_value=.68; q.inputs['Distortion'].default_value=.6; L(mp.outputs[0],q.inputs['Vector'])
rp=N('ShaderNodeValToRGB'); e=rp.color_ramp.elements; e[0].position=.34; e[0].color=(.004,.003,.003,1); e[1].position=.72; e[1].color=(.062,.036,.022,1); L(q.outputs[0],rp.inputs[0]); L(rp.outputs[0],p.inputs['Base Color']); p.inputs['Roughness'].default_value=.62
bp=N('ShaderNodeBump'); bp.inputs['Strength'].default_value=.7; bp.inputs['Distance'].default_value=.01; L(q.outputs[0],bp.inputs['Height']); L(bp.outputs[0],p.inputs['Normal'])
xs=[-.62,-.42,-.19,.03,.24,.47,.70]
for k,xx in enumerate(xs[:-1]):
    w=xs[k+1]-xx; bpy.ops.mesh.primitive_cube_add(size=1); o=bpy.context.object; o.scale=(w-.006,1.6,.05); o.location=(xx+w/2,rng.uniform(-.1,.1),-.035+rng.uniform(-.004,.004)); bpy.ops.object.transform_apply(location=False,scale=True); z=o.modifiers.new('b','BEVEL'); z.width=.007; z.segments=3; o.data.materials.append(m)
    for yy in(-.48,.49): many('n',*ball(.007,.007,.004,14,6),np.array([[xx+w*.28,yy,-.008],[xx+w*.74,yy+.01,-.008]]),np.array([[1.,0,0]]*2),np.array([[0,1.,0]]*2),np.array([[0,0,1.]]*2),'rivet')
shoot(OUT+'/p_bench.png')
