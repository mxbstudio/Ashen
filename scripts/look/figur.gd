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

const WorldScript := preload("res://scripts/world.gd")

## Skill → [Animation, Treffmoment in s] (Treffmoment = schnellste Bewegung der rechten Hand, tests/impact.gd)
const SKILLS := {
	"sickle": ["Sword_Regular_A", 0.25], "sickle2": ["Sword_Regular_B", 0.27], "scythe": ["Staff_Spin", 0.4],
	"rift": ["Staff_Thrust", 0.32], "bell": ["Staff_Slam", 0.42], "ashstorm": ["Staff_Slam", 0.42],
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
var grip: SkeletonModifier3D        # Held: linke Hand greift den Stab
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


## Held „Wächter“ (17.12., Max' Figur aus dem Hauptmenü): Puppe + Kutte (Rock mit zerfetztem Saum, weite Ärmel),
## darauf Max' Vorder- und Rückansicht projiziert (assets/look/figur/moench_*.jpg, aus seinem Turnaround-Blatt).
## Die Projektion rechnet in der A-Haltung des Bilds (Arme ~65° gesenkt), damit Ärmel und Hände auf den Armen landen.
const MONK_PX := 511.0              # Bildpunkte je Meter im Bild (Figur 935 px = 1,83 m)
const MONK_FOOT := 982.0            # Bildzeile der Fußsohlen
const MONK_ARM := 1.13              # A-Haltung: Arme so weit gesenkt (rad)
static var _monk_meshes: Array = []

func _look() -> void:
	var p := _puppet()
	if _monk_meshes.is_empty():
		_monk_meshes = [_monk_project(_monk_body(p), p), _monk_project(_monk_robe(p), p)]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/moench.gdshader")
	m.set_shader_parameter("front", preload("res://assets/look/figur/moench_vorne.jpg"))
	m.set_shader_parameter("back", preload("res://assets/look/figur/moench_hinten.jpg"))
	p.mesh = _monk_meshes[0]   # ohne Umrisslinie (Max: kein dicker schwarzer Rahmen)
	p.material_override = m
	var robe := MeshInstance3D.new()
	robe.mesh = _monk_meshes[1]
	robe.skin = p.skin
	robe.material_override = m
	skeleton.add_child(robe)
	robe.skeleton = NodePath("..")
	_staff()


## Kampfstab (Max: Speer im Bild ist ein Stab): liegt in der rechten Hand, die linke greift per IK mit zu.
const STAFF := [-0.3, 1.5]     # Stab-Enden entlang der Hand-Achse (m), rechte Hand bei 0 (hinten)
const STAFF_GRIP := 0.42       # dort greift die linke Hand (vorn)
func _staff() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.2, 0.14, 0.09)
	wood.roughness = 0.85
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.16, 0.15, 0.14)
	iron.metallic = 0.7
	iron.roughness = 0.5
	var staff := Node3D.new()
	staff.position.z = 0.03
	for part in [[0.022, STAFF[0], STAFF[1], wood], [0.03, STAFF[0], STAFF[0] + 0.12, iron],
			[0.03, STAFF[1] - 0.16, STAFF[1], iron]]:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = part[0]
		cm.bottom_radius = part[0]
		cm.height = part[2] - part[1]
		cm.radial_segments = 8
		cm.rings = 1
		mi.mesh = cm
		mi.material_override = part[3]
		mi.position.y = (part[1] + part[2]) / 2.0
		staff.add_child(mi)
	attach("hand_r", staff)
	grip = Grip.new()
	skeleton.add_child(grip)
	var lib := anim.get_animation_library("")
	for n in STAFF_MOVES:
		lib.add_animation(n, _staff_move(STAFF_MOVES[n], lib.get_animation("Idle")))


