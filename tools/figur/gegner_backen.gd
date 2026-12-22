## Backt die Kampfbewegungen der Gegner (22.12., Max: wie beim Helden) → assets/look/figur/gegner_kunst.res. Posen wie in
## scripts/look/kampfkunst.gd, dort steht auch, was die Zahlen bedeuten. Vorgebacken, weil viele Gegner gleichzeitig laufen:
## im Spiel kostet das nicht mehr als jede andere Animation. Neu backen nach jeder Änderung:
##   godot --headless --path . -s tools/figur/gegner_backen.gd
extends SceneTree

const FPS := 60.0
const HIT := Figur.ENEMY_HIT          # s bis zum Treffer
const SLOUCH := {"hip": Vector3(0, -0.1, 0), "turn": 0.0, "bend": 24.0, "hand": Vector3(-38, 0.36, 0.95), "staff": Vector2(0, -20), "two": 0.0,
		"foot_l": Vector3(0.15, 0.1, 0.14), "foot_r": Vector3(-0.17, 0.1, -0.12)}
const LOW := {"hip": Vector3(0, -0.42, 0), "bend": 72.0, "lean": Vector2(14, 0), "hand": Vector3(-30, 0.46, 0.8), "staff": Vector2(0, -30), "two": 0.0,
		"foot_l": Vector3(0.22, 0.1, 0.2), "foot_r": Vector3(-0.22, 0.1, -0.22)}
