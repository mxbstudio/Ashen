## 42. Chat (Max: Skills gehen fließend ineinander über): Held mit Skelett und echten Animationen.
## Quelle: Quaternius „Universal Animation Library“ 1 und 2, Standard (CC0), Gliederpuppe. Nur benötigte Animationen
## behalten (tools/look/figur_kuerzen.py); bewegung.glb hat kein Mesh – ihre Spuren werden beim Laden aufs Skelett der
## Puppe umgehängt.
## Stehen/Gehen/Laufen nach Tempo gemischt; die Angriffe des Helden rechnet kampfkunst.gd darüber.
class_name Figur
extends RefCounted

const WorldScript := preload("res://scripts/world.gd")

## 50. Chat (Max: Arbeiter sieht man am Gebäude arbeiten): Arbeits-Animationen (UAL 1+2, arbeit.glb und bewegung.glb).
## 52. Chat: Nachtwache mit Fackel (Idle_Torch), Gäste sitzen am Tisch (Sitting_Idle) und essen/trinken (Consume).
## 23.12.: Mähen, Säen, Pflücken, Jäten, Garbe tragen aus feld.res (tools/figur/feld_backen.gd), Axthiebe aus axthieb.gd.
const WORK := ["TreeChopping", "Farm_Harvest", "Farm_PlantSeed", "Farm_Watering", "Chest_Open", "Fixing_Kneeling",
		"Interact", "PickUp_Table", "Push", "Idle_Torch", "Sitting_Idle"]
const SKIN := Color(0.36, 0.27, 0.21)   # 24.12.: rußig, vorher rosa Puppenhaut
## Lumpen der Bewohner (färben Gewand und Kapuze)
const RAGS := [Color(0.62, 0.55, 0.47), Color(0.5, 0.5, 0.52), Color(0.56, 0.44, 0.35), Color(0.44, 0.47, 0.43), Color(0.5, 0.38, 0.36)]
const UPPER := ["spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "upperarm_l", "lowerarm_l",
		"hand_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"]

var root: Node3D
var anim: AnimationPlayer
var skeleton: Skeleton3D
var tree: AnimationTree
var _act: AnimationNodeAnimation
var grip: SkeletonModifier3D        # Held: linke Hand greift den Stab
var body: MeshInstance3D          # sein Körper (Nachbild beim Dash)
var art: Kampfkunst                 # Held: Angriffe aus Code
var _pace := 0.0                   # geglättetes Tempo
var _att := {}                     # Knochen → BoneAttachment3D
var skin_mat: StandardMaterial3D   # Haut der Bauern (Kopf, Unterarme), blinkt bei Treffern
var _work := ""                    # laufende Arbeits-Animation ("" = keine)
var _tools := {}                   # Werkzeug in der rechten Hand: Name → Knoten (beim ersten Mal gebaut)
var _tool := ""
var staff: Node3D                  # Stab des Helden (weg, solange er Axt oder Hacke hält)
var _lifted := {}                  # Fuß-Knochen → gerade angehoben (für foot_down)
var _raised := false               # Werkzeug-Hand gerade oben (für tool_hit)
var _work_pos := 0.0               # Stelle in der Arbeits-Animation (für passed)
var _carrying := false             # trägt eine Garbe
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
	Axthieb.add_to(lib, f.skeleton)
	var field: AnimationLibrary = load("res://assets/look/figur/feld.res")
	for n in field.get_animation_list():
		lib.add_animation(n, field.get_animation(n))
	f._build_tree("Polearm_Idle" if outfit == "ranger" else "Idle")   # Held in Stab-Kampfhaltung
	if outfit == "ranger":
		f._look()
	else:
		f._peasant(outfit)
	return f


## Held „Wächter“ (Max' Figur aus dem Hauptmenü): sein Bild-zu-3D-Modell, 22.12. neu aufbereitet (Teile getrennt,
## Texturen aus allen Ansichten gebacken): tools/figur/waechter_backen.py, dann waechter_bauen.gd.
func _look() -> void:
	var p := _puppet()
	body = p
	var skin: Skin = preload("res://assets/look/figur/waechter_skin.res")
	_cloth(skin)
	p.mesh = preload("res://assets/look/figur/waechter.res")
	p.skin = skin
	var m := ShaderMaterial.new()   # ohne Umrisslinie (Max: kein dicker schwarzer Rahmen)
	m.shader = preload("res://shaders/waechter.gdshader")
	Lights.rims.append(m)
	m.set_shader_parameter("farbe", preload("res://assets/look/figur/waechter_farbe.png"))
	m.set_shader_parameter("relief", preload("res://assets/look/figur/waechter_normal.png"))
	m.set_shader_parameter("orm", preload("res://assets/look/figur/waechter_orm.png"))
	p.material_override = m
	p.lod_bias = 6.0   # volle Form: ausgedünnt verschmieren die Falten, und es gibt nur einen Helden
	_staff()