## Eigene Stab-Bewegungen (UAL hat keine): Schlüsselposen je Knochen als Drehung um die Weltachsen (Grad, YXZ),
## bezogen auf die T-Pose und zusätzlich zur Drehung des Eltern-Knochens. Nicht genannte Knochen machen Idle.
## Name → [Länge s, [Zeit, {Knochen: Drehung}], ...]
const STAFF_MOVES := {
	"Staff_Thrust": [0.75, [0.0, {"spine_01": Vector3(0, -25, 0), "upperarm_r": Vector3(0, 20, 60), "lowerarm_r": Vector3(0, 100, -10), "hand_r": Vector3.ZERO}], [0.2, {"spine_01": Vector3(-5, -40, 0), "upperarm_r": Vector3(0, 10, 65), "lowerarm_r": Vector3(0, 100, -10), "hand_r": Vector3.ZERO}], [0.32, {"spine_01": Vector3(8, 30, 0), "upperarm_r": Vector3(0, 75, -15), "lowerarm_r": Vector3(0, 10, 0), "hand_r": Vector3.ZERO, "thigh_r": Vector3(40, 0, 0), "calf_r": Vector3(-35, 0, 0), "thigh_l": Vector3(-25, 0, 0)}],
		[0.55, {"spine_01": Vector3(8, 30, 0), "upperarm_r": Vector3(0, 75, -15), "lowerarm_r": Vector3(0, 10, 0), "hand_r": Vector3.ZERO, "thigh_r": Vector3(40, 0, 0), "calf_r": Vector3(-35, 0, 0), "thigh_l": Vector3(-25, 0, 0)}], [0.75, {"spine_01": Vector3(0, -25, 0), "upperarm_r": Vector3(0, 20, 60), "lowerarm_r": Vector3(0, 100, -10), "hand_r": Vector3.ZERO}]],
	"Staff_Spin": [0.95, [0.0, {"spine_01": Vector3(0, -25, 0), "upperarm_r": Vector3(0, 20, 60), "lowerarm_r": Vector3(0, 100, -10), "hand_r": Vector3.ZERO}], [0.15, {"spine_01": Vector3(10, -15, 0), "upperarm_r": Vector3(0, 40, 0), "lowerarm_r": Vector3(0, 20, 0), "hand_r": Vector3.ZERO, "thigh_r": Vector3(20, 0, 0), "calf_r": Vector3(-25, 0, 0), "thigh_l": Vector3(-20, 0, 0), "root": Vector3(0, -30, 0)}],
		[0.35, {"spine_01": Vector3(10, -15, 0), "upperarm_r": Vector3(0, 40, 0), "lowerarm_r": Vector3(0, 20, 0), "hand_r": Vector3.ZERO, "thigh_r": Vector3(20, 0, 0), "calf_r": Vector3(-25, 0, 0), "thigh_l": Vector3(-20, 0, 0), "root": Vector3(0, 90, 0)}], [0.55, {"spine_01": Vector3(10, -15, 0), "upperarm_r": Vector3(0, 40, 0), "lowerarm_r": Vector3(0, 20, 0), "hand_r": Vector3.ZERO, "thigh_r": Vector3(20, 0, 0), "calf_r": Vector3(-25, 0, 0), "thigh_l": Vector3(-20, 0, 0), "root": Vector3(0, 210, 0)}],
		[0.75, {"spine_01": Vector3(10, -15, 0), "upperarm_r": Vector3(0, 40, 0), "lowerarm_r": Vector3(0, 20, 0), "hand_r": Vector3.ZERO, "thigh_r": Vector3(20, 0, 0), "calf_r": Vector3(-25, 0, 0), "thigh_l": Vector3(-20, 0, 0), "root": Vector3(0, 330, 0)}], [0.95, {"spine_01": Vector3(0, -25, 0), "upperarm_r": Vector3(0, 20, 60), "lowerarm_r": Vector3(0, 100, -10), "hand_r": Vector3.ZERO}]],
	"Staff_Slam": [0.9, [0.0, {"spine_01": Vector3(0, -25, 0), "upperarm_r": Vector3(0, 20, 60), "lowerarm_r": Vector3(0, 100, -10), "hand_r": Vector3.ZERO}], [0.3, {"spine_01": Vector3(-12, 10, 0), "upperarm_r": Vector3(0, 60, -75), "lowerarm_r": Vector3(-60, 60, 0), "hand_r": Vector3.ZERO}], [0.42, {"spine_01": Vector3(25, 15, 0), "upperarm_r": Vector3(0, 80, 10), "lowerarm_r": Vector3(0, 10, 0), "hand_r": Vector3.ZERO, "thigh_r": Vector3(40, 0, 0), "calf_r": Vector3(-35, 0, 0), "thigh_l": Vector3(-25, 0, 0)}], [0.65, {"spine_01": Vector3(25, 15, 0), "upperarm_r": Vector3(0, 80, 10), "lowerarm_r": Vector3(0, 10, 0), "hand_r": Vector3.ZERO, "thigh_r": Vector3(40, 0, 0), "calf_r": Vector3(-35, 0, 0), "thigh_l": Vector3(-25, 0, 0)}],
		[0.9, {"spine_01": Vector3(0, -25, 0), "upperarm_r": Vector3(0, 20, 60), "lowerarm_r": Vector3(0, 100, -10), "hand_r": Vector3.ZERO}]],
}
func _staff_move(move: Array, base: Animation) -> Animation:
	var a := base.duplicate() as Animation
	a.loop_mode = Animation.LOOP_NONE
	a.length = move[0]
	var bones := {}
	for k in move.slice(1):
		for b in k[1]:
			bones[b] = true
	for b in bones:
		var path := NodePath("Armature/Skeleton3D:" + b)
		for i in range(a.get_track_count() - 1, -1, -1):
			if a.track_get_path(i) == path and a.track_get_type(i) == Animation.TYPE_ROTATION_3D:
				a.remove_track(i)
		var bi := skeleton.find_bone(b)
		var pi := skeleton.get_bone_parent(bi)
		var pg := skeleton.get_bone_global_rest(pi).basis if pi >= 0 else Basis()
		var rest := skeleton.get_bone_rest(bi).basis
		var t := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(t, path)
		for k in move.slice(1):
			var e: Vector3 = k[1].get(b, Vector3.ZERO)
			var g := Basis.from_euler(e * PI / 180.0)
			a.rotation_track_insert_key(t, k[0], (pg.inverse() * g * pg * rest).get_rotation_quaternion())
	return a


