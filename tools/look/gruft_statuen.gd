extends Node3D
# Steinfiguren der Gruft backen: assets/look/gruft/{ritter,beter_m,beter_w}.res. Braucht ein Bild (xvfb-run), headless geht nicht:
# xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 64x64 res://tools/look/gruft_statuen.tscn
func save(f: Figur, a: String, t: float, name: String) -> void:
	if f.tree: f.tree.active = false
	f.anim.play(a); f.anim.seek(t, true)
	await get_tree().process_frame
	f.anim.seek(t, true); f.anim.pause()
	f.skeleton.force_update_all_bone_transforms()
	await get_tree().process_frame
	var p := f._puppet()
	var b := p.bake_mesh_from_current_skeleton_pose()
	var xf := global_transform.affine_inverse() * p.global_transform
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(b, 0, xf); st.index()
	var arr := st.commit_to_arrays()
	arr[Mesh.ARRAY_BONES] = null; arr[Mesh.ARRAY_WEIGHTS] = null; arr[Mesh.ARRAY_COLOR] = null; arr[Mesh.ARRAY_TANGENT] = null; arr[Mesh.ARRAY_TEX_UV] = null; arr[Mesh.ARRAY_TEX_UV2] = null
	var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr); im.generate_lods(25, 60, [])
	var m := im.get_mesh()
	print(name, " ", m.get_aabb(), " tris ", m.surface_get_array_index_len(0) / 3)
	ResourceSaver.save(m, "res://assets/look/gruft/%s.res" % name, ResourceSaver.FLAG_COMPRESS)
	f.root.queue_free()
func _ready() -> void:
	await save(Figur.enemy(self, "schild", 0.0, 1.0), "g/Idle_Shield", 0.4, "ritter")
	await save(Figur.make(self, "prediger_m"), "Fixing_Kneeling", 1.7, "beter_m")
	await save(Figur.make(self, "zaeh_w"), "Fixing_Kneeling", 0.9, "beter_w")
	get_tree().quit()