## Laterne am Gürtel (vorn links), schwingt mit der Kutte. glow = leuchtendes Glas (lantern.gd steuert Größe/Flackern).
func hang_lantern(glow: Node3D) -> void:
	var iron := StandardMaterial3D.new()
	iron.vertex_color_use_as_albedo = true
	iron.metallic = 0.5
	iron.roughness = 0.5
	var bar := iron.duplicate() as StandardMaterial3D   # Zylinder haben keine Punktfarben
	bar.vertex_color_use_as_albedo = false
	bar.albedo_color = Color(0.17, 0.16, 0.15)
	const C := Color(0.17, 0.16, 0.15)
	var out := Vector3.BACK.rotated(Vector3.UP, PI / 4.0)
	var upright := skeleton.get_bone_global_rest(skeleton.find_bone("kutte1_0")).basis.inverse()
	var l := Node3D.new()
	l.transform = Transform3D(upright, upright * (out * 0.15 + Vector3.DOWN * 0.2))
	_turned(l, [[-0.085, 0.002, C], [-0.085, 0.058, C], [-0.065, 0.058, C * 1.4], [-0.06, 0.045, C]], iron)
	_turned(l, [[0.055, 0.045, C], [0.06, 0.064, C * 1.4], [0.075, 0.055, C], [0.1, 0.022, C], [0.12, 0.018, C * 1.4], [0.125, 0.002, C]], iron)
	for i in 5:
		var a := TAU * i / 5.0
		_part(l, _cyl(0.005, 0.005, 0.125), Vector3(cos(a) * 0.05, -0.002, sin(a) * 0.05), Vector3.ZERO, bar)
	_part(l, _cyl(0.005, 0.005, 0.1), Vector3(0, 0.17, 0), Vector3.ZERO, bar)
	var glass := Node3D.new()
	glass.scale = Vector3(0.28, 0.4, 0.28)
	glow.position = Vector3.ZERO
	glass.add_child(glow)
	l.add_child(glass)
	attach("kutte1_0", l)
	(skeleton.get_node("Cloth") as Cloth).lantern = l


## Stoff-Ketten (Knochen aus waechter_skin.res, dort steht auch ihre Bindehaltung):
## Kette → [Eltern-Knochen, Glieder, Steifheit (1/s), Länge des letzten Glieds]
const CLOTH := {
	"kutte0": ["pelvis", 3, 5.0, 0.26], "kutte1": ["pelvis", 3, 5.0, 0.26], "kutte2": ["pelvis", 3, 5.0, 0.26],
	"kutte3": ["pelvis", 3, 5.0, 0.26], "kutte4": ["pelvis", 3, 5.0, 0.26], "kutte5": ["pelvis", 3, 5.0, 0.26],
	"kutte6": ["pelvis", 3, 5.0, 0.26], "kutte7": ["pelvis", 3, 5.0, 0.26],
	"aermel_l": ["lowerarm_l", 2, 1.5, 0.16], "aermel_r": ["upperarm_r", 2, 1.5, 0.19],
}
func _cloth(skin: Skin) -> void:
	var bind := {}
	for i in skin.get_bind_count():
		bind[str(skin.get_bind_name(i))] = skin.get_bind_pose(i)
	var cloth := Cloth.new()
	cloth.name = "Cloth"
	for chain: String in CLOTH:
		var c: Array = CLOTH[chain]
		var above: String = c[0]
		for k in c[1]:
			var b := "%s_%d" % [chain, k]
			var bone := skeleton.add_bone(b)
			skeleton.set_bone_parent(bone, skeleton.find_bone(above))
			skeleton.set_bone_rest(bone, bind[above] * bind[b].affine_inverse())
			skeleton.reset_bone_pose(bone)
			var next := "%s_%d" % [chain, k + 1]
			var length: float = (bind[b] * bind[next].affine_inverse()).origin.length() if bind.has(next) else c[3]
			var out := Vector3.ZERO   # Kutte: wohin die Beine sie drücken dürfen
			if chain.begins_with("kutte"):
				out = Vector3.BACK.rotated(Vector3.UP, int(chain.right(1)) * PI / 4.0)
			cloth.links.append([bone, skeleton.find_bone(above), length, c[2], out])
			above = b
	skeleton.add_child(cloth)


