## Backt die Bewegungen an Feld und Pilzbeet (23.12., Max: „realistische Bewegungsmuster“) → assets/look/figur/feld.res.
## Mähen und Säen sind Posen wie in scripts/look/kampfkunst.gd (dort steht, was die Zahlen bedeuten), Pflücken, Jäten und
## Tragen Ausschnitte aus Quaternius UAL 1+2 (CC0). Vorgebacken, weil viele Bewohner gleichzeitig arbeiten. Neu backen:
##   UAL2=<Ordner>/UAL2_Standard.glb godot --headless --path . res://tools/figur/feld_backen.tscn
extends Node

const FPS := 30.0
## Name → [Dauer, Schlüsselposen …]; die erste und die letzte Pose sind gleich (Schleife).
## Sense: staff zeigt vom Blatt zum oberen Griff, die rechte Hand hält den unteren, die linke den oberen.
const REAP := {"hip": Vector3(-0.05, -0.2, -0.02), "turn": -20.0, "twist": -46.0, "bend": 24.0, "hand": Vector3(-52, 0.44, 0.86),
		"staff": Vector2(112, 44), "foot_l": Vector3(0.22, 0.1, 0.2), "foot_r": Vector3(-0.22, 0.1, -0.2)}
const CAST := {"hip": Vector3(0.02, -0.08, 0), "turn": 14.0, "twist": 22.0, "bend": 16.0, "hand": Vector3(38, 0.24, 1.02),
		"staff": Vector2(30, -10), "two": 0.0, "foot_l": Vector3(0.13, 0.1, -0.12), "foot_r": Vector3(-0.13, 0.1, 0.16)}
const MOVES := {
	"Farm_Mow": [1.7, [0.0, 0, REAP],
		[0.2, 0, {"hip": Vector3(-0.08, -0.22, -0.05), "turn": -26.0, "twist": -54.0, "bend": 24.0, "hand": Vector3(-56, 0.42, 0.88),
			"staff": Vector2(100, 42), "foot_l": Vector3(0.22, 0.1, 0.22), "foot_r": Vector3(-0.22, 0.1, -0.18)}],
		[0.62, 1.6, {"hip": Vector3(0.02, -0.24, 0.06), "turn": 0.0, "twist": 0.0, "bend": 30.0, "hand": Vector3(-14, 0.5, 0.78),
			"staff": Vector2(180, 45), "foot_l": Vector3(0.22, 0.1, 0.2), "foot_r": Vector3(-0.22, 0.1, -0.22)}],
		[0.95, 0, {"hip": Vector3(0.08, -0.2, 0.04), "turn": 22.0, "twist": 40.0, "bend": 24.0, "hand": Vector3(24, 0.44, 0.84),
			"staff": Vector2(262, 42), "foot_l": Vector3(0.22, 0.1, 0.16), "foot_r": Vector3(-0.22, 0.1, -0.26)}],
		[1.25, 0, {"hip": Vector3(0.02, -0.14, 0.0), "turn": 6.0, "twist": 4.0, "bend": 18.0, "hand": Vector3(-14, 0.44, 0.96),
			"staff": Vector2(190, 36), "foot_l": Vector3(0.22, 0.1, 0.24), "foot_r": Vector3(-0.22, 0.1, -0.26)}],
		[1.7, 0, REAP]],
	"Farm_Sow": [1.6, [0.0, 0, CAST],
		[0.3, 0, {"hip": Vector3(0.02, -0.1, -0.02), "turn": 18.0, "twist": 28.0, "bend": 20.0, "hand": Vector3(44, 0.22, 0.94),
			"staff": Vector2(30, -40), "two": 0.0, "foot_l": Vector3(0.13, 0.1, -0.16), "foot_r": Vector3(-0.13, 0.1, 0.12)}],
		[0.75, 1.5, {"hip": Vector3(-0.02, -0.08, 0.06), "turn": -12.0, "twist": -20.0, "bend": 6.0, "hand": Vector3(-30, 0.62, 1.22),
			"staff": Vector2(-30, 10), "two": 0.0, "foot_l": Vector3(0.13, 0.1, 0.18), "foot_r": Vector3(-0.13, 0.1, 0.0)}],
		[0.98, 0, {"hip": Vector3(-0.03, -0.08, 0.05), "turn": -24.0, "twist": -34.0, "bend": 4.0, "hand": Vector3(-62, 0.6, 1.16),
			"staff": Vector2(-70, 4), "two": 0.0, "foot_l": Vector3(0.13, 0.1, 0.12), "foot_r": Vector3(-0.13, 0.1, -0.08)}],
		[1.6, 0, CAST]],
}
const BAG := Vector3(0.2, 0.1, 0.17)   # linke Hand hält den Saatbeutel (vom Becken aus)
## Name → [Quelle, Dauer, Stützstellen [Zeit im Ausschnitt, Zeit in der Quelle] …]
const CUTS := {
	"Farm_Pick": ["Farm_PlantSeed", 2.0, [0.0, 1.0], [0.75, 1.52], [1.05, 1.52], [2.0, 1.0]],   # greifen, abdrehen, zum Korb
	"Farm_Weed": ["Fixing_Kneeling", 5.0, [0.0, 1.0], [2.5, 3.9], [5.0, 1.0]],
	"Farm_Gather": ["Farm_Harvest", 2.5, [0.0, 0.0], [2.5, 2.5]],
	"Walk_Carry": ["Walk_Carry_Loop", 0.0],
}


