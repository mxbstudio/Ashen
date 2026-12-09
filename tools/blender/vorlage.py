"""Blender-Vorlage für Umgebungs-Module (35. Chat): Spielkamera + Wabenraster + Maßfigur.
Die Zahlen stammen aus dem Spiel (docs/ASSET_PIPELINE.md): Kamera = scripts/camera_rig.gd, Wabe = Config.hex_radius.
Weltachsen: Godot (x, y, z) = Blender (x, -z, y).

    /tmp/bvenv/bin/python vorlage.py -- out          # schreibt out/vorlage.blend und out/vorlage.png
    /tmp/bvenv/bin/python vorlage.py -- out module   # dazu Bildvorlagen je Modul (transparent, Spielkamera, 1024 px)
Im Blender-Fenster: vorlage.blend öffnen, Kamera "SpielKamera" bleibt unverändert, Modul in die Mitte-Wabe bauen.
"""
import bpy, math, os, sys
from mathutils import Vector, Euler

HEX_R = 6.0          # Config.hex_radius
WALL_H = 3.0         # Wandhöhe der Module
WALL_T = 0.5
HERO_H = 1.8         # Maßfigur (Held)
PITCH, YAW, DIST, WIDTH = -35.264, 45.0, 40.0, 14.0    # camera_rig.gd / Config.camera_width (Querformat: Höhe)
RES = (1280, 720)


def g2b(v):
    """Godot-Vektor → Blender-Vektor."""
    return Vector((v.x, -v.z, v.y))


def box(name, size, loc, col):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o = bpy.context.object
    o.name = name
    o.scale = size
    m = bpy.data.materials.new(name)
    m.diffuse_color = col
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = col
    o.data.materials.append(m)
    return o


def hex_grid(rings=2):
    """Wabenkanten als Kurve; Mitte-Wabe (0, 0), Spalten 1,5 R auseinander, eine Seite parallel zur x-Achse."""
    H = HEX_R * math.sqrt(3.0)
    cu = bpy.data.curves.new("Raster", 'CURVE')
    cu.dimensions = '3D'
    cu.bevel_depth = 0.03
    for q in range(-rings * 2, rings * 2 + 1):
        for r in range(-rings * 2, rings * 2 + 1):
            if max(abs(q), abs(r), abs(q + r)) > rings:
                continue
            cx, cz = 1.5 * HEX_R * q, H * (r + q / 2.0)     # Godot x/z
            sp = cu.splines.new('POLY')
            sp.points.add(6)
            for i in range(7):
                a = math.tau * (i % 6) / 6.0
                p = g2b(Vector((cx + math.cos(a) * HEX_R, 0.02, cz + math.sin(a) * HEX_R)))
                sp.points[i].co = (p.x, p.y, p.z, 1)
    o = bpy.data.objects.new("Raster", cu)
    bpy.context.collection.objects.link(o)
    m = bpy.data.materials.new("RasterM")
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.9, 0.7, 0.2, 1)
    cu.materials.append(m)


def game_camera(target=Vector((0, 0, 0)), scale=WIDTH):
    rot = Euler((math.radians(PITCH), math.radians(YAW), 0), 'YXZ')    # Godot: rotation_degrees (pitch, yaw, 0)
    fwd = g2b(rot.to_matrix() @ Vector((0, 0, -1)))
    cd = bpy.data.cameras.new("SpielKamera")
    cd.type = 'ORTHO'
    cd.ortho_scale = scale
    cd.sensor_fit = 'VERTICAL'
    cd.clip_start, cd.clip_end = 1.0, 100.0
    ob = bpy.data.objects.new("SpielKamera", cd)
    bpy.context.collection.objects.link(ob)
    ob.location = target - fwd * DIST
    ob.rotation_euler = fwd.to_track_quat('-Z', 'Y').to_euler()
    bpy.context.scene.camera = ob


