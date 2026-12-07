## Viele kleine feste Teile zu einem Mesh zusammenfassen (31. Chat, Max: „wenig FPS, selbst am PC“).
## Im Browser kostet jedes sichtbare Teil einen eigenen Zeichenaufruf – ein Haus aus 12 Kästen also 12. Zusammengefasst
## bleibt einer je Material. Zusammengefasst werden nur direkte Kinder von root, die MeshInstance3D ohne eigene Kinder
## und ohne Skript sind, sichtbar und mit material_override – alles, was sich später bewegt, ein-/ausblendet oder die
## Farbe ändert, gehört in skip (oder liegt in einem eigenen Unterknoten). Ändert man das Material, ändert sich das
## zusammengefasste Mesh mit (gleiches Material-Objekt).
class_name MeshMerge


static func merge(root: Node3D, skip: Array = []) -> void:
	if root == null:
		return
	var groups := {}   # [Material, wirft Schatten] -> Teile
	var n := 0
	for c in root.get_children():
		if c is MeshInstance3D and c.get_child_count() == 0 and c.visible and c.get_script() == null \
				and c.mesh != null and c.material_override != null and not c in skip:
			var key := [c.material_override, c.cast_shadow]
			if not groups.has(key):
				groups[key] = []
			groups[key].append(c)
			n += 1
	if n < 2:
		return
	var by_shadow := {}   # wirft Schatten -> ArrayMesh (je Material eine Fläche)
	for key in groups:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for m: MeshInstance3D in groups[key]:
			for s in m.mesh.get_surface_count():
				st.append_from(m.mesh, s, m.transform)
			root.remove_child(m)
			m.queue_free()
		st.set_material(key[0])
		if not by_shadow.has(key[1]):
			by_shadow[key[1]] = ArrayMesh.new()
		st.commit(by_shadow[key[1]])
	for shadow in by_shadow:
		var mi := MeshInstance3D.new()
		mi.mesh = by_shadow[shadow]
		mi.cast_shadow = shadow
		root.add_child(mi)