## Linke Hand an den Stab: einfache Zwei-Knochen-IK nach der Animation (Godots TwoBoneIK3D bewegte hier nichts).
## Ziel = Griffstelle im Raum der rechten Hand; der Ellbogen bleibt auf der Seite, auf die ihn die Animation beugt.
class Grip extends SkeletonModifier3D:
	var bones := []
	func _process_modification_with_delta(_d: float) -> void:
		var sk := get_skeleton()
		if bones.is_empty():
			bones = ["upperarm_l", "lowerarm_l", "hand_l", "hand_r"].map(sk.find_bone)
		var up: Transform3D = sk.get_bone_global_pose(bones[0])
		var lo: Transform3D = sk.get_bone_global_pose(bones[1])
		var ha: Transform3D = sk.get_bone_global_pose(bones[2])
		var t: Vector3 = sk.get_bone_global_pose(bones[3]) * Vector3(0, STAFF_GRIP, 0.03)
		var a := up.origin
		var l1 := a.distance_to(lo.origin)
		var l2 := lo.origin.distance_to(ha.origin)
		var to := t - a
		var d := clampf(to.length(), 0.05, (l1 + l2) * 0.999)
		var dir := to.normalized()
		var bend := (lo.origin - a) - dir * (lo.origin - a).dot(dir)
		if bend.length() < 0.01:
			bend = Vector3(0, -1, -0.5) - dir * Vector3(0, -1, -0.5).dot(dir)
		var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
		var elbow := a + dir * x + bend.normalized() * sqrt(maxf(l1 * l1 - x * x, 0.0))
		var q1 := Quaternion((lo.origin - a).normalized(), (elbow - a).normalized())
		var lo2 := Transform3D(Basis(q1) * lo.basis, elbow)
		var q2 := Quaternion((Basis(q1) * (ha.origin - lo.origin)).normalized(), (a + dir * d - elbow).normalized())
		sk.set_bone_global_pose(bones[0], Transform3D(Basis(q1) * up.basis, a))
		sk.set_bone_global_pose(bones[1], Transform3D(Basis(q2) * lo2.basis, elbow))
		sk.set_bone_global_pose(bones[2], Transform3D(Basis(q2 * q1) * ha.basis, a + dir * d))


## Knochen → Arm-Seite (+1 links, −1 rechts, 0 Rumpf): alles unterhalb von upperarm_l/_r.
func _arm_side(sk: Skeleton3D, bone: int) -> int:
	var b := bone
	while b >= 0:
		var n := sk.get_bone_name(b)
		if n == "upperarm_l":
			return 1
		if n == "upperarm_r":
			return -1
		b = sk.get_bone_parent(b)
	return 0


