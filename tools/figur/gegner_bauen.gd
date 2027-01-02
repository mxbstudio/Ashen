## Gegner- und Bewohner-Figuren, Schritt 2 (22.12.): packt die Ausgabe von gegner_formen.py und bewohner_formen.py
## (quelle/<gegner|bewohner>/<name>.bin/.json) in assets/look/<gegner|bewohner>/<name>.res (Mesh mit LODs, Meta „knochen“: Knochen → Ruhe-Position) + <name>_skin.res. Aufruf:
##   godot --headless --path . -s tools/figur/gegner_bauen.gd            alle
##   godot --headless --path . -s tools/figur/gegner_bauen.gd -- puppe   nur quelle/puppe.json für Schritt 1 schreiben
extends SceneTree

const SRC := "res://tools/figur/quelle/%s/"
const OUT := "res://assets/look/%s/"


func _init() -> void:
	var pup := (load("res://assets/look/figur/puppe.glb") as PackedScene).instantiate()
	var sk: Skeleton3D = pup.find_children("*", "Skeleton3D", true, false)[0]
	if "puppe" in OS.get_cmdline_user_args():
		_puppet(sk, pup.find_children("*", "MeshInstance3D", true, false)[0])
	else:
		for kind in ["gegner", "bewohner"]:
			if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(SRC % kind)):
				continue   # nur die andere Gruppe neu gebaut
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT % kind))
			for f in DirAccess.get_files_at(SRC % kind):
				if f.ends_with(".json"):
					_build(SRC % kind + f.get_basename(), OUT % kind + f.get_basename(), sk)
	pup.free()
	quit()


func _build(from: String, to: String, sk: Skeleton3D) -> void:
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from + ".json"))
	var count := int(info["punkte"])
	var file := FileAccess.open(from + ".bin", FileAccess.READ)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = file.get_buffer(count * 12).to_vector3_array()
	arr[Mesh.ARRAY_NORMAL] = file.get_buffer(count * 12).to_vector3_array()
	var tan := PackedFloat32Array()   # Binormale ist immer cross(N, T): w = 1
	for t in file.get_buffer(count * 12).to_vector3_array():
		tan.append_array([t.x, t.y, t.z, 1.0])
	arr[Mesh.ARRAY_TANGENT] = tan
	arr[Mesh.ARRAY_TEX_UV] = file.get_buffer(count * 8).to_vector2_array()
	var bones := file.get_buffer(count * 16).to_int32_array()
	var weights := file.get_buffer(count * 16).to_float32_array()
	if info["skelett"]:   # sonst starr (Ramme, Lichtfresser)
		arr[Mesh.ARRAY_BONES] = bones
		arr[Mesh.ARRAY_WEIGHTS] = weights
	arr[Mesh.ARRAY_INDEX] = file.get_buffer(int(info["dreiecke"]) * 12).to_int32_array()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(25.0, 60.0, [])
	var mesh := im.get_mesh()
	print(to.get_file(), ": Punkte ", count, ", Dreiecke ", info["dreiecke"], ", LODs ", range(im.get_surface_lod_count(0)).map(func(i): return im.get_surface_lod_indices(0, i).size() / 3))
	if not info["skelett"]:
		ResourceSaver.save(mesh, to + ".res", ResourceSaver.FLAG_COMPRESS)
		return
	var skin := Skin.new()
	var rest := {}                # nur Knochen, deren Länge von der Puppe abweicht
	for i in info["knochen"].size():
		var b: String = info["knochen"][i]
		var id := sk.find_bone(b)
		var p := Vector3(info["pos"][i][0], info["pos"][i][1], info["pos"][i][2])
		skin.add_named_bind(b, Transform3D(sk.get_bone_global_rest(id).basis, p).affine_inverse())
		if info["stretch"].has(b):
			rest[b] = sk.get_bone_rest(id).origin * float(info["stretch"][b])
	mesh.set_meta("knochen", rest)
	ResourceSaver.save(mesh, to + ".res", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(skin, to + "_skin.res")


func _puppet(sk: Skeleton3D, mi: MeshInstance3D) -> void:
	var bones := {}
	for i in sk.get_bone_count():
		var o := sk.get_bone_global_rest(i).origin
		bones[sk.get_bone_name(i)] = [sk.get_bone_name(sk.get_bone_parent(i)) if i > 0 else "", [o.x, o.y, o.z]]
	var a := mi.mesh.surface_get_arrays(0)
	var v := []
	for p: Vector3 in a[Mesh.ARRAY_VERTEX]:
		v.append_array([p.x, p.y, p.z])
	var binds := range(mi.skin.get_bind_count()).map(func(i): return str(mi.skin.get_bind_name(i)))
	var f := FileAccess.open("res://tools/figur/quelle/puppe.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"bones": bones, "v": v, "b": Array(a[Mesh.ARRAY_BONES]), "w": Array(a[Mesh.ARRAY_WEIGHTS]),
			"i": Array(a[Mesh.ARRAY_INDEX]), "binds": binds}))
