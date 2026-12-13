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
## 50. Chat (Max: Arbeiter sieht man am Gebäude arbeiten): Arbeits-Animationen (UAL 1+2, arbeit.glb und bewegung.glb).
## 52. Chat: Nachtwache mit Fackel (Idle_Torch), Gäste sitzen am Tisch (Sitting_Idle) und essen/trinken (Consume).
const WORK := ["TreeChopping", "Farm_Harvest", "Farm_PlantSeed", "Farm_Watering", "Chest_Open", "Fixing_Kneeling",
		"Interact", "PickUp_Table", "Push", "Idle_Torch", "Sitting_Idle"]
const SKIN := Color(0.62, 0.48, 0.38)
const UPPER := ["spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "upperarm_l", "lowerarm_l",
		"hand_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"]

var root: Node3D
var anim: AnimationPlayer
var skeleton: Skeleton3D
var tree: AnimationTree
var _act: AnimationNodeAnimation
var _sickle_b := false             # Sichel wechselt zwischen Hieb A und B
var _att := {}                     # Knochen → BoneAttachment3D
var skin_mat: StandardMaterial3D   # Haut der Bauern (Kopf, Unterarme), blinkt bei Treffern
var _work := ""                    # laufende Arbeits-Animation ("" = keine)
var _tools := {}                   # Werkzeug in der rechten Hand: Name → Knoten (beim ersten Mal gebaut)
var _tool := ""
var _lifted := {}                  # Fuß-Knochen → gerade angehoben (für foot_down)
var _sip_at := 0                   # sitzt am Tisch: ab und zu ein Bissen/Schluck (Consume, nur Oberkörper)
static var _bare: ArrayMesh        # nur Kopf und Unterarme der Puppe (einmal gebaut, für alle Bauern)


## outfit: "ranger" (Held) oder "Male_Peasant" / "Female_Peasant" (Bewohner).
static func make(parent: Node3D, outfit := "ranger") -> Figur:
	var f := Figur.new()
	f.root = (load("res://assets/look/figur/puppe.glb") as PackedScene).instantiate()
	parent.add_child(f.root)
	f.anim = f.root.find_children("*", "AnimationPlayer", true, false)[0]
	f.skeleton = f.root.find_children("*", "Skeleton3D", true, false)[0]
	var lib := f.anim.get_animation_library("")
	for file in ["bewegung", "arbeit"]:
		var more := (load("res://assets/look/figur/%s.glb" % file) as PackedScene).instantiate()
		var ap: AnimationPlayer = more.find_children("*", "AnimationPlayer", true, false)[0]
		for n in ap.get_animation_list():
			var a := ap.get_animation(n).duplicate() as Animation
			for i in a.get_track_count():   # „Armature/root/pelvis/…/hand_r“ → „Armature/Skeleton3D:hand_r“
				var path := str(a.track_get_path(i))
				a.track_set_path(i, NodePath("Armature/Skeleton3D:" + path.get_slice("/", path.get_slice_count("/") - 1)))
			if WORK.has(n):
				a.loop_mode = Animation.LOOP_LINEAR   # Arbeit wiederholt sich
			lib.add_animation(n, a)
		more.free()
	f._build_tree("Idle_Lantern" if outfit == "ranger" else "Idle")   # Held hält die Laterne
	if outfit == "ranger":
		f._look()
	else:
		f._peasant(outfit)
	return f


## Puppe im Waldläufer-Gewand (Quaternius „Modular Character Outfits – Fantasy“, Male_Ranger, CC0, gleiches Skelett;
## dunkle Grundfarbe) mit Umrisslinie, einfache Klinge in der rechten Hand.
func _look() -> void:
	var ol := ShaderMaterial.new()
	ol.shader = preload("res://shaders/outline.gdshader")
	_puppet().visible = false   # Puppe ist breiter als das Gewand und würde durchstechen
	var cloth := _dress("ranger.glb", "")
	cloth.next_pass = ol
	var shade := StandardMaterial3D.new()   # Gesicht im Kapuzenschatten
	shade.albedo_color = Color(0.05, 0.04, 0.04)
	var face := MeshInstance3D.new()
	face.mesh = SphereMesh.new()
	face.scale = Vector3(0.2, 0.24, 0.2)
	face.position = Vector3(0, 0.1, 0.02)
	face.material_override = shade
	attach("Head", face)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.55, 0.58, 0.6)
	steel.metallic = 0.8
	steel.roughness = 0.35
	var sword := Node3D.new()
	_box(sword, Vector3(0.05, 0.9, 0.012), Vector3(0, 0.55, 0.03), 0.0, steel)   # Klinge entlang der Finger
	attach("hand_r", sword)