## Puppe mit dickerem Rumpf und weiten Ärmeln (entlang der Normalen aufgebläht, Kopf/Hände/Füße bleiben).
func _monk_body(p: MeshInstance3D) -> Array:
	var a := p.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / v.size()
	var grow := {"spine_01": 0.025, "spine_02": 0.028, "spine_03": 0.028, "clavicle_l": 0.02, "clavicle_r": 0.02,
			"upperarm_l": 0.015, "upperarm_r": 0.015, "lowerarm_l": 0.03, "lowerarm_r": 0.03, "neck_01": 0.025,
			"pelvis": 0.025}
	for i in v.size():
		var g := 0.0
		for j in per:
			g += w[i * per + j] * grow.get(str(p.skin.get_bind_name(bones[i * per + j])), 0.0)
		v[i] += nrm[i] * g
	a[Mesh.ARRAY_VERTEX] = v
	return a


## Rock der Kutte: Ring von der Hüfte bis über die Knöchel, Saum in Fetzen, hängt an Becken und Oberschenkeln.
func _monk_robe(p: MeshInstance3D) -> Array:
	var bind := {}
	for i in p.skin.get_bind_count():
		bind[str(p.skin.get_bind_name(i))] = i
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	const SEG := 40
	const RINGS := 9
	var cut := PackedFloat32Array()   # je Spalte: wie weit der Saum hochgerissen ist
	for k in SEG + 1:
		cut.append(rng.randf_range(0.0, 0.13) if k < SEG else cut[0])
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var bo := PackedInt32Array()
	var we := PackedFloat32Array()
	for r in RINGS:
		var t := float(r) / (RINGS - 1)
		for k in SEG + 1:
			var ang := TAU * k / SEG
			var y := lerpf(1.02, 0.17 + cut[k] * t * t * 1.4 if r == RINGS - 1 else 0.17 + cut[k] * 0.3 * t, t)
			var rx := lerpf(0.2, 0.31, t)
			var rz := lerpf(0.15, 0.22, t)
			var d := Vector3(sin(ang), 0, cos(ang))
			v.append(Vector3(d.x * rx, y, d.z * rz - 0.02))
			n.append(Vector3(d.x / rx, 0.15, d.z / rz).normalized())
			var side := clampf(d.x * 1.6, -1.0, 1.0)
			var leg := t * 0.8
			bo.append_array([bind["pelvis"], bind["thigh_l"], bind["thigh_r"], bind["calf_l"]])
			we.append_array([1.0 - leg, leg * maxf(side, 0.0) + leg * 0.5 * (1.0 - absf(side)),
					leg * maxf(-side, 0.0) + leg * 0.5 * (1.0 - absf(side)), 0.0])
	var idx := PackedInt32Array()
	for r in RINGS - 1:
		for k in SEG:
			var i := r * (SEG + 1) + k
			idx.append_array([i, i + SEG + 1, i + 1, i + 1, i + SEG + 1, i + SEG + 2])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_BONES] = bo
	a[Mesh.ARRAY_WEIGHTS] = we
	a[Mesh.ARRAY_INDEX] = idx
	return a


## Projektion: Punkte in die A-Haltung des Bilds drehen (Arme gesenkt), dann Bildkoordinaten vorn/hinten.
func _monk_project(a: Array, p: MeshInstance3D) -> ArrayMesh:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / v.size()
	var side := {}
	for i in p.skin.get_bind_count():
		side[i] = _arm_side(skeleton, skeleton.find_bone(p.skin.get_bind_name(i)))
	var sh := skeleton.get_bone_global_rest(skeleton.find_bone("upperarm_l")).origin
	var rot := {1: Transform3D(Basis(Vector3.BACK, -MONK_ARM), Vector3.ZERO), -1: Transform3D(Basis(Vector3.BACK, MONK_ARM), Vector3.ZERO)}
	for s in [1, -1]:
		var piv := Vector3(sh.x * s, sh.y, sh.z)
		rot[s] = Transform3D(Basis.IDENTITY, piv) * rot[s] * Transform3D(Basis.IDENTITY, -piv)
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	for i in v.size():
		var arm := 0.0
		var s := 0
		for j in per:
			var sd: int = side.get(bones[i * per + j], 0)
			if sd != 0:
				arm += w[i * per + j]
				s = sd
		var q := v[i]
		var nq := nrm[i]
		if s != 0 and arm > 0.0:
			q = q.lerp(rot[s] * q, arm)
			nq = nq.lerp(rot[s].basis * nq, arm).normalized()
		var y := (MONK_FOOT - q.y * MONK_PX) / 1024.0
		uv.append(Vector2(0.5 + q.x * MONK_PX / 1024.0, y))
		uv2.append(Vector2(0.5 - q.x * MONK_PX / 1024.0, y))
		var f := smoothstep(-0.3, 0.3, nq.z)
		col.append(Color(f, 0, 0))
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = col
	for k in [Mesh.ARRAY_TANGENT]:
		a[k] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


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


