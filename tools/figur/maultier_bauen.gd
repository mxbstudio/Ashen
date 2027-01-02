## Packtier, Schritt 2 (26.12.): packt die Ausgabe von maultier_formen.py (quelle/maultier/<name>.bin/.json) in
## assets/look/maultier/<name>.res (Meta „knochen“ = [Name, Eltern, Gelenk] nur beim Körper) und skin.res.
##   godot --headless --path . -s tools/figur/maultier_bauen.gd
extends SceneTree

const SRC := "res://tools/figur/quelle/maultier/"
const OUT := "res://assets/look/maultier/"


func _init() -> void:
	for f in DirAccess.get_files_at(SRC):
		if f.ends_with(".json"):
			_build(f.get_basename())
	quit()


func _build(name: String) -> void:
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SRC + name + ".json"))
	var count := int(info["punkte"])
	var file := FileAccess.open(SRC + name + ".bin", FileAccess.READ)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = file.get_buffer(count * 12).to_vector3_array()
	arr[Mesh.ARRAY_NORMAL] = file.get_buffer(count * 12).to_vector3_array()
	var tan := PackedFloat32Array()
	for t in file.get_buffer(count * 12).to_vector3_array():
		tan.append_array([t.x, t.y, t.z, 1.0])
	arr[Mesh.ARRAY_TANGENT] = tan
	arr[Mesh.ARRAY_TEX_UV] = file.get_buffer(count * 8).to_vector2_array()
	var bones := file.get_buffer(count * 16).to_int32_array()
	var weights := file.get_buffer(count * 16).to_float32_array()
	if info["skelett"]:
		arr[Mesh.ARRAY_BONES] = bones
		arr[Mesh.ARRAY_WEIGHTS] = weights
	arr[Mesh.ARRAY_INDEX] = file.get_buffer(int(info["dreiecke"]) * 12).to_int32_array()
	if info.has("farbe"):
		arr[Mesh.ARRAY_COLOR] = file.get_buffer(count * 16).to_color_array()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	if not info.has("farbe"):
		im.generate_lods(25.0, 60.0, [])
	var mesh := im.get_mesh()
	if name == "maultier":
		var skin := Skin.new()
		var bone_list := []
		for i in info["knochen"].size():
			var p := Vector3(info["pos"][i][0], info["pos"][i][1], info["pos"][i][2])
			skin.add_named_bind(info["knochen"][i], Transform3D(Basis(), -p))
			bone_list.append([info["knochen"][i], int(info["eltern"][i]), p])
		mesh.set_meta("knochen", bone_list)
		ResourceSaver.save(skin, OUT + "skin.res")
	ResourceSaver.save(mesh, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	print(name, ": Punkte ", count, ", Dreiecke ", info["dreiecke"])