## Name → [Grundhaltung, Schlüsselposen wie in Kampfkunst.MOVES …]
const MOVES := {
	"claw": [SLOUCH,   # weit ausholen, Kralle reißt quer durch, der Körper fällt hinterher
		[-0.12, 0, {"hip": Vector3(-0.08, -0.16, -0.2), "turn": -52.0, "twist": -36.0, "bend": -6.0, "hand": Vector3(-105, 0.5, 1.6),
			"staff": Vector2(-120, 40), "two": 0.0, "foot_l": Vector3(0.16, 0.18, 0.2), "foot_r": Vector3(-0.24, 0.1, -0.28)}],
		[0.0, 2.2, {"hip": Vector3(0, -0.26, 0.26), "turn": 12.0, "twist": 20.0, "bend": 30.0, "hand": Vector3(0, 0.64, 1.15),
			"staff": Vector2(30, 0), "two": 0.0, "foot_l": Vector3(0.18, 0.1, 0.5), "foot_r": Vector3(-0.22, 0.14, -0.3)}],
		[0.1, 0, {"hip": Vector3(0.06, -0.38, 0.32), "turn": 42.0, "twist": 42.0, "bend": 52.0, "hand": Vector3(70, 0.5, 0.75),
			"staff": Vector2(110, -20), "two": 0.0, "foot_l": Vector3(0.18, 0.1, 0.5), "foot_r": Vector3(-0.24, 0.18, -0.34)}],
		[0.45, 0, {"hip": Vector3(0.06, -0.36, 0.28), "turn": 40.0, "twist": 40.0, "bend": 50.0, "hand": Vector3(76, 0.48, 0.75),
			"staff": Vector2(116, -20), "two": 0.0, "foot_l": Vector3(0.18, 0.1, 0.5), "foot_r": Vector3(-0.24, 0.18, -0.34)}]],
	"smash": [SLOUCH,   # beide Fäuste über den Kopf, ganzer Körper stürzt nach vorn
		[-0.12, 0, {"hip": Vector3(0, 0.02, -0.16), "bend": -34.0, "lean": Vector2(-6, 0), "hand": Vector3(-20, 0.2, 1.95), "staff": Vector2(90, 10),
			"foot_l": Vector3(0.18, 0.16, 0.2), "foot_r": Vector3(-0.2, 0.12, -0.24)}],
		[0.0, 2.2, {"hip": Vector3(0, -0.36, 0.3), "bend": 48.0, "lean": Vector2(12, 0), "hand": Vector3(-14, 0.6, 0.8), "staff": Vector2(90, 0),
			"foot_l": Vector3(0.22, 0.1, 0.5), "foot_r": Vector3(-0.24, 0.14, -0.22)}],
		[0.09, 0, {"hip": Vector3(0, -0.46, 0.32), "bend": 62.0, "lean": Vector2(16, 0), "hand": Vector3(-14, 0.6, 0.62), "staff": Vector2(90, 0),
			"foot_l": Vector3(0.22, 0.1, 0.5), "foot_r": Vector3(-0.24, 0.16, -0.22)}],
		[0.5, 0, {"hip": Vector3(0, -0.4, 0.28), "bend": 54.0, "lean": Vector2(12, 0), "hand": Vector3(-16, 0.56, 0.68), "staff": Vector2(90, 0),
			"foot_l": Vector3(0.22, 0.1, 0.5), "foot_r": Vector3(-0.24, 0.14, -0.22)}]],
	"leap": [LOW,   # Kriecher: duckt sich, springt flach mit beiden Klauen voran
		[-0.18, 0, {"hip": Vector3(0, -0.56, -0.2), "bend": 66.0, "lean": Vector2(18, 0), "hand": Vector3(-60, 0.4, 0.8), "staff": Vector2(90, 0), "two": 0.0,
			"foot_l": Vector3(0.24, 0.1, 0.1), "foot_r": Vector3(-0.24, 0.1, -0.16)}],
		[0.0, 1.4, {"hip": Vector3(0, 0.12, 0.45), "bend": 30.0, "lean": Vector2(42, 0), "hand": Vector3(-24, 0.55, 1.5), "staff": Vector2(90, 0),
			"foot_l": Vector3(0.18, 0.72, -0.35), "foot_r": Vector3(-0.18, 0.6, -0.5)}],
		[0.12, 0, {"hip": Vector3(0, -0.52, 0.4), "bend": 80.0, "lean": Vector2(20, 0), "hand": Vector3(-20, 0.45, 0.72), "staff": Vector2(90, 0),
			"foot_l": Vector3(0.24, 0.1, 0.4), "foot_r": Vector3(-0.24, 0.1, 0.05)}],
		[0.4, 0, LOW]],
	"bash": [SLOUCH,   # Schildstoß: hinter der Tür zusammenziehen, dann mit der Schulter voran
		[-0.1, 0, {"hip": Vector3(0.04, -0.3, -0.22), "turn": 48.0, "twist": 14.0, "bend": 26.0, "hand": Vector3(-30, 0.16, 1.1), "staff": Vector2(40, 0),
			"foot_l": Vector3(0.2, 0.1, 0.24), "foot_r": Vector3(-0.26, 0.1, -0.26)}],
		[0.0, 2.4, {"hip": Vector3(0, -0.26, 0.36), "turn": -24.0, "twist": -22.0, "bend": 20.0, "hand": Vector3(0, 0.3, 1.25), "staff": Vector2(40, 0),
			"foot_l": Vector3(0.18, 0.1, 0.56), "foot_r": Vector3(-0.22, 0.14, -0.3)}],
		[0.4, 0, {"hip": Vector3(0, -0.3, 0.34), "turn": -28.0, "twist": -26.0, "bend": 24.0, "hand": Vector3(0, 0.28, 1.2), "staff": Vector2(40, 0),
			"foot_l": Vector3(0.18, 0.1, 0.56), "foot_r": Vector3(-0.22, 0.14, -0.3)}]],
	"ram": [SLOUCH,   # Brecher: zieht die Ramme zurück, wirft sich mit dem ganzen Gewicht nach vorn (Arme: breaker.gd)
		[-0.14, 0, {"hip": Vector3(-0.04, -0.2, -0.3), "turn": -16.0, "twist": -14.0, "bend": 2.0, "lean": Vector2(-8, 0), "hand": Vector3(-38, 0.36, 0.95),
			"staff": Vector2(0, -20), "two": 0.0, "foot_l": Vector3(0.2, 0.16, 0.22), "foot_r": Vector3(-0.24, 0.1, -0.42)}],
		[0.0, 2.4, {"hip": Vector3(0, -0.26, 0.4), "turn": 12.0, "twist": 10.0, "bend": 30.0, "lean": Vector2(10, 0), "hand": Vector3(-20, 0.4, 0.95),
			"staff": Vector2(0, -20), "two": 0.0, "foot_l": Vector3(0.2, 0.1, 0.62), "foot_r": Vector3(-0.24, 0.16, -0.3)}],
		[0.22, 0, {"hip": Vector3(0, -0.3, 0.36), "turn": 14.0, "twist": 12.0, "bend": 34.0, "lean": Vector2(8, 0), "hand": Vector3(-20, 0.4, 0.95),
			"staff": Vector2(0, -20), "two": 0.0, "foot_l": Vector3(0.2, 0.1, 0.62), "foot_r": Vector3(-0.24, 0.14, -0.3)}],
		[0.75, 0, SLOUCH]],
	"hurl": [SLOUCH, "throw"], "sweep": [{}, "sweep_a"], "slam": [{}, "slam"],   # Schleuderin, Boss: Bewegungen des Helden
	"hurt": [SLOUCH,   # Treffer: Oberkörper wird zurückgerissen, ein Schritt nach hinten
		[-0.02, 0, SLOUCH],
		[0.05, 0, {"hip": Vector3(0.04, -0.2, -0.22), "turn": -18.0, "twist": -30.0, "bend": -36.0, "lean": Vector2(-10, 4), "hand": Vector3(-70, 0.5, 1.3),
			"staff": Vector2(-60, 40), "two": 0.0, "foot_l": Vector3(0.18, 0.2, 0.2), "foot_r": Vector3(-0.24, 0.1, -0.36)}],
		[0.3, 0, SLOUCH]],
}