## 16.12.: im Bachbett (World.height_at) sinkt die Figur mit dem Boden ab – sie watet durchs Wasser.
func _wade() -> void:
	var p := root.global_position
	var y := (root.get_parent() as Node3D).global_position.y + WorldScript.height_at(p)
	if absf(p.y - y) > 0.005:
		root.global_position = Vector3(p.x, y, p.z)


## Jedes Bild: speed = Tempo (m/s). Ab 4 m/s läuft die Laufanimation schneller statt die Füße rutschen zu lassen.
func update(speed: float) -> void:
	_wade()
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


# --- Gegner (16.12., Max: echte Figuren statt Grundformen) -------------------------------------------------------
## Gegner nutzen dieselbe Puppe wie Held und Bewohner, aber schlanker: ein gemeinsamer Animations-Satz für alle
## (einmal gebaut), kein AnimationTree, Animation läuft nur, solange man den Gegner sieht. Jede Art bekommt ein
## Gewand ("" = nackte Puppe, "ranger", "Male_Peasant", "Female_Peasant"), eine Körperform (Knochen → Skalierung,
## siehe Shape) und Glutrisse (shaders/glut.gdshader als zweiter Durchgang, Stärke glow): je stärker, desto mehr Glut.
## roles: "idle", "walk", "run", "attack", "windup", "throw", "die", "rise" → Animationsname (Rest: ENEMY_ROLES).
const ENEMY_ROLES := {"idle": "Zombie_Idle", "walk": "Zombie_Walk_Fwd", "run": "Jog_Fwd", "attack": "Zombie_Scratch",
		"windup": "Zombie_Scratch", "throw": "OverhandThrow", "die": "Death01", "rise": "LayToIdle"}
const ASH_TINT := Color(0.62, 0.6, 0.58)   # Gewänder verblichen, aschig
const DEAD_SKIN := Color(0.3, 0.3, 0.31)
static var _enemy_lib: AnimationLibrary

var roles := {}
var mats: Array[StandardMaterial3D] = []   # für Treffer-/Brenn-Farben und den Zerfall (EnemyBase._mats)
var glow_mat: ShaderMaterial               # Glutrisse (energy: Stärke, der Zerfall blendet sie aus)
var glow := 0.0
var _loco := ""
var _act_left := 0.0                       # s, die die einmalige Bewegung noch läuft


## Verformt die Puppe nach der Animation: Knochenname → Skalierung (x/z = Dicke, y = Länge des Knochens).
class Shape extends SkeletonModifier3D:
	var scales := {}                       # Knochen-Index → Vector3

	func _process_modification() -> void:
		var sk := get_skeleton()
		for i in scales:
			sk.set_bone_pose_scale(i, scales[i])


