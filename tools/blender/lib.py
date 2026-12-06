"""Hilfsfunktionen: Low-Poly-Teile, Materialien mit Schmutz (Vertex-Farben), Szene, Rendern."""
import bpy, bmesh, math, random
from mathutils import Vector, Matrix, noise

R = random.Random(7)
import os
SUBDIV = not os.environ.get("SPIELMODELL")   # fürs Spiel: keine Unterteilung (weniger Dreiecke)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = 96
    sc.cycles.use_denoising = True
    try:
        sc.view_settings.view_transform = 'AgX'
        sc.view_settings.look = 'AgX - Punchy'
    except Exception:
        pass
    sc.view_settings.exposure = 0.0
    w = bpy.data.worlds.new("W")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.006, 0.007, 0.01, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 1.0


# ---------- Materialien ----------
_mats = {}


def mat(name, col, rough=0.8, metal=0.0, emit=None, estr=0.0, dirt=0.5):
    """Material: Grundfarbe × Vertex-Farbe (Schmutz/Asche). Exportiert sauber nach glTF."""
    key = name
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = estr
        b.inputs["Base Color"].default_value = (*col, 1)
    else:
        ca = nt.nodes.new("ShaderNodeVertexColor")
        ca.layer_name = "Col"
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = 'RGBA'
        mix.blend_type = 'MULTIPLY'
        mix.inputs[0].default_value = 1.0
        mix.inputs[6].default_value = (*col, 1)
        nt.links.new(ca.outputs[0], mix.inputs[7])
        nt.links.new(mix.outputs[2], b.inputs["Base Color"])
    m["dirt"] = dirt
    _mats[key] = m
    return m


def grime(ob, amount=0.5, scale=6.0, ash=(0.55, 0.53, 0.5), seed=0):
    """Vertex-Farben: Flecken, nach unten dunkler (Dreck), Kanten oben etwas Asche."""
    me = ob.data
    if "Col" not in me.color_attributes:
        me.color_attributes.new("Col", 'BYTE_COLOR', 'CORNER')
    ca = me.color_attributes["Col"]
    mw = ob.matrix_world
    off = Vector((seed * 13.1, seed * 7.7, seed * 3.3))
    for poly in me.polygons:
        for li in poly.loop_indices:
            v = me.vertices[me.loops[li].vertex_index]
            p = mw @ v.co
            n = noise.noise(p * scale + off)
            n2 = noise.noise(p * scale * 4 + off)
            k = 1.0 - amount * (0.5 + 0.6 * n + 0.35 * n2)
            k *= 1.0 - amount * 0.35 * max(0.0, 0.6 - p.z) / 0.6  # unten schmutziger
            k = max(0.08, min(1.0, k))
            c = [k, k * 0.97, k * 0.93]
            up = (mw.to_3x3() @ poly.normal).z
            if up > 0.6 and n2 > 0.25:  # Asche auf Oberseiten
                t = min(1, (n2 - 0.25) * 2) * amount
                c = [c[i] * (1 - t) + ash[i] * t for i in range(3)]
            ca.data[li].color = (*c, 1)


# ---------- Formen ----------
def _finish(ob, m, smooth=False, bevel=0.0, g=None, name=None):
    if name:
        ob.name = name
    if m:
        ob.data.materials.append(m)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.select_all(action='DESELECT')
    ob.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0:
        md = ob.modifiers.new("b", 'BEVEL')
        md.width = bevel
        md.segments = 1
        md.limit_method = 'ANGLE'
        bpy.ops.object.modifier_apply(modifier="b")
    if smooth:
        bpy.ops.object.shade_smooth()
    else:
        bpy.ops.object.shade_flat()
    if SUBDIV and m is not None and "dirt" in m and g is not False and len(ob.data.polygons) < 120 and name != "Boden":
        md = ob.modifiers.new("ss", 'SUBSURF')
        md.subdivision_type = 'SIMPLE'
        md.levels = 1
        md.render_levels = 1
        bpy.ops.object.modifier_apply(modifier="ss")
    if m is not None and "dirt" in m and g is not False:
        grime(ob, m["dirt"], seed=R.randint(0, 99))
    return ob


def box(sx, sy, sz, loc=(0, 0, 0), rot=(0, 0, 0), m=None, bevel=0.01, taper=None, name=None):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    ob = bpy.context.object
    ob.scale = (sx, sy, sz)
    if taper:  # oben schmaler/breiter: (fx, fy)
        for v in ob.data.vertices:
            if v.co.z > 0:
                v.co.x *= taper[0]
                v.co.y *= taper[1]
    return _finish(ob, m, bevel=bevel, name=name)