## 22.12.: Kutte und Ärmel hängen, schwingen nach und wehen beim Laufen. Jedes Glied ist ein Pendel an seinem
## Eltern-Knochen; die Beine schieben die Kutte vor sich her (Hülle um Knie und Füße). Schwerer, ruhiger Stoff (Max:
## „zappelig“): er macht FOLLOW der Körperbewegung sofort mit, der Druck der Beine kommt und geht weich.
class Cloth extends SkeletonModifier3D:
	const GRAVITY := 9.0
	const DRAG := 9.0          # Luftwiderstand (1/s)
	const FOLLOW := 0.8        # Anteil der Körperbewegung, den der Stoff ohne Nachschwingen mitmacht
	const LEG := 0.125         # Abstand Stoff–Beinachse (m)
	const PUSH := 30.0         # so schnell schiebt ein Bein die Kutte weg (1/s) …
	const FALL := 5.0          # … und so langsam fällt sie zurück
	var links := []            # [Knochen, Eltern, Länge, Steifheit, Druckrichtung]
	var lantern: Node3D        # hängt an kutte1_0, bleibt aber aufrecht (zeigt das Öl, muss man immer sehen)
	var _tip := []             # je Glied: [Ende (Welt), Tempo (m/s), Druck der Beine (m)]
	var _world := Transform3D()

	func _process_modification_with_delta(delta: float) -> void:
		var sk := get_skeleton()
		var world := sk.global_transform
		var dt := clampf(delta, 0.001, 0.033)
		var pelvis := sk.get_bone_global_pose(sk.find_bone("pelvis"))
		var turn := pelvis.basis * sk.get_bone_global_rest(sk.find_bone("pelvis")).basis.inverse()
		var legs := PackedVector3Array()
		for sd in ["l", "r"]:
			var a := sk.get_bone_global_pose(sk.find_bone("thigh_" + sd)).origin
			var b := sk.get_bone_global_pose(sk.find_bone("calf_" + sd)).origin
			var c := sk.get_bone_global_pose(sk.find_bone("foot_" + sd)).origin
			legs.append_array([a.lerp(b, 0.35), a.lerp(b, 0.7), b, (b + c) / 2.0, c])
		var fresh := _tip.is_empty() or _world.origin.distance_to(world.origin) > 1.5   # Start, Versetzen
		if fresh:
			_tip.resize(links.size())
		var carry := world * _world.affine_inverse()
		_world = world
		for i in links.size():
			var l: Array = links[i]
			var pose: Transform3D = sk.get_bone_global_pose(l[1]) * sk.get_bone_rest(l[0])
			var from := pose.origin
			var rest: Vector3 = from + pose.basis.y.normalized() * l[2]
			if fresh:
				_tip[i] = [world * rest, Vector3.ZERO, 0.0]
			var start: Vector3 = _tip[i][0]
			start = start.lerp(carry * start, FOLLOW)
			var speed: Vector3 = (_tip[i][1] + Vector3.DOWN * GRAVITY * dt) * exp(-DRAG * dt)
			var p := (start + speed * dt).lerp(world * rest, 1.0 - exp(-l[3] * dt))
			p = world.affine_inverse() * p
			p = from + (p - from).normalized() * l[2]
			speed = (world * p - start) / dt
			var push: float = _tip[i][2]
			var out: Vector3 = turn * l[4]
			out = Vector3(out.x, 0.0, out.z).normalized()
			if out != Vector3.ZERO:   # der Druck verschiebt nur, er gibt dem Stoff keinen Schwung
				var need := 0.0
				for leg in legs:
					need = maxf(need, (out.dot(leg) + LEG - out.dot(p)) * smoothstep(-0.18, -0.04, leg.y - p.y))
				push = lerpf(push, need, 1.0 - exp(-(PUSH if need > push else FALL) * dt))
			_tip[i] = [world * p, speed.limit_length(6.0), push]
			if push > 0.001:   # so weit drehen, dass das Ende um „push“ weiter außen liegt (Länge bleibt)
				var v := p - from
				var o := v.dot(out)
				var side := v - out * o
				var far := minf(o + push, l[2] * 0.97)
				p = from + out * far + side.normalized() * sqrt(l[2] * l[2] - far * far)
			var q := Quaternion(pose.basis.y.normalized(), (p - from).normalized())
			sk.set_bone_global_pose(l[0], Transform3D(Basis(q) * pose.basis, from))
		if lantern:
			lantern.basis = sk.get_bone_global_pose(sk.find_bone("kutte1_0")).basis.orthonormalized().inverse()


