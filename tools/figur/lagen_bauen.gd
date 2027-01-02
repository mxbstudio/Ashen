## Macht aus den Zahlen von gravecaller_lagen.py ein Godot-Netz: godot --headless -s tools/figur/lagen_bauen.gd -- <netz.bin> <ziel.res>
extends SceneTree


func _init() -> void:
	var arg := OS.get_cmdline_user_args()
	var d := FileAccess.get_file_as_bytes(arg[0]).to_float32_array()
	var n := int(d[0])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var at := [2]
	var take := func(k: int) -> PackedFloat32Array:
		at[0] += n * k
		return d.slice(at[0] - n * k, at[0])
	var v3 := func(f: PackedFloat32Array) -> PackedVector3Array: return f.to_byte_array().to_vector3_array()
	var v2 := func(f: PackedFloat32Array) -> PackedVector2Array: return f.to_byte_array().to_vector2_array()
	a[Mesh.ARRAY_VERTEX] = v3.call(take.call(3))
	a[Mesh.ARRAY_NORMAL] = v3.call(take.call(3))
	a[Mesh.ARRAY_TEX_UV] = v2.call(take.call(2))
	a[Mesh.ARRAY_TEX_UV2] = v2.call(take.call(2))
	a[Mesh.ARRAY_CUSTOM0] = take.call(4)
	var tri := PackedInt32Array()
	for f in d.slice(at[0]):
		tri.append(int(f))
	a[Mesh.ARRAY_INDEX] = tri
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	m.custom_aabb = AABB(Vector3(-1.4, -0.2, -1.2), Vector3(2.8, 2.9, 2.4))
	ResourceSaver.save(m, arg[1], ResourceSaver.FLAG_COMPRESS)
	print(n, " Punkte, ", tri.size() / 3, " Dreiecke")
	quit()