def cyl(r, h, loc=(0, 0, 0), rot=(0, 0, 0), m=None, n=8, r2=None, bevel=0.0, smooth=False, name=None):
    bpy.ops.mesh.primitive_cone_add(vertices=n, radius1=r, radius2=r if r2 is None else r2, depth=h,
                                    location=loc, rotation=rot)
    return _finish(bpy.context.object, m, smooth=smooth, bevel=bevel, name=name)


def ball(r, loc=(0, 0, 0), rot=(0, 0, 0), m=None, sub=1, scale=(1, 1, 1), jitter=0.0, smooth=False, name=None):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=loc, rotation=rot)
    ob = bpy.context.object
    ob.scale = scale
    if jitter:
        for v in ob.data.vertices:
            v.co += Vector((R.uniform(-1, 1), R.uniform(-1, 1), R.uniform(-1, 1))) * jitter
    return _finish(ob, m, smooth=smooth, name=name)


def half_ball(r, loc, rot=(0, 0, 0), m=None, scale=(1, 1, 1), seg=8, name=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=6, radius=r, location=loc, rotation=rot)
    ob = bpy.context.object
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -0.01], context='VERTS')
    bm.to_mesh(ob.data)
    bm.free()
    ob.scale = scale
    md = ob.modifiers.new("s", 'SOLIDIFY')
    md.thickness = 0.025
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier="s")
    return _finish(ob, m, name=name)


def cloth(top_w, bot_w, length, loc, arc_top=2.4, arc_bot=2.8, rows=7, cols=12, tatter=0.25, m=None,
          lean=0.15, depth=0.18, name=None, rot=(0, 0, 0), wave=0.04):
    """Umhang/Lumpen: Bogen hinter dem Körper, unten zerfetzt (unterschiedlich lange Streifen)."""
    me = bpy.data.meshes.new(name or "cloth")
    bm = bmesh.new()
    grid = []
    lens = [length * (1 - R.uniform(0, tatter)) for _ in range(cols + 1)]
    for i in range(rows + 1):
        t = i / rows
        row = []
        w = top_w + (bot_w - top_w) * t
        arc = arc_top + (arc_bot - arc_top) * t
        for j in range(cols + 1):
            s = j / cols
            a = -arc / 2 + arc * s
            L = lens[j]
            z = -L * t
            x = math.sin(a) * w / 2
            y = math.cos(a) * (w / 2) * depth * 4 + lean * t * L + R.uniform(-wave, wave) * t
            row.append(bm.verts.new((x, y, z)))
        grid.append(row)
    for i in range(rows):
        for j in range(cols):
            bm.faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))
    # Löcher reißen
    for f in list(bm.faces):
        if R.random() < tatter * 0.25 and f.calc_center_median().z < -length * 0.45:
            bm.faces.remove(f)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name or "cloth", me)
    bpy.context.collection.objects.link(ob)
    ob.location = loc
    ob.rotation_euler = rot
    md = ob.modifiers.new("s", 'SOLIDIFY')
    md.thickness = 0.02
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.select_all(action='DESELECT')
    ob.select_set(True)
    bpy.ops.object.modifier_apply(modifier="s")
    return _finish(ob, m, smooth=True, name=name)


def light_point(loc, col, power, radius=0.05, name="L"):
    ld = bpy.data.lights.new(name, 'POINT')
    ld.color = col
    ld.energy = power
    ld.shadow_soft_size = radius
    ob = bpy.data.objects.new(name, ld)
    bpy.context.collection.objects.link(ob)
    ob.location = loc
    return ob


def light_area(loc, target, col, power, size=2.0, name="A"):
    ld = bpy.data.lights.new(name, 'AREA')
    ld.color = col
    ld.energy = power
    ld.size = size
    ob = bpy.data.objects.new(name, ld)
    bpy.context.collection.objects.link(ob)
    ob.location = loc
    d = Vector(target) - Vector(loc)
    ob.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    return ob


# ---------- Gruppen / starre Teile ----------
def group(name, parts_by_node, root_loc=(0, 0, 0)):
    """Fasst Teile je Knoten zusammen (Kopf, Rumpf, ArmL …) und hängt sie an einen Wurzel-Empty."""
    root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root)
    for node, (pivot, objs) in parts_by_node.items():
        objs = [o for o in objs if o]
        bpy.ops.object.select_all(action='DESELECT')
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        if len(objs) > 1:
            bpy.ops.object.join()
        ob = bpy.context.view_layer.objects.active
        ob.name = node
        # Ursprung an den Drehpunkt (Schulter, Hüfte …)
        sc = bpy.context.scene
        sc.cursor.location = pivot
        bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
        ob.parent = root
    root.location = root_loc
    return root