static func enemy(parent: Node3D, outfit: String, glow: float, shape := {}, size := 1.0, role_over := {}) -> Figur:
	var f := Figur.new()
	f.root = (load("res://assets/look/figur/puppe.glb") as PackedScene).instantiate()
	f.root.scale = Vector3.ONE * size
	parent.add_child(f.root)
	f.anim = f.root.find_children("*", "AnimationPlayer", true, false)[0]
	f.skeleton = f.root.find_children("*", "Skeleton3D", true, false)[0]
	f.anim.add_animation_library("g", _enemy_animations())
	f.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	f.roles = ENEMY_ROLES.duplicate()
	f.roles.merge(role_over, true)
	f.glow = glow
	f.glow_mat = ShaderMaterial.new()
	f.glow_mat.shader = preload("res://shaders/glut.gdshader")
	f.glow_mat.set_shader_parameter("energy", glow)
	var p := f._puppet()
	if outfit == "ranger":
		p.visible = false
		f.mats.append(f._ash(f._dress("ranger.glb", "")))
	elif outfit != "":
		f._peasant(outfit)
		f.skin_mat.albedo_color = DEAD_SKIN
		f.mats.append(f._ash(f.skin_mat))
		f.mats.append(f._ash(f._dress("bauern.glb", outfit)))
	else:
		var skin := StandardMaterial3D.new()
		skin.albedo_color = DEAD_SKIN * 0.6
		p.material_override = skin
		f.mats.append(f._ash(skin))
	for mi: MeshInstance3D in f.skeleton.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.lod_bias = 0.05   # ausgedünnte Fassung (Godot erzeugt sie beim Import): ~6.000 statt ~25.000 Dreiecke, kaum zu sehen
	if not shape.is_empty():
		var m := Shape.new()
		for b in shape:
			m.scales[f.skeleton.find_bone(b)] = shape[b]
		f.skeleton.add_child(m)
	f._loco = f.roles["idle"]
	f.anim.play("g/" + f._loco)
	f.anim.seek(randf() * f.anim.current_animation_length, true)
	return f


## Ein Material aschig machen: verblichen, matt, Glutrisse darüber. Ändert das Material selbst (jede Figur hat eigene).
func _ash(m: StandardMaterial3D) -> StandardMaterial3D:
	if m.albedo_texture:
		m.albedo_color *= ASH_TINT
	m.roughness = 1.0
	m.next_pass = glow_mat
	return m


## Alle Gegner-Animationen einmal laden (Pfade auf das Skelett der Puppe umhängen) – alle Gegner teilen sie.
static func _enemy_animations() -> AnimationLibrary:
	if _enemy_lib:
		return _enemy_lib
	_enemy_lib = AnimationLibrary.new()
	var keep := {"Idle": 1, "Walk": 1, "Jog_Fwd": 1, "Sword_Regular_C": 1, "OverhandThrow": 1, "Melee_Hook": 1}
	for file in ["puppe", "bewegung", "gegner1", "gegner2"]:
		var src := (load("res://assets/look/figur/%s.glb" % file) as PackedScene).instantiate()
		var ap: AnimationPlayer = src.find_children("*", "AnimationPlayer", true, false)[0]
		for n in ap.get_animation_list():
			if not file.begins_with("gegner") and not keep.has(n):
				continue
			var a := ap.get_animation(n).duplicate() as Animation
			for i in a.get_track_count():
				var path := str(a.track_get_path(i))
				var bone := path.get_slice(":", 1) if path.contains(":") else path.get_slice("/", path.get_slice_count("/") - 1)
				a.track_set_path(i, NodePath("Armature/Skeleton3D:" + bone))
			_enemy_lib.add_animation(n, a)
		src.free()
	return _enemy_lib


## Jedes Bild (vom Gegner): speed = Tempo, full = sein normales Tempo, seen = sieht man ihn gerade?
func enemy_update(delta: float, speed: float, full: float, seen: bool) -> void:
	_wade()
	if _act_left > 0.0:
		_act_left -= delta
		if _act_left <= 0.0:
			_loco = ""   # zurück zum Stehen/Gehen
	if _act_left <= 0.0:
		var want: String = roles["idle"] if speed < 0.25 else (roles["walk"] if speed < full * 1.15 + 0.5 else roles["run"])
		if want != _loco:
			_loco = want
			anim.play("g/" + want, 0.25)
		anim.speed_scale = clampf(speed / maxf(full, 0.5), 0.6, 1.8) if speed >= 0.25 else 1.0
	if seen:
		anim.advance(delta)


## Einmalige Bewegung (Rolle aus roles), so schnell, dass sie in `time` s fertig ist (0 = normales Tempo).
func enemy_act(role: String, time := 0.0) -> void:
	var n: String = roles.get(role, "")
	if n == "":
		return
	var len := anim.get_animation("g/" + n).length
	anim.play("g/" + n, 0.08)
	anim.speed_scale = clampf(len / time, 0.5, 3.0) if time > 0.0 else 1.0
	_act_left = len / anim.speed_scale


func acting() -> bool:
	return _act_left > 0.0


## Wo sitzt der Kopf gerade (für die Augen, die im Dunkeln sichtbar bleiben)?
func head_transform() -> Transform3D:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