## Kampfstab (Max: Speer im Bild ist ein Stab): liegt in der rechten Hand, die linke greift per IK mit zu.
const STAFF := [-0.5, 1.35]    # Stab-Enden entlang der Stab-Achse (m), rechte Hand bei 0 (hinten)
const STAFF_GRIP := 0.29       # dort greift die linke Hand (vorn; wie in Kevin Iglesias' Stangenwaffen-Animationen)
## Stab in der rechten Faust: quer zu den Fingern (Hand-Z), etwas vor dem Handgelenk
const STAFF_XF := Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0.09, 0.0))
func _staff() -> void:
	var wood := StandardMaterial3D.new()
	wood.vertex_color_use_as_albedo = true
	wood.roughness = 0.8
	var iron := wood.duplicate() as StandardMaterial3D
	iron.metallic = 0.55
	iron.roughness = 0.42
	staff = Node3D.new()
	staff.transform = STAFF_XF
	var lo: float = STAFF[0]
	var hi: float = STAFF[1]
	# Profile: [Höhe, Halbmesser, Farbe]; Holz wächst knorrig, Eisen bleibt rund
	const BARK := Color(0.1, 0.075, 0.055)
	const HIDE := Color(0.13, 0.085, 0.055)
	const IRON := Color(0.2, 0.195, 0.19)
	var shaft := []
	for i in 61:
		var y := lerpf(lo + 0.05, hi - 0.05, i / 60.0)
		var grip_at := absf(y) < 0.09 or absf(y - STAFF_GRIP) < 0.09   # Lederwicklung an den Griffstellen
		shaft.append([y, 0.025 + (0.0025 if i % 2 else 0.0) if grip_at else 0.021 + 0.004 * maxf(sin(y * 17.0), 0.0) ** 4,
				HIDE * (1.0 if i % 2 else 0.6) if grip_at else BARK * randf_range(0.8, 1.25)])
	_turned(staff, shaft, wood, 0.0035)
	_turned(staff, [[lo - 0.03, 0.002, IRON * 1.3], [lo + 0.02, 0.017, IRON], [lo + 0.03, 0.029, IRON * 1.4],
			[lo + 0.045, 0.029, IRON], [lo + 0.05, 0.025, IRON * 0.6], [lo + 0.15, 0.026, IRON], [lo + 0.155, 0.031, IRON * 1.4],
			[lo + 0.175, 0.031, IRON], [lo + 0.18, 0.02, IRON * 0.5]], iron)
	_turned(staff, [[hi - 0.3, 0.02, IRON * 0.5], [hi - 0.295, 0.03, IRON], [hi - 0.275, 0.03, IRON * 1.4], [hi - 0.27, 0.02, IRON * 0.5]], iron)
	_turned(staff, [[hi - 0.2, 0.02, IRON * 0.5], [hi - 0.195, 0.032, IRON * 1.4], [hi - 0.175, 0.032, IRON], [hi - 0.17, 0.026, IRON * 0.6],
			[hi - 0.06, 0.028, IRON], [hi - 0.05, 0.042, IRON * 1.2], [hi - 0.03, 0.046, IRON * 1.5], [hi - 0.01, 0.036, IRON],
			[hi, 0.018, IRON * 0.6], [hi + 0.015, 0.02, IRON], [hi + 0.09, 0.002, IRON * 1.6]], iron)
	attach("hand_r", staff)
	grip = Grip.new()
	skeleton.add_child(grip)
	var lib := anim.get_animation_library("")
	var kampf: AnimationLibrary = preload("res://assets/look/figur/kampf.res")
	for n in kampf.get_animation_list():
		lib.add_animation(n, kampf.get_animation(n))
	art = Kampfkunst.new()
	skeleton.add_child(art)
	skeleton.move_child(art, 0)   # vor Kutte und Griff


## Drehteil um die y-Achse aus Ringen [Höhe, Halbmesser, Farbe]; gnarl = Unregelmäßigkeit (m), windet sich um den Stab.
func _turned(parent: Node3D, rings: Array, mat: Material, gnarl := 0.0) -> void:
	const N := 10
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rings:
		for j in N + 1:
			var a := TAU * j / N
			var ridge := sin(a * 3.0 + r[0] * 22.0)   # gedrehte Rippen, die Furchen dunkler
			st.set_color((r[2] as Color) * (1.0 + 0.45 * ridge if gnarl > 0.0 else 1.0))
			st.add_vertex(Vector3(cos(a), 0, sin(a)) * (r[1] + gnarl * ridge) + Vector3(sin(r[0] * 5.0), 0, cos(r[0] * 7.0)) * gnarl
					+ Vector3(0, r[0], 0))
	for i in rings.size() - 1:
		for j in N:
			var k := i * (N + 1) + j
			for v in [k, k + 1, k + N + 1, k + 1, k + N + 2, k + N + 1]:
				st.add_index(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)


