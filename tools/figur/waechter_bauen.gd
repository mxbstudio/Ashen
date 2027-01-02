## Held „Wächter“, Schritt 2 von 2: packt die Ausgabe von waechter_backen.py (quelle/waechter_teile.*: Form, Gewichte,
## Bindehaltung, Stoff-Knochen) in assets/look/figur/waechter.res (Mesh mit LODs) + waechter_skin.res. Aufruf:
##   godot --headless --path . -s tools/figur/waechter_bauen.gd
extends SceneTree

const SRC := "res://tools/figur/quelle/"


func _init() -> void:
	var info := _pack("waechter_teile", "figur/waechter")
	for f in DirAccess.get_files_at(SRC + "ruestung"):   # Rüstung (ruestung/backen.py): dieselben Knochen
		if f.ends_with(".json"):
			_pack("ruestung/" + f.get_basename(), "ruestung/" + f.get_basename())

	var pup := (load("res://assets/look/figur/puppe.glb") as PackedScene).instantiate()
	var sk: Skeleton3D = pup.find_children("*", "Skeleton3D", true, false)[0]
	var skin := Skin.new()
	for b: String in info["knochen"]:
		var pose: Transform3D
		if info["delta"].has(b):
			var d: Array = info["delta"][b]
			pose = Transform3D(_v(d, 0), _v(d, 3), _v(d, 6), _v(d, 9)) * sk.get_bone_global_rest(sk.find_bone(b))
		else:   # Stoff-Knochen: y zeigt zum nächsten Gelenk
			var j: Array = info["stoff"][b.get_slice("_", 0) if b.begins_with("kutte") else b.left(8)]["gelenke"]
			var k := int(b.right(1))
			var y := (_v(j[k + 1], 0) - _v(j[k], 0)).normalized()
			var x := y.cross(Vector3.BACK).normalized()
			pose = Transform3D(Basis(x, y, x.cross(y)), _v(j[k], 0))
		skin.add_named_bind(b, pose.affine_inverse())
	ResourceSaver.save(skin, "res://assets/look/figur/waechter_skin.res")
	pup.free()
	quit()


func _pack(from: String, to: String) -> Dictionary:
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SRC + from + ".json"))
	var n := int(info["punkte"])
	var file := FileAccess.open(SRC + from + ".bin", FileAccess.READ)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = file.get_buffer(n * 12).to_vector3_array()
	arr[Mesh.ARRAY_NORMAL] = file.get_buffer(n * 12).to_vector3_array()
	var tan := PackedFloat32Array()   # Binormale ist immer cross(N, T): w = 1
	for t in file.get_buffer(n * 12).to_vector3_array():
		tan.append_array([t.x, t.y, t.z, 1.0])
	arr[Mesh.ARRAY_TANGENT] = tan
	arr[Mesh.ARRAY_TEX_UV] = file.get_buffer(n * 8).to_vector2_array()
	arr[Mesh.ARRAY_BONES] = file.get_buffer(n * 16).to_int32_array()
	arr[Mesh.ARRAY_WEIGHTS] = file.get_buffer(n * 16).to_float32_array()
	arr[Mesh.ARRAY_INDEX] = file.get_buffer(int(info["dreiecke"]) * 12).to_int32_array()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(25.0, 60.0, [])
	ResourceSaver.save(im.get_mesh(), "res://assets/look/%s.res" % to, ResourceSaver.FLAG_COMPRESS)
	print(to, ": Punkte ", n, ", Dreiecke ", info["dreiecke"])
	return info


func _v(a: Array, i: int) -> Vector3:
	return Vector3(a[i], a[i + 1], a[i + 2])