func _init() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var pup := (load("res://assets/look/figur/puppe.glb") as PackedScene).instantiate()
	root.add_child(pup)
	var sk: Skeleton3D = pup.find_children("*", "Skeleton3D", true, false)[0]
	var art := Kampfkunst.new()
	sk.add_child(art)
	art.active = false
	art.weight = 1.0
	var lib := AnimationLibrary.new()
	for n: String in MOVES:
		var m: Array = MOVES[n]
		var hit := HIT if n != "hurt" else 0.05
		var base := Kampfkunst._full(m[0])
		var src: Array = Kampfkunst.MOVES[m[1]] if m[1] is String else m.slice(1)
		art._keys = [[0.0, 0, base]]
		art._spin = false
		for k in src:
			art._keys.append([hit + k[0], k[1], Kampfkunst._full(k[2])])
		var a := Animation.new()
		a.length = hit + src[-1][0]
		# ab hier läuft der Hieb in echtem Tempo, davor dehnt sich das Ausholen auf die Vorwarnzeit (Figur.enemy_act)
		if n != "hurt":
			a.add_marker("swing", HIT + src[0][0])
		var tracks := {}
		for b: String in art._b:
			tracks[b] = a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(tracks[b], NodePath("Armature/Skeleton3D:" + b))
		var pos := a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(pos, NodePath("Armature/Skeleton3D:pelvis"))
		for i in ceili(a.length * FPS) + 1:
			var t := minf(i / FPS, a.length)
			art._apply(art._pose(t), 1.0 / FPS)
			if n == "bash":   # Schild (linke Hand) steht senkrecht vor dem Körper, die Spitze nach unten
				var h: int = art._b["hand_l"]
				var ch := sk.get_bone_global_pose(sk.find_bone("spine_03")).basis.z
				var fwd := Vector3(ch.x * 0.5, 0.0, 1.0).normalized()
				sk.set_bone_global_pose(h, Transform3D(Basis(-fwd, Vector3.UP.cross(-fwd), Vector3.UP), sk.get_bone_global_pose(h).origin))
			for b: String in tracks:
				a.rotation_track_insert_key(tracks[b], t, sk.get_bone_pose_rotation(art._b[b]))
			a.position_track_insert_key(pos, t, sk.get_bone_pose_position(art._b["pelvis"]))
		a.optimize(0.004, 0.01, 4)
		lib.add_animation(n, a)
	print("gebacken: ", lib.get_animation_list(), " ", ResourceSaver.save(lib, "res://assets/look/figur/gegner_kunst.res", ResourceSaver.FLAG_COMPRESS))
	quit()