## Bewohner: Bauernkleidung, dazu Kopf und Unterarme der Puppe in Hautfarbe (dem Gewand fehlen sie).
func _peasant(outfit: String) -> void:
	var p := _puppet()
	if _bare == null:
		_bare = _bare_mesh(p)
	p.mesh = _bare
	skin_mat = StandardMaterial3D.new()
	skin_mat.albedo_color = SKIN
	p.material_override = skin_mat
	_dress("bauern.glb", outfit)


func _puppet() -> MeshInstance3D:
	return root.find_children("*", "MeshInstance3D", true, false)[0]


## Kleidung aus `file` (nur Teile, deren Name mit `prefix` beginnt) aufs Skelett der Puppe hängen. Gibt ihr Material.
func _dress(file: String, prefix: String) -> StandardMaterial3D:
	var src := (load("res://assets/look/figur/" + file) as PackedScene).instantiate()
	var cloth: StandardMaterial3D
	for mi: MeshInstance3D in src.find_children(prefix + "*", "MeshInstance3D", true, false):
		if cloth == null:
			cloth = mi.mesh.surface_get_material(0).duplicate()
		mi.owner = null
		mi.reparent(skeleton, false)
		mi.skeleton = NodePath("..")
		mi.material_override = cloth
	src.free()
	return cloth


## Aus der Puppe nur die Dreiecke behalten, die vor allem an Hals, Kopf, Unterarm, Hand oder Fingern hängen.
static func _bare_mesh(p: MeshInstance3D) -> ArrayMesh:
	var a := p.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var keep := {}
	for i in p.skin.get_bind_count():
		var n := str(p.skin.get_bind_name(i))
		if n in ["neck_01", "Head"] or n.begins_with("lowerarm") or n.begins_with("hand") \
				or n.contains("_0") and not n.begins_with("spine"):
			keep[i] = true
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var out := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var ok := true
		for k in 3:
			var v := idx[t + k]
			var best := 0
			for j in per:
				if w[v * per + j] > w[v * per + best]:
					best = j
			if not keep.has(bones[v * per + best]):
				ok = false
				break
		if ok:
			out.append_array([idx[t], idx[t + 1], idx[t + 2]])
	a[Mesh.ARRAY_INDEX] = out
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, rot_x: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.x = rot_x
	parent.add_child(mi)