## Hand nach `t` strecken (Skelett-Raum): einfache Zwei-Knochen-IK nach der Animation (Godots TwoBoneIK3D bewegte hier
## nichts). side = "_l"/"_r". Der Ellbogen bleibt auf der Seite, auf die ihn die Animation beugt, oder zeigt nach pole.
static func reach(sk: Skeleton3D, side: String, t: Vector3, pole := Vector3.ZERO) -> void:
	var bones := ["upperarm" + side, "lowerarm" + side, "hand" + side].map(sk.find_bone)
	var up: Transform3D = sk.get_bone_global_pose(bones[0])
	var lo: Transform3D = sk.get_bone_global_pose(bones[1])
	var ha: Transform3D = sk.get_bone_global_pose(bones[2])
	var a := up.origin
	var l1 := a.distance_to(lo.origin)
	var l2 := lo.origin.distance_to(ha.origin)
	var to := t - a
	var d := clampf(to.length(), 0.05, (l1 + l2) * 0.999)
	var dir := to.normalized()
	var bend := (lo.origin - a if pole == Vector3.ZERO else pole).slide(dir)
	if bend.length() < 0.01:
		bend = Vector3(0, -1, -0.5).slide(dir)
	var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var elbow := a + dir * x + bend.normalized() * sqrt(maxf(l1 * l1 - x * x, 0.0))
	var q1 := Quaternion((lo.origin - a).normalized(), (elbow - a).normalized())
	var lo2 := Transform3D(Basis(q1) * lo.basis, elbow)
	var q2 := Quaternion((Basis(q1) * (ha.origin - lo.origin)).normalized(), (a + dir * d - elbow).normalized())
	sk.set_bone_global_pose(bones[0], Transform3D(Basis(q1) * up.basis, a))
	sk.set_bone_global_pose(bones[1], Transform3D(Basis(q2) * lo2.basis, elbow))
	sk.set_bone_global_pose(bones[2], Transform3D(Basis(q2 * q1) * ha.basis, a + dir * d))


## Linke Hand an den Stab: Ziel = Griffstelle im Raum der rechten Hand.
class Grip extends SkeletonModifier3D:
	func _process_modification_with_delta(_d: float) -> void:
		var sk := get_skeleton()
		Figur.reach(sk, "_l", sk.get_bone_global_pose(sk.find_bone("hand_r")) * STAFF_XF * Vector3(0, STAFF_GRIP, 0))


## Bewohner: Bauernkleidung, dazu Kopf und Unterarme der Puppe in Hautfarbe (dem Gewand fehlen sie).
func _peasant(outfit: String) -> void:
	var p := _puppet()
	if _bare == null:
		_bare = _bare_mesh(p)
	p.mesh = _bare
	skin_mat = StandardMaterial3D.new()
	skin_mat.albedo_color = SKIN
	p.material_override = skin_mat
	var rag: Color = RAGS.pick_random()
	_dress("bauern.glb", outfit).albedo_color = rag
	_hood(rag)


## 24.12.: Kapuze (am Kopf) und Schulterkragen (am Rumpf) aus Formeln. Die Puppe hat weder Haar noch Gesicht, im
## Schatten der Kapuze sieht man das nicht mehr.
static var _hood_mesh: ArrayMesh
static var _cowl_mesh: ArrayMesh
func _hood(rag: Color) -> void:
	if _hood_mesh == null:
		# Bögen von der Öffnung (s = 0) bis zum Zipfel hinten (s = 1), jeder von Schulter zu Schulter über den Kopf
		_hood_mesh = _sheet(12, 18, func(s: float, u: float) -> Array:
			var a := (u * 2.0 - 1.0) * 2.35
			var k := sqrt(1.0 - pow(s, 2.6))
			var fold := 0.006 * sin(a * 7.0 + s * 9.0) * s + 0.004 * sin(a * 13.0)
			var r := 0.118 * k + 0.012 + fold
			var peak := maxf(cos(a), 0.0)
			return [Vector3(sin(a) * r * (1.0 + 0.12 * smoothstep(1.4, 2.3, absf(a))), 0.125 + cos(a) * (r + 0.035 * k) - 0.05 * s + 0.02 * peak * (1.0 - s),
					0.112 + 0.03 * peak - 0.3 * s - 0.02 * absf(a)), 0.55 + 0.45 * k + fold * 40.0])
		# Kragen: Ringe vom Hals bis über die Schultern, unten ausgefranst
		_cowl_mesh = _sheet(6, 28, func(s: float, u: float) -> Array:
			var a := u * TAU
			var fray := (0.02 * sin(a * 5.0) + 0.014 * sin(a * 11.0 + 1.0)) * s
			var fold := 0.007 * sin(a * 9.0 + s * 4.0)
			var wide := lerpf(0.095, 0.245, pow(s, 0.75)) + fold
			return [Vector3(sin(a) * wide, 0.255 - 0.2 * s * s - 0.04 * s - fray - 0.035 * s * absf(sin(a)), cos(a) * lerpf(0.105, 0.175, s) + fold - 0.01),
					0.6 + 0.4 * s + fold * 40.0])
	var m := StandardMaterial3D.new()
	m.albedo_color = rag * 0.3
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	for part in [["Head", _hood_mesh], ["spine_03", _cowl_mesh]]:
		var mi := MeshInstance3D.new()
		mi.mesh = part[1]
		mi.material_override = m
		attach(part[0], mi)