# ---------- Bühne ----------
def stage(ground_col=(0.03, 0.028, 0.026), rocks=True):
    m = mat("Boden", ground_col, rough=0.95, dirt=0.7)
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=40, y_subdivisions=40, size=14)
    g = bpy.context.object
    for v in g.data.vertices:
        v.co.z = noise.noise(v.co * 0.6) * 0.06 + R.uniform(0, 0.015)
    _finish(g, m, name="Boden")
    if rocks:
        rm = mat("Stein", (0.09, 0.085, 0.08), rough=0.9, dirt=0.6)
        for _ in range(14):
            a = R.uniform(0, 6.28)
            d = R.uniform(1.4, 4.5)
            ball(R.uniform(0.05, 0.22), (math.cos(a) * d, math.sin(a) * d + 1.0, 0.02), m=rm, sub=1,
                 scale=(1, R.uniform(0.6, 1.2), R.uniform(0.4, 0.7)), jitter=0.03)
        # Knochenreste / Asche-Häufchen
        bm_ = mat("Knochen", (0.5, 0.46, 0.38), rough=0.7, dirt=0.6)
        for _ in range(6):
            a = R.uniform(0, 6.28)
            d = R.uniform(1.5, 3.8)
            cyl(0.02, R.uniform(0.2, 0.4), (math.cos(a) * d, math.sin(a) * d + 1, 0.03),
                rot=(math.pi / 2, 0, R.uniform(0, 6)), m=bm_, n=5)


def camera(target=(0, 0, 1.0), dist=5.5, elev=28, azim=-30, lens=55):
    cd = bpy.data.cameras.new("C")
    cd.lens = lens
    ob = bpy.data.objects.new("C", cd)
    bpy.context.collection.objects.link(ob)
    e = math.radians(elev)
    a = math.radians(azim)
    ob.location = (target[0] + math.sin(a) * math.cos(e) * dist, target[1] - math.cos(a) * math.cos(e) * dist,
                   target[2] + math.sin(e) * dist)
    d = Vector(target) - ob.location
    ob.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    bpy.context.scene.camera = ob
    return ob


def lights_mood(fire=(-2.0, -1.9, 0.7), fire_power=240, rim_power=2600):
    """Glut von vorn links (warm, tief), kaltes Mondlicht von hinten rechts, ganz wenig Fülllicht."""
    light_point(fire, (1.0, 0.42, 0.14), fire_power, radius=0.3, name="Glut")
    ld = bpy.data.lights.new("Kalt", 'SPOT')
    ld.color = (0.5, 0.65, 1.0); ld.energy = rim_power; ld.spot_size = math.radians(32); ld.spot_blend = 0.6
    ld.shadow_soft_size = 0.3
    ob = bpy.data.objects.new("Kalt", ld); bpy.context.collection.objects.link(ob)
    ob.location = (2.6, 3.4, 4.2)
    ob.rotation_euler = (Vector((0, 0, 1.0)) - ob.location).to_track_quat('-Z', 'Y').to_euler()
    light_area((1.5, -4, 3), (0, 0, 1), (0.45, 0.52, 0.7), 25, size=4, name="Fill")


def render(path, w=720, h=900):
    sc = bpy.context.scene
    sc.render.resolution_x = w
    sc.render.resolution_y = h
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def export(root, path):
    bpy.ops.object.select_all(action='DESELECT')
    root.select_set(True)
    for c in root.children_recursive:
        c.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format='GLB',
                              export_vertex_color='ACTIVE', export_lights=False)


def pose(root, stride=0.18, arm=0.15):
    for c in root.children:
        if c.name.startswith("BeinL"): c.rotation_euler.x = stride
        if c.name.startswith("BeinR"): c.rotation_euler.x = -stride
        if c.name.startswith("ArmL"): c.rotation_euler.x = -arm; c.rotation_euler.y = -0.08
        if c.name.startswith("ArmR"): c.rotation_euler.x = arm * 0.5; c.rotation_euler.y = 0.08


def spike(r, h, loc, rot, m):
    return cyl(r, h, loc, rot=rot, m=m, n=5, r2=0.0)
