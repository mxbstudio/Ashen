## Impostor-Bäcker (22.12.): fotografiert Modelle aus dem Spielwinkel (Orthokamera wie camera_rig.gd) in VIEWS Drehungen.
## Ergebnis: drei Atlanten (Farbe, Normale im Kamera-Raum, Tiefe zur Drehachse), je Modell eine Zeile, je Drehung
## eine Spalte – gelesen von shaders/impostor.gdshader. Am Ende steht das Viereck (rect) für den Shader in der Ausgabe.
## Quellen: "tree:<seed>" (tools/impostor/tree_hd.gd + tree.gdshader, alles gerechnet) oder ein glTF-Pfad.
## Danach tools/impostor/saum.py (verkleinern, Ränder auffüllen, WebP). Aufruf (braucht Bild, nicht --headless):
## xvfb-run godot --path . --rendering-driver opengl3 -s tools/impostor/bake.gd -- <quelle,quelle,…> <ordner> [höhe]
extends SceneTree

const PITCH := -35.264
const YAW := 45.0
const VIEWS := 8
const PX_PER_M := 110.0
const OVERSAMPLE := 2      # doppelt so groß backen, saum.py verkleinert (feine Nadeln ohne Treppen)
const DEPTH_RANGE := 5.0   # ± Meter vor/hinter der Drehachse (muss zu impostor.gdshader passen)
const PALETTES := {
	"asche": {"leaf_low": Color("46525a"), "leaf_high": Color("85734f"), "dry_low": Color("4e372f"), "dry_high": Color("9c4f26"),
		"bark_dark": Color("302e33"), "bark_mid": Color("4c4845"), "bark_warm": Color("76604f")},
	"video": {"leaf_low": Color("5c8250"), "leaf_high": Color("d4ac4a"), "dry_low": Color("a06434"), "dry_high": Color("f08a38"),
		"bark_dark": Color("2c2226"), "bark_mid": Color("634a42"), "bark_warm": Color("94654c")},
}
var PALETTE: Dictionary = PALETTES[OS.get_environment("PAL") if OS.get_environment("PAL") else "asche"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_bake.call_deferred(args[0].split(","), args[1], float(args[2]) if args.size() > 2 else 4.0)


func _bake(sources: PackedStringArray, out_dir: String, height: float) -> void:
	var cam_basis := Basis.from_euler(Vector3(deg_to_rad(PITCH), deg_to_rad(YAW), 0))
	var holders: Array[Node3D] = []
	var umin := INF; var umax := -INF; var vmin := INF; var vmax := -INF
	for src in sources:
		var model := _load(src)
		# Höhe auf `height` (Bäume: alle mit demselben Maß, damit die Wuchsarten verschieden hoch bleiben),
		# Fuß auf y = 0, Stamm (Mitte der unteren 10 %) auf die Drehachse
		var pts := _points(model, Transform3D.IDENTITY)
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for p in pts:
			lo = lo.min(p)
			hi = hi.max(p)
		var foot := Vector3.ZERO
		var nf := 0
		for p in pts:
			if p.y < lo.y + (hi.y - lo.y) * 0.1:
				foot += p
				nf += 1
		foot = Vector3(foot.x / max(nf, 1), lo.y, foot.z / max(nf, 1))
		var s := height / (preload("res://tools/impostor/tree_hd.gd").HEIGHT if model.has_meta("tri") else hi.y - lo.y)
		model.scale = Vector3.ONE * s
		model.position = -foot * s
		for k in VIEWS:
			var r := Basis(Vector3.UP, TAU * k / VIEWS)
			for p in pts:
				var w := r * ((p - foot) * s)
				umin = min(umin, w.dot(cam_basis.x)); umax = max(umax, w.dot(cam_basis.x))
				vmin = min(vmin, w.dot(cam_basis.y)); vmax = max(vmax, w.dot(cam_basis.y))
		var holder := Node3D.new()
		holder.add_child(model)
		holder.visible = false
		holders.append(holder)
	var rect := Rect2(umin - 0.05, vmin - 0.05, umax - umin + 0.1, vmax - vmin + 0.1)
	var cell := Vector2i(int(ceil(rect.size.x * PX_PER_M)), int(ceil(rect.size.y * PX_PER_M))) * OVERSAMPLE
	var vp := SubViewport.new()
	vp.size = cell
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = rect.size.y
	cam.far = 200.0
	var center := cam_basis.x * rect.get_center().x + cam_basis.y * rect.get_center().y
	cam.transform = Transform3D(cam_basis, center + cam_basis.z * 50.0)   # Drehachse 50 m vor der Kamera
	vp.add_child(cam)
	var mats: Array[ShaderMaterial] = []
	for h in holders:
		vp.add_child(h)
		mats.append_array(_bake_materials(h, -50.0))
	DirAccess.make_dir_recursive_absolute(out_dir)
	for mode in 3:
		for m in mats:
			m.set_shader_parameter("mode", mode)
		var atlas := Image.create(cell.x * VIEWS, cell.y * holders.size(), false, Image.FORMAT_RGBA8)
		for row in holders.size():
			holders[row].visible = true
			for k in VIEWS:
				holders[row].rotation.y = TAU * k / VIEWS
				for f in 3:
					await process_frame
				var img := vp.get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				atlas.blit_rect(img, Rect2i(Vector2i.ZERO, cell), Vector2i(k * cell.x, row * cell.y))
			holders[row].visible = false
		atlas.save_png(out_dir.path_join(["col", "nrm", "dep"][mode] + ".png"))
	print("rect = Vector4(%.3f, %.3f, %.3f, %.3f), Zelle %s, Raster %d x %d" % [rect.get_center().x, rect.get_center().y,
			rect.size.x, rect.size.y, cell / OVERSAMPLE, VIEWS, holders.size()])
	quit()


func _load(src: String) -> Node3D:
	if src.begins_with("tree:"):
		var mi := MeshInstance3D.new()
		mi.mesh = preload("res://tools/impostor/tree_hd.gd").build(int(src.substr(5)))
		mi.set_meta("tri", true)
		return mi
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(src, state)
	return doc.generate_scene(state)


## Je Oberfläche ein Bäcker-Material: Rinde und Nadeln gerechnet (tree:) oder die Texturen des glTF.
func _bake_materials(n: Node, ref_z: float) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	if n is MeshInstance3D:
		for si in n.mesh.get_surface_count():
			var m := ShaderMaterial.new()
			if n.has_meta("tri"):
				m.shader = preload("res://tools/impostor/tree.gdshader")
				for key in PALETTE:
					m.set_shader_parameter(key, PALETTE[key])
			else:
				m.shader = preload("res://tools/impostor/bake.gdshader")
				var src_m := n.get_active_material(si) as StandardMaterial3D
				if src_m:
					m.set_shader_parameter("albedo_tex", src_m.albedo_texture)
					m.set_shader_parameter("normal_tex", src_m.normal_texture)
					m.set_shader_parameter("arm_tex", src_m.ao_texture if src_m.ao_texture else src_m.roughness_texture)
			m.set_shader_parameter("ref_z", ref_z)
			m.set_shader_parameter("depth_range", DEPTH_RANGE)
			n.set_surface_override_material(si, m)
			out.append(m)
	for c in n.get_children():
		out.append_array(_bake_materials(c, ref_z))
	return out


func _points(n: Node, xf: Transform3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	var t: Transform3D = xf * ((n as Node3D).transform if n is Node3D else Transform3D.IDENTITY)
	if n is MeshInstance3D:
		for si in n.mesh.get_surface_count():
			var a: PackedVector3Array = n.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for i in range(0, a.size(), 3):
				out.append(t * a[i])
	for c in n.get_children():
		out.append_array(_points(c, t))
	return out
