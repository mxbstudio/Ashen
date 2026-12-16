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


## 15.12. (FPS): große Bodenflächen in Kacheln teilen. Im Browser-Renderer zeichnet jedes echte Licht alles, was es
## berührt, noch einmal – bei einer einzigen Fläche über die ganze Karte also den ganzen Boden je Licht. In Kacheln
## nur die Stücke um das Licht. Die Shader rechnen mit Weltkoordinaten, das Bild bleibt gleich.
## Die Ecken aller Kacheln liegen auf einem gemeinsamen Raster mit bitgleichen Werten (15.12., Max: Bild flackerte
## diagonal): mit je eigener Verschiebung je Kachel rundet die Grafikkarte die Kanten verschieden, und durch die
## haarfeinen Spalten blitzte der Hintergrund als schräge Linie (Kachelkante in der Iso-Sicht).
static func tiled_plane(parent: Node3D, size: Vector2, center: Vector3, mat: Material, tile := 16.0, sub := 5.0) -> void:
	var n := Vector2i((size / tile).ceil())
	var step := size / Vector2(n)
	var pm := PlaneMesh.new()
	pm.size = step
	pm.subdivide_width = maxi(int(step.x / sub), 0)
	pm.subdivide_depth = maxi(int(step.y / sub), 0)
	var src := pm.get_mesh_arrays()
	var cells := Vector2(n * Vector2i(pm.subdivide_width + 1, pm.subdivide_depth + 1))   # Rasterfelder über alles
	var lo := Vector2(center.x, center.z) - size / 2.0
	for ix in n.x:
		for iz in n.y:
			var off := lo + Vector2((ix + 0.5) * step.x, (iz + 0.5) * step.y)
			var verts: PackedVector3Array = (src[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
			for i in verts.size():
				# auf den gemeinsamen Raster schnappen: dieselbe Rechnung für jede Kachel -> dieselben Zahlen an der Kante
				var kx := roundf((verts[i].x + off.x - lo.x) / size.x * cells.x)
				var kz := roundf((verts[i].z + off.y - lo.y) / size.y * cells.y)
				verts[i] = Vector3(lo.x + size.x * kx / cells.x, 0.0, lo.y + size.y * kz / cells.y)
			var arr := src.duplicate()
			arr[Mesh.ARRAY_VERTEX] = verts
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var g := MeshInstance3D.new()
			g.mesh = am
			g.material_override = mat
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.position = Vector3(0, center.y, 0)
			parent.add_child(g)
