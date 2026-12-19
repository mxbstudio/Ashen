## Überträgt Kevin Iglesias' „Human Melee Animations FREE“ (Standard-Asset-Store-EULA: im Spiel frei, kein Weiterverkauf)
## auf das Skelett der UAL-Puppe → assets/look/figur/kampf.res (AnimationLibrary). Die Original-FBX liegen NICHT im Repo
## (öffentlich): zum Neubauen das Paket nach res://_kev/ kopieren (Male/Combat/…), importieren, dann
##   godot --headless --path . -s tools/figur/kampf_uebertragen.gd
## Beide Skelette stehen in T-Haltung mit Blick nach +Z: je Bild die Welt-Drehung „Ruhe → Pose“ jedes Quell-Knochens auf
## die Ruhe des Ziel-Knochens setzen, dann in lokale Drehungen umrechnen. Becken-Höhe nach Beinlänge skaliert.
extends SceneTree

const SRC := "res://_kev/HumanM@%s.fbx"
const ANIMS := {"AttackPolearm01": "Polearm_Attack", "CombatIdlePolearm01": "Polearm_Idle",
		"Attack2H01": "TwoHand_Attack"}   # Treffmoment: Stoß 0,40 s, Hieb von oben 0,57 s (Stabspitze am schnellsten)
const FPS := 30.0
const MAP := {"B-hips": "pelvis", "B-spine": "spine_01", "B-chest": "spine_03", "B-neck": "neck_01", "B-head": "Head",
		"B-shoulder.L": "clavicle_l", "B-upperArm.L": "upperarm_l", "B-forearm.L": "lowerarm_l", "B-hand.L": "hand_l",
		"B-shoulder.R": "clavicle_r", "B-upperArm.R": "upperarm_r", "B-forearm.R": "lowerarm_r", "B-hand.R": "hand_r",
		"B-thigh.L": "thigh_l", "B-shin.L": "calf_l", "B-foot.L": "foot_l", "B-toe.L": "ball_l",
		"B-thigh.R": "thigh_r", "B-shin.R": "calf_r", "B-foot.R": "foot_r", "B-toe.R": "ball_r"}
const FINGERS := {"indexFinger": "index", "middleFinger": "middle", "ringFinger": "ring", "pinky": "pinky", "thumb": "thumb"}


func _init() -> void:
	var map := MAP.duplicate()
	for f in FINGERS:
		for i in 3:
			for s in ["L", "R"]:
				map["B-%s0%d.%s" % [f, i + 1, s]] = "%s_0%d_%s" % [FINGERS[f], i + 1, s.to_lower()]
	var pup := (load("res://assets/look/figur/puppe.glb") as PackedScene).instantiate()
	root.add_child(pup)
	var tk: Skeleton3D = pup.find_children("*", "Skeleton3D", true, false)[0]
	var lib := AnimationLibrary.new()
	for src_name in ANIMS:
		var scene := (load(SRC % src_name) as PackedScene).instantiate()
		root.add_child(scene)
		var sk: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
		var ap: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		var an: String = ap.get_animation_list()[0]
		var src := ap.get_animation(an)
		var scale := tk.get_bone_global_rest(tk.find_bone("pelvis")).origin.y / sk.get_bone_global_rest(sk.find_bone("B-hips")).origin.y
		# Ziel-Knochen → Quell-Knochen (nicht zugeordnete Ziel-Knochen folgen ihrem Eltern-Knochen)
		var back := {}
		for s in map:
			if sk.find_bone(s) >= 0 and tk.find_bone(map[s]) >= 0:
				back[tk.find_bone(map[s])] = sk.find_bone(s)
		var out := Animation.new()
		out.length = src.length
		var tracks := {}
		for b in tk.get_bone_count():
			var t := out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(t, NodePath("Armature/Skeleton3D:" + tk.get_bone_name(b)))
			tracks[b] = t
		var pt := out.add_track(Animation.TYPE_POSITION_3D)
		out.track_set_path(pt, NodePath("Armature/Skeleton3D:pelvis"))
		var frames := int(ceil(src.length * FPS))
		ap.play(an)
		for fi in frames + 1:
			var time := minf(fi / FPS, src.length)
			ap.seek(time, true)
			var sg := _globals(sk)
			var delta := {}   # Ziel-Knochen → Welt-Drehung Ruhe → Pose
			var glob := {}    # Ziel-Knochen → neue globale Basis
			for b in tk.get_bone_count():
				var par := tk.get_bone_parent(b)
				var d: Basis
				if back.has(b):
					var s: int = back[b]
					d = sg[s].basis.orthonormalized() * sk.get_bone_global_rest(s).basis.orthonormalized().inverse()
				else:
					d = delta[par] if par >= 0 else Basis()
				delta[b] = d
				glob[b] = d * tk.get_bone_global_rest(b).basis.orthonormalized()
				var pg: Basis = glob[par] if par >= 0 else Basis()
				out.rotation_track_insert_key(tracks[b], time, (pg.inverse() * glob[b]).get_rotation_quaternion())
			var hips: Vector3 = sg[sk.find_bone("B-hips")].origin * scale
			var pp := tk.get_bone_parent(tk.find_bone("pelvis"))
			var pg_t: Transform3D = tk.get_bone_global_rest(pp)   # Wurzel bewegt sich nicht
			out.position_track_insert_key(pt, time, pg_t.affine_inverse() * hips)
		if src_name.contains("Idle"):
			out.loop_mode = Animation.LOOP_LINEAR
		out.optimize()
		lib.add_animation(ANIMS[src_name], out)
		# Wo greift die linke Hand den Stab? (Abstand entlang der Stab-Achse der rechten Hand, Mittel über die Bilder)
		if src_name == "AttackPolearm01":
			var sum := 0.0
			for fi in frames + 1:
				ap.seek(minf(fi / FPS, src.length), true)
				var g := _globals(sk)
				var pr: Transform3D = g[sk.find_bone("B-handProp.R")]
				var pl: Transform3D = g[sk.find_bone("B-handProp.L")]
				sum += (pl.origin - pr.origin).dot(pr.basis.y.normalized())
			print("Griff links entlang Stab (m, Quelle): ", sum / (frames + 1))
		scene.free()
		print(ANIMS[src_name], " ", out.length, " s")
	ResourceSaver.save(lib, "res://assets/look/figur/kampf.res", ResourceSaver.FLAG_COMPRESS)
	quit()


## Globale Posen aus den lokalen (get_bone_global_pose liefert im Werkzeug noch den alten Stand).
static func _globals(sk: Skeleton3D) -> Dictionary:
	var g := {}
	for b in sk.get_bone_count():
		var par := sk.get_bone_parent(b)
		g[b] = (g[par] if par >= 0 else Transform3D()) * sk.get_bone_pose(b)
	return g
