import bpy, numpy as np, math, sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from load import *
import os
OUT=os.environ.get('OUT','.')   # Zielordner der Bilder
A=ROOT+'/assets/look/figur/'
def B(p): p=np.asarray(p,float); return np.stack([p[...,0],-p[...,2],p[...,1]],-1)
def mesh(name,v,f,mat=None,smooth=True,uv=None,corner=False):
    me=bpy.data.meshes.new(name); me.from_pydata([tuple(x) for x in v],[],[tuple(int(k) for k in x) for x in f]); me.update()
    if uv is not None:
        l=me.uv_layers.new(); idx=np.array([k for x in f for k in x]); l.data.foreach_set('uv',uv[idx].ravel())
    if smooth: me.shade_smooth()
    o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o)
    if mat: me.materials.append(mat)
    return o
def nodes(m):
    m.use_nodes=True; t=m.node_tree; return t,t.nodes['Principled BSDF']
def scene(w,h,spp):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s=bpy.context.scene; s.render.engine='CYCLES'; s.cycles.samples=spp; s.cycles.use_denoising=True; s.cycles.max_bounces=5
    s.render.resolution_x=w; s.render.resolution_y=h; s.render.film_transparent=True; s.view_settings.view_transform='AgX'; s.view_settings.look='AgX - Medium High Contrast'
    s.render.threads_mode='FIXED'; s.render.threads=4; s.cycles.seed=3
    wd=bpy.data.worlds.new('w'); s.world=wd; wd.use_nodes=True; wd.node_tree.nodes['Background'].inputs[0].default_value=(.35,.45,.6,1); wd.node_tree.nodes['Background'].inputs[1].default_value=.16
    return s
def area(loc,to,size,e,col):
    l=bpy.data.lights.new('a','AREA'); l.energy=e; l.size=size; l.color=col
    o=bpy.data.objects.new('a',l); bpy.context.collection.objects.link(o); o.location=loc; o.rotation_euler=(Vector(to)-Vector(loc)).to_track_quat('-Z','Y').to_euler(); return o
def lights(c=(0,0,1.1)):
    area((-1.9,-2.0,2.7),c,.9,130,(1,.86,.7))      # Hauptlicht warm-weiss, links oben
    area((1.7,1.5,2.0),c,.7,110,(1,.36,.1))       # Glut von hinten rechts
    area((-1.6,1.6,1.9),c,.7,40,(.5,.65,1))       # kalter Rand links
    area((.6,-2.2,.1),c,1.2,10,(1,.42,.15))
def hero():
    m=bpy.data.materials.new('h'); t,p=nodes(m)
    def tex(n,cs=True):
        q=t.nodes.new('ShaderNodeTexImage'); q.image=bpy.data.images.load(A+n); 
        if not cs: q.image.colorspace_settings.name='Non-Color'
        return q
    t.links.new(tex('waechter_farbe.png').outputs[0],p.inputs['Base Color'])
    nm=t.nodes.new('ShaderNodeNormalMap'); t.links.new(tex('waechter_normal.png',False).outputs[0],nm.inputs['Color']); t.links.new(nm.outputs[0],p.inputs['Normal'])
    sp=t.nodes.new('ShaderNodeSeparateColor'); t.links.new(tex('waechter_orm.png',False).outputs[0],sp.inputs[0]); t.links.new(sp.outputs[1],p.inputs['Roughness'])
    p.inputs['Specular IOR Level'].default_value=.3
    uv=UV.copy(); uv[:,1]=1-uv[:,1]
    return mesh('hero',B(V),F[:,::-1],m,uv=uv)
def cam(target,dist,yaw,pitch,lens):
    c=bpy.data.cameras.new('c'); c.lens=lens; o=bpy.data.objects.new('c',c); bpy.context.collection.objects.link(o)
    y,p=math.radians(yaw),math.radians(pitch)
    d=Vector((math.sin(y)*math.cos(p),-math.cos(y)*math.cos(p),math.sin(p))); o.location=Vector(target)+d*dist
    o.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler(); bpy.context.scene.camera=o; return o
def shoot(f):
    bpy.context.scene.render.filepath=f; bpy.ops.render.render(write_still=True)
