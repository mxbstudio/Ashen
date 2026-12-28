## Horde, Schritt 3 (28.12., nach gegner_formen.py horde + gegner_bauen.gd): macht aus assets/look/gegner/horde.res ein Mesh ohne
## Skelett und backt die Bewegungen des Kriechers als Knochen-Matrizen in eine Textur (horde_bewegung.res), damit
## shaders/schwarm.gdshader Hunderte in einem Zeichenaufruf bewegt. Je Zeile ein Bild, je Knochen drei Punkte (Zeilen der
## Matrix); der letzte „Knochen“ steht still (Schattenfleck). Meta „clips“: Name → [erste Zeile, Bilder], „eyes“: Augen-Mesh. Aufruf:
##   godot --headless --path . res://tools/figur/horde_backen.tscn
extends Node

const PATH := "res://assets/look/gegner/horde"
const CLIPS := {"idle": "Crouch_Idle", "run": "Crouch_Fwd", "leap": "leap", "die": "Death01"}
const FPS := 30.0
const SHADOW := 0.56   # Halbmesser des Flecks (m)


func _ready() -> void:
	var stage := Node3D.new()
	add_child(stage)
	var f := Figur.enemy(stage, "horde", 2.0, 0.9)
	var skin: Skin = load(PATH + "_skin.res")
	var src: ArrayMesh = load(PATH + ".res")
	var a := src.surface_get_arrays(0)
	var n := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	# nur die benutzten Knochen, je Punkt die zwei stärksten
	var used := {}
	var pick := []
	for v in n:
		var best := range(4).map(func(k): return [a[Mesh.ARRAY_WEIGHTS][v * 4 + k], a[Mesh.ARRAY_BONES][v * 4 + k]])
		best.sort_custom(func(x, y): return x[0] > y[0])
		for k in 2:
			if not used.has(best[k][1]):
				used[best[k][1]] = used.size()
		pick.append(best)
	var head := range(skin.get_bind_count()).filter(func(i): return skin.get_bind_name(i) == "Head")[0] as int
	if not used.has(head):
		used[head] = used.size()
	var still := used.size()

	var custom := PackedVector2Array()   # UV2: die zwei Knochen (erster + 64 × zweiter), Anteil des ersten (2 = Schattenfleck)
	for b in pick:
		custom.append(Vector2(used[b[0][1]] + 64 * used[b[1][1]], b[0][0] / (b[0][0] + b[1][0])))
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:   # Schattenfleck, zuerst gezeichnet
		verts.append(Vector3(c.x, 0.0, c.y) * SHADOW + Vector3(0, 0.03, 0))
		normals.append(Vector3.UP)
		tangents.append_array([1, 0, 0, 1])
		uv.append(c)
		custom.append(Vector2(still, 2.0))
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_TANGENT] = tangents
	out[Mesh.ARRAY_TEX_UV] = uv
	out[Mesh.ARRAY_TEX_UV2] = custom
	out[Mesh.ARRAY_INDEX] = PackedInt32Array([n, n + 1, n + 2, n, n + 2, n + 3]) + (a[Mesh.ARRAY_INDEX] as PackedInt32Array)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)

	var clips := {}
	var rows: Array = []
	for c in CLIPS:
		var anim := f.anim.get_animation("g/" + CLIPS[c])
		var count := roundi(anim.length * FPS)
		clips[c] = [rows.size(), count]
		f.anim.play("g/" + CLIPS[c])
		for i in count:
			f.anim.seek(i / FPS, true)
			var row := []
			row.resize(still + 1)
			for b: int in used:
				var bone := f.skeleton.find_bone(skin.get_bind_name(b))
				row[used[b]] = stage.global_transform.affine_inverse() * f.skeleton.global_transform \
						* f.skeleton.get_bone_global_pose(bone) * skin.get_bind_pose(b)
			row[still] = Transform3D.IDENTITY
			rows.append(row)
	var img := Image.create_empty((still + 1) * 3, rows.size(), false, Image.FORMAT_RGBAH)
	for y in rows.size():
		for b in still + 1:
			var t: Transform3D = rows[y][b]
			for r in 3:
				img.set_pixel(b * 3 + r, y, Color(t.basis.x[r], t.basis.y[r], t.basis.z[r], t.origin[r]))
	ResourceSaver.save(ImageTexture.create_from_image(img), PATH + "_bewegung.res", ResourceSaver.FLAG_COMPRESS)

	# Augen: zwei Punkte am Kopf (wie EnemyBase._fig_step), der Shader zieht sie zur Kamera hin auf
	var e := []
	e.resize(Mesh.ARRAY_MAX)
	var ev := PackedVector3Array()
	var eu := PackedVector2Array()
	var ec := PackedVector2Array()
	var ei := PackedInt32Array()
	for side in [-1.0, 1.0]:
		var at := skin.get_bind_pose(head).affine_inverse() * Vector3(0.036 * side, 0.1, 0.1)
		var k := ev.size()
		ei.append_array([k, k + 1, k + 2, k, k + 2, k + 3])
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			ev.append(at)
			eu.append(c)
			ec.append(Vector2(used[head], 1.0))
	e[Mesh.ARRAY_VERTEX] = ev
	e[Mesh.ARRAY_TEX_UV] = eu
	e[Mesh.ARRAY_TEX_UV2] = ec
	e[Mesh.ARRAY_INDEX] = ei
	var eyes := ArrayMesh.new()
	eyes.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, e)
	mesh.set_meta("clips", clips)
	mesh.set_meta("eyes", eyes)
	ResourceSaver.save(mesh, PATH + ".res", ResourceSaver.FLAG_COMPRESS)
	DirAccess.remove_absolute(PATH + "_skin.res")
	print("Horde: ", n, " Punkte, ", still, " Knochen, Bilder ", clips, ", Textur ", img.get_size())
	get_tree().quit()