func _ready() -> void:
	var pup := (load("res://assets/look/figur/puppe.glb") as PackedScene).instantiate()
	add_child(pup)
	var sk: Skeleton3D = pup.find_children("*", "Skeleton3D", true, false)[0]
	var art := Kampfkunst.new()
	sk.add_child(art)
	art.active = false
	art.weight = 1.0
	var lib := AnimationLibrary.new()
	for n: String in MOVES:
		var m: Array = MOVES[n]
		art._keys = m.slice(1).map(func(k): return [k[0], k[1], Kampfkunst._full(k[2])])
		lib.add_animation(n, _record(sk, m[0], art._b.keys(), func(t: float):
			art._apply(art._pose(t), 1.0 if t == 0.0 else 1.0 / FPS)
			_hands(sk, art, n)))
	var ual := _load_glb(OS.get_environment("UAL2"))
	var all: Array = range(sk.get_bone_count()).map(sk.get_bone_name)
	for n: String in CUTS:
		var c: Array = CUTS[n]
		var src: Animation
		for ap: AnimationPlayer in [ual, _load_glb("res://assets/look/figur/bewegung.glb")]:
			if ap.has_animation(c[0]):
				src = ap.get_animation(c[0])
		var keys: Array = c.slice(2)
		if keys.is_empty():
			keys = [[0.0, 0.0], [src.length, src.length]]
		lib.add_animation(n, _record(sk, keys[-1][0], all, func(t: float): _show(sk, src, _at(keys, t))))
	print("gebacken: ", lib.get_animation_list(), " ", ResourceSaver.save(lib, "res://assets/look/figur/feld.res", ResourceSaver.FLAG_COMPRESS))
	get_tree().quit()


## Eine Schleife aufnehmen: pose(t) stellt das Skelett, die Knochen werden je Bild festgehalten.
func _record(sk: Skeleton3D, length: float, bones: Array, pose: Callable) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR
	var tracks := {}
	for b: String in bones:
		tracks[b] = a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(tracks[b], NodePath("Armature/Skeleton3D:" + b))
	var pos := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(pos, NodePath("Armature/Skeleton3D:pelvis"))
	for i in ceili(length * FPS) + 1:
		var t := minf(i / FPS, length)
		pose.call(t)
		for b: String in tracks:
			a.rotation_track_insert_key(tracks[b], t, sk.get_bone_pose_rotation(sk.find_bone(b)))
		a.position_track_insert_key(pos, t, sk.get_bone_pose_position(sk.find_bone("pelvis")))
	a.optimize(0.004, 0.01, 4)
	return a


## Sense: Blatt liegt flach über dem Boden. Säen: die linke Hand hält den Beutel auf.
func _hands(sk: Skeleton3D, art: Kampfkunst, n: String) -> void:
	if n == "Farm_Sow":
		Figur.reach(sk, "_l", sk.get_bone_global_pose(art._b["pelvis"]).origin + BAG, Vector3(0.8, -0.3, -0.5))
		return
	var h: int = art._b["hand_r"]
	var hand := sk.get_bone_global_pose(h)
	var z := hand.basis.z.normalized()
	var x := z.cross(Vector3.UP).normalized()
	sk.set_bone_global_pose(h, Transform3D(Basis(x, z.cross(x), z), hand.origin))
	Figur.reach(sk, "_l", hand.origin + z.cross(x) * 0.09 + z * 0.42, Vector3(0.8, -0.4, -0.4))


## Zeit in der Quelle, weich zwischen den Stützstellen.
func _at(keys: Array, t: float) -> float:
	for i in range(1, keys.size()):
		if t <= keys[i][0]:
			var u: float = (t - keys[i - 1][0]) / (keys[i][0] - keys[i - 1][0])
			return lerpf(keys[i - 1][1], keys[i][1], smoothstep(0.0, 1.0, u) if keys.size() > 2 else u)
	return keys[-1][1]


func _show(sk: Skeleton3D, a: Animation, t: float) -> void:
	for i in a.get_track_count():
		var path := str(a.track_get_path(i))
		var b := sk.find_bone(path.get_slice("/", path.get_slice_count("/") - 1).get_slice(":", path.count(":")))
		if b < 0:
			continue
		if a.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			sk.set_bone_pose_rotation(b, a.rotation_track_interpolate(i, t))
		elif a.track_get_type(i) == Animation.TYPE_POSITION_3D:
			sk.set_bone_pose_position(b, a.position_track_interpolate(i, t))


func _load_glb(path: String) -> AnimationPlayer:
	var n: Node
	if path.begins_with("res://"):
		n = (load(path) as PackedScene).instantiate()
	else:
		var st := GLTFState.new()
		var doc := GLTFDocument.new()
		doc.append_from_file(path, st)
		n = doc.generate_scene(st)
	add_child(n)
	return n.find_children("*", "AnimationPlayer", true, false)[0]
