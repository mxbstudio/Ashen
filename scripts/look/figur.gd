## 42. Chat (Max: Skills gehen fließend ineinander über): Held mit Skelett und echten Animationen.
## Quelle: Quaternius „Universal Animation Library“ 1 und 2, Standard (CC0), Gliederpuppe. Nur benötigte Animationen
## behalten (tools/look/figur_kuerzen.py); bewegung.glb hat kein Mesh – ihre Spuren werden beim Laden aufs Skelett der
## Puppe umgehängt.
## Unten läuft immer Stehen/Gehen/Laufen (nach Tempo gemischt). Skills spielen darüber als „Schuss“ (OneShot): beim
## Laufen nur der Oberkörper, im Stand der ganze Körper. Jede Skill-Animation ist das Ausholen: sie wird so schnell
## abgespielt, dass ihr Treffmoment genau aufs Ende der Ausholzeit fällt. Der nächste Skill blendet aus der laufenden
## Bewegung heraus ein – so gehen die Skills fließend ineinander über.
class_name Figur
extends RefCounted

## Skill → [Animation, Treffmoment in s] (Treffmoment = schnellste Bewegung der rechten Hand, tests/impact.gd)
const SKILLS := {
	"sickle": ["Sword_Regular_A", 0.25], "sickle2": ["Sword_Regular_B", 0.27], "scythe": ["Sword_Attack", 0.38],
	"rift": ["Sword_Dash", 0.33], "bell": ["Sword_Regular_C", 0.65], "ashstorm": ["Sword_Regular_C", 0.65],
	"purge": ["Spell_Simple_Enter", 0.33], "scream": ["Spell_Simple_Enter", 0.33],
	"bow": ["Spell_Simple_Shoot", 0.2], "lance": ["Spell_Simple_Shoot", 0.2], "bind": ["Spell_Simple_Shoot", 0.2],
	"ember": ["OverhandThrow", 0.38], "seeds": ["OverhandThrow", 0.38], "hook": ["Melee_Hook", 0.25],
	"support": ["Spell_Simple_Enter", 0.33],
}
const UPPER := ["spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "upperarm_l", "lowerarm_l",
		"hand_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"]

var root: Node3D
var anim: AnimationPlayer
var skeleton: Skeleton3D
var tree: AnimationTree
var _act: AnimationNodeAnimation
var _sickle_b := false             # Sichel wechselt zwischen Hieb A und B
var sword: Node3D
var bow: Node3D
var _att := {}                     # Knochen → BoneAttachment3D
const BOW_SKILLS := ["bow", "lance", "bind"]   # mit dem Bogen; alles andere mit dem Schwert
const BACK_SWORD := Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(35.0)), Vector3(0.05, 1.2, -0.17))
const BACK_BOW := Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(-35.0)) * Basis(Vector3(0, 1, 0), PI), Vector3(0.0, 1.25, -0.12))
const HAND_BOW := Basis.IDENTITY   # Lage des Bogens in der Hand (Ruhepose, Modell-Achsen), Griff = Handknochen


static func make(parent: Node3D) -> Figur:
	var f := Figur.new()
	f.root = (load("res://assets/look/figur/puppe.glb") as PackedScene).instantiate()
	parent.add_child(f.root)
	f.anim = f.root.find_children("*", "AnimationPlayer", true, false)[0]
	f.skeleton = f.root.find_children("*", "Skeleton3D", true, false)[0]
	var lib := f.anim.get_animation_library("")
	var more := (load("res://assets/look/figur/bewegung.glb") as PackedScene).instantiate()
	var ap: AnimationPlayer = more.find_children("*", "AnimationPlayer", true, false)[0]
	for n in ap.get_animation_list():
		var a := ap.get_animation(n).duplicate() as Animation
		for i in a.get_track_count():   # „Armature/root/pelvis/…/hand_r“ → „Armature/Skeleton3D:hand_r“
			var path := str(a.track_get_path(i))
			a.track_set_path(i, NodePath("Armature/Skeleton3D:" + path.get_slice("/", path.get_slice_count("/") - 1)))
		lib.add_animation(n, a)
	more.free()
	f._build_tree()
	f._look()
	return f