## Gitter aus shape(s, u) → [Ort, Helligkeit] mit s, u = 0 … 1.
static func _sheet(ns: int, nu: int, shape: Callable) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ns + 1:
		for j in nu + 1:
			var p: Array = shape.call(float(i) / ns, float(j) / nu)
			st.set_color(Color.WHITE * p[1])
			st.add_vertex(p[0])
	for i in ns:
		for j in nu:
			var k := i * (nu + 1) + j
			for v in [k, k + 1, k + nu + 1, k + 1, k + nu + 2, k + nu + 1]:
				st.add_index(v)
	st.generate_normals()
	return st.commit()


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
	bt.add_node("work_seek", AnimationNodeTimeSeek.new())   # neue Arbeit fängt vorn an
	bt.add_node("busy", AnimationNodeBlend2.new())   # 0 = Stehen/Gehen, 1 = Arbeit
	_act = AnimationNodeAnimation.new()
	_act.animation = "Consume"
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
	bt.connect_node("work_seek", 0, "work")
	bt.connect_node("busy", 1, "work_seek")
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
	_pace = lerpf(_pace, speed, 0.2)   # Anlaufen und Stehenbleiben gehen ineinander über
	speed = _pace
	tree.set("parameters/loco/blend_position", minf(speed, 4.0))
	tree.set("parameters/loco_speed/scale", maxf(speed / 4.0, 1.0))
	if grip:   # beim Laufen schwingt die linke Hand frei, sonst liegt sie am Stab; Angriffe greifen selbst
		grip.influence = move_toward(grip.influence, 1.0 - art.weight if speed < 0.5 and _tool == "" else 0.0, 0.2)
		art.run = move_toward(art.run, 1.0 if speed > 0.5 else 0.0, 0.12)
	# am Tisch isst/trinkt nur der Oberkörper, die Beine bleiben sitzen
	(tree.tree_root as AnimationNodeBlendTree).get_node("shot").filter_enabled = _work == "Sitting_Idle"
	if _work == "Sitting_Idle" and speed < 0.3:
		if Time.get_ticks_msec() >= _sip_at:
			_sip_at = Time.get_ticks_msec() + randi_range(3000, 6000)
			_act.animation = "Consume"
			tree.set("parameters/act_speed/scale", 1.0)
			tree.set("parameters/shot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	var b: float = move_toward(tree.get("parameters/busy/blend_amount"), 1.0 if _work != "" and speed < 0.3 else 0.0,
			0.04 if _work in ["Farm_Pick", "Farm_Weed"] else 0.08)   # hinknien braucht länger
	tree.set("parameters/busy/blend_amount", b)
	for t in _tools:   # Werkzeug nur beim Arbeiten in der Hand
		_tools[t].visible = t == _tool and (b > 0.5 or _work == "")   # ohne Bewegung: trägt es zur nächsten Stelle
	if staff:
		staff.visible = _tool == "" or (b <= 0.5 and _work != "")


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


## 20.12. (Max: Holzhacken nicht im Takt): true im Bild, in dem Axt/Hacke auftrifft (TreeChopping gemessen:
## rechte Hand oben ~1,65 m, saust in 0,1 s auf ~1,06 m herab – Auftreffen, sobald sie unter 1,2 m fällt).
## Bei den Axthieben steht der Treffer fest (Axthieb.HIT).
func tool_hit() -> bool:
	if _work.begins_with("Hieb"):
		return passed(Axthieb.HIT) and tree.get("parameters/busy/blend_amount") > 0.5
	var y := skeleton.get_bone_global_pose(skeleton.find_bone("hand_r")).origin.y
	if y > 1.45:
		_raised = true
	elif y < 1.2 and _raised:
		_raised = false
		return true
	return false


## Arbeiten: Animation aus WORK (läuft im Stand in Schleife), dazu Werkzeug in der Hand ("axt", "hammer", "hacke").
## work("") = aufhören.
func work(name: String, tool := "") -> void:
	if name != _work:
		_work = name
		if name != "":
			(tree.tree_root as AnimationNodeBlendTree).get_node("work").animation = name
			tree.set("parameters/work_seek/seek_request", 0.0)
	_tool = tool
	if tool != "" and not _tools.has(tool):
		_tools[tool] = _make_tool(tool)


## true im Bild, in dem die Arbeits-Animation die Stelle at (s) überschreitet.
func passed(at: float) -> bool:
	var now: float = tree.get("parameters/work/current_position")
	var hit := _work_pos < at and now >= at
	_work_pos = now
	return hit