func _build_tree(idle: String) -> void:
	var bt := AnimationNodeBlendTree.new()
	var loco := AnimationNodeBlendSpace1D.new()
	for p in [[idle, 0.0], ["Walk", 1.6], ["Jog_Fwd", 4.0]]:
		var n := AnimationNodeAnimation.new()
		n.animation = p[0]
		loco.add_blend_point(n, p[1], -1, p[0])
	loco.max_space = 4.0
	bt.add_node("loco", loco)
	bt.add_node("loco_speed", AnimationNodeTimeScale.new())
	var work := AnimationNodeAnimation.new()
	work.animation = "TreeChopping"
	bt.add_node("work", work)
	bt.add_node("busy", AnimationNodeBlend2.new())   # 0 = Stehen/Gehen, 1 = Arbeit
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
	bt.connect_node("busy", 0, "loco_speed")
	bt.connect_node("busy", 1, "work")
	bt.connect_node("shot", 0, "busy")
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
	# am Tisch isst/trinkt nur der Oberkörper, die Beine bleiben sitzen
	(tree.tree_root as AnimationNodeBlendTree).get_node("shot").filter_enabled = _work == "Sitting_Idle"
	if _work == "Sitting_Idle" and speed < 0.3:
		if Time.get_ticks_msec() >= _sip_at:
			_sip_at = Time.get_ticks_msec() + randi_range(3000, 6000)
			_act.animation = "Consume"
			tree.set("parameters/act_speed/scale", 1.0)
			tree.set("parameters/shot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	var b: float = move_toward(tree.get("parameters/busy/blend_amount"), 1.0 if _work != "" and speed < 0.3 else 0.0, 0.08)
	tree.set("parameters/busy/blend_amount", b)
	for t in _tools:   # Werkzeug nur beim Arbeiten in der Hand
		_tools[t].visible = t == _tool and b > 0.5


## 54. Chat (Max: Schritt-Klang passte nicht zu den Schritten): true im Bild, in dem ein Fuß aufsetzt –
## sein Knöchel sinkt unter 0,17 m, nachdem er über 0,25 m war (Walk und Jog gemessen: Boden ~0,1, Schwung 0,35–0,5).
func foot_down() -> bool:
	var down := false
	for b in ["foot_l", "foot_r"]:
		var y := skeleton.get_bone_global_pose(skeleton.find_bone(b)).origin.y
		if y > 0.25:
			_lifted[b] = true
		elif y < 0.17 and _lifted.get(b, false):
			_lifted[b] = false
			down = true
	return down


## Arbeiten: Animation aus WORK (läuft im Stand in Schleife), dazu Werkzeug in der Hand ("axt", "hammer", "hacke").
## work("") = aufhören.
func work(name: String, tool := "") -> void:
	if name != _work:
		_work = name
		if name != "":
			(tree.tree_root as AnimationNodeBlendTree).get_node("work").animation = name
	_tool = tool
	if tool != "" and not _tools.has(tool):
		_tools[tool] = _make_tool(tool)


## Werkzeug (52. Chat: runde Stiele, geformte Köpfe statt Kisten): Stiel durch die Faust, Kopf oben.
## "fackel" (Nachtwache) leuchtet.
func _make_tool(tool: String) -> Node3D:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.36, 0.25, 0.16)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.34, 0.35, 0.37)
	iron.metallic = 0.7
	iron.roughness = 0.4
	var t := Node3D.new()
	var l := 0.45 if tool == "hammer" else (0.55 if tool == "fackel" else 0.7)
	var top := l - 0.17
	_part(t, _cyl(0.018, 0.022, l), Vector3(0, 0.06, l / 2.0 - 0.15), Vector3(PI / 2.0, 0, 0), wood)   # Stiel
	match tool:
		"axt":   # Keil, Schneide nach vorn, schmaler Rücken
			var w := PrismMesh.new()
			w.size = Vector3(0.03, 0.24, 0.2)
			_part(t, w, Vector3(0, 0.13, top), Vector3(0, 0, PI), iron)
		"hammer":
			_part(t, _cyl(0.04, 0.04, 0.15), Vector3(0, 0.06, top + 0.02), Vector3(0, 0, PI / 2.0), iron)
		"hacke":   # gebogene Spitzhacke: zwei Spitzen
			for sd in [-1.0, 1.0]:
				var pm := PrismMesh.new()
				pm.size = Vector3(0.06, 0.3, 0.06)
				_part(t, pm, Vector3(0, 0.06 + sd * 0.15, top - 0.03), Vector3(0.0 if sd > 0 else PI, 0, 0), iron)
		"fackel":
			var flame := StandardMaterial3D.new()
			flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			flame.albedo_color = Color(1.0, 0.62, 0.22)
			_part(t, _cyl(0.035, 0.03, 0.1), Vector3(0, 0.06, top + 0.1), Vector3(PI / 2.0, 0, 0), wood)
			var f := SphereMesh.new()
			f.radius = 0.06
			f.height = 0.16
			_part(t, f, Vector3(0, 0.06, top + 0.2), Vector3(PI / 2.0, 0, 0), flame)
			var lt := OmniLight3D.new()
			lt.light_color = Color(1.0, 0.65, 0.35)
			lt.omni_range = 5.0
			lt.light_energy = 1.4
			lt.position = Vector3(0, 0.06, top + 0.3)
			t.add_child(lt)
	attach("hand_l" if tool == "fackel" else "hand_r", t)   # die Fackel hält er links hoch (Idle_Torch)
	return t


static func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 8
	c.rings = 1
	return c


func _part(parent: Node3D, mesh: Mesh, pos: Vector3, rot: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)


## Skill ausholen: die Animation läuft so schnell, dass ihr Treffmoment nach `time` Sekunden kommt.
func windup(id: String, time: float) -> void:
	if id == "sickle":
		_sickle_b = not _sickle_b
		if _sickle_b:
			id = "sickle2"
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