## Dunkle Puppe mit Umrisslinie, einfache Klinge in der rechten Hand.
func _look() -> void:
	var ol := ShaderMaterial.new()
	ol.shader = preload("res://shaders/outline.gdshader")
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i).duplicate() as StandardMaterial3D
			mat.albedo_color = Color(0.25, 0.23, 0.21) if i == 0 else mat.albedo_color.darkened(0.5)
			mat.next_pass = ol
			mi.set_surface_override_material(i, mat)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.55, 0.58, 0.6)
	steel.metallic = 0.8
	steel.roughness = 0.35
	sword = Node3D.new()
	_box(sword, Vector3(0.05, 0.9, 0.012), Vector3(0, 0.55, 0.03), 0.0, steel)   # Klinge entlang der Finger
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.3, 0.2, 0.13)
	bow = Node3D.new()
	for i in 9:   # Bogen: Bogenstück aus 9 Teilen (1,3 m), Sehne gerade
		var ang := deg_to_rad(-48.0 + 12.0 * i)
		_box(bow, Vector3(0.035, 0.17, 0.035), Vector3(0, sin(ang) * 0.8, (cos(ang) - 1.0) * 0.8 + 0.18), -ang, wood)
	_box(bow, Vector3(0.006, 1.19, 0.006), Vector3(0, 0, 0.18 - 0.8 * (1.0 - cos(deg_to_rad(48.0)))), 0.0, wood)
	_hold("melee")


## Waffe wechseln (42. Chat, Max): Fernkampf = Bogen in die linke Hand, Schwert auf den Rücken – sonst umgekehrt.
func _hold(kind: String) -> void:
	var ranged := kind == "bow"
	_put(sword, "spine_03" if ranged else "hand_r", BACK_SWORD if ranged else Transform3D())
	_put(bow, "hand_l" if ranged else "spine_03", Transform3D(HAND_BOW, _rest("hand_l").origin) if ranged else BACK_BOW)


## Hängt n an den Knochen. t = Lage im Modell (Ruhepose, Blick +z) für den Rücken; leer = in Knochen-Koordinaten.
func _put(n: Node3D, bone: String, t: Transform3D) -> void:
	if n.get_parent():
		n.get_parent().remove_child(n)
	attach(bone, n)
	n.transform = _rest(bone).affine_inverse() * t if t != Transform3D() else Transform3D()


func _rest(bone: String) -> Transform3D:
	return skeleton.get_bone_global_rest(skeleton.find_bone(bone))


func _box(parent: Node3D, size: Vector3, pos: Vector3, rot_x: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.x = rot_x
	parent.add_child(mi)


func _build_tree() -> void:
	var bt := AnimationNodeBlendTree.new()
	var loco := AnimationNodeBlendSpace1D.new()
	for p in [["Idle_Lantern", 0.0], ["Walk", 1.6], ["Jog_Fwd", 4.0]]:
		var n := AnimationNodeAnimation.new()
		n.animation = p[0]
		loco.add_blend_point(n, p[1], -1, p[0])
	loco.max_space = 4.0
	bt.add_node("loco", loco)
	bt.add_node("loco_speed", AnimationNodeTimeScale.new())
	_act = AnimationNodeAnimation.new()
	_act.animation = "Sword_Regular_A"
	bt.add_node("act", _act)
	bt.add_node("act_speed", AnimationNodeTimeScale.new())
	var shot := AnimationNodeOneShot.new()
	shot.fadein_time = 0.08
	shot.fadeout_time = 0.2
	for b in UPPER:
		shot.set_filter_path(NodePath("Armature/Skeleton3D:" + b), true)
	bt.add_node("shot", shot)
	bt.connect_node("loco_speed", 0, "loco")
	bt.connect_node("act_speed", 0, "act")
	bt.connect_node("shot", 0, "loco_speed")
	bt.connect_node("shot", 1, "act_speed")
	bt.connect_node("output", 0, "shot")
	tree = AnimationTree.new()
	tree.tree_root = bt
	root.add_child(tree)
	tree.anim_player = tree.get_path_to(anim)
	tree.active = true


## Jedes Bild: speed = Tempo (m/s). Ab 4 m/s läuft die Laufanimation schneller statt die Füße rutschen zu lassen.
func update(speed: float) -> void:
	tree.set("parameters/loco/blend_position", minf(speed, 4.0))
	tree.set("parameters/loco_speed/scale", maxf(speed / 4.0, 1.0))
	tree.set("parameters/shot/filter_enabled", speed > 0.5)   # beim Laufen schlägt nur der Oberkörper


## Skill ausholen: die Animation läuft so schnell, dass ihr Treffmoment nach `time` Sekunden kommt.
func windup(id: String, time: float) -> void:
	if id == "sickle":
		_sickle_b = not _sickle_b
		if _sickle_b:
			id = "sickle2"
	_hold("bow" if id in BOW_SKILLS else "melee")
	var s: Array = SKILLS.get(id, SKILLS["support"])
	_act.animation = s[0]
	tree.set("parameters/act_speed/scale", clampf(s[1] / maxf(time, 0.05), 0.4, 3.0))
	tree.set("parameters/shot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## Etwas an einen Knochen hängen (Klinge, Laternenglas).
func attach(bone: String, node: Node3D) -> void:
	if not _att.has(bone):
		var att := BoneAttachment3D.new()
		att.bone_name = bone
		skeleton.add_child(att)
		_att[bone] = att
	_att[bone].add_child(node)