def setup(out, res):
    os.makedirs(out, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'      # wie die anderen Skripte (Workbench braucht eine Grafikkarte)
    sc.cycles.device = 'CPU'
    sc.cycles.samples = 16
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.world = bpy.data.worlds.new("W")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 2.0   # gleichmäßig hell, damit keine Seite schwarz wird
    sun = bpy.data.objects.new("Sonne", bpy.data.lights.new("Sonne", 'SUN'))
    sun.data.energy = 1.5
    sun.rotation_euler = (math.radians(50), 0, math.radians(30))
    bpy.context.collection.objects.link(sun)
    return sc


def wall(normal_deg, center):
    """Wandmodul an einer Kante mit Normalen-Richtung normal_deg (Godot-Winkel, x = 0°, z = 90°)."""
    w = box("Modul_Wand", (HEX_R, WALL_T, WALL_H), center + Vector((0, 0, WALL_H / 2.0)), (0.55, 0.5, 0.45, 1))
    w.rotation_euler.z = math.radians(90 - normal_deg)     # Blender-y = −Godot-z
    return w


def module_images(out):
    """Eine Bildvorlage je Modul: nur das Modul, transparenter Hintergrund, Spielkamera auf das Modul gerichtet.
    Der Ausschnitt (ortho_scale) steht im Dateinamen – für „Project from View“ dieselbe Kamera nehmen."""
    jobs = [("boden", 13.0, Vector((0, 0, 0)), lambda: hex_floor()),
            ("wand_150", 8.0, Vector((0, 0, WALL_H / 2.0)), lambda: wall(150, Vector((0, 0, 0)))),
            ("wand_210", 8.0, Vector((0, 0, WALL_H / 2.0)), lambda: wall(210, Vector((0, 0, 0)))),
            ("wand_270", 8.0, Vector((0, 0, WALL_H / 2.0)), lambda: wall(270, Vector((0, 0, 0))))]
    for name, scale, target, build in jobs:
        sc = setup(out, (1024, 1024))
        sc.render.film_transparent = True
        build()
        game_camera(target, scale)
        sc.render.filepath = os.path.join(out, "vorlage_%s_%gm.png" % (name, scale))
        bpy.ops.render.render(write_still=True)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "vorlage_%s.blend" % name))


def hex_floor():
    """Bodenmodul: eine Wabe, 0,2 m dick (Oberseite bei 0)."""
    bpy.ops.mesh.primitive_circle_add(vertices=6, radius=HEX_R, fill_type='NGON', location=(0, 0, 0))
    o = bpy.context.object
    o.name = "Modul_Boden"
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.extrude_region_move(TRANSFORM_OT_translate={"value": (0, 0, -0.2)})
    bpy.ops.object.mode_set(mode='OBJECT')
    m = bpy.data.materials.new("Boden")
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.5, 0.48, 0.45, 1)
    o.data.materials.append(m)
    return o


def main():
    out = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "out"
    sc = setup(out, RES)
    H = HEX_R * math.sqrt(3.0)
    box("Boden", (HEX_R * 6, HEX_R * 6, 0.1), (0, 0, -0.05), (0.2, 0.2, 0.22, 1))
    hex_grid()
    # Wandmodul auf der Nordost-Kante der Mitte-Wabe (Kantenmitte bei 30° + 60°·k; Wand 6 m lang, 3 m hoch)
    mid = Vector((math.cos(math.radians(-30)) * H / 2.0, 0, math.sin(math.radians(-30)) * H / 2.0))   # Godot x/z
    wall(-30, g2b(mid))
    box("Mass_Figur_1.8m", (0.5, 0.35, HERO_H), (1.0, 1.0, HERO_H / 2.0), (0.8, 0.3, 0.25, 1))
    game_camera()
    sc.render.filepath = os.path.join(out, "vorlage.png")
    bpy.ops.render.render(write_still=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "vorlage.blend"))
    if sys.argv[-1] == "module":
        module_images(out)


main()