## Garbe auf den Armen: gehen mit angewinkelten Armen.
func carry(on: bool) -> void:
	if on != _carrying:
		_carrying = on
		var loco := (tree.tree_root as AnimationNodeBlendTree).get_node("loco") as AnimationNodeBlendSpace1D
		(loco.get_blend_point_node(1) as AnimationNodeAnimation).animation = "Walk_Carry" if on else "Walk"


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
	if tool == "saat":
		return _seed_bag(t)
	if tool == "sense":
		return _scythe(t, wood, iron)
	var l: float = {"hammer": 0.45, "fackel": 0.55, "axt": 1.0}.get(tool, 0.7)
	var back := 0.38 if tool == "axt" else 0.15   # so weit steht der Stiel hinten über (Axt: Platz für die zweite Hand)
	var top := l - back - 0.02
	_part(t, _cyl(0.018, 0.022, l), Vector3(0, 0.06, l / 2.0 - back), Vector3(PI / 2.0, 0, 0), wood)   # Stiel
	match tool:
		"axt":   # Fälleraxt: schmal am Stiel, zur Schneide (+y) hin breit, geschwungen und dünn
			iron.albedo_color = Color(0.2, 0.2, 0.21)
			iron.metallic = 0.45
			iron.roughness = 0.55
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			const RIM := [[-0.05, -0.035, 0.022], [0.03, -0.035, 0.022], [0.13, -0.1, 0.006], [0.165, -0.05, 0.002], [0.175, 0.0, 0.002],
					[0.165, 0.05, 0.002], [0.13, 0.09, 0.006], [0.03, 0.035, 0.022], [-0.05, 0.035, 0.022]]   # y, z, halbe Dicke
			for i in RIM.size():
				var a: Array = RIM[i]
				var b: Array = RIM[(i + 1) % RIM.size()]
				for s: float in [1.0, -1.0]:
					var tri := [Vector3(s * 0.022, 0.0, 0.0), Vector3(s * a[2], a[0], a[1]), Vector3(s * b[2], b[0], b[1])]
					if s < 0.0:
						tri.reverse()
					for v in tri:
						st.add_vertex(v)
				var q := [Vector3(a[2], a[0], a[1]), Vector3(-a[2], a[0], a[1]), Vector3(b[2], b[0], b[1]), Vector3(-b[2], b[0], b[1])]
				for k in [0, 1, 2, 2, 1, 3]:
					st.add_vertex(q[k])
			st.generate_normals()
			iron.cull_mode = BaseMaterial3D.CULL_DISABLED
			_part(t, st.commit(), Vector3(0, 0.06, top), Vector3.ZERO, iron)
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


## Sense: langer Stiel vom Blatt (unten) bis über die linke Hand, Blatt quer dazu mit der Schneide zum Schnitter.
func _scythe(t: Node3D, wood: Material, iron: Material) -> Node3D:
	_part(t, _cyl(0.016, 0.022, 1.62), Vector3(0, 0.09, -0.28), Vector3(PI / 2.0, 0, 0), wood)
	for z in [0.0, 0.42]:   # die beiden Griffe
		_part(t, _cyl(0.018, 0.018, 0.13), Vector3(0, 0.04, z), Vector3.ZERO, wood)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var q := []
		for k in [i, i + 1]:
			var u: float = k / 8.0
			var c := Vector3(u * 0.72, 0.09, -1.08 + 0.2 * u * u)   # leicht gebogen
			q.append_array([c, c + Vector3(0, 0, 0.075 * sqrt(1.0 - u * 0.98))])
		for v in [q[0], q[1], q[3], q[0], q[3], q[2]]:
			st.add_vertex(v)
	st.generate_normals()
	var steel := iron.duplicate() as StandardMaterial3D
	steel.cull_mode = BaseMaterial3D.CULL_DISABLED
	_part(t, st.commit(), Vector3.ZERO, Vector3.ZERO, steel)
	attach("hand_r", t)
	return t


## Saatbeutel an der linken Hüfte; die Körner fliegen aus der rechten Hand (cast_seed).
func _seed_bag(t: Node3D) -> Node3D:
	var linen := StandardMaterial3D.new()
	linen.albedo_color = Color(0.3, 0.25, 0.18)
	var m := SphereMesh.new()
	m.radius = 0.11
	m.height = 0.34
	m.radial_segments = 10
	m.rings = 5
	_part(t, m, Vector3(0.2, -0.08, 0.1), Vector3(0.1, 0, 0.2), linen)
	attach("pelvis", t)
	t.global_basis = root.global_basis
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


## Etwas an einen Knochen hängen (Klinge, Laternenglas).
func attach(bone: String, node: Node3D) -> void:
	if not _att.has(bone):
		var att := BoneAttachment3D.new()
		att.bone_name = bone
		skeleton.add_child(att)
		_att[bone] = att
	_att[bone].add_child(node)


# --- Gegner (16.12., Max: echte Figuren statt Grundformen) -------------------------------------------------------
## 22.12. (Max: „modern und brutal“): jede Art ist ein eigener Körper aus Formeln (tools/figur/gegner_formen.py) auf dem
## Skelett der Puppe, manche Knochen länger (Meta „knochen“). Ein gemeinsamer Animations-Satz für alle (einmal gebaut),
## kein AnimationTree, Animation läuft nur, solange man den Gegner sieht. Glut (Wunden, Augen, Risse) steckt in der
## Leuchttextur: glow = Stärke.
## roles: "idle", "walk", "run", "attack", "windup", "throw", "die", "rise" → Animationsname (Rest: ENEMY_ROLES).
const ENEMY_ROLES := {"idle": "Zombie_Idle", "walk": "Zombie_Walk_Fwd", "run": "Jog_Fwd", "attack": "claw",
		"windup": "smash", "throw": "hurl", "hurt": "hurt", "die": "Death01", "rise": "LayToIdle"}
const ENEMY_HIT := 0.8   # s bis zum Treffer in den Kampfbewegungen (tools/figur/gegner_backen.gd)
static var _enemy_lib: AnimationLibrary

var roles := {}
var mat: StandardMaterial3D                # für Treffer-/Brenn-Farben und den Zerfall (EnemyBase._mats)
var glow := 0.0
var _loco := ""
var _act_left := 0.0                       # s, die die einmalige Bewegung noch läuft
var _swing_at := 0.0                       # s in der Animation, ab der zugeschlagen wird (0 = kein Angriff)


static func enemy(parent: Node3D, kind: String, glow: float, size := 1.0, role_over := {}) -> Figur:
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
	var p := f._puppet()
	p.mesh = load("res://assets/look/gegner/%s.res" % kind)
	p.skin = load("res://assets/look/gegner/%s_skin.res" % kind)
	var longer: Dictionary = p.mesh.get_meta("knochen")
	for b: String in longer:
		var i := f.skeleton.find_bone(b)
		f.skeleton.set_bone_rest(i, Transform3D(f.skeleton.get_bone_rest(i).basis, longer[b]))
		f.skeleton.reset_bone_pose(i)
	f.mat = enemy_material(kind)
	f.set_glow(1.0)
	p.material_override = f.mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.lod_bias = 0.35   # so viele auf einmal: aus der Spielkamera reicht die ausgedünnte Fassung
	f._loco = f.roles["idle"]
	f.anim.play("g/" + f._loco)
	f.anim.seek(randf() * f.anim.current_animation_length, true)
	return f


## Gebackene Texturen einer Gegner-Art. emission bleibt frei fürs Aufblitzen, die Glut kommt aus der Textur dazu.
static func enemy_material(kind: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var tex := func(t: String) -> Texture2D: return load("res://assets/look/gegner/%s_%s.png" % [kind, t])
	m.albedo_texture = tex.call("farbe")
	m.normal_enabled = true
	m.normal_texture = tex.call("normal")
	var orm: Texture2D = tex.call("orm")
	m.ao_enabled = true
	m.ao_texture = orm
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness_texture = orm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.metallic = 1.0
	m.metallic_texture = orm
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.emission_enabled = true
	m.emission = Color.BLACK
	m.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
	m.emission_texture = tex.call("glut")
	return m


## Glut heller/dunkler (1 = normal): Aufwachen, Zerfall.
func set_glow(k: float) -> void:
	mat.emission_energy_multiplier = glow * k


## Alle Gegner-Animationen einmal laden (Pfade auf das Skelett der Puppe umhängen) – alle Gegner teilen sie.
static func _enemy_animations() -> AnimationLibrary:
	if _enemy_lib:
		return _enemy_lib
	_enemy_lib = AnimationLibrary.new()
	var art: AnimationLibrary = load("res://assets/look/figur/gegner_kunst.res")
	for n in art.get_animation_list():
		_enemy_lib.add_animation(n, art.get_animation(n))
	var keep := {"Idle": 1, "Walk": 1, "Jog_Fwd": 1}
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
		if _swing_at > 0.0 and anim.current_animation_position >= _swing_at:
			anim.speed_scale = 1.0   # ausgeholt: der Hieb läuft in echtem Tempo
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


## Einmalige Bewegung (Rolle aus roles). Angriffe: der Treffer kommt in `time` s – das Ausholen dehnt sich, der Hieb bleibt
## schnell; 0 = er schlägt sofort zu. Andere Bewegungen dauern `time` s (0 = normales Tempo).
func enemy_act(role: String, time := 0.0) -> void:
	var n: String = roles.get(role, "")
	if n == "":
		return
	var a := anim.get_animation("g/" + n)
	anim.play("g/" + n, 0.08)
	anim.seek(0.0)
	_swing_at = a.get_marker_time("swing") if a.has_marker("swing") else 0.0
	if _swing_at > 0.0:
		var pre := time - (ENEMY_HIT - _swing_at)   # so lange darf das Ausholen dauern
		if pre < 0.05:
			pre = 0.0
			anim.seek(_swing_at)
		anim.speed_scale = _swing_at / pre if pre > 0.0 else 1.0
		_act_left = pre + a.length - _swing_at
	else:
		anim.speed_scale = clampf(a.length / time, 0.5, 3.0) if time > 0.0 else 1.0
		_act_left = a.length / anim.speed_scale


func acting() -> bool:
	return _act_left > 0.0


## Wo sitzt der Kopf gerade (für die Augen, die im Dunkeln sichtbar bleiben)?
func head_transform() -> Transform3D:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
